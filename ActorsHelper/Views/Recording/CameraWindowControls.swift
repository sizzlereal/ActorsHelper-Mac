import AppKit
import SwiftUI

/// Record, full-screen and close controls for the camera window. They fade
/// in when the mouse moves and hide again after a few seconds of stillness,
/// so the picture stays clean while taping.
struct CameraWindowControls: View {
    let window: NSWindow?

    @State private var isVisible = true
    @State private var lastMove = Date()
    @State private var isOverBar = false
    @Environment(\.dismissWindow) private var dismissWindow

    private static let hideDelay: Duration = .seconds(3)

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.clear.contentShape(Rectangle())
            if isVisible { bar.transition(.opacity) }
        }
        .onContinuousHover { phase in
            if case .active = phase { reveal() }
        }
        .task(id: lastMove) {
            try? await Task.sleep(for: Self.hideDelay)
            guard !Task.isCancelled, !isOverBar else { return }
            withAnimation(.easeOut(duration: 0.4)) { isVisible = false }
        }
    }

    private var bar: some View {
        let recording = ActiveRecording.shared
        let isRecording = recording.recorder?.isRecording ?? false
        return HStack(spacing: 18) {
            Button {
                recording.toggleRecording?()
                reveal()
            } label: {
                Label(isRecording ? "Stop" : "Record", systemImage: isRecording ? "stop.circle.fill" : "record.circle")
                    .foregroundStyle(.red)
            }
            .keyboardShortcut("r", modifiers: .command)
            .disabled(recording.toggleRecording == nil || recording.recorder?.camera.isRunning != true)
            .help(isRecording ? "Stop the take (⌘R)" : "Record a take (⌘R)")
            if let startedAt = recording.recorder?.startedAt {
                TimelineView(.periodic(from: startedAt, by: 1)) { context in
                    Text(Duration.seconds(context.date.timeIntervalSince(startedAt)).formatted(.time(pattern: .minuteSecond)))
                        .monospacedDigit()
                        .foregroundStyle(.red)
                }
            }
            Divider().frame(height: 20)
            Button(isFullScreen ? "Exit Full Screen" : "Full Screen",
                   systemImage: isFullScreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right") {
                window?.toggleFullScreen(nil)
                reveal()
            }
            .help(isFullScreen ? "Exit full screen (Esc)" : "Fill this display with the camera picture (⌃⌘F)")
            Button("Close Camera Window", systemImage: "xmark") {
                if isFullScreen { window?.toggleFullScreen(nil) }
                dismissWindow(id: CameraWindowView.windowID)
            }
            .help("Close the camera window. Pick another layout in the script window to keep recording.")
        }
        .labelStyle(.titleAndIcon)
        .font(.title3)
        .controlSize(.large)
        .buttonStyle(.borderless)
        .foregroundStyle(.white)
        .padding(.horizontal, 28)
        .padding(.vertical, 16)
        .background(.ultraThinMaterial, in: .capsule)
        .environment(\.colorScheme, .dark)
        .padding(.bottom, 36)
        .onHover { isInside in
            // Keep the bar up while the pointer rests on it.
            isOverBar = isInside
            reveal()
        }
    }

    private var isFullScreen: Bool { window?.styleMask.contains(.fullScreen) ?? false }

    private func reveal() {
        withAnimation(.easeIn(duration: 0.15)) { isVisible = true }
        lastMove = Date()
    }
}
