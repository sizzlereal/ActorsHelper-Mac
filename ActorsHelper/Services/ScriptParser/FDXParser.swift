import Foundation

/// Parses Final Draft (.fdx) XML. FDX paragraphs carry explicit element
/// types, so no layout heuristics are needed.
public struct FDXParser: ScriptSourceParser {
    public init() {}

    public func elements(from data: Data) throws -> [ScriptElement] {
        let delegate = FDXParserDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        guard parser.parse() else {
            throw ScriptParserError.unreadableFile(parser.parserError?.localizedDescription)
        }
        return delegate.elements
    }
}

private final class FDXParserDelegate: NSObject, XMLParserDelegate {
    private(set) var elements: [ScriptElement] = []
    private var path: [String] = []
    private var paragraphType: String?
    private var isInText = false
    private var buffer = ""

    /// Script body paragraphs live under <Content>; title pages and
    /// headers/footers reuse <Paragraph> and must be skipped.
    private var isInScriptBody: Bool {
        path.contains("Content") && !path.contains("TitlePage") && !path.contains("HeaderAndFooter")
    }

    func parser(
        _ parser: XMLParser,
        didStartElement name: String,
        namespaceURI: String?,
        qualifiedName: String?,
        attributes: [String: String] = [:]
    ) {
        path.append(name)
        if name == "Paragraph", isInScriptBody, let type = attributes["Type"] {
            paragraphType = type
            buffer = ""
        } else if name == "Text", paragraphType != nil {
            isInText = true
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if isInText { buffer += string }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement name: String,
        namespaceURI: String?,
        qualifiedName: String?
    ) {
        if name == "Text" {
            isInText = false
        } else if name == "Paragraph", let type = paragraphType {
            emit(type: type, text: buffer)
            paragraphType = nil
        }
        path.removeLast()
    }

    private func emit(type: String, text raw: String) {
        let text = raw.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !text.isEmpty else { return }
        switch type {
        case "Scene Heading":
            elements.append(.sceneHeading(text))
        case "Character":
            elements.append(.character(ScreenplayHeuristics.normalizedCharacterName(text)))
        case "Parenthetical":
            elements.append(.parenthetical(text))
        case "Dialogue":
            elements.append(.dialogue(text))
        case "Transition":
            elements.append(.transition(text))
        default:
            // Action, General, Shot, Cast List, etc.
            elements.append(.action(text))
            elements.append(.paragraphBreak)
        }
    }
}
