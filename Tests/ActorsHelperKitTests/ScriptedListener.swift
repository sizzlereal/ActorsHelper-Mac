import Foundation
@testable import ActorsHelperKit

/// Plays back pre-recorded events for each of the actor's lines.
@MainActor
final class ScriptedListener: LineListening {
    private var lines: [[HeardEvent]]
    private let failure: ListenerError?
    private(set) var languages: [String?] = []
    private(set) var isShutDown = false

    init(lines: [[HeardEvent]], failure: ListenerError? = nil) {
        self.lines = lines
        self.failure = failure
    }

    func prepare() async throws {
        if let failure { throw failure }
        isShutDown = false
    }

    func listen(languageCode: String?, contextualStrings: [String]) throws -> AsyncStream<HeardEvent> {
        languages.append(languageCode)
        let events = lines.isEmpty ? [] : lines.removeFirst()
        // Like the real listener, the stream stays open after the events.
        return AsyncStream { continuation in
            for event in events { continuation.yield(event) }
        }
    }

    func endLine() {}

    func shutdown() {
        isShutDown = true
    }
}
