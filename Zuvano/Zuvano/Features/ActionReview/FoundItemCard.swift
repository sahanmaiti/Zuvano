import SwiftUI

struct FoundItemCard: View {
    let draft: ActionDraftSnapshot
    let onSkip: () -> Void
    let onRestore: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            NavigationLink(value: ZuvanoRoute.actionDetail(draft.id)) {
                HStack(spacing: 14) {
                    ZuvanoIconTile(
                        systemImage: ZuvanoDraftVisual.symbol(for: draft),
                        tint: ZuvanoDraftVisual.tint(for: draft)
                    )

                    VStack(alignment: .leading, spacing: 3) {
                        Text(draft.title.isEmpty ? "Untitled" : draft.title)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(isExcluded ? ZuvanoColors.secondaryText : ZuvanoColors.primaryText)
                            .lineLimit(1)

                        if let subtitle = subtitleLine {
                            Text(subtitle)
                                .font(.subheadline)
                                .foregroundStyle(ZuvanoColors.secondaryText)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }

                        if let warning = warningLine {
                            Label(warning, systemImage: "exclamationmark.circle")
                                .font(.caption)
                                .foregroundStyle(ZuvanoColors.error)
                                .labelStyle(.titleAndIcon)
                        }
                    }

                    Spacer(minLength: 8)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            trailingAccessory
        }
        .zuvanoCard()
        .opacity(isExcluded ? 0.6 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint("Opens this item.")
        .accessibilityAction(named: toggleActionName, performToggle)
    }

    @ViewBuilder
    private var trailingAccessory: some View {
        if isExecuted {
            Image(systemName: "checkmark.circle.fill")
                .font(.title2)
                .foregroundStyle(ZuvanoColors.success)
                .accessibilityHidden(true)
        } else if isExecuting {
            ProgressView()
                .controlSize(.small)
        } else if isFailed {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.title2)
                .foregroundStyle(ZuvanoColors.error)
                .accessibilityHidden(true)
        } else if canToggle {
            Button(action: performToggle) {
                Image(systemName: isIncluded ? "checkmark.circle.fill" : "circle")
                    .font(.title)
                    .foregroundStyle(isIncluded ? AnyShapeStyle(ZuvanoColors.primaryText) : AnyShapeStyle(ZuvanoColors.tertiaryText))
            }
            .buttonStyle(.plain)
            .accessibilityHidden(true)
        } else {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title3)
                .foregroundStyle(ZuvanoColors.warning)
                .accessibilityHidden(true)
        }
    }

    private func performToggle() {
        guard canToggle else { return }
        ZuvanoHaptics.selection()
        if isIncluded { onSkip() } else { onRestore() }
    }

    // MARK: State

    private var isExecuted: Bool {
        draft.confirmationState == .confirmed && draft.executionState == .executed
    }

    private var isExecuting: Bool {
        draft.confirmationState == .confirmed && draft.executionState == .executing
    }

    private var isFailed: Bool {
        draft.confirmationState == .confirmed && draft.executionState == .failed
    }

    private var isExcluded: Bool {
        draft.confirmationState == .rejected
    }

    /// Included = pending and valid, so it will be added when the user confirms.
    private var isIncluded: Bool {
        draft.confirmationState == .pending && DraftValidator.canCreate(draft)
    }

    /// A pending, valid item (can be unchecked) or a rejected item (can be re-checked).
    private var canToggle: Bool {
        isIncluded || isExcluded
    }

    private var toggleActionName: String {
        isIncluded ? "Exclude" : "Include"
    }

    private var subtitleLine: String? {
        var parts: [String] = []
        if let whenLine = ZuvanoDateFormatting.whenLine(for: draft) {
            parts.append(whenLine)
        }
        if let location = draft.location, !location.isEmpty {
            parts.append(location)
        }
        return parts.isEmpty ? nil : parts.joined(separator: "\n")
    }

    private var warningLine: String? {
        guard draft.confirmationState == .pending else { return nil }
        switch DraftValidator.validationConcern(for: draft) {
        case .needsStartTime:
            return "Add a start time"
        case .needsTitle:
            return "Add a title"
        case .invalidEndTime:
            return "Check the end time"
        default:
            return nil
        }
    }

    private var accessibilityLabel: String {
        var parts = [draft.actionKind == .calendarEvent ? "Event" : "Reminder", draft.title]
        if let subtitle = subtitleLine { parts.append(subtitle.replacingOccurrences(of: "\n", with: ", ")) }
        if isExecuted { parts.append("Added") }
        else if isExecuting { parts.append("Adding") }
        else if DraftExecutionEligibility.requiresCheckingDestination(draft) {
            parts.append(draft.actionKind == .calendarEvent ? "Check Calendar" : "Check Reminders")
        } else if isFailed { parts.append("Couldn't add") }
        else if isExcluded { parts.append("Not included") }
        else if isIncluded { parts.append("Included") }
        else if let warning = warningLine { parts.append(warning) }
        return parts.joined(separator: ". ")
    }
}
