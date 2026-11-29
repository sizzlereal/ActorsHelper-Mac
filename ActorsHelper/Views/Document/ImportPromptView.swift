import AppKit
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Empty-document state: drop a script, pick one, or receive one opened
/// from Finder / the Dock.
struct ImportPromptView: View {
    @Environment(\.modelContext) private var context
    @State private var isPickerPresented = false
    @State private var isImporting = false
    @State private var isTargeted = false
    @State private var errorMessage: String?
    @State private var window: NSWindow?

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "text.document")
                .font(.system(size: 52, weight: .light))
                .foregroundStyle(.secondary)
            Text("Drop a script here")
                .font(.title2.weight(.semibold))
            Text("PDF (including scans), Word (.docx), Final Draft (.fdx) or plain text")
                .foregroundStyle(.secondary)
            if isImporting {
                ProgressView("Reading script…")
                    .padding(.top, 6)
            } else {
                Button("Choose Script…", systemImage: "folder") { isPickerPresented = true }
                    .controlSize(.large)
                    .help("Pick a PDF, Word, Final Draft or text script to import (⇧⌘O)")
                    .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                .foregroundStyle(isTargeted ? Color.accentColor : Color.secondary.opacity(0.35))
                .padding(24)
        }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            importScript(from: url)
            return true
        } isTargeted: { isTargeted = $0 }
        .fileImporter(isPresented: $isPickerPresented, allowedContentTypes: UTType.importableScriptTypes) { result in
            if case .success(let url) = result { importScript(from: url) }
        }
        .alert("Couldn’t Import Script", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .background(WindowAccessor { window = $0 })
        .onAppear { PendingImports.shared.emptyWindows += 1 }
        .onDisappear { PendingImports.shared.emptyWindows -= 1 }
        .task(id: PendingImports.shared.count) {
            guard !isImporting, let item = PendingImports.shared.takeNext() else { return }
            window?.makeKeyAndOrderFront(nil)
            importScript(from: item.url, genders: item.genders)
        }
    }

    private func importScript(from url: URL, genders: [String: VoiceGender] = [:]) {
        guard !isImporting else { return }
        isImporting = true
        Task {
            let isScoped = url.startAccessingSecurityScopedResource()
            defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
            do {
                var parsed = try await ScriptImporter().importScript(at: url)
                for index in parsed.characters.indices {
                    if let gender = genders[parsed.characters[index].name] { parsed.characters[index].gender = gender }
                }
                ScriptDocument.insert(parsed, sourceFileName: url.lastPathComponent, into: context)
            } catch {
                errorMessage = error.localizedDescription
            }
            isImporting = false
        }
    }
}
