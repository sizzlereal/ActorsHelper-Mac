import Foundation
import NaturalLanguage

/// Guesses a character's gender so the voice engine can cast a matching
/// voice. Evidence, strongest first: a gendered title in the cue ("MRS.
/// HALE", "FATHER"), subject pronouns in action lines near the
/// character's name, then a short list of common first names. Anything
/// uncertain stays `.unspecified`; the user can always override.
public struct GenderInferrer: Sendable {
    public init() {}

    public func infer(names: [String], from lines: [ParsedLine]) -> [String: VoiceGender] {
        let action = lines.filter { $0.kind == .action }.map(\.text)
        let evidence = pronounEvidence(for: names, in: action)
        var result: [String: VoiceGender] = [:]
        for name in names {
            result[name] = gender(for: name, evidence: evidence[name] ?? Evidence())
        }
        return result
    }

    struct Evidence: Equatable {
        var female = 0
        var male = 0
    }

    func gender(for name: String, evidence: Evidence) -> VoiceGender {
        let words = Self.words(in: name)
        if words.contains(where: GenderLexicon.femaleTitles.contains) { return .female }
        if words.contains(where: GenderLexicon.maleTitles.contains) { return .male }
        if let first = words.first {
            if GenderLexicon.femaleNames.contains(first) { return .female }
            if GenderLexicon.maleNames.contains(first) { return .male }
        }
        if evidence.female > evidence.male * 2 { return .female }
        if evidence.male > evidence.female * 2 { return .male }
        return .unspecified
    }

    /// Counts "she/herself" vs "he/himself" after a character is named as the
    /// subject (within the first words) of a sentence that mentions no one
    /// else, and in the sentence right after. "She looks at Morten" says
    /// nothing about Morten; neither do object pronouns ("John hands her…").
    func pronounEvidence(for names: [String], in paragraphs: [String]) -> [String: Evidence] {
        let keys = Dictionary(uniqueKeysWithValues: names.map { name in
            let words = Self.words(in: name).filter { !GenderLexicon.isTitle($0) }
            return (name, words.isEmpty ? Self.words(in: name) : words)
        })
        var evidence: [String: Evidence] = [:]
        for paragraph in paragraphs {
            var carried: String?
            for sentence in Self.sentences(in: paragraph) {
                let words = Self.words(in: sentence)
                let wordSet = Set(words)
                let mentioned = names.filter { name in
                    guard let key = keys[name], !key.isEmpty else { return false }
                    return key.allSatisfy(wordSet.contains)
                }
                var named: String?
                if mentioned.count == 1, let key = keys[mentioned[0]]?.first,
                   let position = words.firstIndex(of: key), position < 3 {
                    named = mentioned[0]
                }
                if let subject = named ?? (mentioned.isEmpty ? carried : nil) {
                    let start = named.flatMap { keys[$0]?.first }.flatMap(words.firstIndex(of:)) ?? 0
                    let after = words[start...]
                    evidence[subject, default: Evidence()].female += after.filter { $0 == "she" || $0 == "herself" }.count
                    evidence[subject, default: Evidence()].male += after.filter { $0 == "he" || $0 == "himself" }.count
                }
                // Carry the subject one sentence only.
                carried = named
            }
        }
        return evidence
    }

    static func words(in text: String) -> [String] {
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        return tokenizer.tokens(for: text.startIndex..<text.endIndex).map { text[$0].lowercased() }
    }

    static func sentences(in text: String) -> [String] {
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = text
        return tokenizer.tokens(for: text.startIndex..<text.endIndex).map { String(text[$0]) }
    }
}
