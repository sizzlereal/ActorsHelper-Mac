import AppKit
import SwiftUI

/// Hands the hosting `NSWindow` to `onWindow` once the view is in one, for
/// AppKit-only window behaviour (tabbing, full screen, placement).
struct WindowAccessor: NSViewRepresentable {
    let onWindow: @MainActor (NSWindow) -> Void

    func makeNSView(context: Context) -> AccessorView {
        let view = AccessorView()
        view.onWindow = onWindow
        return view
    }

    func updateNSView(_ view: AccessorView, context: Context) {}

    final class AccessorView: NSView {
        var onWindow: (@MainActor (NSWindow) -> Void)?
        private weak var reported: NSWindow?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window, window !== reported else { return }
            reported = window
            onWindow?(window)
        }
    }
}

/// Document windows join each other as tabs, so Show All Tabs lists every
/// open script and each tab is titled with its script's name.
enum ScriptWindowTabbing {
    static let identifier = "ActorsHelperScript"

    @MainActor
    static func adopt(_ window: NSWindow) {
        window.tabbingIdentifier = identifier
        window.tabbingMode = .preferred
        let host = NSApp.orderedWindows.first {
            $0 !== window && $0.isVisible && $0.tabbingIdentifier == identifier && !$0.isMiniaturized
        }
        guard let host, host.tabGroup?.windows.contains(window) != true else { return }
        host.addTabbedWindow(window, ordered: .above)
        window.makeKeyAndOrderFront(nil)
    }
}
