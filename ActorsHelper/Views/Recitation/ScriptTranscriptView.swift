import SwiftUI

/// The whole script, auto-scrolling to the current line. Double-click any
/// line (or use its context menu) to start rehearsing from there.
struct ScriptTranscriptView: View {
    let document: ScriptDocument
    let controller: RecitationController
    let fontSize: Double
    let style: ScriptStyle

    var body: some View {
        let userRoles = Set(document.characters.filter(\.isUserRole).map(\.name))
        GeometryReader { geometry in
            let page = ScreenplayPage(preferredSize: fontSize, availableWidth: geometry.size.width)
            ScrollViewReader { proxy in
                List(document.orderedLines, id: \.lineID) { line in
                    LineRow(
                        line: line,
                        isCurrent: line.lineID == controller.currentLineID,
                        isUserLine: line.characterName.map(userRoles.contains) ?? false,
                        spokenRange: line.lineID == controller.currentLineID ? controller.spokenRange : nil,
                        fontSize: fontSize,
                        page: style == .screenplay ? page : nil
                    )
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) { controller.start(at: line.lineID) }
                    .contextMenu {
                        Button("Play from Here", systemImage: "play") { controller.start(at: line.lineID) }
                    }
                    .listRowSeparator(.hidden)
                    .listRowInsets(style == .screenplay ? EdgeInsets() : nil)
                    .listRowBackground(style == .screenplay ? pageBackground(page) : nil)
                }
                .listStyle(.plain)
                .scrollContentBackground(style == .screenplay ? .hidden : .automatic)
                .background(style == .screenplay ? Color(nsColor: .underPageBackgroundColor) : .clear)
                .onChange(of: controller.currentLineID) { _, lineID in
                    guard let lineID else { return }
                    withAnimation(.easeInOut(duration: 0.3)) { proxy.scrollTo(lineID, anchor: .center) }
                }
            }
        }
    }

    /// Consecutive rows join into one continuous sheet of paper.
    private func pageBackground(_ page: ScreenplayPage) -> some View {
        Color(nsColor: .textBackgroundColor)
            .frame(width: page.width)
            .frame(maxWidth: .infinity)
    }
}

private struct LineRow: View {
    let line: ScriptLine
    let isCurrent: Bool
    let isUserLine: Bool
    let spokenRange: NSRange?
    let fontSize: Double
    /// Set in screenplay style.
    let page: ScreenplayPage?

    var body: some View {
        if let page {
            ScreenplayLine(line: line, isUserLine: isUserLine, highlighted: highlighted, page: page)
                .background(isCurrent ? Color.accentColor.opacity(0.15) : .clear)
                .overlay(alignment: .leading) {
                    if isUserLine && line.kind == .dialogue {
                        Capsule().fill(Color.accentColor).frame(width: 3)
                            .padding(.leading, page.columns(ScreenplayPage.leftMargin - 3))
                            .padding(.vertical, 2)
                    }
                }
                .frame(maxWidth: .infinity)
        } else {
            readerRow
        }
    }

    private var readerRow: some View {
        content
            .padding(.vertical, 6)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isCurrent ? Color.accentColor.opacity(0.15) : .clear, in: .rect(cornerRadius: 8))
            .overlay(alignment: .leading) {
                if isUserLine {
                    Capsule().fill(Color.accentColor).frame(width: 3).padding(.vertical, 4)
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch line.kind {
        case .sceneHeading:
            Text(line.text.uppercased())
                .font(.system(size: fontSize * 0.8, weight: .bold))
                .foregroundStyle(.secondary)
                .padding(.top, 10)
        case .action:
            Text(line.text)
                .font(.system(size: fontSize * 0.85))
                .italic()
                .foregroundStyle(.secondary)
        case .transition:
            Text(line.text)
                .font(.system(size: fontSize * 0.75, weight: .medium))
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, alignment: .trailing)
        case .dialogue:
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(line.characterName ?? "")
                        .font(.system(size: fontSize * 0.75, weight: .semibold))
                        .foregroundStyle(isUserLine ? Color.accentColor : .secondary)
                    if let parenthetical = line.parenthetical {
                        Text(parenthetical)
                            .font(.system(size: fontSize * 0.75))
                            .italic()
                            .foregroundStyle(.tertiary)
                    }
                }
                Text(highlighted)
                    .font(.system(size: fontSize, weight: isCurrent ? .medium : .regular))
            }
        }
    }

    /// Co-star lines highlight the word being spoken; the actor's lines
    /// colour the part they've already said.
    private var highlighted: AttributedString {
        var text = AttributedString(line.text)
        if let spokenRange, let range = Range(spokenRange, in: line.text), let attributed = Range(range, in: text) {
            if isUserLine {
                text[attributed].foregroundColor = .accentColor
            } else {
                text[attributed].backgroundColor = .yellow.opacity(0.45)
            }
        }
        return text
    }
}
