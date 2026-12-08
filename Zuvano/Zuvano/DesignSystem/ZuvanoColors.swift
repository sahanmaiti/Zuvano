import SwiftUI
import UIKit

/// UIKit resolves dynamic colors on whichever thread renders, including SwiftUI's
/// asynchronous render pass, so these providers must stay free of actor isolation.
nonisolated enum ZuvanoColors {
    static let primaryText = Color.primary
    static let secondaryText = Color.secondary
    static let tertiaryText = Color(.tertiaryLabel)
    static let contentBackground = Color(.systemGroupedBackground)
    static let rowBackground = Color(.secondarySystemGroupedBackground)

    // Redesign surfaces — warm paper canvas with warm-white cards (adapts to dark).
    static let canvas = dynamic(light: (245, 241, 231), dark: (20, 19, 17))
    static let cardBackground = dynamic(light: (255, 253, 249), dark: (33, 32, 29))
    static let cardBorder = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(white: 1, alpha: 0.09)
            : UIColor(white: 0, alpha: 0.06)
    })
    static let neutralFill = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(white: 1, alpha: 0.10)
            : UIColor(red: 0.45, green: 0.40, blue: 0.33, alpha: 0.09)
    })

    // Draft tile tints
    static let calendarTint = Color(.systemRed)
    static let reminderTint = Color(.systemGreen)
    static let taskTint = Color(.systemOrange)
    static let scanTint = Color(.systemBlue)

    /// Brand indigo, used only in the processing orb and empty-state illustrations.
    static let indigo = Color(red: 99 / 255, green: 102 / 255, blue: 241 / 255)

    /// Interactive accent. Matches the ink of primary actions so links, toggles,
    /// pickers, and progress stay in the same palette as the rest of the UI.
    static let accent = primaryText

    /// Paste control when the clipboard has text that can be pasted.
    static let pasteActiveBackground = Color(red: 33 / 255, green: 34 / 255, blue: 34 / 255)
    static let pasteActiveForeground = Color(red: 245 / 255, green: 240 / 255, blue: 229 / 255)

    static let success = Color(.systemGreen)
    static let warning = Color(.systemOrange)
    static let error = Color(.systemRed)

    /// Logo gradient stops (Home mark only).
    enum LogoGradient {
        static let violet = Color(red: 166 / 255, green: 129 / 255, blue: 254 / 255)
        static let periwinkle = Color(red: 124 / 255, green: 124 / 255, blue: 252 / 255)
        static let blue = Color(red: 81 / 255, green: 95 / 255, blue: 253 / 255)
    }

    private static func dynamic(
        light: (CGFloat, CGFloat, CGFloat),
        dark: (CGFloat, CGFloat, CGFloat)
    ) -> Color {
        Color(uiColor: UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0 / 255, green: c.1 / 255, blue: c.2 / 255, alpha: 1)
        })
    }
}
