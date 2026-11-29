import Foundation

/// Source file formats the importer understands.
public enum ScriptFormat: String, Codable, Sendable, CaseIterable {
    case pdf, docx, fdx, plainText

    public init?(fileExtension: String) {
        switch fileExtension.lowercased() {
        case "pdf": self = .pdf
        case "docx": self = .docx
        case "fdx": self = .fdx
        case "txt", "text", "fountain": self = .plainText
        default: return nil
        }
    }
}

/// A parsed line, produced off the main actor before it becomes a `ScriptLine` model.
public struct ParsedLine: Sendable, Identifiable, Equatable {
    public var id: UUID
    public var kind: LineKind
    /// Normalised cue name ("MARY"), only set for dialogue.
    public var characterName: String?
    public var text: String
    /// Acting directions such as "(beat)"; shown but never spoken.
    public var parenthetical: String?
    /// BCP-47 code from `NLLanguageRecognizer`, e.g. "en" or "fr".
    public var languageCode: String?
    public var sceneIndex: Int

    public init(
        id: UUID = UUID(),
        kind: LineKind,
        characterName: String? = nil,
        text: String,
        parenthetical: String? = nil,
        languageCode: String? = nil,
        sceneIndex: Int = 0
    ) {
        self.id = id
        self.kind = kind
        self.characterName = characterName
        self.text = text
        self.parenthetical = parenthetical
        self.languageCode = languageCode
        self.sceneIndex = sceneIndex
    }
}

/// A speaking role found in the script, in order of first appearance.
public struct ParsedCharacter: Sendable, Equatable {
    public var name: String
    public var lineCount: Int
    /// Most common language across this character's lines.
    public var languageCode: String?
    /// Inferred by `GenderInferrer`; used to cast a matching voice.
    public var gender: VoiceGender

    public init(name: String, lineCount: Int, languageCode: String?, gender: VoiceGender = .unspecified) {
        self.name = name
        self.lineCount = lineCount
        self.languageCode = languageCode
        self.gender = gender
    }

    static func summarize(_ lines: [ParsedLine]) -> [ParsedCharacter] {
        var order: [String] = []
        var counts: [String: Int] = [:]
        var languages: [String: [String: Int]] = [:]
        for line in lines where line.kind == .dialogue {
            guard let name = line.characterName else { continue }
            if counts[name] == nil { order.append(name) }
            counts[name, default: 0] += 1
            if let code = line.languageCode {
                languages[name, default: [:]][code, default: 0] += 1
            }
        }
        return order.map { name in
            let language = languages[name]?.max { $0.value < $1.value }?.key
            return ParsedCharacter(name: name, lineCount: counts[name] ?? 0, languageCode: language)
        }
    }
}

/// Result of importing a script file.
public struct ParsedScript: Sendable {
    public var title: String
    public var format: ScriptFormat
    public var lines: [ParsedLine]
    public var characters: [ParsedCharacter]
    public var dominantLanguage: String?

    public init(
        title: String,
        format: ScriptFormat,
        lines: [ParsedLine],
        characters: [ParsedCharacter],
        dominantLanguage: String?
    ) {
        self.title = title
        self.format = format
        self.lines = lines
        self.characters = characters
        self.dominantLanguage = dominantLanguage
    }

    public var dialogueLines: [ParsedLine] { lines.filter { $0.kind == .dialogue } }

    /// True when automatic parsing found nothing to rehearse and the
    /// character assignment sheet should be shown.
    public var needsManualReview: Bool { characters.isEmpty }
}
