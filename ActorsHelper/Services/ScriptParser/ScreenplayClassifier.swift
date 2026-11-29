import Foundation

/// Classifies raw text lines (from PDF, DOCX or plain text) into screenplay
/// elements, using indentation when the source provides it and text
/// heuristics otherwise.
public struct ScreenplayClassifier: Sendable {
    public init() {}

    public func classify(_ lines: [RawTextLine]) -> [ScriptElement] {
        let layout = LayoutModel(lines: lines)
        var elements: [ScriptElement] = []
        var inDialogue = false

        for (offset, line) in lines.enumerated() {
            let text = line.text.trimmingCharacters(in: .whitespaces)
            if text.isEmpty {
                // Speech carries on across a page break (and a cue at the
                // foot of a page keeps its speech on the next); action
                // paragraphs don't run across pages in screenplay format.
                if line.isPageBreak {
                    if case .action = elements.last { elements.append(.paragraphBreak) }
                    continue
                }
                if case .character = elements.last { continue }
                if let last = elements.last, last != .paragraphBreak { elements.append(.paragraphBreak) }
                inDialogue = false
                continue
            }
            if ScreenplayHeuristics.isNoise(text) { continue }

            let zone = layout.zone(for: line)
            if zone != .dialogue, ScreenplayHeuristics.isSceneHeading(text) {
                elements.append(.sceneHeading(ScreenplayHeuristics.strippingSceneNumbers(text)))
                inDialogue = false
            } else if zone != .dialogue, ScreenplayHeuristics.isTransition(text) {
                elements.append(.transition(text))
                inDialogue = false
            } else if isCue(text, zone: zone, previous: elements.last, next: nextText(in: lines, after: offset)) {
                elements.append(.character(ScreenplayHeuristics.normalizedCharacterName(text)))
                inDialogue = true
            } else if zone == .left || zone == .unknown, let pair = ScreenplayHeuristics.colonDialogue(text) {
                elements.append(.character(pair.name))
                elements.append(.dialogue(pair.speech))
                inDialogue = false
            } else if inDialogue, zone != .left, text.hasPrefix("(") || isOpenParenthetical(elements.last) {
                elements.append(.parenthetical(text))
            } else if inDialogue, zone != .left {
                elements.append(.dialogue(text))
            } else {
                elements.append(.action(text))
                inDialogue = false
            }
        }
        return elements
    }

    private func isCue(_ text: String, zone: LayoutModel.Zone, previous: ScriptElement?, next: String?) -> Bool {
        switch zone {
        case .left, .dialogue:
            return false
        case .cue:
            return ScreenplayHeuristics.looksLikeCue(text, requireUppercase: false)
        case .unknown:
            // Without layout, a cue starts a block (it never continues an
            // action paragraph) and is followed by speech, not by a heading
            // or another all-caps line such as shouted action.
            if case .action = previous { return false }
            if case .character = previous { return false }
            guard ScreenplayHeuristics.looksLikeCue(text, requireUppercase: true), let next else { return false }
            return !ScreenplayHeuristics.isSceneHeading(next)
                && !ScreenplayHeuristics.isTransition(next)
                && !ScreenplayHeuristics.looksLikeCue(next, requireUppercase: true)
        }
    }

    private func isOpenParenthetical(_ element: ScriptElement?) -> Bool {
        if case .parenthetical(let text) = element { return !text.hasSuffix(")") }
        return false
    }

    private func nextText(in lines: [RawTextLine], after offset: Int) -> String? {
        lines[(offset + 1)...].first { !$0.isBlank }?.text.trimmingCharacters(in: .whitespaces)
    }
}
