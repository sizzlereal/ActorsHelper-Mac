import Foundation

/// Entry point for turning a script file into a `ParsedScript`: picks the
/// format parser, assembles transcript lines and detects languages.
/// Work runs off the main actor; insert the result with
/// `ScriptDocument.insert(_:sourceFileName:into:)`.
public struct ScriptImporter: Sendable {
    public var classifier: ScreenplayClassifier
    public var languageDetector: LanguageDetector

    public init(
        classifier: ScreenplayClassifier = ScreenplayClassifier(),
        languageDetector: LanguageDetector = LanguageDetector()
    ) {
        self.classifier = classifier
        self.languageDetector = languageDetector
    }

    /// Imports a file URL (e.g. from drag-and-drop or the Dock icon).
    /// Callers own security-scoped access for sandboxed URLs.
    public func importScript(at url: URL) async throws -> ParsedScript {
        guard let format = ScriptFormat(fileExtension: url.pathExtension) else {
            throw ScriptParserError.unsupportedFormat(url.pathExtension)
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw ScriptParserError.unreadableFile(error.localizedDescription)
        }
        let title = url.deletingPathExtension().lastPathComponent
        return try await importScript(data: data, format: format, title: title)
    }

    public func importScript(data: Data, format: ScriptFormat, title: String) async throws -> ParsedScript {
        let elements = try parser(for: format).elements(from: data)
        let assembled = ScriptAssembler().assemble(elements)
        let annotated = languageDetector.annotate(assembled)
        var characters = ParsedCharacter.summarize(annotated.lines)
        let genders = GenderInferrer().infer(names: characters.map(\.name), from: annotated.lines)
        for index in characters.indices {
            characters[index].gender = genders[characters[index].name] ?? .unspecified
        }
        return ParsedScript(
            title: title,
            format: format,
            lines: annotated.lines,
            characters: characters,
            dominantLanguage: annotated.dominantLanguage
        )
    }

    func parser(for format: ScriptFormat) -> any ScriptSourceParser {
        switch format {
        case .fdx: FDXParser()
        case .pdf: PDFScriptParser(classifier: classifier)
        case .docx: DOCXScriptParser(classifier: classifier)
        case .plainText: PlainTextScriptParser(classifier: classifier)
        }
    }
}
