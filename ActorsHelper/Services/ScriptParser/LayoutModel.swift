import Foundation

/// Learns where dialogue and character cues sit on the page and maps each
/// line to a zone. Columns are learnt from the script itself (all-caps
/// lines followed by a less-indented block), so non-standard layouts such
/// as audition sides with no action lines still work. Falls back to
/// screenplay-standard offsets from the action margin.
struct LayoutModel {
    enum Zone { case left, dialogue, cue, unknown }

    /// Lines indented at least this far are dialogue or parentheticals.
    let dialogueThreshold: Double?
    /// Lines indented at least this far are cues or transitions.
    let cueThreshold: Double?

    /// Set when dialogue is centred on the page rather than indented
    /// (each line's indent then varies with its length).
    let dialogueCenter: Double?
    private let actionMargin: Double?

    var hasLayout: Bool { dialogueThreshold != nil }

    init(lines: [RawTextLine]) {
        let content = lines.filter { !$0.isBlank && $0.indent != nil }
        actionMargin = Self.actionMargin(content)
        dialogueCenter = Self.centeredDialogue(content)
        if let columns = Self.columnsFromCues(content) {
            dialogueThreshold = columns.dialogue - 20
            cueThreshold = columns.cue - 8
        } else if let margin = actionMargin {
            // Screenplay convention: dialogue ~1" and cues ~2.2" right of action.
            dialogueThreshold = margin + 40
            cueThreshold = margin + 130
        } else {
            dialogueThreshold = nil
            cueThreshold = nil
        }
    }

    func zone(for line: RawTextLine) -> Zone {
        if line.isCentered { return .cue }
        if let dialogueCenter, let margin = actionMargin, let center = line.center, let indent = line.indent,
           abs(center - dialogueCenter) <= 8, indent > margin + 1.5 {
            let text = Self.trimmed(line)
            return ScreenplayHeuristics.looksLikeCue(text, requireUppercase: true) ? .cue : .dialogue
        }
        guard let dialogueThreshold, let cueThreshold, let indent = line.indent else { return .unknown }
        if indent >= cueThreshold { return .cue }
        if indent >= dialogueThreshold { return .dialogue }
        return .left
    }

    /// Dialogue column = most common indent right after a cue-like line;
    /// cue column = leftmost such cue (cues may be centred, so they vary).
    private static func columnsFromCues(_ lines: [RawTextLine]) -> (dialogue: Double, cue: Double)? {
        var pairs: [(cue: Double, dialogue: Double)] = []
        for (offset, line) in lines.enumerated() {
            guard let cueIndent = line.indent,
                  ScreenplayHeuristics.looksLikeCue(trimmed(line), requireUppercase: true) else { continue }
            var next = offset + 1
            while next < lines.count, trimmed(lines[next]).hasPrefix("(") { next += 1 }
            guard next < lines.count, let speechIndent = lines[next].indent,
                  cueIndent - speechIndent >= 30 else { continue }
            pairs.append((cueIndent, speechIndent))
        }
        guard pairs.count >= 2, let dialogue = mostCommon(pairs.map(\.dialogue)) else { return nil }
        let cues = pairs.map(\.cue).filter { $0 >= dialogue + 30 }
        guard cues.count >= 2, let cue = cues.min() else { return nil }
        return (dialogue, cue)
    }

    /// The common centre of cues and the speech after them, when speech
    /// lines start at varying indents but share that centre.
    private static func centeredDialogue(_ lines: [RawTextLine]) -> Double? {
        var centers: [Double] = []
        var indents: [Double] = []
        for (offset, line) in lines.enumerated().dropLast() {
            guard ScreenplayHeuristics.looksLikeCue(trimmed(line), requireUppercase: true),
                  let cueCenter = line.center, let speech = lines[offset + 1].center,
                  let speechIndent = lines[offset + 1].indent, abs(cueCenter - speech) <= 8 else { continue }
            centers.append(speech)
            indents.append(speechIndent)
        }
        guard centers.count >= 3, let low = indents.min(), let high = indents.max(), high - low >= 30 else { return nil }
        return centers.sorted()[centers.count / 2]
    }

    /// Lowest indent that recurs, skipping stray scene numbers in the margin.
    private static func actionMargin(_ lines: [RawTextLine]) -> Double? {
        let indents = lines.compactMap(\.indent)
        guard indents.count >= 4, let low = indents.min(), let high = indents.max(), high - low >= 40 else {
            return nil
        }
        let counts = bucketCounts(indents)
        let threshold = max(2, indents.count / 20)
        return counts.filter { $0.value >= threshold }.keys.min().map { Double($0) * 4 }
    }

    private static func mostCommon(_ values: [Double]) -> Double? {
        bucketCounts(values).max { ($0.value, -$0.key) < ($1.value, -$1.key) }.map { Double($0.key) * 4 }
    }

    private static func bucketCounts(_ values: [Double]) -> [Int: Int] {
        values.reduce(into: [:]) { $0[Int(($1 / 4).rounded()), default: 0] += 1 }
    }

    private static func trimmed(_ line: RawTextLine) -> String {
        line.text.trimmingCharacters(in: .whitespaces)
    }
}
