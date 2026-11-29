import Foundation

/// When a line was performed, in system uptime. For the actor's lines the
/// span covers their actual speech, not the whole listening window.
public struct LineTiming: Sendable, Equatable {
    public var lineID: UUID
    public var characterName: String?
    public var text: String
    public var start: TimeInterval
    public var end: TimeInterval
}

/// Tracks the line in progress for `RecitationController.onLineFinished`.
struct LineClock {
    private struct Current {
        let lineID: UUID
        let characterName: String?
        let text: String
        let began: TimeInterval
        var firstVoice: TimeInterval?
        var firstWords: TimeInterval?
        var lastVoice: TimeInterval?
        var lastWords: TimeInterval?
    }

    /// The recogniser reports words this long after they're spoken, at most.
    static let recognitionLag: TimeInterval = 1.5
    /// Tail added after the last recognised word.
    static let wordTail: TimeInterval = 0.3

    private var current: Current?

    mutating func begin(_ line: ScriptLine, at time: TimeInterval) {
        current = Current(lineID: line.lineID, characterName: line.characterName, text: line.text, began: time)
    }

    /// Microphone level above the room noise (may include the co-star
    /// voice's tail or a cough).
    mutating func heardVoice(at time: TimeInterval) {
        guard current != nil else { return }
        if current?.firstVoice == nil { current?.firstVoice = time }
        current?.lastVoice = time
    }

    /// A transcript update: words were actually recognised.
    mutating func heardWords(at time: TimeInterval) {
        guard current != nil else { return }
        if current?.firstWords == nil { current?.firstWords = time }
        current?.lastWords = time
    }

    /// Ends the line in progress, if any. Recognised words anchor the span;
    /// voice activity refines the start without letting earlier noise
    /// stretch it.
    mutating func finish(at time: TimeInterval) -> LineTiming? {
        guard let line = current else { return nil }
        current = nil
        let start: TimeInterval
        let end: TimeInterval
        if let firstWords = line.firstWords, let lastWords = line.lastWords {
            let earliest = firstWords - Self.recognitionLag
            start = min(max(line.firstVoice ?? earliest, earliest), firstWords)
            end = lastWords + Self.wordTail
        } else {
            start = line.firstVoice ?? line.began
            end = line.lastVoice ?? time
        }
        return LineTiming(
            lineID: line.lineID,
            characterName: line.characterName,
            text: line.text,
            start: start,
            end: max(end, start)
        )
    }
}
