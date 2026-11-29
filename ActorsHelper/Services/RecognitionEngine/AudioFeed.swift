import AVFoundation
import Foundation
import Speech

/// Shared between the audio thread, the recogniser's callback queue and
/// the main actor: forwards microphone buffers to the current line's
/// recognition request and turns levels into voice-activity events.
final class AudioFeed: @unchecked Sendable {
    private let lock = NSLock()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var continuation: AsyncStream<HeardEvent>.Continuation?
    private var session = 0
    /// Adaptive estimate of room noise, in dBFS.
    private var noiseFloor: Float = -60
    private var windowStart: TimeInterval = 0
    private var windowHadSpeech = false
    private var windowPeak: Float = -160
    private var lastLevel: Float = -160

    /// Loudest level of the last tenth of a second, in dBFS.
    var level: Float { lock.withLock { lastLevel } }

    /// Starts a new line; returns its session number so late results from
    /// a previous line's recogniser can be ignored.
    func begin(request: SFSpeechAudioBufferRecognitionRequest, continuation: AsyncStream<HeardEvent>.Continuation) -> Int {
        lock.withLock {
            session += 1
            self.request = request
            self.continuation = continuation
            windowStart = ProcessInfo.processInfo.systemUptime
            windowHadSpeech = false
            return session
        }
    }

    func end() {
        let (request, continuation) = lock.withLock {
            defer {
                self.request = nil
                self.continuation = nil
            }
            return (self.request, self.continuation)
        }
        request?.endAudio()
        continuation?.finish()
    }

    func emit(_ event: HeardEvent, session: Int) {
        let continuation = lock.withLock { self.session == session ? self.continuation : nil }
        continuation?.yield(event)
    }

    /// Called on the audio thread for every microphone buffer.
    func receive(_ buffer: AVAudioPCMBuffer) {
        let level = Self.decibels(of: buffer)
        let now = ProcessInfo.processInfo.systemUptime
        // Plain lock/unlock: a `withLock` closure returning these values
        // crashes the Swift 6.2 compiler's region-isolation pass.
        lock.lock()
        // The floor drops instantly to quiet levels and creeps up slowly,
        // so it tracks the room rather than the voice.
        noiseFloor = level < noiseFloor ? level : min(noiseFloor + 0.02, level)
        windowHadSpeech = windowHadSpeech || level > max(noiseFloor + 10, -55)
        windowPeak = max(windowPeak, level)
        let request = self.request
        var event: HeardEvent?
        if now - windowStart >= 0.1 {
            lastLevel = windowPeak
            windowPeak = -160
            event = .audio(isSpeech: windowHadSpeech, at: now)
            windowStart = now
            windowHadSpeech = false
        }
        let continuation = self.continuation
        lock.unlock()

        if let request { request.append(Self.mono(buffer)) }
        if let event { continuation?.yield(event) }
    }

    /// Speech recognition expects one channel; multi-channel interfaces
    /// otherwise produce no results. Takes the first channel.
    private static func mono(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer {
        guard buffer.format.channelCount > 1, let source = buffer.floatChannelData,
              let format = AVAudioFormat(standardFormatWithSampleRate: buffer.format.sampleRate, channels: 1),
              let mono = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: buffer.frameLength),
              let target = mono.floatChannelData else { return buffer }
        mono.frameLength = buffer.frameLength
        target[0].update(from: source[0], count: Int(buffer.frameLength))
        return mono
    }

    private static func decibels(of buffer: AVAudioPCMBuffer) -> Float {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return -160 }
        var sum: Float = 0
        for index in 0..<Int(buffer.frameLength) { sum += samples[index] * samples[index] }
        let rms = (sum / Float(buffer.frameLength)).squareRoot()
        return 20 * log10(max(rms, 1e-8))
    }
}
