import Foundation
import NaturalLanguage

/// Detects script language at document and line level with
/// `NLLanguageRecognizer`. Short lines ("Yes.", "Hm?") are unreliable to
/// classify, so they inherit the document's dominant language.
public struct LanguageDetector: Sendable {
    /// Minimum probability for a per-line result to override the document language.
    public var minimumConfidence: Double
    /// Lines shorter than this inherit the document language.
    public var minimumCharacters: Int

    public init(minimumConfidence: Double = 0.75, minimumCharacters: Int = 16) {
        self.minimumConfidence = minimumConfidence
        self.minimumCharacters = minimumCharacters
    }

    public func dominantLanguage(of text: String) -> String? {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        return recognizer.dominantLanguage?.rawValue
    }

    /// The language of one line, falling back to `documentLanguage` when unsure.
    public func language(of text: String, documentLanguage: String?) -> String? {
        guard text.count >= minimumCharacters else { return documentLanguage }
        // No `languageHints` here: any hint makes the recognizer report the
        // hinted language with full confidence, hiding real language switches.
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        guard let best = recognizer.languageHypotheses(withMaximum: 1).max(by: { $0.value < $1.value }),
              best.value >= minimumConfidence else { return documentLanguage }
        return best.key.rawValue
    }

    /// Fills in `languageCode` for every line and returns the dominant language.
    public func annotate(_ lines: [ParsedLine]) -> (lines: [ParsedLine], dominantLanguage: String?) {
        // Classify each line on its own first; running the recognizer over
        // a whole script can misfire (an English draft came back Dutch).
        let detected = lines.map { $0.kind == .dialogue ? language(of: $0.text, documentLanguage: nil) : nil }
        var weights: [String: Int] = [:]
        for (line, code) in zip(lines, detected) {
            if let code { weights[code, default: 0] += line.text.count }
        }
        let dominant = weights.max { $0.value < $1.value }?.key
            ?? dominantLanguage(of: lines.map(\.text).joined(separator: "\n"))
        let annotated = zip(lines, detected).map { line, code in
            var line = line
            line.languageCode = code ?? dominant
            return line
        }
        return (annotated, dominant)
    }
}
