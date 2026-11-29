import SwiftUI

/// One-line status under the script: who's speaking, whether the app is
/// listening (and what it heard), or why auto-advance is off.
struct RehearsalStatusBar: View {
    let controller: RecitationController
    let speakerName: String?
    let autoAdvance: Bool
    var idleMessage = "Press ⌘↩ to rehearse from the top, or double-click any line."

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
                .symbolEffect(.pulse, isActive: controller.isListening)
                .frame(width: 18)
            Text(message)
                .lineLimit(1)
                .truncationMode(.head)
            Spacer(minLength: 8)
            if controller.isListening {
                MicrophoneLevel { controller.inputLevel }
            }
            MicrophoneMenu { _ in controller.microphoneChanged() }
                .menuStyle(.borderlessButton)
                .controlSize(.small)
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var symbol: String {
        if controller.state == .waitingForUser, controller.listenerError != nil, autoAdvance {
            return "exclamationmark.triangle.fill"
        }
        return switch controller.state {
        case .speaking: "speaker.wave.2.fill"
        case .waitingForUser: controller.isListening ? "mic.fill" : "space"
        case .finished: "checkmark.circle.fill"
        case .idle: "play.circle"
        }
    }

    private var tint: Color {
        if controller.isListening { return .red }
        if controller.listenerError != nil, autoAdvance, controller.state == .waitingForUser { return .orange }
        return .secondary
    }

    private var message: String {
        switch controller.state {
        case .idle:
            return idleMessage
        case .speaking:
            return "\(speakerName ?? "Co-star") is speaking. Press Space to skip."
        case .finished:
            return "End of script."
        case .waitingForUser:
            if controller.isListening {
                return controller.heardText.isEmpty ? "Listening… say your line." : "Heard: “\(controller.heardText)”"
            }
            if autoAdvance, let error = controller.listenerError { return error }
            return "Your line. Press Space when you’re done."
        }
    }
}
