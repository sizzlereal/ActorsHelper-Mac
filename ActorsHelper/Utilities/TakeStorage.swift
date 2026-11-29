import Foundation

/// Where takes live: ~/Movies/Actor’s Helper/<Script title>/. Kept outside
/// the document so self-tapes are easy to find, trim and upload.
public enum TakeStorage {
    public static var root: URL {
        let movies = FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return movies.appending(path: "Actor’s Helper", directoryHint: .isDirectory)
    }

    /// A new, unused movie file URL for take `number`, creating its folder.
    public static func newMovieURL(title: String, take number: Int, in root: URL = root) throws -> URL {
        let name = folderName(for: title)
        let folder = root.appending(path: name, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var url = folder.appending(path: "\(name) – Take \(number).mov")
        var suffix = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appending(path: "\(name) – Take \(number) (\(suffix)).mov")
            suffix += 1
        }
        return url
    }

    /// Stored in `RecordingTake`; relative so the library can move.
    public static func relativePath(of url: URL, in root: URL = root) -> String {
        let base = root.standardizedFileURL.path + "/"
        let path = url.standardizedFileURL.path
        return path.hasPrefix(base) ? String(path.dropFirst(base.count)) : path
    }

    public static func url(forRelativePath path: String, in root: URL = root) -> URL {
        path.hasPrefix("/") ? URL(fileURLWithPath: path) : root.appending(path: path)
    }

    static func folderName(for title: String) -> String {
        let cleaned = title
            .components(separatedBy: CharacterSet(charactersIn: "/:\\").union(.controlCharacters))
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
        return cleaned.isEmpty ? "Untitled" : String(cleaned.prefix(80))
    }
}
