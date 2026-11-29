import ActorsHelperKit
import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Adds File › Import Script… next to SwiftUI's New / Open. SwiftUI's Open
/// panel only accepts Actor's Helper documents (scripts appear greyed out),
/// and replacing that menu group crashes DocumentGroup at launch.
struct ScriptFileCommands: Commands {
    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("Import Script…") { ScriptOpening.showImportPanel() }
                .keyboardShortcut("o", modifiers: [.command, .shift])
        }
    }
}

@MainActor
enum ScriptOpening {
    static func showImportPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = UTType.importableScriptTypes
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.message = "Choose a script to import: PDF, Word, Final Draft or plain text."
        panel.prompt = "Import"
        panel.begin { response in
            guard response == .OK else { return }
            panel.urls.forEach { open($0) }
        }
    }

    /// Scripts go into an empty document window if one is open, otherwise
    /// a new one; Actor's Helper documents open as usual.
    static func open(_ url: URL, genders: [String: VoiceGender] = [:]) {
        if ScriptFormat(fileExtension: url.pathExtension) != nil {
            let hasEmptyWindow = PendingImports.shared.emptyWindows > PendingImports.shared.count
            PendingImports.shared.enqueue(url, genders: genders)
            if !hasEmptyWindow { NSDocumentController.shared.newDocument(nil) }
        } else {
            NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, _ in }
        }
    }
}
