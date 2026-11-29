import AppKit
import CoreText
import Foundation

/// Builds small script files in memory so tests don't depend on binary fixtures.
enum Fixtures {
    /// Action margin used by PDF and DOCX fixtures (1.5" from the page edge).
    static let actionMargin: CGFloat = 108

    static let fdx = """
    <?xml version="1.0" encoding="UTF-8" standalone="no" ?>
    <FinalDraft DocumentType="Script" Template="No" Version="5">
      <Content>
        <Paragraph Type="Scene Heading"><Text>INT. CAFÉ - NIGHT</Text></Paragraph>
        <Paragraph Type="Action"><Text>Rain streaks the window.</Text></Paragraph>
        <Paragraph Type="Character"><Text>CLAIRE (V.O.)</Text></Paragraph>
        <Paragraph Type="Parenthetical"><Text>(softly)</Text></Paragraph>
        <Paragraph Type="Dialogue"><Text>Je ne sais pas </Text><Text Style="Italic">pourquoi</Text><Text> tu es venu ici ce soir.</Text></Paragraph>
        <Paragraph Type="Character"><Text>SAM</Text></Paragraph>
        <Paragraph Type="Dialogue"><Text>I came because you asked me to, remember?</Text></Paragraph>
        <Paragraph Type="Transition"><Text>CUT TO:</Text></Paragraph>
      </Content>
      <TitlePage>
        <Content><Paragraph Type="Text"><Text>NOT A LINE</Text></Paragraph></Content>
      </TitlePage>
    </FinalDraft>
    """

    /// Rows of (text, offset in columns from the action margin); `nil` is a blank line.
    typealias Row = (text: String, column: Int)?

    static let screenplayRows: [Row] = [
        ("INT. KITCHEN - NIGHT", 0),
        nil,
        ("Mary stirs a pot. She doesn't look up", 0),
        ("when the door opens.", 0),
        nil,
        ("MARY", 22),
        ("You're late. Dinner went cold an", 10),
        ("hour ago.", 10),
        ("(beat)", 15),
        ("Again.", 10),
        nil,
        ("JOHN (CONT'D)", 22),
        ("Traffic on the bridge was terrible.", 10),
        nil,
        ("CUT TO:", 50),
    ]

    /// Audition sides like real-world samples: no action, dialogue 1" and
    /// cues 2" right of the margin, tight top margin, page furniture.
    static let sidesRows: [Row] = [
        ("TECH JOURNALIST", 20),
        ("Why so cryptic?", 10),
        nil,
        ("ROBOT", 20),
        ("I am a helpful robot.", 10),
        nil,
        ("TECH JOURNALIST", 20),
        ("That's your", 10),
        ("response?", 10),
    ]

    static func pdf(rows: [Row], topY: CGFloat = 720, pageFurniture: Bool = false) -> Data {
        let data = NSMutableData()
        var mediaBox = CGRect(x: 0, y: 0, width: 612, height: 792)
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else { return Data() }
        context.beginPDFPage(nil)
        let font = CTFontCreateWithName("Courier" as CFString, 12, nil)
        func draw(_ string: String, x: CGFloat, y: CGFloat) {
            let text = NSAttributedString(string: string, attributes: [.font: font])
            context.textPosition = CGPoint(x: x, y: y)
            CTLineDraw(CTLineCreateWithAttributedString(text), context)
        }
        if pageFurniture {
            draw("2.", x: 528, y: 756)
            draw("Copyright 2026. All rights reserved.", x: 72, y: 34)
        }
        var y = topY
        for row in rows {
            defer { y -= 12 }
            guard let row else { continue }
            draw(row.text, x: actionMargin + CGFloat(row.column) * 7.2, y: y)
        }
        context.endPDFPage()
        context.closePDF()
        return data as Data
    }

    static func docx(rows: [Row]) throws -> Data {
        let document = NSMutableAttributedString()
        let font = NSFont(name: "Courier", size: 12) ?? .systemFont(ofSize: 12)
        for row in rows {
            let style = NSMutableParagraphStyle()
            let indent = row.map { actionMargin + CGFloat($0.column) * 7.2 } ?? actionMargin
            style.firstLineHeadIndent = indent
            style.headIndent = indent
            let text = (row?.text ?? "") + "\n"
            document.append(NSAttributedString(string: text, attributes: [.font: font, .paragraphStyle: style]))
        }
        return try document.data(
            from: NSRange(location: 0, length: document.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.officeOpenXML]
        )
    }

    static func plainText(rows: [Row]) -> String {
        rows.map { row in
            guard let row else { return "" }
            return String(repeating: " ", count: row.column) + row.text
        }.joined(separator: "\n")
    }
}
