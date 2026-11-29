import Foundation

/// The casting-relevant facts about one character.
public struct CastMember: Sendable, Equatable {
    public var name: String
    public var gender: VoiceGender
    public var languageCode: String?
    /// A voice ID chosen by the user; wins over automatic casting when installed.
    public var voiceOverride: String?
    public var isUserRole: Bool

    public init(
        name: String,
        gender: VoiceGender = .unspecified,
        languageCode: String? = nil,
        voiceOverride: String? = nil,
        isUserRole: Bool = false
    ) {
        self.name = name
        self.gender = gender
        self.languageCode = languageCode
        self.voiceOverride = voiceOverride
        self.isUserRole = isUserRole
    }

    public init(_ character: ScriptCharacter) {
        self.init(
            name: character.name,
            gender: character.gender,
            languageCode: character.languageCode,
            voiceOverride: character.voiceIdentifier,
            isUserRole: character.isUserRole
        )
    }
}

public struct VoiceAssignment: Sendable, Equatable {
    public var voiceID: String
    /// Varies when characters must share a voice so they still sound different.
    public var pitchMultiplier: Float

    public init(voiceID: String, pitchMultiplier: Float = 1) {
        self.voiceID = voiceID
        self.pitchMultiplier = pitchMultiplier
    }
}

/// Picks a voice for every computer-read character: matching language,
/// matching gender where known, the best installed quality, and a
/// different voice per character while the pool allows it.
public struct VoiceCasting: Sendable {
    /// Region preferred among same-language voices, e.g. "US" or "GB".
    public var preferredRegion: String?
    /// The user's preferred voice per gender (Settings › Voices). Chosen
    /// first for characters of that gender whose language it speaks.
    public var defaultVoices: [VoiceGender: String] = [:]

    static let pitchVariants: [Float] = [1, 0.88, 1.12, 0.8, 1.2]

    public init(preferredRegion: String? = Locale.current.region?.identifier) {
        self.preferredRegion = preferredRegion
    }

    /// Assignments keyed by character name. User roles are skipped.
    public func assign(
        _ cast: [CastMember],
        voices: [VoiceDescriptor],
        fallbackLanguage: String?
    ) -> [String: VoiceAssignment] {
        var usage: [String: Int] = [:]
        var assignments: [String: VoiceAssignment] = [:]
        for member in cast where !member.isUserRole {
            let override = member.voiceOverride.flatMap { id in voices.first { $0.id == id } }
            guard let voice = override ?? bestVoice(
                gender: member.gender,
                language: member.languageCode ?? fallbackLanguage,
                fallbackLanguage: fallbackLanguage,
                in: voices,
                usage: usage
            ) else { continue }
            let uses = usage[voice.id, default: 0]
            usage[voice.id] = uses + 1
            let pitch = Self.pitchVariants[uses % Self.pitchVariants.count]
            assignments[member.name] = VoiceAssignment(voiceID: voice.id, pitchMultiplier: pitch)
        }
        return assignments
    }

    /// The highest-scoring voice in `language`, then `fallbackLanguage`,
    /// then any language at all.
    public func bestVoice(
        gender: VoiceGender,
        language: String?,
        fallbackLanguage: String? = nil,
        in voices: [VoiceDescriptor],
        usage: [String: Int] = [:]
    ) -> VoiceDescriptor? {
        let usable = voices.contains { $0.quality > .basic } ? voices.filter { $0.quality > .basic } : voices
        var pool = usable
        for code in [language, fallbackLanguage].compactMap(\.self) {
            let matching = usable.filter { $0.matches(language: code) }
            if !matching.isEmpty {
                pool = matching
                break
            }
        }
        // Sorting first makes ties resolve the same way on every launch.
        return pool.sorted { $0.id < $1.id }.max {
            score($0, gender: gender, usage: usage) < score($1, gender: gender, usage: usage)
        }
    }

    func score(_ voice: VoiceDescriptor, gender: VoiceGender, usage: [String: Int]) -> Int {
        var score = voice.quality.rawValue * 2
        switch (gender, voice.gender) {
        case (.female, .female), (.male, .male):
            score += 10
        case (.female, .male), (.male, .female):
            score -= 100
        case (.female, _), (.male, _):
            score += 2
        default:
            break
        }
        if let preferredRegion, voice.region == preferredRegion.uppercased() { score += 1 }
        if gender != .unspecified, defaultVoices[gender] == voice.id { score += 8 }
        return score - usage[voice.id, default: 0] * 6
    }
}
