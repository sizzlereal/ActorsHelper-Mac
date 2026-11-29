import CoreGraphics
import Foundation
import PDFKit
import Vision

/// Reads the text of a scanned PDF page (an image with no text layer) with
/// Vision's text recognition, returning lines with their position on the
/// page so the layout classifier can treat them like normal PDF text.
enum PDFTextRecognizer {
    /// Render resolution: about 216 dpi, enough for 12 pt Courier.
    private static let scale: CGFloat = 3

    static func rows(on page: PDFPage) -> [(text: String, frame: CGRect)] {
        let bounds = page.bounds(for: .mediaBox)
        guard let image = render(page, bounds: bounds) else { return [] }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        try? VNImageRequestHandler(cgImage: image).perform([request])

        let observations = (request.results ?? []).compactMap { observation -> (text: String, frame: CGRect)? in
            guard let text = observation.topCandidates(1).first?.string, !text.isEmpty else { return nil }
            // Vision's boxes are normalised with the origin at the bottom
            // left, like PDF page space.
            let box = observation.boundingBox
            let frame = CGRect(
                x: bounds.minX + box.minX * bounds.width,
                y: bounds.minY + box.minY * bounds.height,
                width: box.width * bounds.width,
                height: box.height * bounds.height
            )
            return (text, frame)
        }
        return mergedIntoLines(observations)
    }

    /// Vision may split one printed line into pieces (a scene number and
    /// its heading); pieces sharing a baseline become one row, top to bottom.
    private static func mergedIntoLines(_ pieces: [(text: String, frame: CGRect)]) -> [(text: String, frame: CGRect)] {
        var rows: [(text: String, frame: CGRect)] = []
        for piece in pieces.sorted(by: { $0.frame.midY > $1.frame.midY }) {
            if let last = rows.last, abs(last.frame.midY - piece.frame.midY) < min(last.frame.height, piece.frame.height) / 2 {
                let ordered = [last, piece].sorted { $0.frame.minX < $1.frame.minX }
                rows[rows.count - 1] = (ordered.map(\.text).joined(separator: " "), last.frame.union(piece.frame))
            } else {
                rows.append(piece)
            }
        }
        return rows
    }

    private static func render(_ page: PDFPage, bounds: CGRect) -> CGImage? {
        guard let pageRef = page.pageRef else { return nil }
        let width = Int(bounds.width * scale), height = Int(bounds.height * scale)
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else { return nil }
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -bounds.minX, y: -bounds.minY)
        context.drawPDFPage(pageRef)
        return context.makeImage()
    }
}
