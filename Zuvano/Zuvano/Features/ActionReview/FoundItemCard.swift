import SwiftUI

struct FoundItemCard: View {
    let draft: ActionDraftSnapshot
    /// Will be added by "Add All".
    let isIncluded: Bool
    /// Access to this item's destination is off, so it is approved but waiting.
    let isWaitingForAccess: Bool
    let onToggle: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            NavigationLink(value: ZuvanoRoute.actionDetail(draft.id)) {
                content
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
        .accessibilityAddTraits(canToggle && isIncluded ? .isSelected : [])
        .accessibilityToggle(enabled: canToggle, name: toggleActionName, action: performToggle)
    }

    @ViewBuilder
    private var content: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 10) {
                iconTile
                textColumn
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(alignment: .top, spacing: 14) {
                iconTile
                textColumn
                Spacer(minLength: 8)
            }
        }
    }

    private var iconTile: some View {
        ZuvanoIconTile(
            systemImage: ZuvanoDraftVisual.symbol(for: draft),
            tint: ZuvanoDraftVisual.tint(for: draft)
        )
    }

    private var textColumn: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(draft.title.isEmpty ? "Untitled" : draft.title)
                .font(.body.weight(.semibold))
                .foregroundStyle(isExcluded ? ZuvanoColors.secondaryText : ZuvanoColors.primaryText)
                .fixedSize(horizontal: false, vertical: true)

            if let subtitle = subtitleLine {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(ZuvanoColors.secondaryText)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let notice = noticeLine {
                Label {
                    Text(notice.text)
                        .foregroundStyle(ZuvanoColors.primaryText)
                } icon: {
                    Image(systemName: notice.symbol)
                        .foregroundStyle(notice.color)
                }
                .font(.caption)
                .labelStyle(.titleAndIcon)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var trailingAccessory: some View {
        if isExecuted {
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle.fill")
                Text("Added")
            }
            .font(.subheadline.weight(.semibold))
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
                    .frame(minWidth: ZuvanoSpacing.minimumTouchTarget, minHeight: ZuvanoSpacing.minimumTouchTarget)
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
        onToggle()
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

    private var needsCheck: Bool {
        !isIncluded && draft.confirmationState == .pending && DraftValidator.needsCheckBeforeBatch(draft)
    }

    /// Valid items can be checked or unchecked; excluded items can be restored.
    private var canToggle: Bool {
        isIncluded || isExcluded || needsCheck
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

    private struct Notice {
        let text: String
        let symbol: String
        let color: Color
    }

    private var noticeLine: Notice? {
        if isWaitingForAccess {
            let app = draft.actionKind == .calendarEvent ? "Calendar" : "Reminders"
            return Notice(text: "Not added. Needs \(app) access", symbol: "lock", color: ZuvanoColors.warning)
        }
        if DraftExecutionEligibility.isAwaitingExecution(draft) {
            return Notice(text: "Not added yet", symbol: "clock", color: ZuvanoColors.warning)
        }
        if DraftExecutionEligibility.requiresCheckingDestination(draft) {
            let app = draft.actionKind == .calendarEvent ? "Calendar" : "Reminders"
            return Notice(text: "May already be in \(app). Check before adding again", symbol: "questionmark.circle", color: ZuvanoColors.warning)
        }
        guard draft.confirmationState == .pending else { return nil }
        if draft.confidence == .low {
            return Notice(
                text: isIncluded ? "Unclear if this is for you, included" : "Unclear if this is for you. Check it, then include it",
                symbol: "exclamationmark.triangle",
                color: ZuvanoColors.warning
            )
        }
        switch DraftValidator.validationConcern(for: draft) {
        case .needsStartTime:
            return Notice(text: "Add a start time", symbol: "exclamationmark.circle", color: ZuvanoColors.error)
        case .needsTitle:
            return Notice(text: "Add a title", symbol: "exclamationmark.circle", color: ZuvanoColors.error)
        case .invalidEndTime:
            return Notice(text: "Check the end time", symbol: "exclamationmark.circle", color: ZuvanoColors.error)
        case .ambiguousReady:
            return Notice(
                text: isIncluded ? "Approximate details, included" : "Approximate details. Check it, then include it",
                symbol: "exclamationmark.triangle",
                color: ZuvanoColors.warning
            )
        case .ready:
            return nil
        }
    }

    private var accessibilityLabel: String {
        var parts = [draft.actionKind == .calendarEvent ? "Event" : "Reminder", draft.title]
        if let subtitle = subtitleLine { parts.append(subtitle.replacingOccurrences(of: "\n", with: ", ")) }
        if isExecuted { parts.append("Added") }
        else if isExecuting { parts.append("Adding") }
        else if isFailed && !DraftExecutionEligibility.requiresCheckingDestination(draft) { parts.append("Couldn't add") }
        else if isExcluded { parts.append("Not included") }
        else if isIncluded { parts.append("Included") }
        else if canToggle { parts.append("Not included") }
        if let notice = noticeLine { parts.append(notice.text) }
        return parts.joined(separator: ". ")
    }
}

private extension View {
    /// A custom action that doesn't exist when the item can't be included or excluded.
    @ViewBuilder
    func accessibilityToggle(enabled: Bool, name: String, action: @escaping () -> Void) -> some View {
        if enabled {
            self.accessibilityAction(named: name, action)
        } else {
            self
        }
    }
}
