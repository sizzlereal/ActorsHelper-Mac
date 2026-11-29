import AVFoundation
import Foundation
import Synchronization

/// Speaks with the voices installed in System Settings › Accessibility ›
/// Spoken Content, via `AVSpeechSynthesizer`.
@MainActor
public final class SystemVoiceEngine: NSObject, VoiceEngineProtocol {
    public nonisolated static let providerID = "system"
    public nonisolated var providerID: String { Self.providerID }

    private struct Playback {
        var utterance: ObjectIdentifier?
        var continuation: AsyncStream<SpeechEvent>.Continuation?
    }

    private let synthesizer = AVSpeechSynthesizer()
    /// Delegate callbacks may arrive on any thread; they yield straight into
    /// the stream under this lock so word events keep their order.
    private let playback = Mutex(Playback())

    public override init() {
        super.init()
        synthesizer.delegate = self
    }

    public func availableVoices() async -> [VoiceDescriptor] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { !$0.voiceTraits.contains(.isNoveltyVoice) && !$0.voiceTraits.contains(.isPersonalVoice) }
            .map(VoiceDescriptor.init(systemVoice:))
    }

    public func speak(_ request: SpeechRequest) -> AsyncStream<SpeechEvent> {
        stop()
        let utterance = Self.makeUtterance(for: request)
        let id = ObjectIdentifier(utterance)
        let (stream, continuation) = AsyncStream.makeStream(of: SpeechEvent.self)
        continuation.onTermination = { [weak self] reason in
            guard case .cancelled = reason else { return }
            Task { @MainActor in self?.stop(ifPlaying: id) }
        }
        playback.withLock { $0 = Playback(utterance: id, continuation: continuation) }
        synthesizer.speak(utterance)
        return stream
    }

    public func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        finish(nil, with: .cancelled)
    }

    private func stop(ifPlaying id: ObjectIdentifier) {
        let isCurrent = playback.withLock { $0.utterance == id }
        if isCurrent { stop() }
    }

    private static func makeUtterance(for request: SpeechRequest) -> AVSpeechUtterance {
        let utterance = AVSpeechUtterance(string: request.text)
        utterance.voice = request.voiceIdentifier.flatMap(AVSpeechSynthesisVoice.init(identifier:))
            ?? request.languageCode.flatMap(AVSpeechSynthesisVoice.init(language:))
        let rate = AVSpeechUtteranceDefaultSpeechRate * Float(request.rateMultiplier)
        utterance.rate = min(max(rate, AVSpeechUtteranceMinimumSpeechRate), AVSpeechUtteranceMaximumSpeechRate)
        utterance.pitchMultiplier = min(max(request.pitchMultiplier, 0.5), 2)
        utterance.volume = min(max(request.volume, 0), 1)
        return utterance
    }

    // MARK: Stream plumbing (callable from any thread)

    private nonisolated func yield(_ event: SpeechEvent, for id: ObjectIdentifier) {
        let continuation = playback.withLock { $0.utterance == id ? $0.continuation : nil }
        continuation?.yield(event)
    }

    /// Ends the stream for `id`, or for whatever is playing when `id` is nil.
    private nonisolated func finish(_ id: ObjectIdentifier?, with event: SpeechEvent) {
        let continuation = playback.withLock { state -> AsyncStream<SpeechEvent>.Continuation? in
            guard id == nil || state.utterance == id else { return nil }
            defer { state = Playback() }
            return state.continuation
        }
        continuation?.yield(event)
        continuation?.finish()
    }
}

extension SystemVoiceEngine: AVSpeechSynthesizerDelegate {
    public nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        yield(.started, for: ObjectIdentifier(utterance))
    }

    public nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        willSpeakRangeOfSpeechString characterRange: NSRange,
        utterance: AVSpeechUtterance
    ) {
        yield(.willSpeak(characterRange), for: ObjectIdentifier(utterance))
    }

    public nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        finish(ObjectIdentifier(utterance), with: .finished)
    }

    public nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        finish(ObjectIdentifier(utterance), with: .cancelled)
    }
}

extension VoiceDescriptor {
    init(systemVoice voice: AVSpeechSynthesisVoice) {
        let gender: VoiceGender = switch voice.gender {
        case .female: .female
        case .male: .male
        default: .unspecified
        }
        let quality: VoiceQuality = switch voice.quality {
        case .premium: .premium
        case .enhanced: .enhanced
        default: Self.isLegacy(voice.identifier) ? .basic : .standard
        }
        self.init(
            providerID: SystemVoiceEngine.providerID,
            identifier: voice.identifier,
            name: voice.name,
            languageCode: voice.language,
            gender: gender,
            quality: quality
        )
    }

    /// Apple's 1990s-era voices (Eloquence's Eddy, Flo…, MacinTalk's Fred,
    /// Kathy, Ralph…): selectable, never the default.
    static func isLegacy(_ identifier: String) -> Bool {
        identifier.hasPrefix("com.apple.eloquence.") || identifier.hasPrefix("com.apple.speech.synthesis.voice.")
    }
}
