import AppKit
import Observation
import SwiftUI

/// The recorder of the script window currently in Record mode, so the
/// separate camera window can show the same session.
@MainActor
@Observable
public final class ActiveRecording {
    public static let shared = ActiveRecording()
    public var recorder: TakeRecorder?
    /// Starts or stops a take in the owning script window, so the camera
    /// window's own controls can drive it.
    public var toggleRecording: (@MainActor () -> Void)?
}

/// Window A in two-screen mode: a clean, full-screen camera preview on the
/// display the script window isn't on.
public struct CameraWindowView: View {
    public static let windowID = "camera"

    @AppStorage("mirrorPreview") private var isMirrored = true
    @State private var window: NSWindow?

    public init() {}

    public var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black
            if let recorder = ActiveRecording.shared.recorder, recorder.camera.isRunning {
                CameraPreview(session: recorder.camera.session, isMirrored: isMirrored)
                if recorder.isRecording {
                    Label("REC", systemImage: "circle.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.red)
                        .padding(8)
                        .background(.black.opacity(0.5), in: .capsule)
                        .padding(16)
                }
            } else {
                Text("Switch a script window to Record mode to see the camera here.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .overlay { CameraWindowControls(window: window) }
        .ignoresSafeArea()
        .background(SecondDisplayPlacement())
        .background(WindowAccessor { window in
            window.tabbingMode = .disallowed
            self.window = window
        })
    }
}

/// Moves its window onto a display other than the one the script window is
/// on and makes it full screen. With a single display the window stays put.
private struct SecondDisplayPlacement: NSViewRepresentable {
    func makeNSView(context: Context) -> PlacementView { PlacementView() }
    func updateNSView(_ view: PlacementView, context: Context) {}

    final class PlacementView: NSView {
        private var isPlaced = false

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window, !isPlaced else { return }
            isPlaced = true
            DispatchQueue.main.async { Self.place(window) }
        }

        private static func place(_ window: NSWindow) {
            let scriptScreen = NSApp.windows
                .first { $0 !== window && $0.isVisible && $0.screen != nil && !($0 is NSPanel) }?
                .screen ?? NSScreen.main
            guard let target = NSScreen.screens.first(where: { $0 != scriptScreen }) else { return }
            window.setFrame(target.visibleFrame, display: true)
            window.collectionBehavior.insert(.fullScreenPrimary)
            if !window.styleMask.contains(.fullScreen) { window.toggleFullScreen(nil) }
        }
    }
}
