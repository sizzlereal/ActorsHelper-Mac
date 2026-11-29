import Foundation

/// Decides when the actor has finished a line, from transcripts and voice
/// activity. The line ends when most of it has been said followed by a
/// short pause, or when a good part of it has been said followed by a
/// long pause (paraphrasing, a dropped ending). Spacebar overrides both.
public struct LineCompletionDetector: Sendable {
    public struct Timing: Sendable, Equatable {
        /// Pause after (nearly) the whole line before moving on.
        public var endPause: TimeInterval = 0.7
        /// Pause after a short line ("No.", "Thank you.").
        public var shortLinePause: TimeInterval = 0.9
        /// Pause after a partly-said line before giving up on the rest.
        public var giveUpPause: TimeInterval = 2.5
        /// Share of words that counts as "the whole line".
        public var completeCoverage = 0.8
        /// Share of words needed before a long pause ends the line.
        public var giveUpCoverage = 0.4

        public init() {}
    }

    public enum Decision: Sendable, Equatable {
        case listening, finished
    }

    public let timing: Timing
    private let words: [SpokenWord]
    public private(set) var matchedWords = 0
    private var lastSpeech: TimeInterval?
    private var lastTranscript = ""

    public init(line text: String, timing: Timing = Timing()) {
        self.words = SpokenWords.words(in: text)
        self.timing = timing
    }

    public var coverage: Double {
        words.isEmpty ? 1 : Double(matchedWords) / Double(words.count)
    }

    /// The part of the line text said so far, for highlighting.
    public var matchedRange: NSRange? {
        guard matchedWords > 0 else { return nil }
        return NSRange(location: 0, length: NSMaxRange(words[matchedWords - 1].range))
    }

    public mutating func consume(_ event: HeardEvent) -> Decision {
        switch event {
        case .transcript(let text, let time):
            guard text != lastTranscript else { return decide(at: time) }
            lastTranscript = text
            lastSpeech = time
            let heard = SpokenWords.normalizedWords(in: text)
            // Partial results get revised; never move the highlight backwards.
            matchedWords = max(matchedWords, SpokenWords.matchCount(heard: heard, expected: words.map(\.normalized)))
            return decide(at: time)
        case .audio(let isSpeech, let time):
            if isSpeech { lastSpeech = time }
            return decide(at: time)
        case .failed:
            return .listening
        }
    }

    private func decide(at time: TimeInterval) -> Decision {
        guard let lastSpeech else { return .listening }
        let pause = time - lastSpeech
        if words.count <= 3 {
            // Recognisers often miss one-word lines; any matched word will do,
            // and a clear pause after speaking ends it anyway.
            let done = (matchedWords > 0 && pause >= timing.shortLinePause) || pause >= timing.giveUpPause
            return done ? .finished : .listening
        }
        if coverage >= timing.completeCoverage, pause >= timing.endPause { return .finished }
        if coverage >= timing.giveUpCoverage, pause >= timing.giveUpPause { return .finished }
        return .listening
    }
}
