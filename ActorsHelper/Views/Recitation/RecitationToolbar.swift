import SwiftUI

enum RecitationMode: String, CaseIterable {
    case rehearse = "Rehearse"
    case record = "Record"

    var symbol: String {
        switch self {
        case .rehearse: "theatermasks"
        case .record: "video"
        }
    }

    var help: String {
        switch self {
        case .rehearse: "Rehearse: run lines with your scene partners (⌘1)"
        case .record: "Record: tape a self-take with the camera (⌘2)"
        }
    }
}

/// The document window's toolbar. Every control has an icon and a tooltip.
struct RecitationToolbar: ToolbarContent {
    let controller: RecitationController
    let isRecording: Bool
    @Binding var mode: RecitationMode
    @Binding var isCastPresented: Bool

    @AppStorage("readerFontSize") private var fontSize = 17.0
    @AppStorage("autoAdvance") private var autoAdvance = true
    @AppStorage(ScriptStyle.storageKey) private var style = ScriptStyle.reader

    var body: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            ControlGroup {
                ForEach(Array(RecitationMode.allCases.enumerated()), id: \.element) { offset, choice in
                    Toggle(isOn: Binding(get: { mode == choice }, set: { if $0 { mode = choice } })) {
                        Label(choice.rawValue, systemImage: choice.symbol)
                    }
                    .help(choice.help)
                    .keyboardShortcut(KeyEquivalent(Character(String(offset + 1))), modifiers: .command)
                }
            }
            .labelStyle(.titleAndIcon)
            .disabled(isRecording)
        }
        ToolbarItem {
            Toggle("Auto-Advance", systemImage: "waveform", isOn: $autoAdvance)
                .help(autoAdvance
                    ? "Auto-Advance is on: listens and moves on when you finish your line"
                    : "Auto-Advance is off: press Space after each of your lines")
        }
        ToolbarItemGroup {
            if mode == .rehearse {
                if controller.isRunning {
                    Button("Stop", systemImage: "stop.fill") { controller.stop() }
                        .keyboardShortcut(".", modifiers: .command)
                        .help("Stop rehearsing (⌘.)")
                } else {
                    Button("Play", systemImage: "play.fill") { controller.start() }
                        .keyboardShortcut(.return, modifiers: .command)
                        .help("Rehearse from the top (⌘↩). Double-click a line to start there.")
                }
            }
            Button("Next Line", systemImage: "forward.end.fill") { controller.advance() }
                .keyboardShortcut(.space, modifiers: [])
                .disabled(!controller.isRunning)
                .help("Skip to the next line (Space)")
        }
        ToolbarItemGroup {
            Toggle("Screenplay Format", systemImage: "doc.richtext", isOn: Binding(
                get: { style == .screenplay },
                set: { style = $0 ? .screenplay : .reader }
            ))
            .keyboardShortcut("f", modifiers: [.command, .shift])
            .help(style == .screenplay
                ? "Showing the script as printed (Courier). Click for the reading view (⇧⌘F)"
                : "Show the script as printed, in Courier with screenplay indents (⇧⌘F)")
            Menu("Text Size", systemImage: "textformat.size") {
                Button("Larger", systemImage: "plus.magnifyingglass") { fontSize = min(fontSize + 4, 72) }
                    .keyboardShortcut("+", modifiers: .command)
                Button("Smaller", systemImage: "minus.magnifyingglass") { fontSize = max(fontSize - 4, 12) }
                    .keyboardShortcut("-", modifiers: .command)
                Button("Reading Distance", systemImage: "eyeglasses") { fontSize = 44 }
                Button("Default Size", systemImage: "arrow.uturn.backward") { fontSize = 17 }
            }
            .help("Text size: larger (⌘+), smaller (⌘−) or big enough to read from a distance")
            Button("Cast", systemImage: "person.2") { isCastPresented = true }
                .help("Cast: choose your role and the voices for everyone else")
        }
    }
}
