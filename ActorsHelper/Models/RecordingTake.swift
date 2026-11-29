import Foundation
import SwiftData

/// When a line was delivered during a take. Drives SRT export now and
/// automatic take editing later.
public struct LineTimecode: Codable, Sendable, Hashable {
    public var lineID: UUID
    public var characterName: String?
    public var text: String
    /// Seconds from the start of the recording.
    public var start: TimeInterval
    public var end: TimeInterval

    public init(lineID: UUID, characterName: String?, text: String, start: TimeInterval, end: TimeInterval) {
        self.lineID = lineID
        self.characterName = characterName
        self.text = text
        self.start = start
        self.end = end
    }
}

/// A self-tape recording stored in the document's package.
@Model
public final class RecordingTake {
    public var takeID: UUID
    public var number: Int
    public var createdAt: Date
    /// Path relative to `TakeStorage.root` (~/Movies/Actor’s Helper).
    public var videoFileName: String
    public var subtitleFileName: String?
    public var duration: TimeInterval
    public var lineTimecodes: [LineTimecode]
    public var notes: String
    public var document: ScriptDocument?

    public init(
        takeID: UUID = UUID(),
        number: Int,
        createdAt: Date = .now,
        videoFileName: String,
        subtitleFileName: String? = nil,
        duration: TimeInterval = 0,
        lineTimecodes: [LineTimecode] = [],
        notes: String = ""
    ) {
        self.takeID = takeID
        self.number = number
        self.createdAt = createdAt
        self.videoFileName = videoFileName
        self.subtitleFileName = subtitleFileName
        self.duration = duration
        self.lineTimecodes = lineTimecodes
        self.notes = notes
    }
}
