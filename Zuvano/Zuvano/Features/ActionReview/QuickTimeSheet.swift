import SwiftUI

/// Quick time correction (D6; Figma `94:20682` event, `94:20754` reminder): nudge the start by half an
/// hour without opening the full editor. An event keeps its length. Saves through `updateDraft`.
struct QuickTimeSheet: View {
    let draft: ActionDraftSnapshot
    let onApply: (ActionDraftSnapshot) -> Void
    /// Opens the full editor for any time the three choices don't cover.
    let onOtherTime: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected: Date

    private let start: Date
    private var isEvent: Bool { draft.actionKind == .calendarEvent }
    private var duration: TimeInterval? {
        guard let end = draft.when?.endDate, end > start else { return nil }
        return end.timeIntervalSince(start)
    }

    init(draft: ActionDraftSnapshot, onApply: @escaping (ActionDraftSnapshot) -> Void, onOtherTime: @escaping () -> Void) {
        self.draft = draft
        self.onApply = onApply
        self.onOtherTime = onOtherTime
        let start = draft.when?.startDate ?? .now
        self.start = start
        _selected = State(initialValue: start)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                Text(isEvent ? "Event time" : "Reminder time")
                    .zuvanoTextStyle(.section)
                    .foregroundStyle(ZuvanoColors.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                ZuvanoCircularButton(systemImage: "xmark") { dismiss() }
                    .accessibilityLabel("Close")
            }

            HStack(spacing: 14) {
                ZuvanoKindBadge(kind: draft.actionKind)
                VStack(alignment: .leading, spacing: 2) {
                    Text(draft.title)
                        .zuvanoTextStyle(.button)
                        .foregroundStyle(ZuvanoColors.ink)
                    Text(start.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                        .zuvanoTextStyle(.small)
                        .foregroundStyle(ZuvanoColors.body)
                }
            }
            .accessibilityElement(children: .combine)
            .padding(.top, 14)

            Text(isEvent ? "Start time" : "Remind me at")
                .zuvanoTextStyle(.medium)
                .foregroundStyle(ZuvanoColors.ink)
                .padding(.top, 24)

            VStack(spacing: 0) {
                ForEach(Array(Self.options(around: start).enumerated()), id: \.element) { index, option in
                    if index > 0 { Divider().overlay(ZuvanoColors.line).padding(.leading, 20) }
                    Button { selected = option } label: {
                        HStack {
                            Text(ZuvanoDateFormatting.time(for: option))
                                .zuvanoTextStyle(.medium)
                                .foregroundStyle(ZuvanoColors.ink)
                            Spacer()
                            if option == selected {
                                ZuvanoSelectionMark(isSelected: true)
                                    .transition(ZuvanoMotion.checkmark(reduced: reduceMotion))
                            }
                        }
                        .padding(.horizontal, 20)
                        .frame(minHeight: 54)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(option == selected ? .isSelected : [])
                }
                Divider().overlay(ZuvanoColors.line).padding(.leading, 20)
                Button {
                    onOtherTime()
                    dismiss()
                } label: {
                    HStack {
                        Text("Other time…").zuvanoTextStyle(.medium).foregroundStyle(ZuvanoColors.link)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(ZuvanoColors.hint)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 20)
                    .frame(minHeight: 54)
                    .contentShape(Rectangle())
                }
                .buttonStyle(ZuvanoCardButtonStyle())
                .accessibilityHint("Opens the editor.")
            }
            .background(ZuvanoColors.card, in: RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous))
            .padding(.top, 10)

            Text("\(Text(isEvent ? "Event  " : "Due at  ").foregroundStyle(ZuvanoColors.body))\(Text(ZuvanoDateFormatting.timeRange(start: selected, end: duration.map { selected + $0 })).foregroundStyle(ZuvanoColors.link))")
                .zuvanoTextStyle(.medium)
                .contentTransition(reduceMotion ? .opacity : .numericText(value: selected.timeIntervalSinceReferenceDate))
                .frame(maxWidth: .infinity)
                .padding(.top, 22)

            Button("Apply", action: apply)
                .buttonStyle(ZuvanoPrimaryButtonStyle(isEnabled: selected != start))
                .disabled(selected == start)
                .padding(.top, 20)

            Text(footnote)
                .zuvanoTextStyle(.meta)
                .foregroundStyle(ZuvanoColors.body)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .padding(.top, 14)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 24)
        .padding(.top, 28)
        .animation(reduceMotion ? ZuvanoMotion.fade : ZuvanoMotion.selection, value: selected)
        .zuvanoFeedback(.selection, trigger: selected)
        .zuvanoFittedSheet()
    }

    private var footnote: String {
        guard isEvent else { return "Only this reminder will change." }
        guard let duration else { return "Only this event will change." }
        let length = Duration.seconds(duration).formatted(.units(allowed: [.hours, .minutes], width: .wide))
        return "The event stays \(length) long."
    }

    private func apply() {
        guard selected != start, let when = draft.when else { return }
        // The user picked an exact time, so it is no longer approximate.
        let updated = ActionDraftSnapshot(
            id: draft.id,
            intakeID: draft.intakeID,
            intentKind: draft.intentKind,
            actionKind: draft.actionKind,
            title: draft.title,
            sourcePhrase: draft.sourcePhrase,
            when: ActionDateTime(
                rawExpression: when.rawExpression,
                startDate: selected,
                endDate: duration.map { selected + $0 },
                allDay: false,
                ambiguous: false
            ),
            location: draft.location,
            person: draft.person,
            notes: draft.notes,
            confidence: draft.confidence,
            ambiguous: false,
            confirmationState: draft.confirmationState,
            executionState: draft.executionState,
            nativeIdentifier: draft.nativeIdentifier,
            executionError: draft.executionError,
            createdAt: draft.createdAt,
            updatedAt: .now
        )
        onApply(updated)
        dismiss()
    }

    /// Half an hour either side of the current start, as in Figma.
    nonisolated static func options(around start: Date) -> [Date] {
        [-1800, 0, 1800].map { start.addingTimeInterval($0) }
    }
}
