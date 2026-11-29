import SwiftUI

enum RecordingLayout: String, CaseIterable {
    /// Teleprompter floating over the full camera preview.
    case overlay
    /// Camera and teleprompter side by side with a draggable divider.
    case sideBySide
    /// Clean camera on the other display; this window is the teleprompter.
    case dualScreen

    var title: String {
        switch self {
        case .overlay: "Overlay"
        case .sideBySide: "Side by Side"
        case .dualScreen: "Two Screens"
        }
    }

    var help: String {
        switch self {
        case .overlay: "Overlay: script floats over the camera picture"
        case .sideBySide: "Side by Side: camera and script next to each other"
        case .dualScreen: "Two Screens: full-screen camera on the other display, script here"
        }
    }

    var symbol: String {
        switch self {
        case .overlay: "rectangle.inset.topleading.filled"
        case .sideBySide: "rectangle.split.2x1"
        case .dualScreen: "display.2"
        }
    }
}

/// Record mode: camera preview and teleprompter in the chosen layout, with
/// the recording controls underneath.
struct RecordingView: View {
    let document: ScriptDocument
    let rehearsal: RecitationController
    let recorder: TakeRecorder

    @AppStorage("recordingLayout") private var layout = RecordingLayout.overlay
    @AppStorage("mirrorPreview") private var isMirrored = true
    @AppStorage("teleprompterFontSize") private var promptSize = 30.0
    @State private var startLineID: UUID?
    @State private var isTakesPresented = false
    @AppStorage(Microphones.storageKey) private var microphoneID = ""
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        // The takes drawer slides in from the right edge. (SwiftUI's
        // `.inspector` hides the control bar in a document window.)
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                stage
                if isTakesPresented {
                    Divider()
                    TakesDrawer(document: document, isPresented: $isTakesPresented)
                        .frame(width: 320)
                        .background(.background)
                        .transition(.move(edge: .trailing))
                }
            }
            .clipped()
            controls
        }
        .task {
            ActiveRecording.shared.recorder = recorder
            ActiveRecording.shared.toggleRecording = toggleRecording
            await recorder.camera.start()
            if layout == .dualScreen { openWindow(id: CameraWindowView.windowID) }
        }
        .onChange(of: microphoneID) { selectMicrophone() }
        .onChange(of: recorder.isRecording) { selectMicrophone() }
        .onChange(of: layout) { old, new in
            if new == .dualScreen {
                openWindow(id: CameraWindowView.windowID)
            } else if old == .dualScreen {
                dismissWindow(id: CameraWindowView.windowID)
            }
        }
        .onDisappear {
            if layout == .dualScreen { dismissWindow(id: CameraWindowView.windowID) }
            if ActiveRecording.shared.recorder === recorder {
                ActiveRecording.shared.recorder = nil
                ActiveRecording.shared.toggleRecording = nil
            }
            Task {
                await recorder.stop(document, rehearsal: rehearsal)
                recorder.camera.stop()
            }
        }
    }

    @ViewBuilder private var stage: some View {
        switch layout {
        case .overlay:
            GeometryReader { geometry in
                ZStack(alignment: .top) {
                    camera
                    teleprompter
                        .frame(maxWidth: 900)
                        .frame(height: geometry.size.height * 0.4)
                        .background(.black.opacity(0.55), in: .rect(cornerRadius: 14))
                        .padding(.top, 14)
                        .padding(.horizontal, 24)
                }
            }
        case .sideBySide:
            HSplitView {
                camera.frame(minWidth: 320, maxWidth: .infinity)
                teleprompter
                    .frame(minWidth: 280, idealWidth: 440, maxWidth: .infinity)
                    .background(.black)
            }
        case .dualScreen:
            ZStack(alignment: .bottomTrailing) {
                teleprompter.background(.black)
                if NSScreen.screens.count < 2 {
                    Text("Only one display is connected, so the camera window opened on this screen.")
                        .font(.callout)
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(10)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
                camera
                    .frame(width: 240, height: 135)
                    .clipShape(.rect(cornerRadius: 8))
                    .padding(16)
            }
        }
    }

    private var controls: some View {
        RecordingControls(
            document: document,
            rehearsal: rehearsal,
            recorder: recorder,
            startLineID: startLineID,
            layout: $layout,
            isMirrored: $isMirrored,
            isTakesPresented: $isTakesPresented
        )
    }

    /// The camera follows the status bar's microphone choice, but never
    /// switches in the middle of a take.
    private func selectMicrophone() {
        guard !recorder.isRecording, recorder.camera.microphoneID != Microphones.selectedID else { return }
        Task { await recorder.camera.selectMicrophone(Microphones.selectedID) }
    }

    private func toggleRecording() {
        Task {
            if recorder.isRecording {
                await recorder.stop(document, rehearsal: rehearsal)
            } else {
                await recorder.record(document, rehearsal: rehearsal, from: startLineID)
            }
        }
    }

    private var teleprompter: some View {
        TeleprompterView(document: document, rehearsal: rehearsal, startLineID: $startLineID, fontSize: $promptSize)
    }

    private var camera: some View {
        ZStack {
            Color.black
            if recorder.camera.isRunning {
                CameraPreview(session: recorder.camera.session, isMirrored: isMirrored)
            } else if let error = recorder.camera.error {
                ContentUnavailableView("Camera Unavailable", systemImage: "video.slash", description: Text(error))
                    .foregroundStyle(.white)
            } else {
                ProgressView("Starting camera…")
                    .tint(.white)
                    .foregroundStyle(.white)
            }
        }
    }
}
