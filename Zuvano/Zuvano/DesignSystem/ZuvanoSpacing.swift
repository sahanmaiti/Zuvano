import CoreGraphics

enum ZuvanoSpacing {
    nonisolated static let section: CGFloat = 24
    nonisolated static let minimumTouchTarget: CGFloat = 44
    /// Shared height for filled action buttons, including the system Paste control.
    nonisolated static let buttonHeight: CGFloat = 58
}

/// Shared corner-radius scale so surfaces rhyme across the app.
enum ZuvanoRadius {
    /// Every filled button — Paste, capture tiles, and primary/secondary actions.
    nonisolated static let button: CGFloat = 20
    nonisolated static let card: CGFloat = 22
    nonisolated static let control: CGFloat = 16
    nonisolated static let innerControl: CGFloat = 13
}
