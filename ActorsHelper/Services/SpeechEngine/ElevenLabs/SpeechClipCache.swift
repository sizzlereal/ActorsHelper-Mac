import CryptoKit
import Foundation

/// Generated lines saved on disk, so each line costs ElevenLabs characters
/// only once and plays instantly on every later rehearsal. Concurrent
/// requests for the same line share one download. Kept in Application
/// Support, not Caches: macOS empties Caches when space runs low, and
/// regenerating would use the user's characters again.
actor SpeechClipCache {
    static let defaultDirectory = URL.applicationSupportDirectory.appending(path: "ElevenLabs Voice Lines", directoryHint: .isDirectory)
    private static let legacyDirectory = URL.cachesDirectory.appending(path: "ElevenLabs", directoryHint: .isDirectory)

    private let directory: URL
    private var inFlight: [String: Task<SpeechClip, any Error>] = [:]

    init(directory: URL = SpeechClipCache.defaultDirectory) {
        self.directory = directory
        if directory == Self.defaultDirectory { Self.moveLegacyLines() }
    }

    /// Lines saved by earlier versions in Caches move to the new place.
    private static func moveLegacyLines() {
        let files = FileManager.default
        guard files.fileExists(atPath: legacyDirectory.path), !files.fileExists(atPath: defaultDirectory.path) else { return }
        try? files.createDirectory(at: defaultDirectory.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? files.moveItem(at: legacyDirectory, to: defaultDirectory)
    }

    func clip(text: String, voiceID: String, client: ElevenLabsClient) async throws -> SpeechClip {
        let key = Self.key(text: text, voiceID: voiceID)
        if let task = inFlight[key] { return try await task.value }
        let file = directory.appending(path: key + ".json")
        if let data = try? Data(contentsOf: file), let clip = try? JSONDecoder().decode(SpeechClip.self, from: data) {
            return clip
        }
        let task = Task { try await client.speech(text, voiceID: voiceID) }
        inFlight[key] = task
        defer { inFlight[key] = nil }
        let clip = try await task.value
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? JSONEncoder().encode(clip).write(to: file, options: .atomic)
        return clip
    }

    func isCached(text: String, voiceID: String) -> Bool {
        FileManager.default.fileExists(atPath: directory.appending(path: Self.key(text: text, voiceID: voiceID) + ".json").path)
    }

    /// Number of saved lines and the bytes they use.
    func usage() -> (lines: Int, bytes: Int) {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        let clips = files.filter { $0.pathExtension == "json" }
        return (clips.count, clips.reduce(0) { $0 + ((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) })
    }

    func clear() {
        try? FileManager.default.removeItem(at: directory)
    }

    private static func key(text: String, voiceID: String) -> String {
        let digest = SHA256.hash(data: Data("\(ElevenLabsClient.model)|\(voiceID)|\(text)".utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
