import AVFoundation
import Foundation

/// Owns the capture session and movie output. AVCaptureSession is
/// configured and started on its own serial queue (startRunning blocks);
/// the preview layer reads `session` directly.
final class CaptureSessionBox: @unchecked Sendable {
    let session = AVCaptureSession()
    let movieOutput = AVCaptureMovieFileOutput()
    private let delegate = RecordingDelegate()
    private let queue = DispatchQueue(label: "com.sizzlereal.ActorsHelper.capture")

    func run<T: Sendable>(_ work: @escaping @Sendable (CaptureSessionBox) throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { continuation.resume(with: Result { try work(self) }) }
        }
    }

    /// Call through `run`. Falls back to the system default devices.
    func configure(cameraID: String?, microphoneID: String?) throws {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        for input in session.inputs { session.removeInput(input) }

        guard let camera = cameraID.flatMap(AVCaptureDevice.init(uniqueID:)) ?? AVCaptureDevice.default(for: .video) else {
            throw CameraError.noCamera
        }
        try add(AVCaptureDeviceInput(device: camera))
        if let microphone = microphoneID.flatMap(AVCaptureDevice.init(uniqueID:)) ?? AVCaptureDevice.default(for: .audio) {
            try add(AVCaptureDeviceInput(device: microphone))
        }
        session.sessionPreset = session.canSetSessionPreset(.hd1920x1080) ? .hd1920x1080 : .high
        if !session.outputs.contains(movieOutput), session.canAddOutput(movieOutput) {
            session.addOutput(movieOutput)
        }
    }

    var activeCameraID: String? {
        session.inputs.compactMap { ($0 as? AVCaptureDeviceInput)?.device }.first { $0.hasMediaType(.video) }?.uniqueID
    }

    /// Returns the system uptime at which the first frame was written, so
    /// line timings can be converted to positions in the movie.
    func startRecording(to url: URL) async throws -> TimeInterval {
        try await withCheckedThrowingContinuation { continuation in
            delegate.expectStart(continuation)
            queue.async { self.movieOutput.startRecording(to: url, recordingDelegate: self.delegate) }
        }
    }

    func stopRecording() async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            delegate.expectFinish(continuation)
            queue.async { self.movieOutput.stopRecording() }
        }
    }

    private func add(_ input: AVCaptureDeviceInput) throws {
        guard session.canAddInput(input) else { throw CameraError.deviceBusy(input.device.localizedName) }
        session.addInput(input)
    }
}

/// Bridges AVCaptureFileOutput's delegate callbacks (on an arbitrary queue)
/// to async start/stop calls.
private final class RecordingDelegate: NSObject, AVCaptureFileOutputRecordingDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var start: CheckedContinuation<TimeInterval, any Error>?
    private var finish: CheckedContinuation<URL, any Error>?
    /// A finish that arrived before anyone waited for it (a failed start).
    private var earlyFinish: Result<URL, any Error>?

    func expectStart(_ continuation: CheckedContinuation<TimeInterval, any Error>) {
        lock.lock()
        start = continuation
        earlyFinish = nil
        lock.unlock()
    }

    func expectFinish(_ continuation: CheckedContinuation<URL, any Error>) {
        lock.lock()
        if let result = earlyFinish {
            earlyFinish = nil
            lock.unlock()
            continuation.resume(with: result)
            return
        }
        finish = continuation
        lock.unlock()
    }

    func fileOutput(_ output: AVCaptureFileOutput, didStartRecordingTo fileURL: URL, from connections: [AVCaptureConnection]) {
        let time = ProcessInfo.processInfo.systemUptime
        lock.lock()
        let continuation = start
        start = nil
        lock.unlock()
        continuation?.resume(returning: time)
    }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: (any Error)?) {
        // Errors such as "disk full" can still leave a playable file.
        let finishedCleanly = (error as NSError?)?.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool
        let result: Result<URL, any Error> = error == nil || finishedCleanly == true
            ? .success(outputFileURL)
            : .failure(error ?? CameraError.recordingFailed)
        lock.lock()
        let pendingStart = start
        let pendingFinish = finish
        start = nil
        finish = nil
        if pendingFinish == nil { earlyFinish = result }
        lock.unlock()
        // Still waiting to start means the recording never began.
        pendingStart?.resume(throwing: error ?? CameraError.recordingFailed)
        pendingFinish?.resume(with: result)
    }
}

public enum CameraError: LocalizedError, Equatable {
    case notAuthorized
    case noCamera
    case deviceBusy(String)
    case recordingFailed

    public var errorDescription: String? {
        switch self {
        case .notAuthorized:
            "Recording needs Camera and Microphone access. Allow them in System Settings › Privacy & Security."
        case .noCamera:
            "No camera found. Connect a camera or use Continuity Camera with your iPhone."
        case .deviceBusy(let name):
            "“\(name)” is in use by another app."
        case .recordingFailed:
            "The recording couldn’t be saved."
        }
    }
}
