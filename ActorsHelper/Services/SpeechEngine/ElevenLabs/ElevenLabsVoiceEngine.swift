import AVFoundation
import Foundation

/// Studio-quality voices from ElevenLabs, with the user's own API key.
/// Lines are generated once and cached; if ElevenLabs can't be reached
/// (offline, key revoked, characters used up) the line is read by an Apple
/// voice instead so the rehearsal carries on.
@MainActor
public final class ElevenLabsVoiceEngine: VoiceEngineProtocol {
    public nonisolated static let providerID = "elevenlabs"
    public nonisolated var providerID: String { Self.providerID }

    let client: ElevenLabsClient
    private let cache: SpeechClipCache
    private let fallback: any VoiceEngineProtocol
    private var voices: [VoiceDescriptor]?
    private var player: AVAudioPlayer?
    private var playback: Task<Void, Never>?
    private var continuation: AsyncStream<SpeechEvent>.Continuation?
    /// Why the last line fell back to an Apple voice, if it did.
    public private(set) var lastError: String?

    public init(apiKey: String, fallback: any VoiceEngineProtocol = SystemVoiceEngine()) {
        client = ElevenLabsClient(apiKey: apiKey)
        cache = SpeechClipCache()
        self.fallback = fallback
    }

    public func availableVoices() async -> [VoiceDescriptor] {
        if let voices { return voices }
        do {
            let fetched = try await client.voices()
            voices = fetched
            lastError = nil
            return fetched
        } catch {
            lastError = error.localizedDescription
            return []
        }
    }

    public func speak(_ request: SpeechRequest) -> AsyncStream<SpeechEvent> {
        stop()
        let (stream, continuation) = AsyncStream.makeStream(of: SpeechEvent.self)
        self.continuation = continuation
        continuation.onTermination = { [weak self] reason in
            guard case .cancelled = reason else { return }
            Task { @MainActor in self?.stop() }
        }
        playback = Task { [weak self] in await self?.play(request, into: continuation) }
        return stream
    }

    /// Generates a line ahead of time so it plays without a pause.
    public func prefetch(_ request: SpeechRequest) {
        guard let voiceID = request.voiceIdentifier else { return }
        let cache = cache, client = client, text = request.text
        Task.detached(priority: .utility) { _ = try? await cache.clip(text: text, voiceID: voiceID, client: client) }
    }

    public func stop() {
        playback?.cancel()
        playback = nil
        player?.stop()
        player = nil
        fallback.stop()
        continuation?.yield(.cancelled)
        continuation?.finish()
        continuation = nil
    }

    private func play(_ request: SpeechRequest, into continuation: AsyncStream<SpeechEvent>.Continuation) async {
        let clip: SpeechClip
        do {
            guard let voiceID = request.voiceIdentifier else { throw ElevenLabsError.badResponse }
            clip = try await cache.clip(text: request.text, voiceID: voiceID, client: client)
            lastError = nil
        } catch {
            guard !Task.isCancelled else { return }
            lastError = error.localizedDescription
            var apple = request
            apple.voiceIdentifier = nil
            for await event in fallback.speak(apple) { continuation.yield(event) }
            finish(continuation, with: nil)
            return
        }
        guard !Task.isCancelled, let player = try? AVAudioPlayer(data: clip.audio) else {
            finish(continuation, with: Task.isCancelled ? nil : .finished)
            return
        }
        let rate = Float(min(max(request.rateMultiplier, 0.5), 2))
        player.enableRate = rate != 1
        player.rate = rate
        player.volume = min(max(request.volume, 0), 1)
        self.player = player
        player.play()
        continuation.yield(.started)

        for (time, range) in WordTiming.words(in: request.text, characterStarts: clip.characterStarts) {
            let wait = time / Double(rate) - player.currentTime / Double(rate)
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard !Task.isCancelled else { return }
            continuation.yield(.willSpeak(range))
        }
        while player.isPlaying, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(30))
        }
        guard !Task.isCancelled else { return }
        finish(continuation, with: .finished)
    }

    private func finish(_ continuation: AsyncStream<SpeechEvent>.Continuation, with event: SpeechEvent?) {
        if let event { continuation.yield(event) }
        continuation.finish()
    }
}

/// Turns per-character start times into (start time, word range) pairs
/// for word-by-word highlighting.
enum WordTiming {
    static func words(in text: String, characterStarts: [Double]) -> [(TimeInterval, NSRange)] {
        var result: [(TimeInterval, NSRange)] = []
        var index = text.startIndex
        var offset = 0
        while index < text.endIndex {
            guard !text[index].isWhitespace else {
                index = text.index(after: index)
                offset += 1
                continue
            }
            let start = index, startOffset = offset
            while index < text.endIndex, !text[index].isWhitespace {
                index = text.index(after: index)
                offset += 1
            }
            let time = startOffset < characterStarts.count ? characterStarts[startOffset] : characterStarts.last ?? 0
            result.append((time, NSRange(start..<index, in: text)))
        }
        return result
    }
}
