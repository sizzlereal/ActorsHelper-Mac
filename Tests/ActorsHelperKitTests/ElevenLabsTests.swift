import Foundation
import Testing
@testable import ActorsHelperKit

@Suite struct ElevenLabsTests {
    @Test func wordTimingsFollowCharacterStarts() {
        let text = "Can we  cut it?"
        let starts = text.indices.enumerated().map { Double($0.offset) / 10 }
        let words = WordTiming.words(in: text, characterStarts: starts)
        #expect(words.map { ($0.1.location, $0.1.length) }.map { "\($0),\($1)" } == ["0,3", "4,2", "8,3", "12,3"])
        #expect(words.map(\.0) == [0, 0.4, 0.8, 1.2])
    }

    /// A French line keeps the character's ElevenLabs voice instead of
    /// switching to an Apple French voice.
    @Test func multilingualVoicesKeepTheirCharacters() {
        let studio = VoiceDescriptor(
            providerID: "elevenlabs", identifier: "rachel", name: "Rachel", languageCode: "en",
            gender: .female, quality: .studio, otherLanguages: ElevenLabsClient.languages
        )
        let amelie = VoiceDescriptor(providerID: "system", identifier: "amelie", name: "Amélie", languageCode: "fr-CA", gender: .female)
        #expect(studio.matches(language: "fr-FR") && studio.matches(language: "fil") && !studio.matches(language: "he"))
        let voice = VoiceCasting().bestVoice(gender: .female, language: "fr", in: [studio, amelie])
        #expect(voice?.identifier == "rachel")
    }

    @Test func savedLinesCanBeCountedAndCleared() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "el-usage-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data(count: 1000).write(to: directory.appending(path: "a.json"))
        try Data(count: 500).write(to: directory.appending(path: "b.json"))
        let cache = SpeechClipCache(directory: directory)
        let usage = await cache.usage()
        #expect(usage.lines == 2 && usage.bytes == 1500)
        await cache.clear()
        #expect(await cache.usage().lines == 0)
    }

    @Test @MainActor func registryFollowsTheKey() {
        let registry = VoiceEngineRegistry()
        registry.refreshCloudProviders(apiKey: "test-key")
        #expect(registry.engines[ElevenLabsVoiceEngine.providerID] != nil)
        registry.refreshCloudProviders(apiKey: nil)
        #expect(registry.engines[ElevenLabsVoiceEngine.providerID] == nil)
    }

    /// Talks to ElevenLabs for real (about 20 characters of quota). Runs only
    /// when ELEVENLABS_KEY_FILE points at a file holding an API key.
    @Test func generatesAndCachesALine() async throws {
        guard let path = ProcessInfo.processInfo.environment["ELEVENLABS_KEY_FILE"],
              let key = try? String(contentsOfFile: path, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines),
              !key.isEmpty else { return }
        let client = ElevenLabsClient(apiKey: key)
        let voices = try await client.voices()
        #expect(voices.contains { $0.gender == .male } && voices.contains { $0.gender == .female })
        let voice = try #require(voices.first { $0.gender == .male })

        let cache = SpeechClipCache(directory: FileManager.default.temporaryDirectory.appending(path: "el-cache-\(UUID())"))
        let text = "Can we cut the crap?"
        let clip = try await cache.clip(text: text, voiceID: voice.identifier, client: client)
        #expect(clip.audio.count > 1000)
        #expect(clip.characterStarts.count == text.count)
        #expect(await cache.isCached(text: text, voiceID: voice.identifier))
        // A second request is served from disk, not the network.
        let start = Date()
        _ = try await cache.clip(text: text, voiceID: voice.identifier, client: ElevenLabsClient(apiKey: "invalid"))
        #expect(Date().timeIntervalSince(start) < 0.5)
        await cache.clear()
    }
}
