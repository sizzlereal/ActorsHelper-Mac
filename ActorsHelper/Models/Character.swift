import Foundation
import SwiftData

public enum VoiceGender: String, Codable, Sendable, CaseIterable {
    case female, male, neutral, unspecified
}

/// A speaking role. Named `ScriptCharacter` to avoid clashing with `Swift.Character`.
@Model
public final class ScriptCharacter {
    /// Normalised cue name; matches `ScriptLine.characterName`.
    public var name: String
    public var displayOrder: Int
    public var lineCount: Int
    public var genderRaw: String
    public var languageCode: String?
    /// Voice chosen by the user, as a `VoiceDescriptor.id`
    /// ("provider:identifier"). `nil` lets `VoiceCasting` choose automatically.
    public var voiceIdentifier: String?
    /// The role the actor performs: the app listens instead of speaking.
    public var isUserRole: Bool
    public var document: ScriptDocument?

    public var gender: VoiceGender {
        get { VoiceGender(rawValue: genderRaw) ?? .unspecified }
        set { genderRaw = newValue.rawValue }
    }

    public init(
        name: String,
        displayOrder: Int,
        lineCount: Int = 0,
        gender: VoiceGender = .unspecified,
        languageCode: String? = nil,
        voiceIdentifier: String? = nil,
        isUserRole: Bool = false
    ) {
        self.name = name
        self.displayOrder = displayOrder
        self.lineCount = lineCount
        self.genderRaw = gender.rawValue
        self.languageCode = languageCode
        self.voiceIdentifier = voiceIdentifier
        self.isUserRole = isUserRole
    }
}
