import AudioToolbox
import AVFoundation
import Foundation

/// Cleans up a recorded take's sound with Apple's Sound Isolation audio
/// unit: decodes the movie's audio, renders it offline through the effect,
/// and swaps the result back in beside the untouched video.
public struct VoiceIsolationProcessor: Sendable {
    /// Isolated voice share, 0–100 (100 = voice only).
    public var mix: Float
    static let sampleRate = 48_000.0

    public init(mix: Float) {
        self.mix = mix
    }

    public func process(movieAt movie: URL) async throws {
        let asset = AVURLAsset(url: movie)
        guard let audioTrack = try await asset.loadTracks(withMediaType: .audio).first else { return }
        let scratch = FileManager.default.temporaryDirectory.appending(path: "isolation-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }

        let raw = scratch.appending(path: "raw.caf")
        let clean = scratch.appending(path: "clean.caf")
        try await decode(audioTrack, of: asset, to: raw)
        try render(raw, to: clean)

        let output = scratch.appending(path: "take.mov")
        // The camera's sound often starts a moment after the first frame.
        let audioStart = try await audioTrack.load(.timeRange).start
        try await remux(video: asset, audio: AVURLAsset(url: clean), at: audioStart, to: output)
        _ = try FileManager.default.replaceItemAt(movie, withItemAt: output)
    }

    /// The movie's audio as 48 kHz mono float PCM.
    private func decode(_ track: AVAssetTrack, of asset: AVAsset, to url: URL) async throws {
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsNonInterleaved: false,
            AVLinearPCMIsBigEndianKey: false,
            AVSampleRateKey: Self.sampleRate,
            AVNumberOfChannelsKey: 1,
        ])
        reader.add(output)
        guard reader.startReading() else { throw reader.error ?? ProcessingError.unreadable }
        let format = AVAudioFormat(standardFormatWithSampleRate: Self.sampleRate, channels: 1)!
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        while let sample = output.copyNextSampleBuffer() {
            let frames = AVAudioFrameCount(CMSampleBufferGetNumSamples(sample))
            guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { continue }
            buffer.frameLength = frames
            let status = CMSampleBufferCopyPCMDataIntoAudioBufferList(
                sample, at: 0, frameCount: Int32(frames), into: buffer.mutableAudioBufferList
            )
            guard status == noErr else { throw ProcessingError.unreadable }
            try file.write(from: buffer)
        }
        if reader.status == .failed { throw reader.error ?? ProcessingError.unreadable }
    }

    /// Renders `input` through Sound Isolation, faster than real time, and
    /// removes the effect's delay so lips stay in sync.
    private func render(_ input: URL, to url: URL) throws {
        let source = try AVAudioFile(forReading: input)
        let format = source.processingFormat
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        let effect = AVAudioUnitEffect(audioComponentDescription: AudioComponentDescription(
            componentType: kAudioUnitType_Effect,
            componentSubType: kAudioUnitSubType_AUSoundIsolation,
            componentManufacturer: kAudioUnitManufacturer_Apple,
            componentFlags: 0,
            componentFlagsMask: 0
        ))
        engine.attach(player)
        engine.attach(effect)
        engine.connect(player, to: effect, format: format)
        engine.connect(effect, to: engine.mainMixerNode, format: format)
        try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
        AudioUnitSetParameter(effect.audioUnit, AudioUnitParameterID(kAUSoundIsolationParam_WetDryMixPercent), kAudioUnitScope_Global, 0, mix, 0)
        AudioUnitSetParameter(
            effect.audioUnit, AudioUnitParameterID(kAUSoundIsolationParam_SoundToIsolate), kAudioUnitScope_Global, 0,
            AudioUnitParameterValue(kAUSoundIsolationSoundType_HighQualityVoice), 0
        )
        try engine.start()
        defer { engine.stop() }

        let dry = try Self.samples(of: source)
        source.framePosition = 0
        player.scheduleFile(source, at: nil)
        player.play()

        // Render with a second of headroom: the effect delays its output by
        // more than it reports, so the delay is measured instead.
        let total = source.length + AVAudioFramePosition(format.sampleRate)
        var wet: [Float] = []
        wet.reserveCapacity(Int(total))
        let buffer = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: engine.manualRenderingMaximumFrameCount)!
        while engine.manualRenderingSampleTime < total {
            let frames = AVAudioFrameCount(min(Int64(buffer.frameCapacity), total - engine.manualRenderingSampleTime))
            guard try engine.renderOffline(frames, to: buffer) == .success else { throw ProcessingError.renderFailed }
            wet.append(contentsOf: UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
        }
        let delay = SignalAlignment.delay(of: wet, behind: dry, sampleRate: format.sampleRate)
        let aligned = Array(wet[min(delay, wet.count)...].prefix(dry.count))

        let output = try AVAudioFile(forWriting: url, settings: [
            // 16-bit PCM: AAC adds encoder priming that shifts the sound.
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVSampleRateKey: format.sampleRate,
            AVNumberOfChannelsKey: 1,
        ])
        guard let result = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(aligned.count)) else { return }
        result.frameLength = AVAudioFrameCount(aligned.count)
        aligned.withUnsafeBufferPointer { result.floatChannelData![0].update(from: $0.baseAddress!, count: aligned.count) }
        try output.write(from: result)
    }

    private static func samples(of file: AVAudioFile) throws -> [Float] {
        guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)) else { return [] }
        try file.read(into: buffer)
        return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
    }

    private func remux(video asset: AVAsset, audio: AVAsset, at audioStart: CMTime, to url: URL) async throws {
        let composition = AVMutableComposition()
        let duration = try await asset.load(.duration)
        for videoTrack in try await asset.loadTracks(withMediaType: .video) {
            let track = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
            try track?.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: videoTrack, at: .zero)
            track?.preferredTransform = try await videoTrack.load(.preferredTransform)
        }
        if let audioTrack = try await audio.loadTracks(withMediaType: .audio).first {
            let audioDuration = try await audio.load(.duration)
            let track = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
            let length = min(duration - audioStart, audioDuration)
            try track?.insertTimeRange(CMTimeRange(start: .zero, duration: length), of: audioTrack, at: audioStart)
        }
        guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough) else {
            throw ProcessingError.renderFailed
        }
        try await export.export(to: url, as: .mov)
    }

    enum ProcessingError: LocalizedError {
        case unreadable, renderFailed

        var errorDescription: String? {
            switch self {
            case .unreadable: "The take’s sound couldn’t be read."
            case .renderFailed: "The take’s sound couldn’t be cleaned up."
            }
        }
    }
}
