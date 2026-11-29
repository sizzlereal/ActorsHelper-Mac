import Foundation
import SwiftData
import Testing
@testable import ActorsHelperKit

@Suite @MainActor struct ScriptDocumentTests {
    @Test func insertingParsedScriptBuildsOrderedModels() async throws {
        let parsed = try await ScriptImporter().importScript(data: Data(Fixtures.fdx.utf8), format: .fdx, title: "Café")
        let container = try ModelContainer(
            for: ScriptDocument.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext

        let document = ScriptDocument.insert(parsed, sourceFileName: "cafe.fdx", into: context)
        try context.save()

        #expect(document.orderedLines.map(\.lineID) == parsed.lines.map(\.id))
        #expect(document.orderedCharacters.map(\.name) == ["CLAIRE", "SAM"])
        #expect(document.orderedCharacters.first?.languageCode == "fr")

        let sam = try #require(document.character(named: "SAM"))
        sam.isUserRole = true
        let samLine = try #require(document.orderedLines.first { $0.characterName == "SAM" })
        #expect(document.isUserLine(samLine))

        let fetched = try context.fetch(FetchDescriptor<ScriptLine>())
        #expect(fetched.count == parsed.lines.count)
    }

    @Test func languageDetectorFallsBackForShortLines() {
        let detector = LanguageDetector()
        #expect(detector.language(of: "Oui.", documentLanguage: "en") == "en")
        #expect(detector.language(of: "Wo bist du gestern Abend gewesen, mein Freund?", documentLanguage: "en") == "de")
    }
}
