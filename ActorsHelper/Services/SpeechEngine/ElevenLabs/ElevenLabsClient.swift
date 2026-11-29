import Foundation

/// A generated line: MP3 audio plus when each character is spoken.
struct SpeechClip: Codable, Sendable {
    var audio: Data
    /// Start time in seconds of each character of the text (by `Character`).
    var characterStarts: [Double]
}

/// The few ElevenLabs REST calls the app needs. The key needs Text to
/// Speech access and Voices read; User read is optional (usage display).
struct ElevenLabsClient: Sendable {
    let apiKey: String
    /// Highest-quality model for expressive, multilingual dialogue.
    static let model = "eleven_multilingual_v2"
    /// The languages that model speaks, in any of its voices.
    static let languages: Set<String> = [
        "ar", "bg", "cs", "da", "de", "el", "en", "es", "fi", "fil", "fr", "hi", "hr", "id", "it",
        "ja", "ko", "ms", "nl", "pl", "pt", "ro", "ru", "sk", "sv", "ta", "tr", "uk", "zh",
    ]
    private static let base = URL(string: "https://api.elevenlabs.io/v1/")!

    func voices() async throws -> [VoiceDescriptor] {
        let response: VoicesResponse = try await get("voices?show_legacy=false")
        return response.voices.map { voice in
            VoiceDescriptor(
                providerID: ElevenLabsVoiceEngine.providerID,
                identifier: voice.voice_id,
                name: voice.displayName,
                languageCode: voice.labels?["language"] ?? "en",
                gender: VoiceGender(rawValue: voice.labels?["gender"] ?? "") ?? .unspecified,
                quality: .studio,
                otherLanguages: Self.languages
            )
        }
    }

    /// Characters used and allowed this billing period.
    func usage() async throws -> (used: Int, limit: Int) {
        let response: Subscription = try await get("user/subscription")
        return (response.character_count, response.character_limit)
    }

    func speech(_ text: String, voiceID: String) async throws -> SpeechClip {
        var request = URLRequest(url: Self.base.appending(path: "text-to-speech/\(voiceID)/with-timestamps"))
        request.url?.append(queryItems: [URLQueryItem(name: "output_format", value: "mp3_44100_128")])
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["text": text, "model_id": Self.model])
        let response: TimestampedSpeech = try await send(request)
        guard let audio = Data(base64Encoded: response.audio_base64) else { throw ElevenLabsError.badResponse }
        return SpeechClip(audio: audio, characterStarts: response.alignment?.character_start_times_seconds ?? [])
    }

    private func get<T: Decodable>(_ path: String) async throws -> T {
        try await send(URLRequest(url: URL(string: path, relativeTo: Self.base)!))
    }

    private func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        var request = request
        request.setValue(apiKey, forHTTPHeaderField: "xi-api-key")
        request.timeoutInterval = 30
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw ElevenLabsError.http(status, Self.message(in: data)) }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private static func message(in data: Data) -> String? {
        struct Failure: Decodable {
            struct Detail: Decodable { var message: String? }
            var detail: Detail?
        }
        return (try? JSONDecoder().decode(Failure.self, from: data))?.detail?.message
    }

    // MARK: Response shapes (snake_case as sent by the API)

    private struct VoicesResponse: Decodable {
        struct Voice: Decodable {
            var voice_id: String
            var name: String
            var labels: [String: String]?
            /// "Roger - Laid-Back, Casual, Resonant" → "Roger (Laid-Back, Casual, Resonant)"
            var displayName: String {
                let parts = name.components(separatedBy: " - ")
                return parts.count > 1 ? "\(parts[0]) (\(parts.dropFirst().joined(separator: " - ")))" : name
            }
        }
        var voices: [Voice]
    }

    private struct Subscription: Decodable {
        var character_count: Int
        var character_limit: Int
    }

    private struct TimestampedSpeech: Decodable {
        struct Alignment: Decodable { var character_start_times_seconds: [Double] }
        var audio_base64: String
        var alignment: Alignment?
    }
}

enum ElevenLabsError: LocalizedError {
    case http(Int, String?)
    case badResponse

    var errorDescription: String? {
        switch self {
        case .http(401, _): "ElevenLabs didn’t accept the API key. Check it in Settings › Voices."
        case .http(429, _): "ElevenLabs is busy or your monthly characters are used up."
        case .http(let code, let message): "ElevenLabs error \(code)\(message.map { ": \($0)" } ?? "")."
        case .badResponse: "ElevenLabs sent audio the app couldn’t read."
        }
    }
}
