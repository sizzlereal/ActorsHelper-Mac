import SwiftUI

/// Large-type dialogue that follows the rehearsal. Double-click a line to
/// start the next take there.
struct TeleprompterView: View {
    let document: ScriptDocument
    let rehearsal: RecitationController
    @Binding var startLineID: UUID?
    @Binding var fontSize: Double
    @AppStorage(ScriptStyle.storageKey) private var style = ScriptStyle.reader

    var body: some View {
        let lines = document.orderedLines.filter { $0.kind == .dialogue }
        let userRoles = Set(document.characters.filter(\.isUserRole).map(\.name))
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: fontSize * 0.7) {
                    ForEach(lines, id: \.lineID) { line in
                        TeleprompterLine(
                            line: line,
                            isUserLine: line.characterName.map(userRoles.contains) ?? false,
                            isCurrent: line.lineID == rehearsal.currentLineID,
                            isStart: line.lineID == startLineID && !rehearsal.isRunning,
                            spokenRange: line.lineID == rehearsal.currentLineID ? rehearsal.spokenRange : nil,
                            fontSize: fontSize,
                            isCourier: style == .screenplay
                        )
                        .id(line.lineID)
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) {
                            guard !rehearsal.isRunning else { return }
                            startLineID = line.lineID == startLineID ? nil : line.lineID
                        }
                    }
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 40)
            }
            .scrollIndicators(.never)
            .onChange(of: rehearsal.currentLineID) { _, lineID in scroll(proxy, to: lineID) }
            .onChange(of: startLineID) { _, lineID in scroll(proxy, to: lineID) }
            .onAppear { scroll(proxy, to: rehearsal.currentLineID ?? startLineID) }
        }
        .overlay(alignment: .topTrailing) { sizeButtons }
    }

    private var sizeButtons: some View {
        HStack(spacing: 2) {
            Button("Smaller", systemImage: "textformat.size.smaller") { fontSize = max(fontSize - 4, 16) }
                .help("Smaller teleprompter text")
            Button("Larger", systemImage: "textformat.size.larger") { fontSize = min(fontSize + 4, 80) }
                .help("Larger teleprompter text")
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .foregroundStyle(.white.opacity(0.6))
        .padding(10)
    }

    private func scroll(_ proxy: ScrollViewProxy, to lineID: UUID?) {
        guard let lineID else { return }
        withAnimation(.easeInOut(duration: 0.35)) { proxy.scrollTo(lineID, anchor: UnitPoint(x: 0.5, y: 0.3)) }
    }
}

private struct TeleprompterLine: View {
    let line: ScriptLine
    let isUserLine: Bool
    let isCurrent: Bool
    let isStart: Bool
    let spokenRange: NSRange?
    let fontSize: Double
    let isCourier: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: fontSize * 0.15) {
            HStack(spacing: 8) {
                if isStart {
                    Label("Start here", systemImage: "arrowtriangle.right.fill")
                        .font(.system(size: fontSize * 0.4, weight: .bold))
                        .foregroundStyle(.red)
                }
                Text(isUserLine ? "YOU" : line.characterName ?? "")
                    .font(.system(size: fontSize * 0.45, weight: .semibold))
                    .foregroundStyle(isUserLine ? Color.accentColor : .white.opacity(0.6))
            }
            Text(highlighted)
                .font(isCourier
                    ? ScreenplayFont.font(size: fontSize, bold: isCurrent)
                    : .system(size: fontSize, weight: isCurrent ? .semibold : .regular))
                .foregroundStyle(.white)
        }
        .opacity(isCurrent || isStart ? 1 : 0.45)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var highlighted: AttributedString {
        var text = AttributedString(line.text)
        if let spokenRange, let range = Range(spokenRange, in: line.text), let attributed = Range(range, in: text) {
            text[attributed].foregroundColor = isUserLine ? .accentColor : .yellow
        }
        return text
    }
}
