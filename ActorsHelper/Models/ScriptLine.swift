import Foundation
import SwiftData

public enum LineKind: String, Codable, Sendable, CaseIterable {
    case sceneHeading, action, dialogue, transition
}

/// One entry in the script transcript. Only `.dialogue` lines are spoken
/// or listened for; the rest give the actor context.
@Model
public final class ScriptLine {
    /// Stable identity used by recordings, timecodes and SRT export.
    public var lineID: UUID
    /// Position in the script; SwiftData relationships are unordered.
    public var index: Int
    public var kindRaw: String
    public var characterName: String?
    public var text: String
    public var parenthetical: String?
    public var languageCode: String?
    public var sceneIndex: Int
    public var document: ScriptDocument?

    public var kind: LineKind {
        get { LineKind(rawValue: kindRaw) ?? .action }
        set { kindRaw = newValue.rawValue }
    }

    public init(
        lineID: UUID = UUID(),
        index: Int,
        kind: LineKind,
        characterName: String? = nil,
        text: String,
        parenthetical: String? = nil,
        languageCode: String? = nil,
        sceneIndex: Int = 0
    ) {
        self.lineID = lineID
        self.index = index
        self.kindRaw = kind.rawValue
        self.characterName = characterName
        self.text = text
        self.parenthetical = parenthetical
        self.languageCode = languageCode
        self.sceneIndex = sceneIndex
    }

    public convenience init(parsed: ParsedLine, index: Int) {
        self.init(
            lineID: parsed.id,
            index: index,
            kind: parsed.kind,
            characterName: parsed.characterName,
            text: parsed.text,
            parenthetical: parsed.parenthetical,
            languageCode: parsed.languageCode,
            sceneIndex: parsed.sceneIndex
        )
    }
}
