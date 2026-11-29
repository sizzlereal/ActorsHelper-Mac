#if DEBUG
import AVFoundation
import Foundation
import Speech

/// Debug-only diagnostics, run inside the signed app so permission state is
/// the app's own: `ActorsHelper.app/Contents/MacOS/ActorsHelper -speechSelfTest <audio file>`.
/// Prints permission status (without prompting), recogniser availability,
/// and a transcription of the file fed in as live buffers, then exits.
enum SpeechSelfTest {
    static func runIfRequested() {
        let arguments = CommandLine.arguments
        guard let flag = arguments.firstIndex(of: "-speechSelfTest") else { return }
        let path = arguments.indices.contains(flag + 1) ? arguments[flag + 1] : nil
        Task.detached {
            await run(audioPath: path)
            exit(0)
        }
    }

    private static func run(audioPath: String?) async {
        print("speech auth:", SFSpeechRecognizer.authorizationStatus().rawValue, "(3 = authorized)")
        print("mic auth:", AVCaptureDevice.authorizationStatus(for: .audio).rawValue, "(3 = authorized)")
        let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
        print("recogniser:", recognizer?.locale.identifier ?? "nil",
              "available:", recognizer?.isAvailable ?? false,
              "on-device:", recognizer?.supportsOnDeviceRecognition ?? false)
        guard SFSpeechRecognizer.authorizationStatus() == .authorized, let recognizer, let audioPath else { return }

        for onDevice in [false, true] {
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.requiresOnDeviceRecognition = onDevice
            request.shouldReportPartialResults = true
            do {
                let file = try AVAudioFile(forReading: URL(fileURLWithPath: audioPath))
                while file.framePosition < file.length {
                    guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 4096) else { break }
                    try file.read(into: buffer)
                    request.append(buffer)
                }
                request.endAudio()
            } catch {
                print("audio error:", error)
                return
            }
            let text = await transcribe(request, with: recognizer)
            print("on-device \(onDevice):", text)
        }
    }

    private static func transcribe(_ request: SFSpeechAudioBufferRecognitionRequest, with recognizer: SFSpeechRecognizer) async -> String {
        await withCheckedContinuation { continuation in
            let once = Once()
            recognizer.recognitionTask(with: request) { result, error in
                if let error {
                    once.run { continuation.resume(returning: "ERROR \((error as NSError).domain) \((error as NSError).code): \(error.localizedDescription)") }
                } else if let result, result.isFinal {
                    once.run { continuation.resume(returning: "“\(result.bestTranscription.formattedString)”") }
                }
            }
        }
    }

    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var done = false
        func run(_ body: () -> Void) {
            lock.lock()
            defer { lock.unlock() }
            guard !done else { return }
            done = true
            body()
        }
    }
}
#endif
