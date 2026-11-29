import SwiftUI

/// Character assignment sheet: pick the role(s) the actor plays and fix
/// gender or voice for the computer-read characters.
struct CastSheet: View {
    let document: ScriptDocument
    let reader: CastReader

    @Environment(\.dismiss) private var dismiss
    @State private var voices: [VoiceDescriptor] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Cast").font(.title2.weight(.semibold))
                Text("Tick the role you’re playing. Everyone else is read aloud.")
                    .foregroundStyle(.secondary)
            }
            List(document.orderedCharacters) { character in
                CastRow(character: character, voices: voices) { preview(character) }
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
            HStack {
                Text("\(document.characters.count) characters · \(document.lines.filter { $0.kind == .dialogue }.count) lines")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                SettingsLink {
                    Label("Default Voices…", systemImage: "person.wave.2")
                }
                .help("Choose the default female and male voices, and get better ones")
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
                    .help("Close the cast list (Return)")
            }
        }
        .padding(20)
        .frame(minWidth: 680, minHeight: 460)
        .task {
            voices = await reader.registry.allVoices().sorted { $0.name < $1.name }
        }
    }

    private func preview(_ character: ScriptCharacter) {
        Task {
            reader.stop()
            await reader.prepare(for: document)
            guard let line = document.orderedLines.first(where: { $0.characterName == character.name }) else { return }
            for await _ in reader.speak(line) {}
        }
    }
}

private struct CastRow: View {
    @Bindable var character: ScriptCharacter
    let voices: [VoiceDescriptor]
    let preview: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Toggle("Me", isOn: $character.isUserRole)
                .toggleStyle(.checkbox)
                .help("I’m playing this role")
            VStack(alignment: .leading, spacing: 2) {
                Text(character.name).font(.headline)
                Text(details).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Picker("Gender", selection: $character.gender) {
                ForEach(VoiceGender.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            .labelsHidden()
            .frame(width: 110)
            .help("Gender decides which voices suit this character")
            Picker("Voice", selection: $character.voiceIdentifier) {
                Text("Automatic").tag(String?.none)
                ForEach([VoiceQuality.studio, .premium, .enhanced, .standard, .basic], id: \.self) { quality in
                    let group = matchingVoices.filter { $0.quality == quality }
                    if !group.isEmpty {
                        Section(quality.displayName) {
                            ForEach(group) { voice in
                                Text("\(voice.name) (\(voice.languageCode))").tag(Optional(voice.id))
                            }
                        }
                    }
                }
            }
            .labelsHidden()
            .frame(width: 210)
            .help("The voice that reads this character. Premium voices sound most natural.")
            Button("Preview", systemImage: "speaker.wave.2", action: preview)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Hear this character’s first line")
        }
        .opacity(character.isUserRole ? 0.75 : 1)
    }

    private var details: String {
        let language = character.languageCode.flatMap { Locale.current.localizedString(forLanguageCode: $0) }
        return ["\(character.lineCount) lines", language].compactMap(\.self).joined(separator: " · ")
    }

    private var matchingVoices: [VoiceDescriptor] {
        guard let language = character.languageCode else { return voices }
        let matching = voices.filter { $0.matches(language: language) }
        return matching.isEmpty ? voices : matching
    }
}

extension VoiceGender {
    var displayName: String {
        switch self {
        case .female: "Female"
        case .male: "Male"
        case .neutral: "Neutral"
        case .unspecified: "Unknown"
        }
    }
}
