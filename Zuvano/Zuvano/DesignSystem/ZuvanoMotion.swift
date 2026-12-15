import SwiftUI

/// Use short fades for content swaps and no animation for layout under Reduce Motion.
enum ZuvanoMotion {
    static let press = Animation.smooth(duration: 0.12)
    static let selection = Animation.snappy(duration: 0.16, extraBounce: -0.1)
    static let emphasis = Animation.easeOut(duration: 0.18)
    static let content = Animation.smooth(duration: 0.22)
    static let card = Animation.spring(duration: 0.26, bounce: 0.03)
    static let screen = Animation.smooth(duration: 0.28)
    static let completion = Animation.spring(duration: 0.38, bounce: 0.05)
    static let fade = Animation.easeOut(duration: 0.12)

    // Remove outgoing form labels immediately so two tabs never overlap.
    static let tabContent = AnyTransition.asymmetric(insertion: .opacity, removal: .identity)

    static func reveal(reduced: Bool) -> AnyTransition {
        reduced ? .opacity : .asymmetric(
            insertion: .opacity.combined(with: .offset(y: 6)),
            removal: .opacity
        )
    }

    static func checkmark(reduced: Bool) -> AnyTransition {
        reduced ? .opacity : .opacity.combined(with: .scale(scale: 0.84))
    }
}

private struct PressFeedback: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduced
    let pressed: Bool

    func body(content: Content) -> some View {
        content
            .opacity(pressed ? 0.83 : 1)
            .scaleEffect(pressed && !reduced ? 0.986 : 1)
            .animation(ZuvanoMotion.press, value: pressed)
    }
}

extension View {
    func zuvanoPress(_ pressed: Bool) -> some View {
        modifier(PressFeedback(pressed: pressed))
    }
}

struct ZuvanoCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.zuvanoPress(configuration.isPressed)
    }
}
