import CoreGraphics

enum ZuvanoSpacing {
    nonisolated static let emptyStateVertical: CGFloat = 32
    nonisolated static let section: CGFloat = 24
    nonisolated static let actionStack: CGFloat = 12
    nonisolated static let footnoteTop: CGFloat = 8
    nonisolated static let minimumTouchTarget: CGFloat = 44
    /// Shared height for filled action buttons, including the system Paste control.
    nonisolated static let buttonHeight: CGFloat = 50
    nonisolated static let homeActionButtonHeight: CGFloat = buttonHeight
}

/// Shared corner-radius scale so surfaces rhyme across the app.
enum ZuvanoRadius {
    /// Every filled button — Paste, capture tiles, and primary/secondary actions.
    nonisolated static let button: CGFloat = 24
    nonisolated static let card: CGFloat = 24
    nonisolated static let captureTile: CGFloat = button
    nonisolated static let largeTile: CGFloat = 20
    nonisolated static let control: CGFloat = 16
    nonisolated static let tile: CGFloat = 14
    nonisolated static let innerControl: CGFloat = 12
}
