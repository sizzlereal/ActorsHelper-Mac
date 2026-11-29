import Foundation
import SwiftData

/// Root model of an Actor's Helper document (one SwiftData store per
/// document via `DocumentGroup(editing:)`).
@Model
public final class ScriptDocument {
    public var title: String
    public var sourceFileName: String?
    public var sourceFormatRaw: String
    public var dominantLanguage: String?
    public var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \ScriptLine.document)
    public var lines: [ScriptLine] = []

    @Relationship(deleteRule: .cascade, inverse: \ScriptCharacter.document)
    public var characters: [ScriptCharacter] = []

    @Relationship(deleteRule: .cascade, inverse: \RecordingTake.document)
    public var takes: [RecordingTake] = []

    public init(
        title: String,
        sourceFileName: String? = nil,
        sourceFormat: ScriptFormat,
        dominantLanguage: String? = nil,
        createdAt: Date = .now
    ) {
        self.title = title
        self.sourceFileName = sourceFileName
        self.sourceFormatRaw = sourceFormat.rawValue
        self.dominantLanguage = dominantLanguage
        self.createdAt = createdAt
    }

    public var sourceFormat: ScriptFormat? { ScriptFormat(rawValue: sourceFormatRaw) }

    public var orderedLines: [ScriptLine] { lines.sorted { $0.index < $1.index } }

    public var orderedCharacters: [ScriptCharacter] {
        characters.sorted { $0.displayOrder < $1.displayOrder }
    }

    public var orderedTakes: [RecordingTake] { takes.sorted { $0.number < $1.number } }

    public func character(named name: String) -> ScriptCharacter? {
        characters.first { $0.name == name }
    }

    /// Whether the actor (not the computer) performs this line.
    public func isUserLine(_ line: ScriptLine) -> Bool {
        guard line.kind == .dialogue, let name = line.characterName else { return false }
        return character(named: name)?.isUserRole ?? false
    }
}

extension ScriptDocument {
    /// Creates a document from an import result and inserts it into `context`.
    @discardableResult
    public static func insert(
        _ parsed: ParsedScript,
        sourceFileName: String? = nil,
        into context: ModelContext
    ) -> ScriptDocument {
        let document = ScriptDocument(
            title: parsed.title,
            sourceFileName: sourceFileName,
            sourceFormat: parsed.format,
            dominantLanguage: parsed.dominantLanguage
        )
        context.insert(document)
        document.lines = parsed.lines.enumerated().map { ScriptLine(parsed: $1, index: $0) }
        document.characters = parsed.characters.enumerated().map { order, character in
            ScriptCharacter(
                name: character.name,
                displayOrder: order,
                lineCount: character.lineCount,
                gender: character.gender,
                languageCode: character.languageCode ?? parsed.dominantLanguage
            )
        }
        return document
    }
}
