import AVFoundation
import Foundation

/// macOS camera and microphone effects. Portrait, Studio Light and mic modes
/// belong to the user (Control Center); apps can only show their state and
/// open the system panel. Center Stage can be switched by the app.
public struct SystemEffectsStatus: Equatable, Sendable {
    public var centerStageSupported = false
    public var centerStage = false
    public var portrait = false
    public var studioLight = false
    public var micMode = "Standard"
    /// Hand-gesture reactions (balloons, fireworks) would end up in the tape.
    public var reactionGestures = false

    public init() {}

    @MainActor
    public static func current(cameraID: String?) -> SystemEffectsStatus {
        var status = SystemEffectsStatus()
        if let device = cameraID.flatMap(AVCaptureDevice.init(uniqueID:)) ?? AVCaptureDevice.default(for: .video) {
            status.centerStageSupported = device.activeFormat.isCenterStageSupported
            status.centerStage = device.isCenterStageActive
            status.portrait = device.isPortraitEffectActive
            status.studioLight = device.isStudioLightActive
        }
        status.micMode = switch AVCaptureDevice.activeMicrophoneMode {
        case .voiceIsolation: "Voice Isolation"
        case .wideSpectrum: "Wide Spectrum"
        default: "Standard"
        }
        status.reactionGestures = AVCaptureDevice.reactionEffectGesturesEnabled
        return status
    }
}

@MainActor
public enum SystemEffects {
    /// Opens Control Center's Video Effects (Portrait, Studio Light, Center Stage…).
    public static func showVideoEffects() {
        AVCaptureDevice.showSystemUserInterface(.videoEffects)
    }

    /// Opens Control Center's Mic Mode (Voice Isolation, Wide Spectrum).
    public static func showMicrophoneModes() {
        AVCaptureDevice.showSystemUserInterface(.microphoneModes)
    }

    public static func setCenterStage(_ isOn: Bool) {
        AVCaptureDevice.centerStageControlMode = .cooperative
        AVCaptureDevice.isCenterStageEnabled = isOn
    }
}
