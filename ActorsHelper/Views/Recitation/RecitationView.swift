import AppKit
import SwiftUI

/// The document window: Rehearse mode (script transcript) or Record mode
/// (camera), sharing one rehearsal controller and toolbar.
struct RecitationView: View {
    let document: ScriptDocument

    @State private var controller: RecitationController?
    @State private var recorder = TakeRecorder()
    @State private var mode = RecitationMode.rehearse
    @State private var isCastPresented = false
    @State private var window: NSWindow?
    @AppStorage("readerFontSize") private var fontSize = 17.0
    @AppStorage("autoAdvance") private var autoAdvance = true
    @AppStorage(ScriptStyle.storageKey) private var style = ScriptStyle.reader

    var body: some View {
        Group {
            if let controller {
                content(for: controller)
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        RehearsalStatusBar(
                            controller: controller,
                            speakerName: currentSpeaker(controller),
                            autoAdvance: autoAdvance,
                            idleMessage: mode == .record
                                ? "Press ⌘R to record a take. Co-star lines are read as you go."
                                : "Press ⌘↩ to rehearse from the top, or double-click any line."
                        )
                    }
                    .toolbar {
                        RecitationToolbar(
                            controller: controller,
                            isRecording: recorder.isRecording,
                            mode: $mode,
                            isCastPresented: $isCastPresented
                        )
                    }
                    .onChange(of: autoAdvance) { _, isOn in controller.autoAdvance = isOn }
                    // A new ElevenLabs key re-casts voices in open scripts.
                    .onReceive(NotificationCenter.default.publisher(for: ElevenLabsKey.didChange)) { _ in
                        Task { await controller.load(document) }
                    }
                    .onChange(of: mode) { controller.stop() }
                    .sheet(isPresented: $isCastPresented, onDismiss: { Task { await controller.load(document) } }) {
                        CastSheet(document: document, reader: controller.reader)
                    }
            } else {
                ProgressView()
            }
        }
        .navigationTitle(document.title)
        .background(WindowAccessor { window = $0 })
        .task(id: window) {
            // Untitled imports show the script's name in the title bar and
            // tab. SwiftUI may still be wiring up a new document's window, so
            // try again briefly until the name sticks.
            for _ in 0..<10 {
                guard let window else { return }
                if let file = NSDocumentController.shared.document(for: window), file.fileURL == nil {
                    file.displayName = document.title
                    file.windowControllers.forEach { $0.synchronizeWindowTitleWithDocumentName() }
                }
                if window.title == document.title { return }
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
        .task {
            guard controller == nil else { return }
            let controller = RecitationController(
                reader: CastReader(registry: VoiceEngineRegistry()),
                listener: SpeechLineListener()
            )
            controller.autoAdvance = autoAdvance
            await controller.load(document)
            self.controller = controller
            // First open: ask which role the actor is playing.
            if !document.characters.contains(where: \.isUserRole) { isCastPresented = true }
        }
    }

    @ViewBuilder
    private func content(for controller: RecitationController) -> some View {
        switch mode {
        case .rehearse:
            ScriptTranscriptView(document: document, controller: controller, fontSize: fontSize, style: style)
        case .record:
            RecordingView(document: document, rehearsal: controller, recorder: recorder)
        }
    }

    private func currentSpeaker(_ controller: RecitationController) -> String? {
        guard let lineID = controller.currentLineID else { return nil }
        return document.lines.first { $0.lineID == lineID }?.characterName?.capitalized
    }
}
