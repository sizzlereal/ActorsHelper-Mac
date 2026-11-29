import Foundation
import Observation

/// Runs a rehearsal: co-star lines are read aloud, and on the actor's lines
/// it listens and moves on when they finish speaking. Spacebar (`advance()`)
/// always skips ahead; without microphone access it simply waits for it.
@MainActor
@Observable
public final class RecitationController {
    public enum State: Equatable, Sendable {
        case idle
        case speaking
        case waitingForUser
        case finished
    }

    public private(set) var state: State = .idle
    public private(set) var currentLineID: UUID?
    /// UTF-16 range to highlight in the current line: the word being spoken
    /// for co-stars, the part already said for the actor.
    public private(set) var spokenRange: NSRange?
    /// What the recogniser has heard of the actor's current line.
    public private(set) var heardText = ""
    public private(set) var isListening = false
    /// Why auto-advance is unavailable (permissions, language), if it is.
    public private(set) var listenerError: String?

    /// Advance automatically when the actor finishes a line.
    public var autoAdvance = true
    public var timing = LineCompletionDetector.Timing()
    /// Called as each line ends (spoken, said, skipped or stopped), for
    /// take timecodes and subtitles.
    @ObservationIgnored public var onLineFinished: (@MainActor (LineTiming) -> Void)?

    public let reader: CastReader
    @ObservationIgnored private let listener: (any LineListening)?
    @ObservationIgnored private var clock = LineClock()
    @ObservationIgnored private var document: ScriptDocument?
    @ObservationIgnored private var lines: [ScriptLine] = []
    @ObservationIgnored private var index = 0
    @ObservationIgnored private var task: Task<Void, Never>?

    /// Microphone loudness in dBFS while listening (not observed; poll it).
    public var inputLevel: Float { listener?.inputLevel ?? -160 }

    /// Switches listening to the microphone now chosen in `Microphones`.
    public func microphoneChanged() {
        listener?.microphoneChanged()
    }

    public init(reader: CastReader, listener: (any LineListening)? = nil) {
        self.reader = reader
        self.listener = listener
    }

    public var isRunning: Bool { state == .speaking || state == .waitingForUser }

    /// Loads or reloads the script and re-casts voices (call after cast edits).
    public func load(_ document: ScriptDocument) async {
        self.document = document
        lines = document.orderedLines.filter { $0.kind == .dialogue }
        await reader.prepare(for: document)
    }

    /// Starts at `lineID`, or at the next dialogue line after it when it
    /// points at a heading or action line.
    public func start(at lineID: UUID? = nil) {
        stop()
        guard let document else { return }
        if let lineID, let target = document.orderedLines.first(where: { $0.lineID == lineID }) {
            index = lines.firstIndex { $0.index >= target.index } ?? lines.count
        } else {
            index = 0
        }
        task = Task { [weak self] in
            await self?.prepareListener()
            await self?.playFromCurrentLine()
        }
    }

    /// Moves to the next line, cutting off speech or listening in progress.
    public func advance() {
        guard isRunning else { return }
        cancelPlayback()
        index += 1
        task = Task { [weak self] in await self?.playFromCurrentLine() }
    }

    public func stop() {
        cancelPlayback()
        listener?.shutdown()
        state = .idle
        currentLineID = nil
    }

    private func cancelPlayback() {
        finishLine()
        task?.cancel()
        task = nil
        reader.stop()
        listener?.endLine()
        isListening = false
        spokenRange = nil
    }

    private func prepareListener() async {
        guard autoAdvance, let listener, let document, lines.contains(where: document.isUserLine) else { return }
        do {
            try await listener.prepare()
            listenerError = nil
        } catch {
            listenerError = error.localizedDescription
        }
    }

    private func playFromCurrentLine() async {
        while index < lines.count, !Task.isCancelled {
            let line = lines[index]
            currentLineID = line.lineID
            spokenRange = nil
            heardText = ""
            clock.begin(line, at: Self.now)
            if let document { reader.prefetch(from: lines[index...], in: document) }
            if document?.isUserLine(line) == true {
                state = .waitingForUser
                // Without auto-advance, wait here for advance().
                guard await listen(to: line) else { return }
            } else {
                state = .speaking
                for await event in reader.speak(line) {
                    if case .willSpeak(let range) = event { spokenRange = range }
                }
            }
            guard !Task.isCancelled else { return }
            finishLine()
            index += 1
        }
        guard !Task.isCancelled else { return }
        state = .finished
        currentLineID = nil
        spokenRange = nil
        listener?.shutdown()
    }

    /// Follows the actor through one line; true once they've finished it.
    private func listen(to line: ScriptLine) async -> Bool {
        guard autoAdvance, listenerError == nil, let listener else { return false }
        let stream: AsyncStream<HeardEvent>
        do {
            stream = try listener.listen(languageCode: line.languageCode, contextualStrings: Self.hints(for: line))
        } catch {
            listenerError = error.localizedDescription
            return false
        }
        isListening = true
        var detector = LineCompletionDetector(line: line.text, timing: timing)
        var isFinished = false
        for await event in stream {
            switch event {
            case .transcript(let text, let time):
                heardText = text
                clock.heardWords(at: time)
            case .audio(true, let time):
                clock.heardVoice(at: time)
            default:
                break
            }
            if case .failed(let message) = event {
                listenerError = message
                break
            }
            if detector.consume(event) == .finished {
                isFinished = true
                break
            }
            spokenRange = detector.matchedRange
        }
        // A cancelled task leaves clean-up to cancelPlayback(), which may
        // already have started listening for the next line.
        guard !Task.isCancelled else { return false }
        listener.endLine()
        isListening = false
        // If the stream ended some other way, wait for Space.
        return isFinished
    }

    private func finishLine() {
        if let timing = clock.finish(at: Self.now) { onLineFinished?(timing) }
    }

    private static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    /// Unusual words from the line (names, jargon) help the recogniser.
    private static func hints(for line: ScriptLine) -> [String] {
        let words = line.text.split(whereSeparator: { !$0.isLetter && $0 != "'" && $0 != "’" }).map(String.init)
        return Array(Set(words.filter { $0.count > 3 })).sorted().prefix(20).map(\.self)
    }
}
