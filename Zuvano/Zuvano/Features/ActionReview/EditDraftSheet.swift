import SwiftUI

/// Full-screen editor for a single draft, matching the redesigned Event / Details layout.
struct EditDraftView: View {
    let draft: ActionDraftSnapshot
    let hasSourceText: Bool
    let onSave: (ActionDraftSnapshot) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTab = 0
    @State private var title: String
    @State private var actionKind: ActionKind
    @State private var startDate: Date
    @State private var hasStartDate: Bool
    @State private var endDate: Date
    @State private var hasEndDate: Bool
    @State private var dueDate: Date
    @State private var hasDueDate: Bool
    @State private var location: String
    @State private var person: String
    @State private var notes: String
    @State private var isAmbiguous: Bool
    @State private var showDiscardConfirmation = false

    init(draft: ActionDraftSnapshot, hasSourceText: Bool, onSave: @escaping (ActionDraftSnapshot) -> Void) {
        self.draft = draft
        self.hasSourceText = hasSourceText
        self.onSave = onSave
        _title = State(initialValue: draft.title)
        _actionKind = State(initialValue: draft.actionKind)
        _startDate = State(initialValue: draft.when?.startDate ?? .now)
        _hasStartDate = State(initialValue: draft.when?.startDate != nil)
        _endDate = State(initialValue: draft.when?.endDate ?? Date.now.addingTimeInterval(3600))
        _hasEndDate = State(initialValue: draft.when?.endDate != nil)
        _dueDate = State(initialValue: draft.when?.startDate ?? .now)
        _hasDueDate = State(initialValue: draft.when?.startDate != nil)
        _location = State(initialValue: draft.location ?? "")
        _person = State(initialValue: draft.person ?? "")
        _notes = State(initialValue: draft.notes ?? "")
        _isAmbiguous = State(initialValue: draft.ambiguous)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: ZuvanoSpacing.section) {
                    header
                    ZuvanoSegmentedControl(selection: $selectedTab, titles: ["Event", "Details"])
                    ZStack(alignment: .top) {
                        if selectedTab == 0 {
                            eventCard.transition(ZuvanoMotion.replacement)
                        } else {
                            detailsCard.transition(ZuvanoMotion.replacement)
                        }
                    }
                    .animation(reduceMotion ? nil : ZuvanoMotion.emphasis, value: selectedTab)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }

