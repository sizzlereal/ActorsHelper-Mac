import AVFoundation
import CoreAudio
import Foundation

/// The microphone chosen for listening and recording, shared app-wide.
/// IDs are `AVCaptureDevice.uniqueID`, which is also the Core Audio UID.
public enum Microphones {
    public static let storageKey = "microphoneID"

    public struct Device: Identifiable, Hashable, Sendable {
        public let id: String
        public let name: String
    }

    public static var available: [Device] {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.microphone, .external], mediaType: .audio, position: .unspecified)
            .devices
            .filter(\.isConnected)
            // Core Audio's private helper devices, not real microphones.
            .filter { !$0.localizedName.hasPrefix("CADefaultDeviceAggregate") }
            .map { Device(id: $0.uniqueID, name: $0.localizedName) }
    }

    /// The chosen microphone if it's still connected; nil means the Mac's
    /// default input (System Settings › Sound › Input).
    public static var selectedID: String? {
        guard let id = UserDefaults.standard.string(forKey: storageKey), !id.isEmpty,
              AVCaptureDevice(uniqueID: id)?.isConnected == true else { return nil }
        return id
    }

    public static var defaultName: String {
        AVCaptureDevice.default(for: .audio)?.localizedName ?? "None"
    }

    public static var currentName: String {
        selectedID.flatMap { AVCaptureDevice(uniqueID: $0)?.localizedName } ?? defaultName
    }

    /// Core Audio's device number for a UID, for pointing `AVAudioEngine`
    /// at a specific input.
    static func audioDeviceID(forUID uid: String) -> AudioDeviceID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslateUIDToDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var cfUID = uid as CFString
        var device = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = withUnsafeMutablePointer(to: &cfUID) { pointer in
            AudioObjectGetPropertyData(
                AudioObjectID(kAudioObjectSystemObject), &address,
                UInt32(MemoryLayout<CFString>.size), pointer, &size, &device
            )
        }
        return status == noErr && device != kAudioObjectUnknown ? device : nil
    }
}
