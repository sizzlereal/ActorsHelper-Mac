import AVFoundation
import SwiftUI

/// Picks the microphone used for listening and recording. Available at any
/// time, even mid-line; the change applies straight away.
struct MicrophoneMenu: View {
    /// Called after the choice is stored (`nil` = the Mac's default input).
    let onChange: (String?) -> Void

    @AppStorage(Microphones.storageKey) private var microphoneID = ""
    @State private var devices: [Microphones.Device] = []

    var body: some View {
        Menu {
            Picker("Microphone", selection: Binding(
                get: { Microphones.selectedID ?? "" },
                set: { id in
                    microphoneID = id
                    onChange(id.isEmpty ? nil : id)
                }
            )) {
                Text("System Default (\(Microphones.defaultName))").tag("")
                Divider()
                ForEach(devices) { Text($0.name).tag($0.id) }
            }
            .pickerStyle(.inline)
            Divider()
            Button("Sound Settings…", systemImage: "gearshape") {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Sound-Settings.extension?input")!)
            }
        } label: {
            Label(Microphones.currentName, systemImage: "mic")
        }
        .fixedSize()
        .help("Microphone: \(Microphones.currentName). Choose which mic hears your lines and records your takes.")
        .onAppear { devices = Microphones.available }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureDevice.wasConnectedNotification)) { _ in
            devices = Microphones.available
        }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureDevice.wasDisconnectedNotification)) { _ in
            devices = Microphones.available
        }
        // Re-render the label when the stored choice changes elsewhere.
        .id(microphoneID)
    }
}

/// A small live meter of the microphone level, so you can see it hears you.
struct MicrophoneLevel: View {
    let level: () -> Float

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { _ in
            let fraction = CGFloat(min(max((level() + 60) / 60, 0), 1))
            Capsule()
                .fill(.quaternary)
                .overlay(alignment: .leading) {
                    Capsule().fill(fraction > 0.85 ? Color.orange : .green).frame(width: 60 * fraction)
                }
                .frame(width: 60, height: 6)
        }
        .help("Microphone level. If it doesn’t move when you speak, choose another microphone.")
    }
}
