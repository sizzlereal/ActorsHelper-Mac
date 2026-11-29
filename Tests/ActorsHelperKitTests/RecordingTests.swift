import Foundation
import SwiftData
import Testing
@testable import ActorsHelperKit

@Suite struct RecordingTests {
    @Test func srtFormatsTimecodesInOrder() {
        let timecodes = [
            LineTimecode(lineID: UUID(), characterName: "SAM", text: "Second.", start: 65.5, end: 3_725.0125),
            LineTimecode(lineID: UUID(), characterName: "CLAIRE", text: "First.", start: 1.2, end: 3.04),
            LineTimecode(lineID: UUID(), characterName: nil, text: "Empty span", start: 9, end: 9),
        ]
        #expect(SRTExporter.srt(for: timecodes) == """
        1
        00:00:01,200 --> 00:00:03,040
        First.

        2
        00:01:05,500 --> 01:02:05,013
        Second.

        """)
    }

    @Test func takeFilesGetUniqueSafeNames() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }

        let first = try TakeStorage.newMovieURL(title: "Sides: Act 1/Scene 2", take: 1, in: root)
        #expect(first.lastPathComponent == "Sides- Act 1-Scene 2 – Take 1.mov")
        FileManager.default.createFile(atPath: first.path, contents: Data())
        let clash = try TakeStorage.newMovieURL(title: "Sides: Act 1/Scene 2", take: 1, in: root)
        #expect(clash.lastPathComponent == "Sides- Act 1-Scene 2 – Take 1 (2).mov")

        let relative = TakeStorage.relativePath(of: first, in: root)
        #expect(relative == "Sides- Act 1-Scene 2/Sides- Act 1-Scene 2 – Take 1.mov")
        #expect(TakeStorage.url(forRelativePath: relative, in: root).standardizedFileURL == first.standardizedFileURL)
        #expect(TakeStorage.folderName(for: "  ") == "Untitled")
    }

    @Test(.timeLimit(.minutes(1))) @MainActor
    func rehearsalReportsWhenEachLineWasPerformed() async throws {
        let container = try ModelContainer(for: ScriptDocument.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let parsed = try await ScriptImporter().importScript(data: Data(Fixtures.fdx.utf8), format: .fdx, title: "Café")
        let document = ScriptDocument.insert(parsed, into: container.mainContext)
        document.character(named: "SAM")?.isUserRole = true

        let now = ProcessInfo.processInfo.systemUptime
        let listener = ScriptedListener(lines: [[
            // The co-star voice's tail, well before the actor speaks.
            .audio(isSpeech: true, at: now + 95),
            .audio(isSpeech: true, at: now + 100),
            .transcript("I came because you asked me to remember", at: now + 101.5),
            .audio(isSpeech: false, at: now + 102),
            .audio(isSpeech: false, at: now + 102.4),
        ]])
        let reader = CastReader(registry: VoiceEngineRegistry())
        reader.volume = 0
        reader.rateMultiplier = 2
        let controller = RecitationController(reader: reader, listener: listener)
        await controller.load(document)

        var timings: [LineTiming] = []
        controller.onLineFinished = { timings.append($0) }
        controller.start()
        for _ in 0..<200 where controller.state != .finished { try await Task.sleep(for: .milliseconds(50)) }

        #expect(timings.map(\.characterName) == ["CLAIRE", "SAM"])
        let claire = try #require(timings.first)
        #expect(claire.end > claire.start)
        // The actor's line spans their speech, not the listening window or
        // earlier noise: words heard at +101.5 mean speech began by +100.
        let sam = try #require(timings.last)
        #expect(sam.start == now + 100)
        #expect(abs(sam.end - (now + 101.8)) < 0.001)
    }
}
