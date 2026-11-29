import AppKit
import SwiftUI

/// While macOS asks "Do you want to keep this new document?", a banner
/// along the bottom of the window explains the keyboard shortcuts. The
/// dialog itself belongs to the system and can't show a tooltip or take a
/// custom shortcut such as ⌘D.
struct CloseHint: ViewModifier {
    @State private var window: NSWindow?
    @State private var isShowing = false

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if isShowing {
                    Label {
                        Text("Press **⌘⌫** (Command-Delete) to delete this document, Return to save it, or Esc to cancel.")
                    } icon: {
                        Image(systemName: "keyboard")
                    }
                    .font(.callout)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: .capsule)
                    .padding(.bottom, 44)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .background(WindowAccessor { window = $0 })
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.willBeginSheetNotification)) { note in
                guard let window, note.object as? NSWindow === window else { return }
                // Let AppKit attach the sheet before checking what it is.
                DispatchQueue.main.async {
                    withAnimation { isShowing = window.attachedSheet is NSSavePanel }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didEndSheetNotification)) { note in
                guard note.object as? NSWindow === window else { return }
                withAnimation { isShowing = false }
            }
    }
}

extension View {
    func closeHint() -> some View { modifier(CloseHint()) }
}