            bottomBar
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .zuvanoContentBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: handleCancel)
        }
        .discardConversationConfirmation(
            isPresented: $showDiscardConfirmation,
            cancelTitle: "Keep Editing",
            onDiscard: { dismiss() }
        )
    }

    private var header: some View {
        VStack(spacing: 12) {
            ZuvanoIconTile(
                systemImage: ZuvanoDraftVisual.symbol(forActionKind: actionKind),
                tint: ZuvanoDraftVisual.tint(forActionKind: actionKind),
                size: 64,
                cornerRadius: ZuvanoRadius.largeTile
            )
            .animation(ZuvanoMotion.emphasis, value: actionKind)
            Text(title.isEmpty ? "Untitled" : title)
                .font(.title.bold())
                .foregroundStyle(ZuvanoColors.primaryText)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    // MARK: Event tab

    private var eventCard: some View {
        VStack(spacing: 0) {
            fieldRow(label: "Title") {
                TextField("Title", text: $title)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(ZuvanoColors.primaryText)
            }
            Divider().padding(.leading, 16)

            VStack(spacing: 0) {
                if actionKind == .calendarEvent {
                    calendarScheduleRows
                } else {
                    reminderScheduleRows
                }
            }
            .animation(reduceMotion ? nil : ZuvanoMotion.content, value: hasStartDate)
            .animation(reduceMotion ? nil : ZuvanoMotion.content, value: hasEndDate)
            .animation(reduceMotion ? nil : ZuvanoMotion.content, value: hasDueDate)

            fieldRow(label: "Location") {
                TextField("Add location", text: $location)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(ZuvanoColors.primaryText)
            }
            Divider().padding(.leading, 16)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Notes")
                        .font(.body)
                        .foregroundStyle(ZuvanoColors.secondaryText)
                    Spacer()
                    Text("\(notes.count)/500")
                        .font(.caption)
                        .foregroundStyle(ZuvanoColors.tertiaryText)
                }
                TextField("Add notes", text: $notes, axis: .vertical)
                    .lineLimit(2...5)
                    .foregroundStyle(ZuvanoColors.primaryText)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)

            VStack(spacing: 0) {
                if actionKind == .calendarEvent && !hasStartDate {
                    validationNote("Add a start time to add this event.")
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : ZuvanoMotion.content, value: hasStartDate)
        }
        .zuvanoCard(padding: 4)
    }

    @ViewBuilder
    private var calendarScheduleRows: some View {
        toggleRow(label: "Set date & time", isOn: $hasStartDate)
        if hasStartDate {
            Divider().padding(.leading, 16)
            datePickerRow(label: "Starts", selection: $startDate)
            Divider().padding(.leading, 16)
            toggleRow(label: "Set end time", isOn: $hasEndDate)
            if hasEndDate {
                Divider().padding(.leading, 16)
                datePickerRow(label: "Ends", selection: $endDate)
            }
        }
        Divider().padding(.leading, 16)
    }

    @ViewBuilder
    private var reminderScheduleRows: some View {
        toggleRow(label: "Set due date", isOn: $hasDueDate)
        if hasDueDate {
            Divider().padding(.leading, 16)
            datePickerRow(label: "Due", selection: $dueDate)
        }
        Divider().padding(.leading, 16)
    }

    // MARK: Details tab

    private var detailsCard: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Type")
                    .font(.body)
                    .foregroundStyle(ZuvanoColors.secondaryText)
                Spacer()
                Picker("Type", selection: $actionKind) {
                    Text("Calendar Event").tag(ActionKind.calendarEvent)
                    Text("Reminder").tag(ActionKind.reminder)
                }
                .labelsHidden()
                .tint(ZuvanoColors.accent)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            Divider().padding(.leading, 16)

            fieldRow(label: "Person") {
                TextField("Add person", text: $person)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(ZuvanoColors.primaryText)
            }
            Divider().padding(.leading, 16)

            toggleRow(label: "Time is approximate", isOn: $isAmbiguous)

            if let raw = draft.when?.rawExpression, !raw.isEmpty {
                Divider().padding(.leading, 16)
                detailStaticRow(label: "Original", value: raw)
            }

            if !draft.sourcePhrase.isEmpty {
                Divider().padding(.leading, 16)
                detailStaticRow(label: "From", value: "“\(draft.sourcePhrase)”")
            }

            if hasSourceText {
                Divider().padding(.leading, 16)
                NavigationLink(value: ZuvanoRoute.sourceText) {
                    HStack {
                        Text("View Source Text")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(ZuvanoColors.accent)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(ZuvanoColors.tertiaryText)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.plain)
            }
        }
        .zuvanoCard(padding: 4)
    }

    // MARK: Row builders

    private func fieldRow<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Text(label)
                .font(.body)
                .foregroundStyle(ZuvanoColors.secondaryText)
            Spacer(minLength: 16)
            content()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private func toggleRow(label: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(label)
                .font(.body)
                .foregroundStyle(ZuvanoColors.primaryText)
        }
        .tint(ZuvanoColors.accent)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func datePickerRow(label: String, selection: Binding<Date>) -> some View {
        DatePicker(selection: selection) {
            Text(label)
                .font(.body)
                .foregroundStyle(ZuvanoColors.primaryText)
        }
        .tint(ZuvanoColors.accent)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    private func detailStaticRow(label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.body)
                .foregroundStyle(ZuvanoColors.secondaryText)
            Spacer(minLength: 16)
            Text(value)
                .font(.body)
                .foregroundStyle(ZuvanoColors.primaryText)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private func validationNote(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.circle")
            .font(.footnote)
            .foregroundStyle(ZuvanoColors.error)
            .labelStyle(.titleAndIcon)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
    }

    // MARK: Bottom bar

    private var bottomBar: some View {
        HStack(spacing: 12) {
            Button("Cancel", action: handleCancel)
                .buttonStyle(ZuvanoSecondaryButtonStyle())
                .frame(maxWidth: 140)
            Button("Save Changes", action: save)
                .buttonStyle(ZuvanoPrimaryButtonStyle())
                .disabled(!hasUnsavedChanges)
                .opacity(hasUnsavedChanges ? 1 : 0.4)
                .animation(ZuvanoMotion.emphasis, value: hasUnsavedChanges)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
    }

    private func handleCancel() {
        if hasUnsavedChanges {
            showDiscardConfirmation = true
        } else {
            dismiss()
        }
    }

    // MARK: Save

    private var hasUnsavedChanges: Bool {
        title != draft.title
            || actionKind != draft.actionKind
            || location != (draft.location ?? "")
            || person != (draft.person ?? "")
            || notes != (draft.notes ?? "")
            || isAmbiguous != draft.ambiguous
            || scheduleChanged
    }

    private var scheduleChanged: Bool {
        if actionKind == .calendarEvent {
            let originalHasStart = draft.when?.startDate != nil
            if hasStartDate != originalHasStart { return true }
            if hasStartDate, let originalStart = draft.when?.startDate, startDate != originalStart {
                return true
            }
            let originalHasEnd = draft.when?.endDate != nil
            if hasEndDate != originalHasEnd { return true }
            if hasEndDate, let originalEnd = draft.when?.endDate, endDate != originalEnd {
                return true
            }
            return false
        }

        let originalHasDue = draft.when?.startDate != nil
        if hasDueDate != originalHasDue { return true }
        if hasDueDate, let originalDue = draft.when?.startDate, dueDate != originalDue {
            return true
        }
        return false
    }

    private func save() {
        let keepAmbiguous = isAmbiguous
        let when: ActionDateTime?
        if actionKind == .calendarEvent {
            when = hasStartDate
                ? ActionDateTime(
                    rawExpression: draft.when?.rawExpression ?? "",
                    startDate: startDate,
                    endDate: hasEndDate ? endDate : nil,
                    allDay: draft.when?.allDay == true && !scheduleChanged,
                    ambiguous: keepAmbiguous
                )
                : ActionDateTime(
                    rawExpression: draft.when?.rawExpression ?? "",
                    ambiguous: keepAmbiguous
                )
        } else {
            when = hasDueDate
                ? ActionDateTime(
                    rawExpression: draft.when?.rawExpression ?? "",
                    startDate: dueDate,
                    allDay: draft.when?.allDay == true && !scheduleChanged,
                    ambiguous: keepAmbiguous
                )
                : nil
        }

        let updated = ActionDraftSnapshot(
            id: draft.id,
            intakeID: draft.intakeID,
            intentKind: draft.intentKind,
            actionKind: actionKind,
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            sourcePhrase: draft.sourcePhrase,
            when: when,
            location: location.isEmpty ? nil : location,
            person: person.isEmpty ? nil : person,
            notes: notes.isEmpty ? nil : notes,
            confidence: draft.confidence,
            ambiguous: keepAmbiguous,
            confirmationState: draft.confirmationState,
            executionState: draft.executionState,
            nativeIdentifier: draft.nativeIdentifier,
            executionError: draft.executionError,
            createdAt: draft.createdAt,
            updatedAt: .now
        )
        onSave(updated)
        dismiss()
    }
}
