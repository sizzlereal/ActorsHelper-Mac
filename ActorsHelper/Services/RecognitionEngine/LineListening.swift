import Foundation

/// Something heard while the actor says a line. Times are seconds of
/// system uptime, so they can be compared across events.
public enum HeardEvent: Sendable, Equatable {
    /// The recogniser's best transcript of the line so far.
    case transcript(String, at: TimeInterval)
    /// Voice activity, sampled about ten times a second.
    case audio(isSpeech: Bool, at: TimeInterval)
    /// Recognition stopped working for this line (e.g. Siri & Dictation off).
    case failed(String)
}

/// Listens to the actor one line at a time. `SpeechLineListener` is the
/// real implementation; tests substitute scripted events.
@MainActor
public protocol LineListening: AnyObject {
    /// Asks for microphone and speech permission and starts the microphone.
    func prepare() async throws
    /// Starts recognising one line. The stream stays open until `endLine()`.
    func listen(languageCode: String?, contextualStrings: [String]) throws -> AsyncStream<HeardEvent>
    func endLine()
    /// Stops the microphone.
    func shutdown()
    /// Microphone loudness in dBFS, for a level meter.
    var inputLevel: Float { get }
    /// Re-reads the chosen microphone (`Microphones`) and switches to it.
    func microphoneChanged()
}

public extension LineListening {
    var inputLevel: Float { -160 }
    func microphoneChanged() {}
}

public enum ListenerError: LocalizedError, Equatable {
    case notAuthorized
    case noMicrophone
    case unsupportedLanguage(String)
    case notPrepared
    case audio(String)

    public var errorDescription: String? {
        switch self {
        case .notAuthorized:
            "Auto-advance needs Microphone and Speech Recognition access. Allow them in System Settings › Privacy & Security, or press Space after each line."
        case .noMicrophone:
            "No microphone is available. Press Space after each line."
        case .unsupportedLanguage(let code):
            "Speech recognition isn’t available for “\(code)”. Press Space after each line."
        case .notPrepared:
            "The microphone isn’t running."
        case .audio(let detail):
            "The microphone couldn’t start: \(detail)"
        }
    }
}
