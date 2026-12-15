import SwiftUI

enum ZuvanoHaptics {
    static let preferenceKey = "zuvano.hapticFeedback"

    case selection, imported, discarded, success, warning, error

    func feedback(enabled: Bool) -> SensoryFeedback? {
        guard enabled else { return nil }
        switch self {
        case .selection: return .selection
        case .imported: return .impact(weight: .light, intensity: 0.6)
        case .discarded: return .impact(weight: .medium, intensity: 0.7)
        case .success: return .success
        case .warning: return .warning
        case .error: return .error
        }
    }
}

/// Distinguish separate actions with the same outcome without replaying on render.
struct ZuvanoFeedback: Equatable {
    let id = UUID()
    let haptic: ZuvanoHaptics?
    var announcement: String?
}

private struct FeedbackModifier<Trigger: Equatable>: ViewModifier {
    @AppStorage(ZuvanoHaptics.preferenceKey) private var enabled = true
    @Environment(\.scenePhase) private var scenePhase
    let trigger: Trigger
    let signal: (Trigger) -> ZuvanoHaptics?

    func body(content: Content) -> some View {
        content.sensoryFeedback(trigger: trigger) { _, newValue in
            signal(newValue)?.feedback(enabled: enabled && scenePhase == .active)
        }
    }
}

extension View {
    func zuvanoFeedback<T: Equatable>(_ haptic: ZuvanoHaptics?, trigger: T) -> some View {
        modifier(FeedbackModifier(trigger: trigger, signal: { _ in haptic }))
    }

    func zuvanoFeedback(_ event: ZuvanoFeedback?) -> some View {
        modifier(FeedbackModifier(trigger: event, signal: { $0?.haptic }))
    }
}
