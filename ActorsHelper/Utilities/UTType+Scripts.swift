import UniformTypeIdentifiers

extension UTType {
    /// The app's own document package (SwiftData store + recordings).
    /// Must be declared under Exported Type Identifiers in the app's Info.plist.
    public static let actorsHelperScript = UTType(exportedAs: "com.actorshelper.script", conformingTo: .package)

    /// Final Draft XML. Declared under Imported Type Identifiers.
    public static let finalDraftScript = UTType(filenameExtension: "fdx", conformingTo: .xml)
        ?? UTType(importedAs: "com.finaldraft.fdx", conformingTo: .xml)

    /// Microsoft Word (.docx); the system already declares this type.
    public static let wordDocument = UTType("org.openxmlformats.wordprocessingml.document")
        ?? UTType(importedAs: "org.openxmlformats.wordprocessingml.document")

    /// Everything accepted by the import panel, drag-and-drop and the Dock icon.
    public static let importableScriptTypes: [UTType] = [.pdf, .wordDocument, .finalDraftScript, .plainText]
}

extension ScriptFormat {
    public init?(contentType: UTType) {
        if contentType.conforms(to: .pdf) {
            self = .pdf
        } else if contentType.conforms(to: .wordDocument) {
            self = .docx
        } else if contentType.conforms(to: .finalDraftScript) {
            self = .fdx
        } else if contentType.conforms(to: .plainText) {
            self = .plainText
        } else {
            return nil
        }
    }
}
