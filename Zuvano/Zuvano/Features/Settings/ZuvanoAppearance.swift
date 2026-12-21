import SwiftUI

/// App-wide light/dark override (D4). System is the default; Morning and Midnight are the Figma names.
enum ZuvanoAppearance: String, CaseIterable, Identifiable {
    case system, morning, midnight

    static let preferenceKey = "zuvano.appearance"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "System"
        case .morning: "Morning"
        case .midnight: "Midnight"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .morning: .light
        case .midnight: .dark
        }
    }
}
