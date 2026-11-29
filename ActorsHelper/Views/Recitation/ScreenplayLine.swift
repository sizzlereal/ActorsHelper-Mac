import SwiftUI

/// Page geometry of a standard US screenplay, in Courier characters
/// (10 per inch): 1.5" left margin, 1" right margin, 6" of text.
struct ScreenplayPage {
    static let leftMargin = 15.0
    static let textWidth = 60.0
    static let rightMargin = 10.0
    static let totalWidth = leftMargin + textWidth + rightMargin
    /// Courier advances exactly 0.6 em per character.
    static let charsPerPoint = 0.6

    /// Point size: the reader's chosen size, shrunk so the page fits.
    let fontSize: Double

    init(preferredSize: Double, availableWidth: Double) {
        let fitting = (availableWidth - 24) / (Self.totalWidth * Self.charsPerPoint)
        fontSize = max(min(preferredSize, fitting), 8)
    }

    var charWidth: Double { fontSize * Self.charsPerPoint }
    var width: Double { Self.totalWidth * charWidth }
    func columns(_ count: Double) -> Double { count * charWidth }
}

/// One element laid out as it appears in the printed script.
struct ScreenplayLine: View {
    let line: ScriptLine
    let isUserLine: Bool
    let highlighted: AttributedString
    let page: ScreenplayPage

    var body: some View {
        element
            .font(ScreenplayFont.font(size: page.fontSize))
            .lineSpacing(0)
            .padding(.top, page.fontSize)
            .frame(width: page.columns(ScreenplayPage.textWidth), alignment: .leading)
            .padding(.leading, page.columns(ScreenplayPage.leftMargin))
            .padding(.trailing, page.columns(ScreenplayPage.rightMargin))
    }

    @ViewBuilder private var element: some View {
        switch line.kind {
        case .sceneHeading:
            Text(line.text.uppercased())
                .font(ScreenplayFont.font(size: page.fontSize, bold: true))
        case .action:
            Text(line.text)
        case .transition:
            Text(line.text.uppercased())
                .frame(maxWidth: .infinity, alignment: .trailing)
        case .dialogue:
            VStack(alignment: .leading, spacing: 0) {
                Text((line.characterName ?? "").uppercased())
                    .fontWeight(isUserLine ? .bold : .regular)
                    .foregroundStyle(isUserLine ? Color.accentColor : .primary)
                    .padding(.leading, page.columns(22))
                if let parenthetical = line.parenthetical {
                    Text(parenthetical)
                        .frame(width: page.columns(25), alignment: .leading)
                        .padding(.leading, page.columns(16))
                }
                Text(highlighted)
                    .frame(width: page.columns(35), alignment: .leading)
                    .padding(.leading, page.columns(10))
            }
        }
    }
}
