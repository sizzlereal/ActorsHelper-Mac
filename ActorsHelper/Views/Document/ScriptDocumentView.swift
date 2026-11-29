import Observation
import SwiftData
import SwiftUI

/// Root view of a document window: an import prompt for a new document,
/// the rehearsal view once a script has been imported.
public struct ScriptDocumentView: View {
    @Query private var documents: [ScriptDocument]

    public init() {}

    public var body: some View {
        Group {
            if let document = documents.first {
                RecitationView(document: document)
            } else {
                ImportPromptView()
            }
        }
        .frame(minWidth: 640, minHeight: 480)
        .background(WindowAccessor(onWindow: ScriptWindowTabbing.adopt))
        .closeHint()
    }
}

/// Script files opened from Finder or dropped on the Dock icon. The app
/// delegate queues them; an empty document window's import prompt takes
/// the next one, and a new window is opened when none is waiting.
@MainActor
@Observable
public final class PendingImports {
    public static let shared = PendingImports()

    /// A script waiting for a window, with any genders known in advance
    /// (the bundled sample's), which win over the inferred ones.
    public struct Item: Sendable {
        public var url: URL
        public var genders: [String: VoiceGender]
    }

    private var items: [Item] = []
    /// Import prompts on screen, waiting for a script.
    public internal(set) var emptyWindows = 0

    public var count: Int { items.count }

    public func enqueue(_ url: URL, genders: [String: VoiceGender] = [:]) {
        items.append(Item(url: url, genders: genders))
    }

    func takeNext() -> Item? {
        items.isEmpty ? nil : items.removeFirst()
    }
}
