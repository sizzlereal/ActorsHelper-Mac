import Foundation

/// A screenplay element, as recognised by a format parser. The
/// `ScriptAssembler` turns a stream of these into `ParsedLine`s.
public enum ScriptElement: Sendable, Equatable {
    case sceneHeading(String)
    case action(String)
    case character(String)
    case parenthetical(String)
    case dialogue(String)
    case transition(String)
    /// A blank line or paragraph boundary that ends the current block.
    case paragraphBreak
}

/// One physical line of text pulled from a source file, plus the layout
/// hints `ScreenplayClassifier` uses to tell cues from dialogue and action.
public struct RawTextLine: Sendable, Equatable {
    public var text: String
    /// Left indent in points, when the source exposes layout.
    public var indent: Double?
    public var isCentered: Bool
    /// Width of the line's text in points, when the source exposes layout.
    public var width: Double?
    /// Marks the gap between two PDF pages, which isn't a paragraph break:
    /// speech and action often run on across it.
    public var isPageBreak = false

    public static let pageBreak: RawTextLine = {
        var line = RawTextLine("")
        line.isPageBreak = true
        return line
    }()

    public init(_ text: String, indent: Double? = nil, isCentered: Bool = false, width: Double? = nil) {
        self.text = text
        self.indent = indent
        self.isCentered = isCentered
        self.width = width
    }

    /// Horizontal middle of the text, when its position and width are known.
    var center: Double? { indent.flatMap { indent in width.map { indent + $0 / 2 } } }

    public static let blank = RawTextLine("")

    public var isBlank: Bool { text.allSatisfy(\.isWhitespace) }

    /// Width of leading spaces/tabs in points, assuming 12pt Courier
    /// (7.2pt per column, tab stops every 4 columns).
    public static func leadingWhitespaceWidth<S: StringProtocol>(of text: S) -> Double {
        var columns = 0
        for character in text {
            if character == " " {
                columns += 1
            } else if character == "\t" {
                columns += 4 - columns % 4
            } else {
                break
            }
        }
        return Double(columns) * 7.2
    }
}

/// Converts the bytes of one source format into screenplay elements.
public protocol ScriptSourceParser: Sendable {
    func elements(from data: Data) throws -> [ScriptElement]
}

public enum ScriptParserError: LocalizedError, Equatable {
    case unsupportedFormat(String)
    case unreadableFile(String?)
    case noTextLayer

    public var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let ext):
            "Files of type “\(ext)” can’t be imported. Use PDF, DOCX, FDX or plain text."
        case .unreadableFile(let detail):
            "The script couldn’t be read." + (detail.map { " \($0)" } ?? "")
        case .noTextLayer:
            "No text could be read from this PDF. If it’s a scan, try a sharper copy."
        }
    }
}
