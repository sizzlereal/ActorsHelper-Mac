import Foundation

/// How a take's sound is cleaned up after recording, named after the macOS
/// mic modes. The app applies it itself (Apple's Sound Isolation audio
/// unit), because Control Center's mic modes aren't offered to camera
/// recording apps.
public enum MicProcessing: String, CaseIterable, Sendable {
    /// Only your voice: background noise and room echo removed.
    case voiceIsolation
    /// Your voice brought forward, some room sound kept.
    case standard
    /// Everything the microphone hears, untouched.
    case wideSpectrum

    public static let storageKey = "micProcessing"

    public static var current: MicProcessing {
        UserDefaults.standard.string(forKey: storageKey).flatMap(MicProcessing.init(rawValue:)) ?? .voiceIsolation
    }

    public var title: String {
        switch self {
        case .voiceIsolation: "Voice Isolation"
        case .standard: "Standard"
        case .wideSpectrum: "Wide Spectrum"
        }
    }

    public var detail: String {
        switch self {
        case .voiceIsolation: "Only your voice. Background noise and room echo are removed."
        case .standard: "Your voice brought forward, with a little room sound kept."
        case .wideSpectrum: "Everything the microphone hears, unprocessed."
        }
    }

    public var symbol: String {
        switch self {
        case .voiceIsolation: "person.wave.2"
        case .standard: "mic"
        case .wideSpectrum: "waveform"
        }
    }

    /// Share of the isolated voice in the mix (0–100), or nil for none.
    var isolationMix: Float? {
        switch self {
        case .voiceIsolation: 100
        case .standard: 60
        case .wideSpectrum: nil
        }
    }
}
