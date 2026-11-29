import SwiftUI

/// Actor's Helper › Settings (⌘,).
public struct SettingsView: View {
    public init() {}

    public var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") { GeneralSettingsView() }
            Tab("Voices", systemImage: "person.wave.2") { VoiceSettingsView() }
        }
        .frame(width: 560)
    }
}

private struct GeneralSettingsView: View {
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system
    @AppStorage(ScriptStyle.storageKey) private var style = ScriptStyle.reader
    @AppStorage("autoAdvance") private var autoAdvance = true

    var body: some View {
        Form {
            Picker("Appearance", selection: $appearance) {
                ForEach(AppAppearance.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .help("Light, Dark, or follow the Mac’s setting")
            .onChange(of: appearance) { _, new in new.apply() }
            Picker("Script layout", selection: $style) {
                Text("Reading view").tag(ScriptStyle.reader)
                Text("Screenplay format (Courier)").tag(ScriptStyle.screenplay)
            }
            .help("Reading view is easier on screen; screenplay format matches the printed script (⇧⌘F)")
            Toggle("Auto-Advance after my lines", isOn: $autoAdvance)
                .help("Listen to you and move on when you finish a line. Off: press Space.")
        }
        .formStyle(.grouped)
        .frame(height: 220)
    }
}
