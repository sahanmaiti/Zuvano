import SwiftUI

/// Full-screen editor for one draft (Figma `8:846` event, `8:927` reminder, `43:4783` details, `43:4929` unsaved,
/// `43:5014` discard, `43:5104` no due date, `43:5180` missing title, `43:5281` invalid end).
struct EditDraftView: View {
    let draft: ActionDraftSnapshot
    let hasSourceText: Bool
    let onSave: (ActionDraftSnapshot) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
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
    @FocusState private var isTyping: Bool

    init(draft: ActionDraftSnapshot, hasSourceText: Bool, onSave: @escaping (ActionDraftSnapshot) -> Void) {
        self.draft = draft
        self.hasSourceText = hasSourceText
        self.onSave = onSave
        _title = State(initialValue: draft.title)
        _actionKind = State(initialValue: draft.actionKind)
        _startDate = State(initialValue: draft.when?.startDate ?? .now)
        _hasStartDate = State(initialValue: draft.when?.startDate != nil)
        _endDate = State(initialValue: draft.when?.endDate ?? (draft.when?.startDate ?? .now).addingTimeInterval(3600))
        _hasEndDate = State(initialValue: draft.when?.endDate != nil)
        _dueDate = State(initialValue: draft.when?.startDate ?? .now)
        _hasDueDate = State(initialValue: draft.when?.startDate != nil)
        _location = State(initialValue: draft.location ?? "")
        _person = State(initialValue: draft.person ?? "")
        _notes = State(initialValue: draft.notes ?? "")
        _isAmbiguous = State(initialValue: draft.ambiguous)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ZuvanoSegmentedControl(selection: $selectedTab, titles: [isEvent ? "Event" : "Reminder", "Details"])
                    .padding(.top, 12)
                ZStack(alignment: .top) {
                    if selectedTab == 0 {
                        scheduleTab.transition(ZuvanoMotion.replacement)
                    } else {
                        detailsTab.transition(ZuvanoMotion.replacement)
                    }
                }
                .animation(reduceMotion ? nil : ZuvanoMotion.emphasis, value: selectedTab)
                .padding(.top, 24)

                // At accessibility sizes a pinned footer would cover most of the screen.
                if typeSize.isAccessibilitySize {
                    bottomBar.padding(.horizontal, -24).padding(.top, 24)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ZuvanoColors.paper)
        .toolbar(.hidden, for: .navigationBar)
        .zuvanoSwipeBack(isEnabled: !hasUnsavedChanges)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(title: isEvent ? "Edit event" : "Edit reminder", onBack: handleCancel, backSystemImage: "xmark")
                .background(ZuvanoColors.paper)
        }
        .safeAreaInset(edge: .bottom) {
            if !typeSize.isAccessibilitySize { bottomBar }
        }
        .discardConversationConfirmation(
            isPresented: $showDiscardConfirmation,
            title: "Discard changes?",
            message: "Your original draft will stay as it was.",
            confirmTitle: "Discard",
            cancelTitle: "Keep editing",
            onDiscard: { dismiss() }
        )
    }

    private var isEvent: Bool { actionKind == .calendarEvent }

    // MARK: Event / Reminder tab

    private var scheduleTab: some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Title")
                    .zuvanoTextStyle(.caption)
                    .foregroundStyle(ZuvanoColors.body)
                    .accessibilityHidden(true)
                TextField("Enter a title", text: $title, axis: .vertical)
                    .zuvanoTextStyle(.medium)
                    .foregroundStyle(ZuvanoColors.ink)
                    .submitLabel(.done)
                    .focused($isTyping)
                    .accessibilityLabel("Title")
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .zuvanoOutlinedCard()

            ZuvanoGroupedCard {
                if isEvent {
                    toggleRow("calendar", "Set date and time", isOn: $hasStartDate)
                    if hasStartDate {
                        dateRow("Starts", selection: $startDate)
                        toggleRow("clock", "Set end time", isOn: $hasEndDate)
                        if hasEndDate {
                            dateRow("Ends", selection: $endDate, isInvalid: concern == .invalidEndTime)
                        }
                    }
                } else {
                    toggleRow("calendar", "Set due date", isOn: $hasDueDate)
                    if hasDueDate {
                        dateRow("Due", selection: $dueDate)
                    }
                }
                textRow("mappin.and.ellipse", "Location", placeholder: "Add location", text: $location)
            }
            .animation(reduceMotion ? nil : ZuvanoMotion.content, value: hasStartDate)
            .animation(reduceMotion ? nil : ZuvanoMotion.content, value: hasEndDate)
            .animation(reduceMotion ? nil : ZuvanoMotion.content, value: hasDueDate)
            .onChange(of: startDate) { old, new in
                endDate = Self.endDate(endDate, movedWithStartFrom: old, to: new)
            }

            if let notice {
                ZuvanoNoticeCard(systemImage: notice.isWarning ? "exclamationmark.triangle" : "info.circle",
                                 text: notice.text, isWarning: notice.isWarning)
                    .transition(ZuvanoMotion.reveal(reduced: reduceMotion))
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Notes")
                        .zuvanoTextStyle(.caption)
                        .foregroundStyle(ZuvanoColors.body)
                    Spacer()
                    Text("\(notes.count) / 500")
                        .zuvanoTextStyle(.meta)
                        .foregroundStyle(notes.count > 500 ? ZuvanoColors.error : ZuvanoColors.hint)
                        .accessibilityLabel("\(notes.count) of 500 characters")
                }
                TextField("Add notes", text: $notes, axis: .vertical)
                    .lineLimit(2...6)
                    .zuvanoTextStyle(.detail)
                    .foregroundStyle(ZuvanoColors.ink)
                    .focused($isTyping)
                    .accessibilityLabel("Notes")
            }
            .padding(16)
            .zuvanoOutlinedCard()

        }
        .animation(reduceMotion ? nil : ZuvanoMotion.content, value: notice?.text)
    }

    /// The one thing to fix before this draft can be added, or a reassurance for a reminder without a date.
    private var notice: (text: String, isWarning: Bool)? {
        let noun = isEvent ? "event" : "reminder"
        switch concern {
        case .needsTitle: return ("Add a title before creating this \(noun).", true)
        case .needsStartTime: return ("Add a start time before creating this event.", true)
        case .invalidEndTime: return ("Choose an end time after the start.", true)
        case .ready, .ambiguousReady:
            return !isEvent && !hasDueDate ? ("A reminder can be added without a due date.", false) : nil
        }
    }

    private var concern: DraftValidationConcern {
        DraftValidator.validationConcern(for: editedDraft)
    }

    // MARK: Details tab

    private var detailsTab: some View {
        VStack(spacing: 16) {
            ZuvanoGroupedCard {
                ZuvanoRow(systemImage: isEvent ? "calendar" : "bell", title: "Type", minHeight: 52) {
                    Picker("Type", selection: $actionKind) {
                        Text("Calendar event").tag(ActionKind.calendarEvent)
                        Text("Reminder").tag(ActionKind.reminder)
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .tint(ZuvanoColors.body)
                    .accessibilityLabel("Type")
                }
                textRow("person", "Person", placeholder: "Add person", text: $person)
                toggleRow("clock", "Approximate time", isOn: $isAmbiguous)
            }

            let raw = draft.when?.rawExpression ?? ""
            if !raw.isEmpty || !draft.sourcePhrase.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(raw.isEmpty ? "From the message" : "Original time")
                        .zuvanoTextStyle(.caption)
                        .foregroundStyle(ZuvanoColors.body)
                    if !raw.isEmpty {
                        Text(raw)
                            .zuvanoTextStyle(.button)
                            .foregroundStyle(ZuvanoColors.ink)
                    }
                    if !draft.sourcePhrase.isEmpty {
                        Text("“\(draft.sourcePhrase)”")
                            .zuvanoTextStyle(.small)
                            .foregroundStyle(ZuvanoColors.body)
                            .padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(16)
                .zuvanoOutlinedCard()
                .accessibilityElement(children: .combine)
            }

            if hasSourceText {
                NavigationLink("View original message", value: ZuvanoRoute.sourceText)
                    .buttonStyle(ZuvanoTextButtonStyle())
                    .frame(minHeight: 44)
            }
        }
    }

    // MARK: Rows

    private func toggleRow(_ icon: String, _ title: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 10) {
            rowIcon(icon)
            Toggle(isOn: isOn) {
                Text(title)
                    .zuvanoTextStyle(.medium)
                    .foregroundStyle(ZuvanoColors.ink)
            }
            .tint(ZuvanoColors.primary)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
    }

    /// Native compact `DatePicker`; an invalid end turns red with the notice below the card (Figma `43:5281`).
    private func dateRow(_ title: String, selection: Binding<Date>, isInvalid: Bool = false) -> some View {
        let label = Text(title)
            .zuvanoTextStyle(.medium)
            .foregroundStyle(isInvalid ? ZuvanoColors.error : ZuvanoColors.ink)
        let picker = DatePicker(selection: selection) { label }
            .tint(ZuvanoColors.link)
            .accessibilityHint(isInvalid ? "Choose an end time after the start." : "")
        return Group {
            // At accessibility sizes the pickers need the full width, so the label sits above them.
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        rowIcon("clock", color: isInvalid ? ZuvanoColors.error : ZuvanoColors.link)
                        label.accessibilityHidden(true)
                    }
                    picker.labelsHidden()
                }
                .padding(.vertical, 10)
            } else {
                HStack(spacing: 10) {
                    rowIcon("clock", color: isInvalid ? ZuvanoColors.error : ZuvanoColors.link)
                    picker
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
    }

    private func textRow(_ icon: String, _ title: String, placeholder: String, text: Binding<String>) -> some View {
        ZuvanoRow(systemImage: icon, title: title, minHeight: 52) {
            TextField(placeholder, text: text)
                .zuvanoTextStyle(.small)
                .foregroundStyle(ZuvanoColors.body)
                .multilineTextAlignment(.trailing)
                .focused($isTyping)
                .accessibilityLabel(title)
        }
    }

    private func rowIcon(_ name: String, color: Color = ZuvanoColors.link) -> some View {
        Image(systemName: name)
            .font(.system(size: 18))
            .foregroundStyle(color)
            .frame(width: 19)
            .accessibilityHidden(true)
    }

    // MARK: Bottom bar

    private var bottomBar: some View {
        VStack(spacing: 4) {
            Button("Save changes", action: save)
                .buttonStyle(ZuvanoPrimaryButtonStyle(isEnabled: hasUnsavedChanges))
                .disabled(!hasUnsavedChanges)
                .accessibilityHint(hasUnsavedChanges ? "" : "Change something to save.")
            // Above the keyboard there is little room, and the close button at the top does the same.
            if !isTyping || typeSize.isAccessibilitySize {
                Button("Cancel", action: handleCancel)
                    .buttonStyle(ZuvanoTextButtonStyle(color: ZuvanoColors.ink))
                    .frame(minHeight: 44)
                    .transition(ZuvanoMotion.replacement)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, isTyping ? 8 : 0)
        .background(ZuvanoColors.paper)
        .animation(reduceMotion ? nil : ZuvanoMotion.content, value: isTyping)
    }

    /// Moving the start keeps the event's length. An end that was already wrong stays put, so moving the start can fix it.
    nonisolated static func endDate(_ end: Date, movedWithStartFrom old: Date, to new: Date) -> Date {
        end > old ? end.addingTimeInterval(new.timeIntervalSince(old)) : end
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
        onSave(editedDraft)
        dismiss()
    }

    /// The draft as currently edited; drives both Save and the validation notice.
    private var editedDraft: ActionDraftSnapshot {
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

        return ActionDraftSnapshot(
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
    }
}
