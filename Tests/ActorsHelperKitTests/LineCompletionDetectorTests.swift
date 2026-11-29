import Foundation
import Testing
@testable import ActorsHelperKit

@Suite struct LineCompletionDetectorTests {
    private let line = "No, I meant—why not give clearer messages?"

    /// Feeds a transcript at `time`, then silence ticks every 0.1s until `until`.
    private func run(_ detector: inout LineCompletionDetector, said text: String, at time: TimeInterval, until end: TimeInterval) -> TimeInterval? {
        if detector.consume(.transcript(text, at: time)) == .finished { return time }
        var now = time
        while now < end {
            now += 0.1
            if detector.consume(.audio(isSpeech: false, at: now)) == .finished { return now }
        }
        return nil
    }

    @Test func wholeLineFinishesAfterAShortPause() throws {
        var detector = LineCompletionDetector(line: line)
        let finishedAt = try #require(run(&detector, said: "No I meant why not give clearer messages", at: 10, until: 12))
        #expect(finishedAt >= 10.7 && finishedAt < 10.9)
        #expect(detector.coverage == 1)
    }

    @Test func dramaticPauseMidLineKeepsListening() {
        var detector = LineCompletionDetector(line: line)
        // Two of eight words, then a long silence: not enough to give up on.
        #expect(run(&detector, said: "No I", at: 10, until: 15) == nil)
    }

    @Test func paraphraseEndsAfterTheLongPause() throws {
        var detector = LineCompletionDetector(line: line)
        let finishedAt = try #require(run(&detector, said: "No I meant why don't you give clear", at: 10, until: 14))
        #expect(finishedAt >= 12.5)
    }

    @Test func toleratesRecogniserSlipsAndSkippedWords() {
        let expected = SpokenWords.normalizedWords(in: "Je ne sais pas pourquoi tu es venu ici ce soir.")
        let heard = SpokenWords.normalizedWords(in: "je sais pas pourquoi tu es venue ce soir")
        #expect(SpokenWords.matchCount(heard: heard, expected: expected) == expected.count)
        #expect(SpokenWords.normalize("You’re") == "youre")
        #expect(SpokenWords.isSimilar("colour", "color"))
        #expect(!SpokenWords.isSimilar("cat", "hat"))
    }

    @Test func revisedPartialsNeverMoveProgressBackwards() {
        var detector = LineCompletionDetector(line: line)
        _ = detector.consume(.transcript("No I meant why not", at: 1))
        let progress = detector.matchedWords
        _ = detector.consume(.transcript("Know I", at: 1.2))
        #expect(detector.matchedWords == progress)
        #expect(detector.matchedRange == NSRange(location: 0, length: ("No, I meant—why not" as NSString).length))
    }

    @Test func shortLineEndsOnPauseEvenIfMisheard() throws {
        var detector = LineCompletionDetector(line: "No.")
        _ = detector.consume(.audio(isSpeech: true, at: 5))
        var now = 5.0
        var finishedAt: TimeInterval?
        while now < 9, finishedAt == nil {
            now += 0.1
            if detector.consume(.audio(isSpeech: false, at: now)) == .finished { finishedAt = now }
        }
        // Nothing recognised: falls back to the long pause.
        #expect(try #require(finishedAt) >= 7.5)

        var heard = LineCompletionDetector(line: "No.")
        let quick = run(&heard, said: "No", at: 5, until: 7)
        #expect(quick.map { $0 < 6.1 } == true)
    }

    @Test func silenceBeforeSpeakingNeverFinishes() {
        var detector = LineCompletionDetector(line: line)
        var finished = false
        for tick in 0..<100 where detector.consume(.audio(isSpeech: false, at: Double(tick) / 10)) == .finished {
            finished = true
        }
        #expect(!finished)
    }
}
