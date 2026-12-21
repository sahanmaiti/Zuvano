import SwiftUI

/// A focused editor for a saved Recent action. Changes update only Zuvano's private history record.
struct RecentActionEditSheet: View {
    let item: RecentActionItem
    let onSave: (RecentActionItem) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var title: String
    @State private var whenText: String
    @State private var location: String
    @State private var showDiscardConfirmation = false

    init(item: RecentActionItem, onSave: @escaping (RecentActionItem) -> Void) {
        self.item = item
        self.onSave = onSave
        _title = State(initialValue: item.title)
        _whenText = State(initialValue: item.whenText ?? "")
        _location = State(initialValue: item.location ?? "")
    }

    var body: some View {
        VStack(spacing: 0) {
            editorTopBar
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ZuvanoNoticeCard(
                        systemImage: "lock",
                        text: item.actionKind == .calendarEvent
                            ? "Changes stay in Zuvano. Your Calendar event will stay as it is."
                            : "Changes stay in Zuvano. Your reminder in Reminders will stay as it is."
                    )
                    fieldsCard
                        .padding(.top, 14)
                    if titleIsBlank {
                        Text("Enter a title to save.")
                            .zuvanoTextStyle(.small)
                            .foregroundStyle(ZuvanoColors.error)
                            .padding(.top, 14)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ZuvanoColors.paper)
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
        // Swiping down with edits would drop them silently; Cancel asks first.
        .interactiveDismissDisabled(hasUnsavedChanges)
        .discardConversationConfirmation(
            isPresented: $showDiscardConfirmation,
            title: "Discard changes?",
            message: "The saved item in Zuvano won’t change.",
            cancelTitle: "Keep editing",
            onDiscard: { dismiss() }
        )
    }

    /// Figma `64:5190`: Cancel, title, Save as a sheet navigation bar. At accessibility sizes the title
    /// moves under the buttons so the three never overlap.
    private var editorTopBar: some View {
        let title = Text("Edit saved item")
            .zuvanoTextStyle(.button)
            .foregroundStyle(ZuvanoColors.ink)
            .accessibilityAddTraits(.isHeader)
        let buttons = HStack {
            Button("Cancel", action: cancel)
                .buttonStyle(ZuvanoTextButtonStyle())
            Spacer()
            Button("Save", action: save)
                .buttonStyle(ZuvanoTextButtonStyle(color: canSave ? ZuvanoColors.link : ZuvanoColors.hint))
                .disabled(!canSave)
        }
        return Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) { buttons; title }
            } else {
                ZStack { title; buttons }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 8)
    }

    private var fieldsCard: some View {
        ZuvanoGroupedCard {
            field("Title", placeholder: "Enter a title", text: $title)
            field("When", placeholder: "Add timing", text: $whenText)
            field("Location", placeholder: "Add location", text: $location)
        }
    }

    private func field(_ label: String, placeholder: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .zuvanoTextStyle(.meta)
                .foregroundStyle(ZuvanoColors.body)
            TextField(placeholder, text: text, axis: .vertical)
                .zuvanoTextStyle(.copy)
                .foregroundStyle(ZuvanoColors.ink)
                .accessibilityLabel(label)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private var titleIsBlank: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var canSave: Bool {
        hasUnsavedChanges && !titleIsBlank
    }

    private var hasUnsavedChanges: Bool {
        title != item.title
            || whenText != (item.whenText ?? "")
            || location != (item.location ?? "")
    }

    private func cancel() {
        if hasUnsavedChanges {
            showDiscardConfirmation = true
        } else {
            dismiss()
        }
    }

    private func save() {
        var updatedItem = item
        updatedItem.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        updatedItem.whenText = optionalText(whenText)
        updatedItem.location = optionalText(location)
        onSave(updatedItem)
        dismiss()
    }

    private func optionalText(_ value: String) -> String? {
        let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedValue.isEmpty ? nil : trimmedValue
    }
}
