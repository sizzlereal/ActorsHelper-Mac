import Foundation

/// Groups screenplay elements into transcript lines: a cue plus its
/// dialogue and parentheticals becomes one spoken `ParsedLine`, and
/// consecutive action lines become one paragraph.
public struct ScriptAssembler: Sendable {
    public init() {}

    public func assemble(_ elements: [ScriptElement]) -> [ParsedLine] {
        var builder = Builder()
        for element in elements { builder.consume(element) }
        builder.flush()
        return builder.lines
    }
}

private struct Builder {
    var lines: [ParsedLine] = []
    var sceneIndex = 0
    var speaker: String?
    var speech: [String] = []
    var parentheticals: [String] = []
    var action: [String] = []

    mutating func consume(_ element: ScriptElement) {
        switch element {
        case .sceneHeading(let text):
            flush()
            // "SCENE 1. THRESHOLD" followed directly by "INT. TRAIN. MORNING."
            // is one scene, not two.
            if let last = lines.last, last.kind == .sceneHeading, last.sceneIndex == sceneIndex {
                lines[lines.count - 1].text += " — " + text
            } else {
                sceneIndex += 1
                append(.sceneHeading, text: text)
            }
        case .transition(let text):
            flush()
            append(.transition, text: text)
        case .action(let text):
            flushSpeech()
            action.append(text)
        case .paragraphBreak:
            flush()
        case .character(let name):
            flush()
            speaker = name
        case .parenthetical(let text):
            if speaker == nil {
                action.append(text)
            } else if let last = parentheticals.last, !last.hasSuffix(")") {
                parentheticals[parentheticals.count - 1] = last + " " + text
            } else {
                parentheticals.append(text)
            }
        case .dialogue(let text):
            if speaker == nil { action.append(text) } else { speech.append(text) }
        }
    }

    mutating func flush() {
        flushSpeech()
        flushAction()
    }

    private mutating func flushSpeech() {
        defer {
            speaker = nil
            speech = []
            parentheticals = []
        }
        guard let speaker, !speech.isEmpty else { return }
        let parenthetical = parentheticals.isEmpty ? nil : parentheticals.joined(separator: " ")
        append(.dialogue, text: joined(speech), characterName: speaker, parenthetical: parenthetical)
    }

    private mutating func flushAction() {
        guard !action.isEmpty else { return }
        append(.action, text: joined(action))
        action = []
    }

    private mutating func append(
        _ kind: LineKind,
        text: String,
        characterName: String? = nil,
        parenthetical: String? = nil
    ) {
        lines.append(ParsedLine(
            kind: kind,
            characterName: characterName,
            text: text,
            parenthetical: parenthetical,
            sceneIndex: sceneIndex
        ))
    }

    private func joined(_ parts: [String]) -> String {
        parts.joined(separator: " ").split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
