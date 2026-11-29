import Foundation

/// Writes take timecodes as SubRip (.srt) subtitles.
public enum SRTExporter {
    public static func srt(for timecodes: [LineTimecode]) -> String {
        timecodes
            .filter { $0.end > $0.start }
            .sorted { $0.start < $1.start }
            .enumerated()
            .map { index, line in
                "\(index + 1)\n\(timestamp(line.start)) --> \(timestamp(line.end))\n\(line.text)\n"
            }
            .joined(separator: "\n")
    }

    /// "HH:MM:SS,mmm"
    static func timestamp(_ seconds: TimeInterval) -> String {
        let milliseconds = Int((max(seconds, 0) * 1000).rounded())
        return String(
            format: "%02d:%02d:%02d,%03d",
            milliseconds / 3_600_000,
            milliseconds / 60_000 % 60,
            milliseconds / 1000 % 60,
            milliseconds % 1000
        )
    }
}
