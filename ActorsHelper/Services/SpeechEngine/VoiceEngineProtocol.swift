import Foundation

/// A text-to-speech provider: Apple system voices today, cloud providers
/// (e.g. ElevenLabs) later. Engines are driven from the main actor.
@MainActor
public protocol VoiceEngineProtocol: AnyObject {
    /// Stable key stored in voice IDs, e.g. "system".
    var providerID: String { get }

    func availableVoices() async -> [VoiceDescriptor]

    /// Starts speaking, interrupting anything already playing. The stream
    /// ends after `.finished` or `.cancelled`; cancelling the consuming
    /// task stops playback.
    func speak(_ request: SpeechRequest) -> AsyncStream<SpeechEvent>

    func stop()

    /// Prepares a line ahead of time (cloud voices generate it). Optional.
    func prefetch(_ request: SpeechRequest)
}

public extension VoiceEngineProtocol {
    func prefetch(_ request: SpeechRequest) {}
}

public enum VoiceQuality: Int, Codable, Sendable, Comparable {
    /// Legacy formant voices (e.g. Apple's Eloquence set): selectable
    /// manually, never auto-cast while anything better is installed.
    case basic
    case standard, enhanced, premium
    /// Cloud studio voices (ElevenLabs).
    case studio

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// A voice offered by any provider.
public struct VoiceDescriptor: Codable, Sendable, Hashable, Identifiable {
    public var providerID: String
    /// Provider-specific voice identifier.
    public var identifier: String
    public var name: String
    /// BCP-47 tag such as "en-US".
    public var languageCode: String
    public var gender: VoiceGender
    public var quality: VoiceQuality
    /// Other languages this voice speaks well (base codes such as "fr"),
    /// for multilingual cloud voices. Empty for single-language voices.
    public var otherLanguages: Set<String>

    public init(
        providerID: String,
        identifier: String,
        name: String,
        languageCode: String,
        gender: VoiceGender,
        quality: VoiceQuality = .standard,
        otherLanguages: Set<String> = []
    ) {
        self.providerID = providerID
        self.identifier = identifier
        self.name = name
        self.languageCode = languageCode
        self.gender = gender
        self.quality = quality
        self.otherLanguages = otherLanguages
    }

    /// Globally unique "provider:identifier"; stored in `ScriptCharacter.voiceIdentifier`.
    public var id: String { "\(providerID):\(identifier)" }

    public var baseLanguage: String { Self.baseLanguage(of: languageCode) }

    public var region: String? {
        let parts = languageCode.split(whereSeparator: { $0 == "-" || $0 == "_" })
        return parts.count > 1 ? parts.last.map { $0.uppercased() } : nil
    }

    public func matches(language: String) -> Bool {
        let base = Self.baseLanguage(of: language)
        return baseLanguage == base || otherLanguages.contains(base)
    }

    static func baseLanguage(of code: String) -> String {
        String(code.split(whereSeparator: { $0 == "-" || $0 == "_" }).first ?? Substring(code)).lowercased()
    }

    /// Splits a voice ID into provider and provider-specific identifier.
    public static func parse(_ id: String) -> (providerID: String, identifier: String)? {
        let parts = id.split(separator: ":", maxSplits: 1)
        guard parts.count == 2 else { return nil }
        return (String(parts[0]), String(parts[1]))
    }
}

public struct SpeechRequest: Sendable, Equatable {
    public var text: String
    public var lineID: UUID?
    /// Provider-specific voice identifier; `nil` uses a default voice for `languageCode`.
    public var voiceIdentifier: String?
    public var languageCode: String?
    /// 1.0 is the provider's natural speaking rate.
    public var rateMultiplier: Double
    /// 0.5–2.0; used to tell apart characters that share a voice.
    public var pitchMultiplier: Float
    public var volume: Float

    public init(
        text: String,
        lineID: UUID? = nil,
        voiceIdentifier: String? = nil,
        languageCode: String? = nil,
        rateMultiplier: Double = 1,
        pitchMultiplier: Float = 1,
        volume: Float = 1
    ) {
        self.text = text
        self.lineID = lineID
        self.voiceIdentifier = voiceIdentifier
        self.languageCode = languageCode
        self.rateMultiplier = rateMultiplier
        self.pitchMultiplier = pitchMultiplier
        self.volume = volume
    }
}

public enum SpeechEvent: Sendable, Equatable {
    case started
    /// UTF-16 range in `SpeechRequest.text` about to be spoken, for word
    /// highlighting. Providers without word timing may never send it.
    case willSpeak(NSRange)
    case finished
    case cancelled
}
