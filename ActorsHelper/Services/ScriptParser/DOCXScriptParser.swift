import AppKit
import Foundation

/// Reads Word documents through AppKit's built-in Office Open XML importer
/// and feeds paragraph indents and alignment to the classifier.
public struct DOCXScriptParser: ScriptSourceParser {
    public var classifier: ScreenplayClassifier

    public init(classifier: ScreenplayClassifier = ScreenplayClassifier()) {
        self.classifier = classifier
    }

    public func elements(from data: Data) throws -> [ScriptElement] {
        let attributed: NSAttributedString
        do {
            attributed = try NSAttributedString(
                data: data,
                options: [.documentType: NSAttributedString.DocumentType.officeOpenXML],
                documentAttributes: nil
            )
        } catch {
            throw ScriptParserError.unreadableFile(error.localizedDescription)
        }
        return classifier.classify(Self.lines(in: attributed))
    }

    static func lines(in attributed: NSAttributedString) -> [RawTextLine] {
        let string = attributed.string as NSString
        var lines: [RawTextLine] = []
        string.enumerateSubstrings(
            in: NSRange(location: 0, length: string.length),
            options: .byParagraphs
        ) { paragraph, range, _, _ in
            guard let paragraph, range.length > 0 else {
                lines.append(.blank)
                return
            }
            let style = attributed.attribute(.paragraphStyle, at: range.location, effectiveRange: nil)
                as? NSParagraphStyle
            let paragraphIndent = Double(style?.firstLineHeadIndent ?? 0)
            let isCentered = style?.alignment == .center
            // Soft line breaks (Shift-Return) split a paragraph into lines.
            for line in paragraph.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "\u{2028}" || $0.isNewline }) {
                let indent = paragraphIndent + RawTextLine.leadingWhitespaceWidth(of: line)
                lines.append(RawTextLine(String(line), indent: indent, isCentered: isCentered))
            }
        }
        return lines
    }
}
