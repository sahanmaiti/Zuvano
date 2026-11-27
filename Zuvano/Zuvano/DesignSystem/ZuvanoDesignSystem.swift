import SwiftUI

// MARK: - Surfaces

/// Elevated card surface used across the redesigned screens.
struct ZuvanoCardModifier: ViewModifier {
    var padding: CGFloat = 20
    var cornerRadius: CGFloat = ZuvanoRadius.card

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(ZuvanoColors.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(ZuvanoColors.cardBorder, lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(reduceTransparency ? 0 : 0.06), radius: 14, y: 5)
    }
}

extension View {
    func zuvanoCard(padding: CGFloat = 20, cornerRadius: CGFloat = ZuvanoRadius.card) -> some View {
        modifier(ZuvanoCardModifier(padding: padding, cornerRadius: cornerRadius))
    }
}

// MARK: - Icon tile

/// Rounded, softly tinted tile holding an SF Symbol. Matches the leading glyph in the mockups.
struct ZuvanoIconTile: View {
    let systemImage: String
    var tint: Color = ZuvanoColors.accent
    var size: CGFloat = 44
    var cornerRadius: CGFloat = ZuvanoRadius.tile

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(tint.opacity(0.16))
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: systemImage)
                    .font(.system(size: size * 0.44, weight: .semibold))
                    .foregroundStyle(tint)
            )
            .accessibilityHidden(true)
    }
}

// MARK: - Buttons

/// Full-width, high-emphasis action. Uses label color so it inverts correctly in dark mode.
struct ZuvanoPrimaryButtonStyle: ButtonStyle {
    var isEnabled = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Color(.systemBackground))
            .frame(maxWidth: .infinity)
            .frame(minHeight: ZuvanoSpacing.buttonHeight)
            .background(
                RoundedRectangle(cornerRadius: ZuvanoRadius.button, style: .continuous)
                    .fill(ZuvanoColors.primaryText.opacity(isEnabled ? 1 : 0.35))
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
            .contentShape(RoundedRectangle(cornerRadius: ZuvanoRadius.button, style: .continuous))
    }
}

/// Full-width, low-emphasis action on a neutral fill.
struct ZuvanoSecondaryButtonStyle: ButtonStyle {
    var role: ButtonRole?

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(role == .destructive ? AnyShapeStyle(ZuvanoColors.error) : AnyShapeStyle(ZuvanoColors.primaryText))
            .frame(maxWidth: .infinity)
            .frame(minHeight: ZuvanoSpacing.buttonHeight)
            .background(
                RoundedRectangle(cornerRadius: ZuvanoRadius.button, style: .continuous)
                    .fill(ZuvanoColors.neutralFill)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
            .contentShape(RoundedRectangle(cornerRadius: ZuvanoRadius.button, style: .continuous))
    }
}

// MARK: - Circular toolbar button

/// Circular icon button used for the floating back / gear affordances in the mockups.
struct ZuvanoCircularButton: View {
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(ZuvanoColors.primaryText)
                .frame(width: 40, height: 40)
                .background(Circle().fill(ZuvanoColors.cardBackground))
                .overlay(Circle().strokeBorder(ZuvanoColors.cardBorder, lineWidth: 0.5))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Draft visuals

/// Maps a draft to its tile symbol and accent so the same glyph is used everywhere it appears.
enum ZuvanoDraftVisual {
    static func symbol(for draft: ActionDraftSnapshot) -> String {
        switch draft.actionKind {
        case .calendarEvent:
            return "calendar"
        case .reminder:
            switch draft.intentKind {
            case .task, .followUp, .commitment:
                return "doc.text.fill"
            default:
                return "checklist"
            }
        }
    }

    static func tint(for draft: ActionDraftSnapshot) -> Color {
        switch draft.actionKind {
        case .calendarEvent:
            return ZuvanoColors.calendarTint
        case .reminder:
            switch draft.intentKind {
            case .task, .followUp, .commitment:
                return ZuvanoColors.taskTint
            default:
                return ZuvanoColors.reminderTint
            }
        }
    }

    static func symbol(forActionKind kind: ActionKind) -> String {
        kind == .calendarEvent ? "calendar" : "checklist"
    }

    static func tint(forActionKind kind: ActionKind) -> Color {
        kind == .calendarEvent ? ZuvanoColors.calendarTint : ZuvanoColors.reminderTint
    }

    static func symbol(for item: RecentActionItem) -> String {
        switch item.actionKind {
        case .calendarEvent:
            return "calendar"
        case .reminder:
            switch item.intentKind {
            case .task, .followUp, .commitment:
                return "doc.text.fill"
            default:
                return "checklist"
            }
        }
    }

    static func tint(for item: RecentActionItem) -> Color {
        switch item.actionKind {
        case .calendarEvent:
            return ZuvanoColors.calendarTint
        case .reminder:
            switch item.intentKind {
            case .task, .followUp, .commitment:
                return ZuvanoColors.taskTint
            default:
                return ZuvanoColors.reminderTint
            }
        }
    }
}
