import AppKit
import SwiftUI

/// The document's recorded takes in a drawer beside the camera, with quick
/// access to the files.
struct TakesDrawer: View {
    let document: ScriptDocument
    @Binding var isPresented: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Takes").font(.title3.weight(.semibold))
                Spacer()
                Button("Close", systemImage: "sidebar.trailing") { isPresented = false }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Hide the takes drawer")
            }
            if document.takes.isEmpty {
                ContentUnavailableView("No Takes Yet", systemImage: "film", description: Text("Press Record (⌘R) to tape a scene."))
                    .frame(maxHeight: .infinity)
            } else {
                List(document.orderedTakes.reversed()) { take in
                    TakeRow(take: take)
                }
                .listStyle(.inset(alternatesRowBackgrounds: true))
            }
            Button("Show Folder in Finder", systemImage: "folder") {
                NSWorkspace.shared.open(TakeStorage.root)
            }
            .help("Open the folder with every take and subtitle file in Finder")
        }
        .padding(14)
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

private struct TakeRow: View {
    let take: RecordingTake

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Take \(take.number)").font(.headline)
                Text(details).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer()
            Button("Play", systemImage: "play.fill") { NSWorkspace.shared.open(movieURL) }
                .help("Play this take")
            Button("Show in Finder", systemImage: "magnifyingglass") {
                NSWorkspace.shared.activateFileViewerSelecting([movieURL])
            }
            .help("Show this take’s movie and subtitles in Finder")
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }

    private var movieURL: URL { TakeStorage.url(forRelativePath: take.videoFileName) }

    private var details: String {
        let duration = Duration.seconds(take.duration).formatted(.time(pattern: .minuteSecond))
        let date = take.createdAt.formatted(date: .abbreviated, time: .shortened)
        return "\(date) · \(duration) · \(take.lineTimecodes.count) lines"
    }
}
