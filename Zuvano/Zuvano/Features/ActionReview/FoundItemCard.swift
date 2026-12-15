import SwiftUI

struct FoundItemCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    let draft: ActionDraftSnapshot
    let onSkip: () -> Void
    let onRestore: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            NavigationLink(value: ZuvanoRoute.actionDetail(draft.id)) {
                HStack(spacing: 14) {
                    if !typeSize.isAccessibilitySize {
                        ZuvanoIconTile(
                            systemImage: ZuvanoDraftVisual.symbol(for: draft),
                            tint: ZuvanoDraftVisual.tint(for: draft)
                        )
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        if typeSize.isAccessibilitySize {
                            Text(draft.actionKind == .calendarEvent ? "Event" : "Reminder")
                                .font(.caption)
                                .foregroundStyle(ZuvanoColors.secondaryText)
                        }
                        Text(draft.title.isEmpty ? "Untitled" : draft.title)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(ZuvanoColors.primaryText)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                            .multilineTextAlignment(.leading)

                        if let subtitle = subtitleLine {
                            Text(subtitle)
                                .font(.subheadline)
                                .foregroundStyle(ZuvanoColors.secondaryText)
                                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                                .multilineTextAlignment(.leading)
                        }

                        if let status = statusLine {
                            Text(status)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(ZuvanoColors.primaryText)
                                .multilineTextAlignment(.leading)
                                .transition(.opacity)
                        }

                        if let warning = warningLine {
                            Label(warning, systemImage: "exclamationmark.circle")
                                .font(.caption)
                                .foregroundStyle(ZuvanoColors.error)
                                .labelStyle(.titleAndIcon)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(ZuvanoCardButtonStyle())
            .accessibilityLabel(accessibilityLabel)
            .accessibilityHint("Opens this item.")

            ZStack {
                trailingAccessory
            }
            .frame(minWidth: 44, minHeight: 44)
            .animation(reduceMotion ? ZuvanoMotion.fade : ZuvanoMotion.completion, value: isExecuted)
        }
        .zuvanoCard()
        .opacity(isExcluded ? 0.82 : 1)
        .animation(reduceMotion ? ZuvanoMotion.fade : ZuvanoMotion.selection, value: isExcluded)
        .animation(reduceMotion ? nil : ZuvanoMotion.content, value: statusLine)
        .animation(reduceMotion ? nil : ZuvanoMotion.content, value: warningLine)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var trailingAccessory: some View {
        if isExecuted {
            Image(systemName: "checkmark.circle.fill")
                .font(.title2)
                .foregroundStyle(ZuvanoColors.success)
                .transition(ZuvanoMotion.checkmark(reduced: reduceMotion))
                .accessibilityHidden(true)
        } else if isExecuting {
            ProgressView()
                .controlSize(.small)
                .accessibilityHidden(true)
        } else if isFailed {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.title2)
                .foregroundStyle(ZuvanoColors.error)
                .accessibilityHidden(true)
        } else if canToggle {
            Button(action: performToggle) {
                Image(systemName: isIncluded ? "checkmark.circle.fill" : "circle")
                    .font(.title)
                    .contentTransition(reduceMotion ? .opacity : .symbolEffect(.replace))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .foregroundStyle(isIncluded ? AnyShapeStyle(ZuvanoColors.primaryText) : AnyShapeStyle(ZuvanoColors.secondaryText))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(toggleActionName) \(draft.title)")
            .accessibilityValue(isIncluded ? "Included" : "Excluded")
        } else {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title3)
                .foregroundStyle(ZuvanoColors.warning)
                .accessibilityHidden(true)
        }
    }

    private func performToggle() {
        guard canToggle else { return }
        if isIncluded { onSkip() } else { onRestore() }
    }

    // MARK: State

    private var isExecuted: Bool {
        draft.confirmationState == .confirmed && draft.executionState == .executed && draft.nativeIdentifier != nil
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

    private var statusLine: String? {
        let destination = draft.actionKind == .calendarEvent ? "Calendar" : "Reminders"
        if isExecuted { return "Added to \(destination)" }
        if isExecuting { return "Adding to \(destination)…" }
        if DraftExecutionEligibility.requiresCheckingDestination(draft) { return "Check \(destination)" }
        if isFailed {
            return draft.executionError == .persistenceFailed ? "Couldn’t save changes" : "Couldn’t add to \(destination)"
        }
        return nil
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
        if let statusLine { parts.append(statusLine) }
        else if isExcluded { parts.append("Not included") }
        else if isIncluded { parts.append("Included") }
        else if let warning = warningLine { parts.append(warning) }
        return parts.joined(separator: ". ")
    }
}
