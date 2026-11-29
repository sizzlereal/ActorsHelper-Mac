import AppKit
import AVFoundation
import SwiftUI

/// Settings › Voices: one preferred female and one male voice for scene
/// partners, and a way to get Apple's high-quality voices.
struct VoiceSettingsView: View {
    @State private var registry = VoiceEngineRegistry()
    @State private var voices: [VoiceDescriptor] = []

    private var language: String { Locale.current.language.languageCode?.identifier ?? "en" }

    var body: some View {
        Form {
            Section {
                DefaultVoiceRow(gender: .female, voices: choices(for: .female), registry: registry)
                DefaultVoiceRow(gender: .male, voices: choices(for: .male), registry: registry)
            } header: {
                Text("Scene partner voices")
            } footer: {
                Text("Used for characters of that gender. Pick a different voice per character in the Cast sheet.")
                    .foregroundStyle(.secondary)
            }
            ElevenLabsSettingsSection { Task { await reload() } }
            Section("Better Apple voices") {
                if let missing {
                    Label(missing, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
                Text("Apple’s Premium and Enhanced voices sound far more natural than the ones installed by default. In System Settings, click the ⓘ next to System Voice, choose Manage Voices, then download English voices marked Premium (for example Ava, Zoe, Evan or Nathan). They appear here straight away.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open Spoken Content Settings…", systemImage: "arrow.down.circle") {
                    let url = URL(string: "x-apple.systempreferences:com.apple.Accessibility-Settings.extension?SpokenContent")!
                    NSWorkspace.shared.open(url)
                }
                .help("Opens System Settings › Accessibility › Spoken Content, where you can download voices")
            }
        }
        .formStyle(.grouped)
        .frame(height: 620)
        .task { await reload() }
        .onReceive(NotificationCenter.default.publisher(for: AVSpeechSynthesizer.availableVoicesDidChangeNotification)) { _ in
            Task { await reload() }
        }
    }

    /// Good voices first; legacy voices only when nothing else exists.
    private func choices(for gender: VoiceGender) -> [VoiceDescriptor] {
        let matching = voices.filter { $0.gender == gender && $0.matches(language: language) }
        let good = matching.filter { $0.quality > .basic }
        return (good.isEmpty ? matching : good).sorted {
            ($0.quality, $1.name) > ($1.quality, $0.name)
        }
    }

    private var missing: String? {
        let genders = [VoiceGender.female, .male].filter { DefaultVoices.needsBetterVoice($0, language: language, in: voices) }
        guard !genders.isEmpty else { return nil }
        let names = genders.map { $0.displayName.lowercased() }.joined(separator: " or ")
        return "No high-quality \(names) voice is installed yet."
    }

    private func reload() async {
        registry.refreshCloudProviders()
        voices = await registry.allVoices()
    }
}

private struct DefaultVoiceRow: View {
    let gender: VoiceGender
    let voices: [VoiceDescriptor]
    let registry: VoiceEngineRegistry

    @AppStorage private var voiceID: String

    init(gender: VoiceGender, voices: [VoiceDescriptor], registry: VoiceEngineRegistry) {
        self.gender = gender
        self.voices = voices
        self.registry = registry
        _voiceID = AppStorage(wrappedValue: "", DefaultVoices.key(for: gender))
    }

    var body: some View {
        HStack {
            Picker(gender == .female ? "Female voice" : "Male voice", selection: $voiceID) {
                Text("Automatic (\(voices.first?.name ?? "none"))").tag("")
                Divider()
                ForEach(voices) { voice in
                    Text("\(voice.name) — \(voice.quality.displayName) (\(voice.languageCode))").tag(voice.id)
                }
            }
            .help("The voice used for \(gender.displayName.lowercased()) characters")
            Button("Preview", systemImage: "play.circle") { preview() }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Hear this voice")
        }
    }

    private func preview() {
        let id = voiceID.isEmpty ? voices.first?.id : voiceID
        let route = registry.resolve(id)
        let sample = "I’ve been waiting for you. Where have you been all night?"
        Task { for await _ in route.engine.speak(SpeechRequest(text: sample, voiceIdentifier: route.identifier)) {} }
    }
}

extension VoiceQuality {
    var displayName: String {
        switch self {
        case .basic: "Legacy"
        case .standard: "Standard"
        case .enhanced: "Enhanced"
        case .premium: "Premium"
        case .studio: "ElevenLabs"
        }
    }
}
