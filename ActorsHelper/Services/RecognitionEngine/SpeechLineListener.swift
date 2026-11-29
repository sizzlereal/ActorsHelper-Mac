import AVFoundation
import Foundation
import Speech

/// Transcribes the actor's lines with `SFSpeechRecognizer` (on-device where
/// the language allows). The microphone runs for the whole rehearsal; each
/// line gets its own recognition request so transcripts never bleed
/// between lines.
@MainActor
public final class SpeechLineListener: LineListening {
    private let engine = AVAudioEngine()
    private let feed = AudioFeed()
    private var task: SFSpeechRecognitionTask?
    private var recognizers: [String: SFSpeechRecognizer] = [:]
    private var isRunning = false

    public init() {}

    /// Microphone loudness in dBFS, updated ten times a second.
    public var inputLevel: Float { feed.level }

    public func prepare() async throws {
        guard !isRunning else { return }
        guard await Self.requestPermissions() else { throw ListenerError.notAuthorized }
        try startEngine()
    }

    /// Switches to the microphone now chosen in `Microphones`, keeping the
    /// current line's recognition going.
    public func microphoneChanged() {
        guard isRunning else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        isRunning = false
        try? startEngine()
    }

    private func startEngine() throws {
        let input = engine.inputNode
        if let uid = Microphones.selectedID, let device = Microphones.audioDeviceID(forUID: uid) {
            // Falls back to the default input if the device refuses.
            try? input.auAudioUnit.setDeviceID(device)
        }
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw ListenerError.noMicrophone }
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.tapBlock(feeding: feed))
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw ListenerError.audio(error.localizedDescription)
        }
        isRunning = true
    }

    public func listen(languageCode: String?, contextualStrings: [String]) throws -> AsyncStream<HeardEvent> {
        endLine()
        guard isRunning else { throw ListenerError.notPrepared }
        guard let recognizer = recognizer(for: languageCode), recognizer.isAvailable else {
            throw ListenerError.unsupportedLanguage(languageCode ?? Locale.current.identifier)
        }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        // Not forced on-device: if the on-device model isn't downloaded the
        // request fails outright. The system still uses it when it can.
        request.requiresOnDeviceRecognition = false
        request.contextualStrings = contextualStrings
        request.taskHint = .dictation

        let (stream, continuation) = AsyncStream.makeStream(of: HeardEvent.self, bufferingPolicy: .bufferingNewest(100))
        let session = feed.begin(request: request, continuation: continuation)
        task = recognizer.recognitionTask(with: request, resultHandler: Self.resultHandler(feed: feed, session: session))
        return stream
    }

    public func endLine() {
        task?.cancel()
        task = nil
        feed.end()
    }

    public func shutdown() {
        endLine()
        guard isRunning else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        isRunning = false
    }

    /// A recogniser for the line's language, preferring the user's region
    /// ("en" → en-GB for a UK user).
    private func recognizer(for languageCode: String?) -> SFSpeechRecognizer? {
        let code = languageCode ?? Locale.current.identifier
        if let cached = recognizers[code] { return cached }
        let language = Locale(identifier: code).language.languageCode?.identifier ?? code
        let candidates = SFSpeechRecognizer.supportedLocales()
            .filter { $0.language.languageCode?.identifier == language }
            .sorted { $0.identifier < $1.identifier }
        let locale = candidates.first { $0.region == Locale.current.region }
            ?? candidates.first { $0.identifier.replacingOccurrences(of: "_", with: "-") == code }
            ?? candidates.first
        let recognizer = locale.flatMap(SFSpeechRecognizer.init(locale:))
        recognizers[code] = recognizer
        return recognizer
    }

    // MARK: Callbacks that run off the main actor

    private nonisolated static func requestPermissions() async -> Bool {
        let speech = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
        guard speech else { return false }
        return await AVCaptureDevice.requestAccess(for: .audio)
    }

    private nonisolated static func tapBlock(feeding feed: AudioFeed) -> AVAudioNodeTapBlock {
        { buffer, _ in feed.receive(buffer) }
    }

    private nonisolated static func resultHandler(
        feed: AudioFeed,
        session: Int
    ) -> @Sendable (SFSpeechRecognitionResult?, (any Error)?) -> Void {
        { result, error in
            let time = ProcessInfo.processInfo.systemUptime
            if let result {
                feed.emit(.transcript(result.bestTranscription.formattedString, at: time), session: session)
            } else if let error {
                // Errors after endLine() go nowhere: the session has moved on.
                feed.emit(.failed(describe(error)), session: session)
            }
        }
    }

    /// Plain-language reasons for the recogniser errors people actually hit.
    nonisolated static func describe(_ error: any Error) -> String {
        let error = error as NSError
        switch (error.domain, error.code) {
        case ("kAFAssistantErrorDomain", 1101), ("kAFAssistantErrorDomain", 1700):
            return "Speech recognition is off. Turn on Dictation in System Settings › Keyboard, or press Space after each line."
        case ("kAFAssistantErrorDomain", 1110):
            return "No speech was detected. Check the microphone in System Settings › Sound › Input."
        default:
            return "Speech recognition failed (\(error.domain) \(error.code)): \(error.localizedDescription) Press Space after each line."
        }
    }
}

