import AppKit
import SwiftUI

/// Light, Dark, or follow the system. Applied app-wide through
/// `NSApp.appearance`, which (unlike `preferredColorScheme`) also reaches
/// sheets, panels and the camera window.
public enum AppAppearance: String, CaseIterable, Sendable {
    case system, light, dark

    public static let storageKey = "appearance"

    public var title: String {
        switch self {
        case .system: "Match System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    public static var current: AppAppearance {
        UserDefaults.standard.string(forKey: storageKey).flatMap(AppAppearance.init(rawValue:)) ?? .system
    }

    @MainActor
    public func apply() {
        NSApp.appearance = switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

/// How the script reads on screen.
enum ScriptStyle: String, CaseIterable {
    /// Clean, app-styled reading layout.
    case reader
    /// Courier on a page, indented like the original screenplay.
    case screenplay

    static let storageKey = "scriptStyle"
}

enum ScreenplayFont {
    /// Courier Prime when installed (it's what most scripts use today),
    /// otherwise the system's Courier New.
    static func font(size: Double, bold: Bool = false) -> Font {
        let name = NSFont(name: "Courier Prime", size: size) != nil ? "Courier Prime" : "Courier New"
        let font = Font.custom(name, size: size)
        return bold ? font.bold() : font
    }
}
