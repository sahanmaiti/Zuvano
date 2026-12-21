import SwiftUI

/// One draft on Review. `.detailed` is the Figma destination card (`6:161`); `.compact` is the row used
/// for longer lists and once saving starts (`67:8770`, `43:5507`).
struct FoundItemCard: View {
    enum Style { case detailed, compact }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let draft: ActionDraftSnapshot
    let style: Style
    var accessDenied = false
    /// Another item in this batch is saving, so a confirmed, unstarted one is queued behind it.
    var batchSaving = false
    /// A failed save the user chose to skip ("Skip reminder").
    var failureDismissed = false
    let onSkip: () -> Void
    let onRestore: () -> Void
    let onAdjustTime: () -> Void

    var body: some View {
        Group {
            switch style {
            case .detailed: detailed
            case .compact: compact
            }
        }
        .animation(reduceMotion ? ZuvanoMotion.fade : ZuvanoMotion.selection, value: isExcluded)
        .animation(reduceMotion ? nil : ZuvanoMotion.content, value: statusLine)
        .accessibilityElement(children: .contain)
    }

    // MARK: Detailed

    private var detailed: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Label(isEvent ? "Calendar" : "Reminders", systemImage: isEvent ? "calendar" : "bell")
                    .labelStyle(DestinationLabelStyle())
                    .foregroundStyle(kindColor)
                    .accessibilityHidden(true)
                Spacer(minLength: 8)
                trailingAccessory
                    .frame(width: 44, height: 44)
                    .padding(.trailing, -8)
            }
            .padding(.top, -6)

            NavigationLink(value: ZuvanoRoute.actionDetail(draft.id)) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(titleText)
                        .zuvanoTextStyle(.lead)
                        .foregroundStyle(ZuvanoColors.ink)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(ZuvanoColors.hint)
                }
                .frame(minHeight: 32)
                .contentShape(Rectangle())
            }
            .buttonStyle(ZuvanoCardButtonStyle())
            .accessibilityLabel(accessibilityLabel)
            .accessibilityHint("Opens this item.")

            VStack(alignment: .leading, spacing: 8) {
                scheduleChip
                if let location = draft.location, !location.isEmpty {
                    Label(location, systemImage: "mappin.and.ellipse")
                        .zuvanoTextStyle(.small)
                        .foregroundStyle(ZuvanoColors.body)
                        .accessibilityHidden(true)
                }
                // A missing start already shows as the "Choose a start time" chip.
                if let warning = warningLine, draft.when?.startDate != nil || !isEvent {
                    Label(warning, systemImage: "exclamationmark.triangle")
                        .zuvanoTextStyle(.small)
                        .foregroundStyle(ZuvanoColors.warningInk)
                        .accessibilityHidden(true)
                }
            }
            .padding(.top, 6)
        }
        .opacity(isExcluded || isSkippedFailure ? 0.55 : 1)
        .padding(.horizontal, 17)
        .padding(.top, 15)
        .padding(.bottom, 17)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ZuvanoColors.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(ZuvanoColors.line, lineWidth: 1)
        }
        .zuvanoShadow(.card)
    }

    @ViewBuilder
    private var scheduleChip: some View {
        if let start = draft.when?.startDate {
            let chip = HStack(spacing: 8) {
                Image(systemName: "clock")
                Text(Self.chipText(start: start, when: draft.when, approximate: isApproximate))
                    .zuvanoTextStyle(.small)
                if canAdjustTime {
                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold))
                }
            }
            .foregroundStyle(kindColor)
            .padding(.leading, 12)
            .padding(.trailing, 10)
            .frame(minHeight: 44)
            .background(isEvent ? ZuvanoColors.eventSurface : ZuvanoColors.reminderSurface,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            if canAdjustTime {
                Button(action: onAdjustTime) { chip }
                    .buttonStyle(ZuvanoCardButtonStyle())
                    .accessibilityLabel("Time, \(Self.chipText(start: start, when: draft.when, approximate: isApproximate))")
                    .accessibilityHint("Adjusts the time.")
            } else {
                chip.accessibilityHidden(true)
            }
        } else if isEvent, draft.confirmationState == .pending {
            NavigationLink(value: ZuvanoRoute.editDraft(draft.id)) {
                Label("Choose a start time", systemImage: "clock")
                    .zuvanoTextStyle(.small)
                    .foregroundStyle(ZuvanoColors.warningInk)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .background(ZuvanoColors.sand, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(ZuvanoCardButtonStyle())
        } else if !isEvent {
            Text("No due date")
                .zuvanoTextStyle(.small)
                .foregroundStyle(ZuvanoColors.body)
                .accessibilityHidden(true)
        }
    }

    // MARK: Compact

    private var compact: some View {
        HStack(spacing: 14) {
            NavigationLink(value: ZuvanoRoute.actionDetail(draft.id)) {
                HStack(spacing: 14) {
                    ZuvanoKindBadge(kind: draft.actionKind)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(titleText)
                            .zuvanoTextStyle(.button)
                            .foregroundStyle(ZuvanoColors.ink)
                            .multilineTextAlignment(.leading)
                        Text(compactSubtitle)
                            .zuvanoTextStyle(.small)
                            .foregroundStyle(ZuvanoColors.body)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(ZuvanoCardButtonStyle())
            .accessibilityLabel(accessibilityLabel)
            .accessibilityHint("Opens this item.")

            trailingAccessory
                .frame(width: 44, height: 44)
        }
        .opacity(isExcluded || isSkippedFailure ? 0.55 : 1)
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ZuvanoColors.card, in: RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous)
                .strokeBorder(ZuvanoColors.line, lineWidth: 0.8)
        }
    }

    private var compactSubtitle: String {
        if let statusLine { return statusLine }
        if accessDenied, !isExecuted { return "\(isEvent ? "Calendar" : "Reminders") access needed" }
        // Confirmed and queued behind another save (Figma `67:8213`).
        if isQueued {
            return "Waiting for \(isEvent ? "Calendar" : "Reminders")"
        }
        if let warningLine { return warningLine }
        if let start = draft.when?.startDate {
            return Self.chipText(start: start, when: draft.when, approximate: isApproximate)
        }
        return isEvent ? "Choose a start time" : "No due date"
    }

    // MARK: Trailing

    @ViewBuilder
    private var trailingAccessory: some View {
        if isExecuted {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(ZuvanoColors.green)
                .transition(ZuvanoMotion.checkmark(reduced: reduceMotion))
                .accessibilityHidden(true)
        } else if isExecuting || isQueued {
            ProgressView()
                .controlSize(.small)
                .accessibilityHidden(true)
        } else if isSkippedFailure {
            EmptyView()
        } else if isFailed || (accessDenied && !canToggle) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(ZuvanoColors.warningInk)
                .accessibilityHidden(true)
        } else if canToggle {
            Button(action: performToggle) {
                ZuvanoSelectionMark(isSelected: isIncluded)
                    .animation(reduceMotion ? nil : ZuvanoMotion.selection, value: isIncluded)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(isIncluded ? "Exclude" : "Include") \(draft.title)")
            .accessibilityValue(isIncluded ? "Included" : "Excluded")
            .accessibilityAddTraits(isIncluded ? .isSelected : [])
        } else {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(ZuvanoColors.warningInk)
                .accessibilityHidden(true)
        }
    }

    private func performToggle() {
        guard canToggle else { return }
        if isIncluded { onSkip() } else { onRestore() }
    }

    // MARK: State

    private var isEvent: Bool { draft.actionKind == .calendarEvent }
    private var kindColor: Color { isEvent ? ZuvanoColors.event : ZuvanoColors.link }
    private var titleText: String { draft.title.isEmpty ? "Untitled" : draft.title }
    private var isApproximate: Bool { draft.ambiguous || draft.when?.ambiguous == true }

    private var isExecuted: Bool {
        draft.confirmationState == .confirmed && draft.executionState == .executed && draft.nativeIdentifier != nil
    }

    private var isExecuting: Bool {
        draft.confirmationState == .confirmed && draft.executionState == .executing
    }

    /// Confirmed and waiting behind another save in this batch (Figma `67:8213`).
    private var isQueued: Bool {
        batchSaving && draft.confirmationState == .confirmed && draft.executionState == .notStarted
    }

    private var isFailed: Bool {
        draft.confirmationState == .confirmed && draft.executionState == .failed
    }

    private var isSkippedFailure: Bool { isFailed && failureDismissed }

    private var isExcluded: Bool { ReviewSelection.isExcluded(draft) }
    private var isIncluded: Bool { ReviewSelection.isIncluded(draft) }

    /// A pending, valid item (can be unchecked) or a rejected item (can be re-checked).
    private var canToggle: Bool { isIncluded || isExcluded }

    private var canAdjustTime: Bool { ReviewSelection.canAdjustTime(draft) }

    private var statusLine: String? {
        let destination = isEvent ? "Calendar" : "Reminders"
        if isExecuted { return "Added to \(destination)" }
        if isExecuting { return "Adding to \(destination)…" }
        if DraftExecutionEligibility.requiresCheckingDestination(draft) { return "Check \(destination)" }
        if isSkippedFailure { return "Skipped" }
        if isFailed {
            return draft.executionError == .persistenceFailed ? "Couldn’t save changes" : "Couldn’t add to \(destination)"
        }
        return nil
    }

    private var warningLine: String? {
        guard draft.confirmationState == .pending else { return nil }
        switch DraftValidator.validationConcern(for: draft) {
        case .needsStartTime: return "Add a start time"
        case .needsTitle: return "Add a title"
        case .invalidEndTime: return "Check the end time"
        default: return nil
        }
    }

    private var accessibilityLabel: String {
        var parts = [isEvent ? "Calendar event" : "Reminder", titleText]
        if let start = draft.when?.startDate {
            parts.append(Self.chipText(start: start, when: draft.when, approximate: isApproximate))
        }
        if let location = draft.location, !location.isEmpty { parts.append(location) }
        if let statusLine { parts.append(statusLine) }
        else if isExcluded { parts.append("Not included") }
        else if isIncluded { parts.append("Included") }
        else if let warning = warningLine { parts.append(warning) }
        return parts.joined(separator: ". ")
    }

    /// "Sat 16 May · 5:00 – 6:00 PM", "Sat 16 May · About 5:00 PM" or the day alone when all-day.
    static func chipText(start: Date, when: ActionDateTime?, approximate: Bool) -> String {
        let day = ZuvanoDateFormatting.dayText(for: start)
        if when?.allDay == true { return day }
        let time = ZuvanoDateFormatting.timeRange(start: start, end: when?.endDate)
        return "\(day)  ·  \(approximate ? "About \(time)" : time)"
    }
}

/// Icon + destination name in `link` type (Figma "Destination").
private struct DestinationLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            configuration.icon.font(.system(size: 17))
            configuration.title.zuvanoTextStyle(.link)
        }
    }
}
