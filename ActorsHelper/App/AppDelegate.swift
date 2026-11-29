import ActorsHelperKit
import AppKit

/// Launch behaviour and scripts opened from Finder or the Dock icon.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        // Start with an empty document ("Drop a script here") rather than
        // the system Open panel, which can't select scripts.
        UserDefaults.standard.register(defaults: ["NSShowAppCentricOpenPanelInsteadOfUntitledFile": false])
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppAppearance.current.apply()
        SampleScript.openOnFirstLaunch()
        #if DEBUG
        SpeechSelfTest.runIfRequested()
        #endif
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        urls.forEach { ScriptOpening.open($0) }
    }
}
