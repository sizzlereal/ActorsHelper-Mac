import Foundation
import NaturalLanguage

/// A word of a script line, normalised for comparison with recognised speech.
struct SpokenWord: Sendable, Equatable {
    let normalized: String
    /// UTF-16 range in the original line text.
    let range: NSRange
}

/// Tokenising and loose matching between script text and speech transcripts.
enum SpokenWords {
    static func words(in text: String) -> [SpokenWord] {
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        return tokenizer.tokens(for: text.startIndex..<text.endIndex).compactMap { range in
            let normalized = normalize(text[range])
            return normalized.isEmpty ? nil : SpokenWord(normalized: normalized, range: NSRange(range, in: text))
        }
    }

    static func normalizedWords(in text: String) -> [String] {
        words(in: text).map(\.normalized)
    }

    /// Case, accents and punctuation removed: "You’re" → "youre".
    static func normalize<S: StringProtocol>(_ token: S) -> String {
        String(token)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .filter { $0.isLetter || $0.isNumber }
    }

    /// How far into `expected` the speaker has got: walks the heard words in
    /// order, letting each match one of the next few expected words so
    /// dropped or swapped words don't stall progress.
    static func matchCount(heard: [String], expected: [String], lookahead: Int = 4) -> Int {
        var next = 0
        var matched = 0
        for word in heard where next < expected.count {
            let window = next..<min(next + lookahead, expected.count)
            if let hit = window.first(where: { isSimilar(word, expected[$0]) }) {
                next = hit + 1
                matched = next
            }
        }
        return matched
    }

    /// Exact, or within a small edit distance for longer words, which
    /// absorbs recogniser slips such as "colour"/"color".
    static func isSimilar(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        let shorter = min(a.count, b.count)
        guard shorter >= 4 else { return false }
        return editDistance(a, b, limit: shorter >= 8 ? 2 : 1) != nil
    }

    /// Levenshtein distance, or nil once it exceeds `limit`.
    private static func editDistance(_ a: String, _ b: String, limit: Int) -> Int? {
        let a = Array(a), b = Array(b)
        guard abs(a.count - b.count) <= limit else { return nil }
        var previous = Array(0...b.count)
        for i in 1...a.count {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
            }
            guard current.min() ?? 0 <= limit else { return nil }
            previous = current
        }
        return previous[b.count] <= limit ? previous[b.count] : nil
    }
}
