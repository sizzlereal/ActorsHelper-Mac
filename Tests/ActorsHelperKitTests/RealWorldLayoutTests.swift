import Foundation
import Testing
@testable import ActorsHelperKit

/// Regressions for layouts seen in real scripts (audition sides, Word
/// drafts with scene titles), reproduced with synthetic text.
@Suite struct RealWorldLayoutTests {
    let importer = ScriptImporter()

    @Test func sidesWithoutActionLinesAndPageFurniture() async throws {
        // Starts 0.62" from the top, like the sample sides PDF.
        let pdf = Fixtures.pdf(rows: Fixtures.sidesRows, topY: 735, pageFurniture: true)
        let script = try await importer.importScript(data: pdf, format: .pdf, title: "Sides")

        #expect(script.lines.map(\.kind) == [.dialogue, .dialogue, .dialogue])
        #expect(script.lines.map(\.characterName) == ["TECH JOURNALIST", "ROBOT", "TECH JOURNALIST"])
        #expect(script.lines.last?.text == "That's your response?")
        #expect(!script.lines.contains { $0.text.contains("Copyright") || $0.text == "2." })
    }

    @Test func sceneTitleAndSluglineMergeIntoOneScene() {
        let text = """
        SCENE 1. THRESHOLD
        INT. TRAIN. MORNING.

        Sophie stares out of the window.

        SCENE 2. ARRIVING
        EXT. TRAIN STATION. DAY.
        """
        let lines = ScriptAssembler().assemble(ScreenplayClassifier().classify(PlainTextScriptParser.lines(in: text)))

        let headings = lines.filter { $0.kind == .sceneHeading }
        #expect(headings.map(\.text) == [
            "SCENE 1. THRESHOLD — INT. TRAIN. MORNING.",
            "SCENE 2. ARRIVING — EXT. TRAIN STATION. DAY.",
        ])
        #expect(headings.map(\.sceneIndex) == [1, 2])
    }

    @Test func allCapsCaptionIsNotColonDialogue() {
        #expect(ScreenplayHeuristics.colonDialogue("CALLING: CARL.") == nil)
        #expect(ScreenplayHeuristics.colonDialogue("CARL: Pick up.")?.name == "CARL")
    }

    @Test func unmatchedBracketInCueIsCleaned() {
        #expect(ScreenplayHeuristics.normalizedCharacterName("CAROLINE)") == "CAROLINE")
    }

    @Test func dominantLanguageIsMajorityOfLines() {
        let lines = [
            "I think we should leave before the storm gets worse.",
            "You always say that, and we never actually go anywhere.",
            "Hvorfor taler I engelsk med hinanden hele tiden?",
            "Fine.",
        ].map { ParsedLine(kind: .dialogue, characterName: "A", text: $0) }

        let result = LanguageDetector().annotate(lines)
        #expect(result.dominantLanguage == "en")
        #expect(result.lines.map(\.languageCode) == ["en", "en", "da", "en"])
    }
}
