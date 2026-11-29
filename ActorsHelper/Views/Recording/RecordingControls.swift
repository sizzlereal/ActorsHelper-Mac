import SwiftUI

/// Record button, layout, devices and system effects for Record mode.
struct RecordingControls: View {
    let document: ScriptDocument
    let rehearsal: RecitationController
    let recorder: TakeRecorder
    let startLineID: UUID?
    @Binding var layout: RecordingLayout
    @Binding var isMirrored: Bool
    @Binding var isTakesPresented: Bool

    var body: some View {
        HStack(spacing: 12) {
            recordButton
            elapsed
            Divider().frame(height: 22)
            ControlGroup {
                ForEach(RecordingLayout.allCases, id: \.self) { choice in
                    Toggle(choice.title, systemImage: choice.symbol, isOn: Binding(
                        get: { layout == choice },
                        set: { if $0 { layout = choice } }
                    ))
                    .help(choice.help)
                }
            }
            .labelStyle(.iconOnly)
            .fixedSize()
            Toggle("Mirror", systemImage: "arrow.left.and.right.righttriangle.left.righttriangle.right", isOn: $isMirrored)
                .toggleStyle(.button)
                .labelStyle(.iconOnly)
                .help("Mirror the preview (recordings are never mirrored)")
            devices
            Spacer(minLength: 8)
            SystemEffectsBar(camera: recorder.camera)
            Toggle("Takes (\(document.takes.count))", systemImage: "film.stack", isOn: $isTakesPresented.animation())
                .toggleStyle(.button)
                .help("Show or hide your recorded takes")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.bar)
        .alert("Recording Problem", isPresented: .constant(recorder.error != nil)) {
            Button("OK") {}
        } message: {
            Text(recorder.error ?? "")
        }
    }

    private var recordButton: some View {
        Button {
            Task {
                if recorder.isRecording {
                    await recorder.stop(document, rehearsal: rehearsal)
                } else {
                    await recorder.record(document, rehearsal: rehearsal, from: startLineID)
                }
            }
        } label: {
            Label(recorder.isRecording ? "Stop" : "Record", systemImage: recorder.isRecording ? "stop.circle.fill" : "record.circle")
                .foregroundStyle(.red)
        }
        .keyboardShortcut("r", modifiers: .command)
        .disabled(!recorder.camera.isRunning)
        .help(startLineID == nil
            ? "Record a take from the top (⌘R). Double-click a line to start elsewhere."
            : "Record a take from the marked line (⌘R)")
    }

    @ViewBuilder private var elapsed: some View {
        if let startedAt = recorder.startedAt {
            TimelineView(.periodic(from: startedAt, by: 1)) { context in
                Text(Duration.seconds(context.date.timeIntervalSince(startedAt)).formatted(.time(pattern: .minuteSecond)))
                    .monospacedDigit()
                    .foregroundStyle(.red)
            }
        }
    }

    /// Camera choice. The microphone is chosen in the status bar below.
    private var devices: some View {
        Menu("Camera", systemImage: "web.camera") {
            Picker("Camera", selection: Binding(get: { recorder.camera.cameraID }, set: { id in Task { await recorder.camera.selectCamera(id) } })) {
                Text("Default Camera").tag(String?.none)
                ForEach(recorder.camera.cameras) { Text($0.name).tag(Optional($0.id)) }
            }
        }
        .fixedSize()
        .disabled(recorder.isRecording)
        .help("Choose the camera")
    }
}
