import Foundation
import Testing
@testable import ActorsHelperKit

@Suite struct GenderInferrerTests {
    let inferrer = GenderInferrer()

    private func action(_ text: String) -> ParsedLine { ParsedLine(kind: .action, text: text) }

    @Test func titlesBeatEverythingElse() {
        let result = inferrer.infer(names: ["MRS. KOWALSKI", "OLD MAN", "FATHER"], from: [])
        #expect(result == ["MRS. KOWALSKI": .female, "OLD MAN": .male, "FATHER": .male])
    }

    @Test func subjectPronounsNearTheNameDecide() {
        let lines = [
            action("RIVER (30s) bursts in. She drops her keys."),
            action("Kai watches River. He says nothing."),
            action("Kai hands her the cup."),
        ]
        let result = inferrer.infer(names: ["RIVER", "KAI"], from: lines)
        // "Kai watches River" names both, so it's ambiguous; "her" is an object pronoun.
        #expect(result["RIVER"] == .female)
        #expect(result["KAI"] == .unspecified)
    }

    @Test func pronounsAboutSomeoneElseAreIgnored() {
        let lines = [action("She looks at Bjarke. She laughs."), action("Bjarke turns away. He sighs.")]
        #expect(inferrer.infer(names: ["BJARKE"], from: lines)["BJARKE"] == .male)
    }

    @Test func commonNamesNeedNoEvidence() {
        let result = inferrer.infer(names: ["SOPHIE", "MORTEN", "SAM"], from: [])
        #expect(result == ["SOPHIE": .female, "MORTEN": .male, "SAM": .unspecified])
    }

    @Test func importerStoresInferredGender() async throws {
        let script = try await ScriptImporter().importScript(data: Data(Fixtures.fdx.utf8), format: .fdx, title: "Café")
        #expect(script.characters.map(\.gender) == [.female, .unspecified])
    }
}

@Suite @MainActor struct SystemVoiceEngineTests {
    @Test func listsInstalledVoicesWithProviderIDs() async {
        let voices = await SystemVoiceEngine().availableVoices()
        #expect(!voices.isEmpty)
        #expect(voices.allSatisfy { $0.providerID == "system" && !$0.languageCode.isEmpty })
    }

    @Test(.timeLimit(.minutes(1)))
    func speakingStreamsStartWordsAndFinish() async {
        let engine = SystemVoiceEngine()
        let request = SpeechRequest(text: "Hello there, friend.", languageCode: "en-US", rateMultiplier: 2, volume: 0)
        var events: [SpeechEvent] = []
        for await event in engine.speak(request) { events.append(event) }

        #expect(events.first == .started)
        #expect(events.last == .finished)
        #expect(events.contains { if case .willSpeak = $0 { true } else { false } })
    }

    @Test(.timeLimit(.minutes(1)))
    func stoppingEndsTheStreamAsCancelled() async {
        let engine = SystemVoiceEngine()
        let stream = engine.speak(SpeechRequest(text: String(repeating: "A long line. ", count: 20), languageCode: "en-US", volume: 0))
        engine.stop()
        var events: [SpeechEvent] = []
        for await event in stream { events.append(event) }
        #expect(events.last == .cancelled)
    }
}
