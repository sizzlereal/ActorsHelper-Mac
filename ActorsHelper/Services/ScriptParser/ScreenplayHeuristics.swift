import Foundation

/// Text-only rules for recognising screenplay elements, shared by every
/// layout-based parser so PDF, DOCX and plain text behave the same way.
enum ScreenplayHeuristics {
    private static let headingPrefixes = [
        "INT.", "EXT.", "INT ", "EXT ", "INT/", "EXT/", "I/E", "EST.", "INTERIOR ", "EXTERIOR ",
    ]
    private static let fixedTransitions: Set<String> = [
        "FADE IN:", "FADE OUT.", "FADE OUT:", "FADE TO BLACK.", "CUT TO BLACK.", "THE END", "THE END.",
    ]
    private static let noiseLines: Set<String> = [
        "(MORE)", "(CONTINUED)", "CONTINUED:", "CONTINUED", "(CONT'D)", "(CONT’D)",
    ]
    private static let cueSymbols = CharacterSet(charactersIn: " .'’-#&")

    // MARK: Headings and transitions

    static func isSceneHeading(_ text: String) -> Bool {
        let body = strippingSceneNumbers(text)
        if headingPrefixes.contains(where: { body.hasPrefix($0) }) { return true }
        // Non-standard "SCENE 3B. THAT DAY" headings.
        let words = body.split(separator: " ")
        return words.count >= 2 && words[0] == "SCENE" && words[1].first?.isNumber == true
    }

    /// Removes production scene numbers: "12A INT. HOUSE - DAY 12A" → "INT. HOUSE - DAY".
    static func strippingSceneNumbers(_ text: String) -> String {
        var words = text.split(whereSeparator: \.isWhitespace)
        if let first = words.first, isSceneNumber(first) { words.removeFirst() }
        if words.count > 1, let last = words.last, isSceneNumber(last) { words.removeLast() }
        return words.joined(separator: " ")
    }

    private static func isSceneNumber(_ word: Substring) -> Bool {
        guard let first = word.first, first.isNumber, word.count <= 5 else { return false }
        return word.allSatisfy { $0.isNumber || $0.isUppercase || $0 == "." }
    }

    static func isTransition(_ text: String) -> Bool {
        guard text == text.uppercased(), text.contains(where: \.isLetter) else { return false }
        return fixedTransitions.contains(text) || text.hasSuffix(" TO:")
    }

    /// Page furniture: page numbers, (MORE), CONTINUED markers.
    static func isNoise(_ text: String) -> Bool {
        if noiseLines.contains(text.uppercased()) { return true }
        let core = text.trimmingCharacters(in: CharacterSet(charactersIn: "-. "))
        guard let first = core.first, first.isNumber, core.count <= 4 else { return false }
        return core.allSatisfy { $0.isNumber || $0.isUppercase }
    }

    // MARK: Character cues

    /// The cue with extensions removed: "MARY (V.O.) (CONT'D)" → "MARY".
    static func cueName(_ text: String) -> String {
        var name = text.replacingOccurrences(of: "^", with: "").trimmingCharacters(in: .whitespaces)
        while name.hasSuffix(")"), let open = name.lastIndex(of: "(") {
            name = name[..<open].trimmingCharacters(in: .whitespaces)
        }
        // Typos such as "CAROLINE)" leave an unmatched bracket behind.
        name = name.trimmingCharacters(in: CharacterSet(charactersIn: "()[] "))
        return name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    static func normalizedCharacterName(_ text: String) -> String {
        cueName(text).uppercased()
    }

    /// Whether `text` reads like a cue such as "MARY (V.O.)". Caseless
    /// scripts (e.g. Chinese) only pass when `requireUppercase` is false,
    /// which callers use when layout already places the line in cue position.
    static func looksLikeCue(_ text: String, requireUppercase: Bool) -> Bool {
        let name = cueName(text)
        guard !name.isEmpty, name.count <= 35,
              !name.hasSuffix("."), !name.hasSuffix(":"),
              name.split(separator: " ").count <= 4 else { return false }
        let scalars = name.unicodeScalars
        guard scalars.contains(where: CharacterSet.letters.contains),
              !scalars.contains(where: CharacterSet.lowercaseLetters.contains) else { return false }
        let allowed = scalars.allSatisfy {
            CharacterSet.letters.contains($0) || CharacterSet.decimalDigits.contains($0) || cueSymbols.contains($0)
        }
        guard allowed else { return false }
        return !requireUppercase || scalars.contains(where: CharacterSet.uppercaseLetters.contains)
    }

    /// Stage-play / sides format: "MARY: You're late."
    static func colonDialogue(_ text: String) -> (name: String, speech: String)? {
        guard let colon = text.firstIndex(of: ":") else { return nil }
        let name = String(text[..<colon])
        let speech = text[text.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        // All-caps text after the colon is a caption ("CALLING: CARL."), not speech.
        guard !speech.isEmpty, name.count <= 30, speech.contains(where: \.isLowercase),
              looksLikeCue(name, requireUppercase: true) else { return nil }
        return (normalizedCharacterName(name), speech)
    }
}
