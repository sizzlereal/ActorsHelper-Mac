import ActorsHelperKit
import SwiftData
import SwiftUI

@main
struct ActorsHelperApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        DocumentGroup(editing: ScriptDocument.self, contentType: .actorsHelperScript) {
            ScriptDocumentView()
        }
        .defaultSize(width: 900, height: 760)
        .commands {
            ScriptFileCommands()
            AboutCommands()
            HelpCommands()
        }

        // Two-screen recording: a clean camera view the script window opens
        // on the other display (see CameraWindowView).
        Window("Camera", id: CameraWindowView.windowID) {
            CameraWindowView()
        }
        .windowStyle(.hiddenTitleBar)
        .defaultWindowPlacement { _, context in
            let display = context.defaultDisplay.visibleRect
            return WindowPlacement(.center, size: CGSize(width: min(1280, display.width), height: min(720, display.height)))
        }
        .restorationBehavior(.disabled)
        .defaultLaunchBehavior(.suppressed)
        // Otherwise SwiftUI opens this window for scripts opened from Finder.
        .handlesExternalEvents(matching: [])

        Settings { SettingsView() }
    }
}
