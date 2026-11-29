import Foundation

/// The preferred female and male voices from Settings › Voices, stored as
/// voice IDs ("provider:identifier"). Unset means "best installed".
public enum DefaultVoices {
    public static func key(for gender: VoiceGender) -> String { "defaultVoice.\(gender.rawValue)" }

    public static var stored: [VoiceGender: String] {
        var voices: [VoiceGender: String] = [:]
        for gender in [VoiceGender.female, .male] {
            if let id = UserDefaults.standard.string(forKey: key(for: gender)), !id.isEmpty { voices[gender] = id }
        }
        return voices
    }

    /// True when the best voice for `gender` in `language` is only
    /// standard quality, so downloading a Premium voice would help.
    public static func needsBetterVoice(
        _ gender: VoiceGender,
        language: String,
        in voices: [VoiceDescriptor]
    ) -> Bool {
        !voices.contains { $0.gender == gender && $0.quality >= .enhanced && $0.matches(language: language) }
    }
}
