import AVFoundation
import Foundation
import Observation

/// Camera and microphone capture for self-tapes: device lists, the live
/// session for the preview, and movie recording.
@MainActor
@Observable
public final class CameraEngine {
    public struct Device: Identifiable, Hashable, Sendable {
        public let id: String
        public let name: String
    }

    public private(set) var cameras: [Device] = []
    public private(set) var microphones: [Device] = []
    /// `nil` uses the system default device.
    public private(set) var cameraID: String?
    public private(set) var microphoneID: String?
    public private(set) var isRunning = false
    public private(set) var isRecording = false
    public private(set) var error: String?

    @ObservationIgnored let box = CaptureSessionBox()

    public init() {
        microphoneID = Microphones.selectedID
    }

    /// The running session, for `AVCaptureVideoPreviewLayer`.
    public var session: AVCaptureSession { box.session }

    public func start() async {
        guard !isRunning else { return }
        guard await Self.requestAccess() else {
            error = CameraError.notAuthorized.errorDescription
            return
        }
        refreshDevices()
        await reconfigure()
    }

    public func stop() {
        guard isRunning, !isRecording else { return }
        isRunning = false
        Task { [box] in try? await box.run { $0.session.stopRunning() } }
    }

    public func selectCamera(_ id: String?) async {
        cameraID = id
        await reconfigure()
    }

    public func selectMicrophone(_ id: String?) async {
        microphoneID = id
        await reconfigure()
    }

    /// The camera actually in use (after falling back to the default).
    public func activeCameraID() async -> String? {
        try? await box.run { $0.activeCameraID }
    }

    /// Starts writing a movie; returns the uptime of its first frame.
    public func startRecording(to url: URL) async throws -> TimeInterval {
        guard isRunning else { throw CameraError.noCamera }
        isRecording = true
        do {
            return try await box.startRecording(to: url)
        } catch {
            isRecording = false
            throw error
        }
    }

    public func stopRecording() async throws -> URL {
        defer { isRecording = false }
        return try await box.stopRecording()
    }

    private func reconfigure() async {
        let camera = cameraID, microphone = microphoneID
        do {
            try await box.run { box in
                try box.configure(cameraID: camera, microphoneID: microphone)
                if !box.session.isRunning { box.session.startRunning() }
            }
            isRunning = true
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func refreshDevices() {
        cameras = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera],
            mediaType: .video,
            position: .unspecified
        ).devices.map { Device(id: $0.uniqueID, name: $0.localizedName) }
        microphones = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.microphone, .external],
            mediaType: .audio,
            position: .unspecified
        ).devices.map { Device(id: $0.uniqueID, name: $0.localizedName) }
    }

    private nonisolated static func requestAccess() async -> Bool {
        let video = await AVCaptureDevice.requestAccess(for: .video)
        let audio = await AVCaptureDevice.requestAccess(for: .audio)
        return video && audio
    }
}
