import AVFoundation
import Foundation
import Observation

/// Records a self-tape take: starts the camera recording and the rehearsal
/// together, logs when each line was performed, and on stop saves the
/// movie, an .srt beside it, and a `RecordingTake` in the document.
@MainActor
@Observable
public final class TakeRecorder {
    public let camera = CameraEngine()
    public private(set) var isRecording = false
    public private(set) var startedAt: Date?
    public private(set) var error: String?
    /// True while a finished take's sound is being cleaned up.
    public private(set) var isProcessing = false

    @ObservationIgnored private var firstFrame: TimeInterval = 0
    @ObservationIgnored private var timecodes: [LineTimecode] = []

    public init() {}

    public func record(_ document: ScriptDocument, rehearsal: RecitationController, from lineID: UUID? = nil) async {
        guard !isRecording else { return }
        let number = (document.takes.map(\.number).max() ?? 0) + 1
        do {
            let url = try TakeStorage.newMovieURL(title: document.title, take: number)
            timecodes = []
            firstFrame = try await camera.startRecording(to: url)
            isRecording = true
            startedAt = .now
            error = nil
            rehearsal.onLineFinished = { [weak self] timing in self?.log(timing) }
            rehearsal.start(at: lineID)
        } catch {
            self.error = error.localizedDescription
        }
    }

    public func stop(_ document: ScriptDocument, rehearsal: RecitationController) async {
        guard isRecording else { return }
        rehearsal.stop()  // reports the line in progress
        rehearsal.onLineFinished = nil
        isRecording = false
        startedAt = nil
        do {
            let movie = try await camera.stopRecording()
            await cleanUpSound(of: movie)
            let subtitles = movie.deletingPathExtension().appendingPathExtension("srt")
            try SRTExporter.srt(for: timecodes).write(to: subtitles, atomically: true, encoding: .utf8)
            let duration = (try? await AVURLAsset(url: movie).load(.duration).seconds) ?? 0
            let number = (document.takes.map(\.number).max() ?? 0) + 1
            document.takes.append(RecordingTake(
                number: number,
                videoFileName: TakeStorage.relativePath(of: movie),
                subtitleFileName: TakeStorage.relativePath(of: subtitles),
                duration: duration,
                lineTimecodes: timecodes
            ))
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Applies the chosen mic processing. A failure keeps the original sound.
    private func cleanUpSound(of movie: URL) async {
        guard let mix = MicProcessing.current.isolationMix else { return }
        isProcessing = true
        defer { isProcessing = false }
        let processor = VoiceIsolationProcessor(mix: mix)
        do {
            try await Task.detached(priority: .userInitiated) { try await processor.process(movieAt: movie) }.value
        } catch {
            self.error = "The take was saved with its original sound. \(error.localizedDescription)"
        }
    }

    private func log(_ timing: LineTiming) {
        guard isRecording else { return }
        let start = max(0, timing.start - firstFrame)
        let end = max(start + 0.5, timing.end - firstFrame)
        timecodes.append(LineTimecode(
            lineID: timing.lineID,
            characterName: timing.characterName,
            text: timing.text,
            start: start,
            end: end
        ))
    }
}
