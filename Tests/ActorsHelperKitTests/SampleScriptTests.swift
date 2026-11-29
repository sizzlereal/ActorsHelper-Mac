import AppKit
import Foundation
import PDFKit
import Testing
@testable import ActorsHelperKit

/// The sample script shipped with the app: a PDF with a title page and
/// dialogue centred on the page instead of indented.
@Suite struct SampleScriptTests {
    private let url = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "ActorsHelper/App/Sample/For the Greater Good (Sample).pdf")

    @Test func readsCentredDialogueAndSkipsTitlePage() async throws {
        let script = try await ScriptImporter().importScript(at: url)
        #expect(Set(script.characters.map(\.name)) == ["HACKER", "DETECTIVE"])

        let dialogue = script.lines.filter { $0.kind == .dialogue }
        #expect(dialogue.count >= 20)
        #expect(dialogue.first?.characterName == "HACKER")
        #expect(dialogue.first?.text == "What are you doing in Prague, Detective?")
        // A cue at the foot of a page keeps the speech on the next page.
        #expect(dialogue.contains { $0.characterName == "HACKER" && $0.text == "Ah…" })
        #expect(script.lines.filter { $0.kind == .action }.allSatisfy { !$0.text.hasPrefix("I want nothing") })
        #expect(script.lines.contains { $0.kind == .action && $0.text == "DETECTIVE walks away." })
        // Speech that runs on from the previous page without a repeated cue.
        #expect(dialogue.contains { $0.characterName == "DETECTIVE" && $0.text.contains("bury your head in the sand") })
    }

    /// The same script as a scan: every page flattened to an image, so the
    /// text has to be recognised.
    @Test func readsAScannedCopy() async throws {
        let original = try #require(PDFDocument(url: url))
        let scan = PDFDocument()
        for index in 0..<original.pageCount {
            let page = try #require(original.page(at: index))
            let size = page.bounds(for: .mediaBox).size
            let image = page.thumbnail(of: CGSize(width: size.width * 2.5, height: size.height * 2.5), for: .mediaBox)
            // Like a phone scan: an image page, not at Letter/A4 size.
            scan.insert(try #require(PDFPage(image: image)), at: index)
        }
        let data = try #require(scan.dataRepresentation())
        #expect(PDFDocument(data: data)?.page(at: 1)?.string?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)

        let script = try await ScriptImporter().importScript(data: data, format: .pdf, title: "Scan")
        #expect(Set(script.characters.map(\.name)) == ["HACKER", "DETECTIVE"])
        let dialogue = script.lines.filter { $0.kind == .dialogue }
        #expect(dialogue.count >= 20)
        #expect(dialogue.first?.text.hasPrefix("What are you doing in Prague") == true)
    }
}
