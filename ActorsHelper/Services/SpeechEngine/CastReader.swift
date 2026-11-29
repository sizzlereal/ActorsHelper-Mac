import Foundation

/// Reads co-star lines aloud: casts a voice per character for a document,
/// then routes each line to the engine that owns its voice. Recitation
/// mode drives this one line at a time.
@MainActor
public final class CastReader {
    public let registry: VoiceEngineRegistry
    public var casting: VoiceCasting
    /// Global speaking-rate preference (1.0 = natural).
    public var rateMultiplier: Double = 1
    /// Co-star volume, 0–1.
    public var volume: Float = 1

    public private(set) var assignments: [String: VoiceAssignment] = [:]
    private var voices: [VoiceDescriptor] = []
    private var genders: [String: VoiceGender] = [:]
    private var fallbackLanguage: String?

    public init(registry: VoiceEngineRegistry, casting: VoiceCasting = VoiceCasting()) {
        self.registry = registry
        self.casting = casting
    }

    /// Re-casts voices; call after loading a document or editing the cast.
    public func prepare(for document: ScriptDocument) async {
        registry.refreshCloudProviders()
        voices = await registry.allVoices()
        casting.defaultVoices = DefaultVoices.stored
        let cast = document.orderedCharacters.map(CastMember.init)
        genders = Dictionary(cast.map { ($0.name, $0.gender) }, uniquingKeysWith: { first, _ in first })
        fallbackLanguage = document.dominantLanguage
        assignments = casting.assign(cast, voices: voices, fallbackLanguage: fallbackLanguage)
    }

    public func voice(for characterName: String) -> VoiceDescriptor? {
        assignments[characterName].flatMap { assignment in voices.first { $0.id == assignment.voiceID } }
    }

    /// Speaks one line in its character's voice. A line in a different
    /// language from the character's voice (a French aside in an English
    /// scene) gets a matching voice of the same gender for that line.
    public func speak(_ line: ScriptLine) -> AsyncStream<SpeechEvent> {
        let (engine, request) = route(line)
        return engine.speak(request)
    }

    /// Lets cloud voices generate upcoming lines while the scene plays.
    public func prefetch(_ lines: [ScriptLine]) {
        for line in lines {
            let (engine, request) = route(line)
            engine.prefetch(request)
        }
    }

    /// The next few co-star lines from `upcoming`, so they're ready in time.
    public func prefetch(from upcoming: ArraySlice<ScriptLine>, in document: ScriptDocument) {
        prefetch(Array(upcoming.prefix(6).filter { !document.isUserLine($0) }.prefix(3)))
    }

    private func route(_ line: ScriptLine) -> (any VoiceEngineProtocol, SpeechRequest) {
        let name = line.characterName ?? ""
        var assignment = assignments[name]
        let language = line.languageCode ?? fallbackLanguage

        if let language, let current = voice(for: name), !current.matches(language: language),
           let switched = casting.bestVoice(gender: genders[name] ?? .unspecified, language: language, in: voices),
           switched.matches(language: language) {
            assignment = VoiceAssignment(voiceID: switched.id, pitchMultiplier: assignment?.pitchMultiplier ?? 1)
        }

        let route = registry.resolve(assignment?.voiceID)
        let request = SpeechRequest(
            text: line.text,
            lineID: line.lineID,
            voiceIdentifier: route.identifier,
            languageCode: language,
            rateMultiplier: rateMultiplier,
            pitchMultiplier: assignment?.pitchMultiplier ?? 1,
            volume: volume
        )
        return (route.engine, request)
    }

    public func stop() {
        registry.stopAll()
    }
}
