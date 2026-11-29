import SwiftUI

/// Live state of macOS camera and mic effects, with shortcuts to change them.
/// macOS only lets the user switch Portrait, Studio Light and mic modes, so
/// each button asks the system to open its panel and shows a popover with
/// the current state and where to find the setting.
struct SystemEffectsBar: View {
    let camera: CameraEngine

    @State private var effects = SystemEffectsStatus()
    @State private var openPanel: Panel?
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    enum Panel: String, Identifiable {
        case video
        var id: String { rawValue }
    }

    var body: some View {
        HStack(spacing: 8) {
            if effects.reactionGestures {
                Image(systemName: "hand.thumbsup.fill")
                    .foregroundStyle(.orange)
                    .help("Reactions are on: hand gestures can add balloons or fireworks to your take. Turn them off in Video Effects.")
            }
            if effects.centerStageSupported {
                Toggle("Center Stage", systemImage: "person.crop.rectangle", isOn: Binding(
                    get: { effects.centerStage },
                    set: { SystemEffects.setCenterStage($0); refresh() }
                ))
                .toggleStyle(.button)
                .labelStyle(.iconOnly)
                .help("Center Stage keeps you framed as you move")
            }
            Button(videoEffectsLabel, systemImage: "camera.filters") { show(.video) }
                .help("Video effects: Portrait (blurred background), Studio Light, Reactions")
                .popover(item: popoverBinding(.video), arrowEdge: .top) { _ in videoPopover }
            MicModeMenu()
        }
        .fixedSize()
        .onReceive(timer) { _ in refresh() }
    }

    private var videoEffectsLabel: String {
        let active = [effects.portrait ? "Portrait" : nil, effects.studioLight ? "Studio Light" : nil].compactMap(\.self)
        return active.isEmpty ? "Effects" : active.joined(separator: " + ")
    }

    private var videoPopover: some View {
        EffectsPopover(
            title: "Video Effects",
            rows: [
                ("Portrait", effects.portrait),
                ("Studio Light", effects.studioLight),
                ("Reactions", effects.reactionGestures),
            ],
            instructions: "These are switched by macOS, not the app. Click Control Center in the menu bar, then Video Effects.",
            openAgain: SystemEffects.showVideoEffects
        )
    }

    private func show(_ panel: Panel) {
        SystemEffects.showVideoEffects()
        openPanel = panel
    }

    private func popoverBinding(_ panel: Panel) -> Binding<Panel?> {
        Binding(get: { openPanel == panel ? panel : nil }, set: { openPanel = $0 })
    }

    private func refresh() {
        Task {
            let id = await camera.activeCameraID()
            effects = .current(cameraID: id)
        }
    }
}

/// The take's sound: Voice Isolation (default), Standard or Wide Spectrum.
/// Applied when a take finishes, so it can be changed at any time.
private struct MicModeMenu: View {
    @AppStorage(MicProcessing.storageKey) private var mode = MicProcessing.voiceIsolation

    var body: some View {
        Menu("Mic: \(mode.title)", systemImage: mode.symbol) {
            Picker("Mic Mode", selection: $mode) {
                ForEach(MicProcessing.allCases, id: \.self) { choice in
                    Button(choice.title, systemImage: choice.symbol) {}
                        .tag(choice)
                }
            }
            .pickerStyle(.inline)
            Divider()
            Text(mode.detail)
        }
        .fixedSize()
        .help("Mic mode for your takes: \(mode.title). \(mode.detail) Change it any time; it applies when the take finishes.")
    }
}

private struct EffectsPopover: View {
    let title: String
    let rows: [(String, Bool)]
    let instructions: String
    let openAgain: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            ForEach(rows, id: \.0) { name, isOn in
                HStack {
                    Text(name)
                    Spacer()
                    Text(isOn ? "On" : "Off").foregroundStyle(isOn ? .green : .secondary)
                }
            }
            Text(instructions)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Open \(title)", systemImage: "switch.2", action: openAgain)
                .help("Ask macOS to show the \(title) panel")
        }
        .padding(16)
        .frame(width: 280)
    }
}
