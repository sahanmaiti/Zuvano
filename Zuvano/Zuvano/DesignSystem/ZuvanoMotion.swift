import SwiftUI

/// Use short fades for content swaps and no animation for layout under Reduce Motion.
enum ZuvanoMotion {
    static let press = Animation.smooth(duration: 0.12)
    static let selection = Animation.snappy(duration: 0.16, extraBounce: -0.1)
    static let emphasis = easeOut(0.18)
    static let content = Animation.smooth(duration: 0.22)
    static let card = Animation.spring(duration: 0.26, bounce: 0.03)
    static let screen = easeOut(0.28)
    static let completion = card
    static let fade = easeOut(0.12)
    static let entrance = easeOut(0.22)
    static let confirmation = easeOut(0.25)

    private static func easeOut(_ duration: Double) -> Animation {
        .timingCurve(0.23, 1, 0.32, 1, duration: duration)
    }

    // Remove outgoing labels immediately so rapid changes never layer two sets of text.
    static let replacement = AnyTransition.asymmetric(insertion: .opacity, removal: .identity)

    static func reveal(reduced: Bool) -> AnyTransition {
        reduced ? .opacity : .asymmetric(
            insertion: .opacity.combined(with: .offset(y: 6)),
            removal: .opacity
        )
    }

    static func checkmark(reduced: Bool) -> AnyTransition {
        reduced ? .opacity : .opacity.combined(with: .scale(scale: 0.95))
    }

    static func dialog(reduced: Bool) -> AnyTransition {
        reduced ? .opacity : .opacity.combined(with: .scale(scale: 0.96))
    }
}

/// The screen already fades. Offset only the incoming groups, once per screen identity.
private struct ScreenEntrance: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var appeared = false
    let followsHeader: Bool

    func body(content: Content) -> some View {
        content
            .offset(y: appeared || reduced ? 0 : 8)
            .animation(reduced ? nil : ZuvanoMotion.entrance.delay(followsHeader ? 0.05 : 0), value: appeared)
            .onAppear { appeared = true }
    }
}

private struct PressFeedback: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduced
    let pressed: Bool

    func body(content: Content) -> some View {
        content.animation(ZuvanoMotion.press) { label in
            label
                .opacity(pressed ? 0.83 : 1)
                .scaleEffect(pressed && !reduced ? 0.986 : 1)
        }
    }
}

extension View {
    func zuvanoEntrance(followsHeader: Bool = false) -> some View {
        modifier(ScreenEntrance(followsHeader: followsHeader))
    }

    func zuvanoPress(_ pressed: Bool) -> some View {
        modifier(PressFeedback(pressed: pressed))
    }
}

struct ZuvanoCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.zuvanoPress(configuration.isPressed)
    }
}
