import SwiftUI
import UIKit

enum ZuvanoColors {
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

    static let success = Color(.systemGreen)
    static let warning = Color(.systemOrange)
    static let error = Color(.systemRed)

    // Figma "A little lighter" palette, Morning / Midnight (docs/UI-Migration/FIGMA_INVENTORY.md §2).
    // The tokens above stay until each screen migrates (removed in M13).
    static let paper = dynamic(light: 0xF8F7F2, dark: 0x101623)
    static let card = dynamic(light: 0xFFFFFF, dark: 0x1B2435)
    static let ink = dynamic(light: 0x141E35, dark: 0xF7F7F1)
    static let body = dynamic(light: 0x535D71, dark: 0xBDC7D9)
    static let hint = dynamic(light: 0x687184, dark: 0xA4B3CB)
    static let line = dynamic(light: 0xE5E4E1, dark: 0x344057)
    /// Segmented-control track.
    static let soft = dynamic(light: 0xEEF1F6, dark: 0x232F46)
    static let primary = dynamic(light: 0x204ADC, dark: 0x315AE4)
    static let onPrimary = Color.white
    static let link = dynamic(light: 0x204ADC, dark: 0x94B6FF)
    static let event = dynamic(light: 0xBC4326, dark: 0xFF987B)
    static let eventSurface = dynamic(light: 0xFFE9DD, dark: 0x492E2D)
    static let reminderSurface = dynamic(light: 0xE9EFFF, dark: 0x26395E)
    static let green = dynamic(light: 0x177653, dark: 0x73DFB2)
    /// Figma "Color/warning"; named apart from the legacy `warning` token.
    static let warningInk = dynamic(light: 0x944F05, dark: 0xFFD18D)
    static let sand = dynamic(light: 0xFFF1D5, dark: 0x49371D)
    /// Figma "Color/red" (destructive actions). Figma defines no Night value, so both modes share it.
    static let red = dynamic(light: 0xB5322B, dark: 0xB5322B)

    /// Logo gradient stops (Home mark only).
    enum LogoGradient {
        static let violet = Color(red: 166 / 255, green: 129 / 255, blue: 254 / 255)
        static let periwinkle = Color(red: 124 / 255, green: 124 / 255, blue: 252 / 255)
        static let blue = Color(red: 81 / 255, green: 95 / 255, blue: 253 / 255)
    }

    // nonisolated: SwiftUI resolves the provider on its async render thread during animations;
    // a MainActor-inherited closure traps there (dispatch_assert_queue).
    nonisolated private static func dynamic(
        light: (CGFloat, CGFloat, CGFloat),
        dark: (CGFloat, CGFloat, CGFloat)
    ) -> Color {
        Color(uiColor: UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0 / 255, green: c.1 / 255, blue: c.2 / 255, alpha: 1)
        })
    }

    nonisolated private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        func rgb(_ hex: UInt32) -> (CGFloat, CGFloat, CGFloat) {
            (CGFloat(hex >> 16 & 0xFF), CGFloat(hex >> 8 & 0xFF), CGFloat(hex & 0xFF))
        }
        return dynamic(light: rgb(light), dark: rgb(dark))
    }
}
