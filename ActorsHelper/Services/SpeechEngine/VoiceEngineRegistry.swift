import Foundation

/// Holds every available voice provider and routes a voice ID
/// ("provider:identifier") to the engine that owns it. Cloud providers
/// enabled in Settings are added with `register(_:)`.
@MainActor
public final class VoiceEngineRegistry {
    public private(set) var engines: [String: any VoiceEngineProtocol] = [:]
    /// Used for lines with no assigned voice or an unknown provider.
    public let defaultEngine: any VoiceEngineProtocol

    public init(defaultEngine: any VoiceEngineProtocol = SystemVoiceEngine()) {
        self.defaultEngine = defaultEngine
        register(defaultEngine)
    }

    public func register(_ engine: any VoiceEngineProtocol) {
        engines[engine.providerID] = engine
    }

    public func unregister(providerID: String) {
        guard providerID != defaultEngine.providerID else { return }
        engines[providerID]?.stop()
        engines[providerID] = nil
    }

    /// Adds, replaces or removes the ElevenLabs engine to match the key in
    /// the keychain. Cheap to call; re-creates the engine only on a change.
    public func refreshCloudProviders(apiKey: String? = ElevenLabsKey.current) {
        let current = engines[ElevenLabsVoiceEngine.providerID] as? ElevenLabsVoiceEngine
        guard current?.client.apiKey != apiKey else { return }
        unregister(providerID: ElevenLabsVoiceEngine.providerID)
        if let apiKey { register(ElevenLabsVoiceEngine(apiKey: apiKey)) }
    }

    public func allVoices() async -> [VoiceDescriptor] {
        var voices: [VoiceDescriptor] = []
        for providerID in engines.keys.sorted() {
            guard let engine = engines[providerID] else { continue }
            voices += await engine.availableVoices()
        }
        return voices
    }

    public func resolve(_ voiceID: String?) -> (engine: any VoiceEngineProtocol, identifier: String?) {
        guard let voiceID, let parsed = VoiceDescriptor.parse(voiceID),
              let engine = engines[parsed.providerID] else { return (defaultEngine, nil) }
        return (engine, parsed.identifier)
    }

    public func stopAll() {
        engines.values.forEach { $0.stop() }
    }
}
