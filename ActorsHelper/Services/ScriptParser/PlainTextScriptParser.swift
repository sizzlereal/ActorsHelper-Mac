import Foundation

/// Plain text and Fountain-style files; leading spaces act as indentation.
public struct PlainTextScriptParser: ScriptSourceParser {
    public var classifier: ScreenplayClassifier

    public init(classifier: ScreenplayClassifier = ScreenplayClassifier()) {
        self.classifier = classifier
    }

    public func elements(from data: Data) throws -> [ScriptElement] {
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .macOSRoman) else {
            throw ScriptParserError.unreadableFile("Unknown text encoding.")
        }
        return classifier.classify(Self.lines(in: text))
    }

    static func lines(in text: String) -> [RawTextLine] {
        text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map { line in
            RawTextLine(String(line), indent: RawTextLine.leadingWhitespaceWidth(of: line))
        }
    }
}
