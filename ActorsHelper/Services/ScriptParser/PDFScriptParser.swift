import Foundation
import PDFKit

/// Extracts text lines with their x-position and vertical spacing from a
/// PDF, so the classifier can use standard screenplay indentation.
public struct PDFScriptParser: ScriptSourceParser {
    public var classifier: ScreenplayClassifier

    public init(classifier: ScreenplayClassifier = ScreenplayClassifier()) {
        self.classifier = classifier
    }

    public func elements(from data: Data) throws -> [ScriptElement] {
        guard let document = PDFDocument(data: data) else {
            throw ScriptParserError.unreadableFile("The PDF could not be opened.")
        }
        var lines: [RawTextLine] = []
        for pageIndex in 0..<document.pageCount {
            guard let page = document.page(at: pageIndex) else { continue }
            let pageLines = Self.lines(on: page)
            if pageIndex == 0, Self.isTitlePage(pageLines) { continue }
            lines += pageLines
            lines.append(.pageBreak)
        }
        guard lines.contains(where: { !$0.isBlank }) else { throw ScriptParserError.noTextLayer }
        return classifier.classify(lines)
    }

    static func lines(on page: PDFPage) -> [RawTextLine] {
        let mediaBox = page.bounds(for: .mediaBox)
        let selection = page.selection(for: mediaBox) ?? PDFSelection(document: page.document ?? PDFDocument())
        var rows: [(text: String, frame: CGRect)] = selection.selectionsByLine().compactMap { line in
            guard let text = line.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty else { return nil }
            return (text, line.bounds(for: page))
        }
        // A scanned page has no text layer: read the image instead.
        if rows.isEmpty { rows = PDFTextRecognizer.rows(on: page) }

        // Layout rules are in points on a Letter/A4-width page; scans and
        // phone captures come in other sizes, so scale those to fit.
        let scale = (550...650).contains(mediaBox.width) ? 1 : 612 / mediaBox.width
        let transform = CGAffineTransform(scaleX: scale, y: scale)
        let pageBounds = mediaBox.applying(transform)
        rows = rows.map { ($0.text, $0.frame.applying(transform)) }

        // Page numbers, copyright notices and revision headers sit in the
        // top and bottom 0.6"; script text (even on tight-margin sides) doesn't.
        let body = pageBounds.insetBy(dx: 0, dy: 43)
        rows = rows.filter { (body.minY...body.maxY).contains($0.frame.midY) }

        // PDFs have no blank lines; infer paragraph breaks from gaps larger
        // than the typical line spacing.
        let gaps = zip(rows, rows.dropFirst()).map { $0.frame.minY - $1.frame.minY }.filter { $0 > 0 }
        let lineSpacing = median(gaps) ?? 12

        var result: [RawTextLine] = []
        for (index, row) in rows.enumerated() {
            if index > 0, rows[index - 1].frame.minY - row.frame.minY > lineSpacing * 1.5 {
                result.append(.blank)
            }
            result.append(RawTextLine(
                row.text,
                indent: Double(row.frame.minX - pageBounds.minX),
                width: Double(row.frame.width)
            ))
        }
        return result
    }

    /// A cover page: a few lines including a "by" / "Written by" credit
    /// and no scene heading. Its title would otherwise read as a cue.
    static func isTitlePage(_ lines: [RawTextLine]) -> Bool {
        let texts = lines.map { $0.text.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard texts.count <= 15, !texts.contains(where: ScreenplayHeuristics.isSceneHeading) else { return false }
        return texts.contains { text in
            let lower = text.lowercased()
            return lower == "by" || lower.hasPrefix("written by") || lower.hasPrefix("by ")
        }
    }

    private static func median(_ values: [CGFloat]) -> CGFloat? {
        guard !values.isEmpty else { return nil }
        return values.sorted()[values.count / 2]
    }
}
