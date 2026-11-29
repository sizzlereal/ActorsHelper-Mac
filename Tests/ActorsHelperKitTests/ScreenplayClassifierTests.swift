import Testing
@testable import ActorsHelperKit

@Suite struct ScreenplayClassifierTests {
    private func parse(_ text: String) -> [ParsedLine] {
        let elements = ScreenplayClassifier().classify(PlainTextScriptParser.lines(in: text))
        return ScriptAssembler().assemble(elements)
    }

    @Test func unindentedScriptUsesBlankLinesAndCase() {
        let lines = parse("""
        12 INT. PARK - DAY 12

        Anna sits on a bench. A DOG barks.

        ANNA
        Is this seat taken?

        BEN (O.S.)
        (smiling)
        It is now.
        """)

        #expect(lines.map(\.kind) == [.sceneHeading, .action, .dialogue, .dialogue])
        #expect(lines[0].text == "INT. PARK - DAY")
        #expect(lines[2].characterName == "ANNA")
        #expect(lines[3].characterName == "BEN")
        #expect(lines[3].parenthetical == "(smiling)")
        #expect(lines[3].text == "It is now.")
    }

    @Test func colonFormatForSidesAndPlays() {
        let lines = parse("""
        HAMLET: To be, or not to be.
        HORATIO: My lord?
        He exits.
        """)

        #expect(lines.compactMap(\.characterName) == ["HAMLET", "HORATIO"])
        #expect(lines[1].text == "My lord?")
    }

    @Test func allCapsActionIsNotACue() {
        let lines = parse("""
        BOOM
        THE WINDOWS SHATTER

        Glass everywhere.
        """)

        #expect(lines.allSatisfy { $0.kind == .action })
    }

    @Test func pageFurnitureIsDropped() {
        let lines = parse("""
        MARY
        I was going to say
        (MORE)
        2.
        MARY (CONT'D)
        something kind.
        """)

        #expect(lines.filter { $0.kind == .dialogue }.map(\.text) == ["I was going to say", "something kind."])
        #expect(!lines.contains { $0.text.contains("MORE") || $0.text == "2." })
    }

    @Test func cueNamesAreNormalized() {
        #expect(ScreenplayHeuristics.normalizedCharacterName("Mary  Jane (V.O.) (CONT’D)") == "MARY JANE")
        #expect(ScreenplayHeuristics.looksLikeCue("DR. SMITH", requireUppercase: true))
        #expect(!ScreenplayHeuristics.looksLikeCue("Mary", requireUppercase: true))
        #expect(!ScreenplayHeuristics.looksLikeCue("BANG!", requireUppercase: true))
        #expect(ScreenplayHeuristics.looksLikeCue("小明", requireUppercase: false))
    }
}
