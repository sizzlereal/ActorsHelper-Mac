import Foundation
import Testing
@testable import ActorsHelperKit

@Suite struct ScriptImporterTests {
    let importer = ScriptImporter()

    @Test func fdxProducesTypedLinesAndSkipsTitlePage() async throws {
        let script = try await importer.importScript(data: Data(Fixtures.fdx.utf8), format: .fdx, title: "Café")

        #expect(script.lines.map(\.kind) == [.sceneHeading, .action, .dialogue, .dialogue, .transition])
        #expect(script.characters.map(\.name) == ["CLAIRE", "SAM"])

        let claire = try #require(script.dialogueLines.first)
        #expect(claire.text == "Je ne sais pas pourquoi tu es venu ici ce soir.")
        #expect(claire.parenthetical == "(softly)")
        #expect(claire.languageCode == "fr")
        #expect(script.dialogueLines.last?.languageCode == "en")
        #expect(!script.lines.contains { $0.text.contains("NOT A LINE") })
    }

    @Test(arguments: [ScriptFormat.pdf, .docx, .plainText])
    func indentedScreenplayIsParsedConsistently(format: ScriptFormat) async throws {
        let data: Data = switch format {
        case .pdf: Fixtures.pdf(rows: Fixtures.screenplayRows)
        case .docx: try Fixtures.docx(rows: Fixtures.screenplayRows)
        default: Data(Fixtures.plainText(rows: Fixtures.screenplayRows).utf8)
        }
        let script = try await importer.importScript(data: data, format: format, title: "Kitchen")

        #expect(script.lines.map(\.kind) == [.sceneHeading, .action, .dialogue, .dialogue, .transition])
        #expect(script.lines[0].text == "INT. KITCHEN - NIGHT")
        #expect(script.lines[1].text == "Mary stirs a pot. She doesn't look up when the door opens.")

        let mary = script.dialogueLines[0]
        #expect(mary.characterName == "MARY")
        #expect(mary.text == "You're late. Dinner went cold an hour ago. Again.")
        #expect(mary.parenthetical == "(beat)")

        let john = script.dialogueLines[1]
        #expect(john.characterName == "JOHN")
        #expect(john.text == "Traffic on the bridge was terrible.")
        #expect(script.dominantLanguage == "en")
        #expect(script.characters.map(\.lineCount) == [1, 1])
    }

    @Test func unsupportedExtensionThrows() async {
        await #expect(throws: ScriptParserError.unsupportedFormat("pages")) {
            try await importer.importScript(at: URL(fileURLWithPath: "/tmp/script.pages"))
        }
    }

    @Test func emptyPDFReportsMissingTextLayer() async {
        await #expect(throws: ScriptParserError.noTextLayer) {
            try await importer.importScript(data: Fixtures.pdf(rows: []), format: .pdf, title: "Scan")
        }
    }
}
