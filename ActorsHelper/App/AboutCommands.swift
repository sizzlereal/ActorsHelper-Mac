import ActorsHelperKit
import AppKit
import SwiftUI

/// Actor's Helper menu: About (with credits) and a Buy Me a Coffee link.
/// The app is free; donations are welcome but there's no paid support.
struct AboutCommands: Commands {
    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About Actor’s Helper") { About.show() }
            Button("Buy Me a Coffee…") { NSWorkspace.shared.open(About.donationURL) }
            Button("Get ElevenLabs Voices…") { NSWorkspace.shared.open(About.elevenLabsURL) }
        }
    }
}

/// Help menu: the user guide (shipped in the app, so it works offline) and
/// a short real script to try the app with.
struct HelpCommands: Commands {
    var body: some Commands {
        CommandGroup(replacing: .help) {
            Button("Actor’s Helper Help") {
                if let guide = Bundle.main.url(forResource: "ActorsHelperHelp", withExtension: "html") {
                    NSWorkspace.shared.open(guide)
                }
            }
            .keyboardShortcut("?", modifiers: .command)
            Divider()
            Button("Open Sample Script") { SampleScript.open() }
                .keyboardShortcut("o", modifiers: [.command, .option])
        }
    }
}

@MainActor
enum SampleScript {
    private static let shownKey = "hasShownSampleScript"

    static var url: URL? {
        Bundle.main.url(forResource: "For the Greater Good (Sample)", withExtension: "pdf")
    }

    /// The script doesn't say outright; the Detective is "her" in the action.
    private static let genders: [String: VoiceGender] = ["DETECTIVE": .female, "HACKER": .male]

    static func open() {
        if let url { ScriptOpening.open(url, genders: genders) }
    }

    /// Opens the sample once, the first time the app is launched.
    static func openOnFirstLaunch() {
        guard !UserDefaults.standard.bool(forKey: shownKey) else { return }
        UserDefaults.standard.set(true, forKey: shownKey)
        // Give the launch's empty window a moment to appear so the sample
        // fills it rather than opening a second one.
        Task {
            for _ in 0..<20 where PendingImports.shared.emptyWindows == 0 {
                try? await Task.sleep(for: .milliseconds(100))
            }
            open()
        }
    }
}

@MainActor
enum About {
    static let donationURL = URL(string: "https://buymeacoffee.com/actorshelper")!
    /// Referral link: ElevenLabs accounts created through it support the app.
    static let elevenLabsURL = URL(string: "https://try.elevenlabs.io/actors-helper")!

    static func show() {
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "Actor’s Helper",
            .credits: credits,
        ])
        NSApp.activate()
    }

    private static var credits: NSAttributedString {
        let centered = NSMutableParagraphStyle()
        centered.alignment = .center
        let body: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: centered,
        ]
        let text = NSMutableAttributedString(
            string: "Created by Sean Patterson\nDeveloped by Euro Digital Partners LLC\n\n"
                + "Actor’s Helper is free. If it helps you,\n",
            attributes: body
        )
        var link = body
        link[.link] = donationURL
        text.append(NSAttributedString(string: "buy me a coffee ☕", attributes: link))
        return text
    }
}
