import Foundation
import SwiftData
import Testing
@testable import ActorsHelperKit

@Suite @MainActor struct RecitationControllerTests {
    @Test(.timeLimit(.minutes(1)))
    func readsCoStarLinesAndWaitsOnTheActorsLines() async throws {
        let container = try ModelContainer(for: ScriptDocument.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let parsed = try await ScriptImporter().importScript(data: Data(Fixtures.fdx.utf8), format: .fdx, title: "Café")
        let document = ScriptDocument.insert(parsed, into: container.mainContext)
        document.character(named: "SAM")?.isUserRole = true

        let reader = CastReader(registry: VoiceEngineRegistry())
        reader.volume = 0
        reader.rateMultiplier = 2
        let controller = RecitationController(reader: reader)
        await controller.load(document)

        controller.start()
        #expect(await waitFor { controller.state == .waitingForUser })
        let samLine = document.orderedLines.first { $0.characterName == "SAM" }
        #expect(controller.currentLineID == samLine?.lineID)

        controller.advance()
        #expect(await waitFor { controller.state == .finished })
        #expect(controller.currentLineID == nil)
    }

    @Test func startingOnAnActionLineBeginsAtTheNextDialogue() async throws {
        let container = try ModelContainer(for: ScriptDocument.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let parsed = try await ScriptImporter().importScript(data: Data(Fixtures.fdx.utf8), format: .fdx, title: "Café")
        let document = ScriptDocument.insert(parsed, into: container.mainContext)
        for character in document.characters { character.isUserRole = true }

        let controller = RecitationController(reader: CastReader(registry: VoiceEngineRegistry()))
        await controller.load(document)
        let action = try #require(document.orderedLines.first { $0.kind == .action })
        controller.start(at: action.lineID)

        #expect(await waitFor { controller.state == .waitingForUser })
        #expect(controller.currentLineID == document.orderedLines.first { $0.characterName == "CLAIRE" }?.lineID)
        controller.stop()
        #expect(controller.state == .idle)
    }

    @Test(.timeLimit(.minutes(1)))
    func advancesOnItsOwnWhenTheActorFinishesSpeaking() async throws {
        let container = try ModelContainer(for: ScriptDocument.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let parsed = try await ScriptImporter().importScript(data: Data(Fixtures.fdx.utf8), format: .fdx, title: "Café")
        let document = ScriptDocument.insert(parsed, into: container.mainContext)
        document.character(named: "SAM")?.isUserRole = true

        let listener = ScriptedListener(lines: [[
            .audio(isSpeech: true, at: 1.0),
            .transcript("I came because you asked me to remember", at: 1.4),
            .audio(isSpeech: false, at: 1.8),
            .audio(isSpeech: false, at: 2.2),
        ]])
        let reader = CastReader(registry: VoiceEngineRegistry())
        reader.volume = 0
        reader.rateMultiplier = 2
        let controller = RecitationController(reader: reader, listener: listener)
        await controller.load(document)

        controller.start()
        #expect(await waitFor { controller.state == .finished })
        #expect(listener.languages == ["en"])
        #expect(listener.isShutDown)
    }

    @Test func withoutPermissionItFallsBackToSpace() async throws {
        let container = try ModelContainer(for: ScriptDocument.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let parsed = try await ScriptImporter().importScript(data: Data(Fixtures.fdx.utf8), format: .fdx, title: "Café")
        let document = ScriptDocument.insert(parsed, into: container.mainContext)
        for character in document.characters { character.isUserRole = true }

        let listener = ScriptedListener(lines: [], failure: .notAuthorized)
        let controller = RecitationController(reader: CastReader(registry: VoiceEngineRegistry()), listener: listener)
        await controller.load(document)
        controller.start()

        #expect(await waitFor { controller.state == .waitingForUser })
        #expect(controller.listenerError == ListenerError.notAuthorized.errorDescription)
        #expect(!controller.isListening)
        controller.advance()
        #expect(await waitFor { controller.currentLineID == document.orderedLines.first { $0.characterName == "SAM" }?.lineID })
        controller.stop()
    }

    private func waitFor(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<200 {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return condition()
    }
}
