import AppKit
import SwiftUI

/// Settings › Voices › ElevenLabs: paste an API key, see usage, get an account.
struct ElevenLabsSettingsSection: View {
    /// Called after the key is saved or removed, so voice lists reload.
    let onChange: () -> Void

    /// Actor's Helper's ElevenLabs referral link: new accounts help support the app.
    static let signUpURL = URL(string: "https://try.elevenlabs.io/actors-helper")!

    @State private var keyField = ""
    @State private var hasKey = ElevenLabsKey.current != nil
    @State private var status: String?
    @State private var isChecking = false
    @State private var saved: (lines: Int, bytes: Int) = (0, 0)
    @State private var isConfirmingClear = false

    var body: some View {
        Section {
            if hasKey {
                LabeledContent("API key") {
                    HStack {
                        Text("Saved in your keychain").foregroundStyle(.secondary)
                        Button("Remove", role: .destructive) { remove() }
                            .help("Delete the key from this Mac. Voices fall back to Apple’s.")
                    }
                }
            } else {
                HStack {
                    SecureField("API key", text: $keyField, prompt: Text("Paste your ElevenLabs API key"))
                    Button("Save") { Task { await save() } }
                        .disabled(keyField.trimmingCharacters(in: .whitespaces).isEmpty || isChecking)
                        .help("Check the key with ElevenLabs and store it in your keychain")
                }
            }
            if let status {
                Text(status).font(.callout).foregroundStyle(.secondary)
            }
            if saved.lines > 0 {
                LabeledContent("Saved voice lines") {
                    HStack {
                        Text("\(saved.lines.formatted()) lines · \(saved.bytes.formatted(.byteCount(style: .file)))")
                            .foregroundStyle(.secondary)
                        Button("Clear…") { isConfirmingClear = true }
                            .help("Delete the saved ElevenLabs audio. Lines are generated again (using characters) the next time they’re read.")
                    }
                }
                .help("ElevenLabs lines already generated and kept on this Mac, so rehearsing them again is instant and free")
            }
            Button("Get an ElevenLabs Account…", systemImage: "person.badge.plus") {
                NSWorkspace.shared.open(Self.signUpURL)
            }
            .help("Opens ElevenLabs’ sign-up page through Actor’s Helper’s referral link. The free plan includes 10,000 characters a month.")
        } header: {
            Text("ElevenLabs studio voices")
        } footer: {
            Text("Lifelike voices from ElevenLabs, using your own account. Signing up through this link supports Actor’s Helper at no cost to you. Each line is generated once and saved on this Mac, so rehearsing a scene again is free. In ElevenLabs, create a key with Text to Speech access and Voices read (User read shows your usage here).")
                .foregroundStyle(.secondary)
        }
        .task {
            saved = await SpeechClipCache().usage()
            if hasKey { await refreshUsage() }
        }
        .confirmationDialog("Delete \(saved.lines.formatted()) saved voice lines?", isPresented: $isConfirmingClear) {
            Button("Delete Saved Lines", role: .destructive) {
                Task {
                    await SpeechClipCache().clear()
                    saved = (0, 0)
                }
            }
        } message: {
            Text("They’ll be generated again, using ElevenLabs characters, the next time they’re read.")
        }
    }

    private func save() async {
        let key = keyField.trimmingCharacters(in: .whitespacesAndNewlines)
        isChecking = true
        defer { isChecking = false }
        do {
            let voices = try await ElevenLabsClient(apiKey: key).voices()
            ElevenLabsKey.save(key)
            keyField = ""
            hasKey = true
            status = "Connected: \(voices.count) voices available."
            onChange()
            await refreshUsage()
        } catch {
            status = error.localizedDescription
        }
    }

    private func remove() {
        ElevenLabsKey.remove()
        hasKey = false
        status = nil
        onChange()
    }

    private func refreshUsage() async {
        guard let key = ElevenLabsKey.current,
              let usage = try? await ElevenLabsClient(apiKey: key).usage() else { return }
        let left = max(usage.limit - usage.used, 0)
        status = "\(left.formatted()) of \(usage.limit.formatted()) characters left this month."
    }
}
