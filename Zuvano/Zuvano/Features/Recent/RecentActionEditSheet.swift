import SwiftUI

/// A focused editor for a saved Recent action. Changes update only Zuvano's private history record.
struct RecentActionEditSheet: View {
    let item: RecentActionItem
    let onSave: (RecentActionItem) -> Void

    @Environment(\.dismiss) private var dismiss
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
                .padding(.top, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: ZuvanoSpacing.section) {
                    ZuvanoScreenHeader(
                        title: "Edit Action",
                        subtitle: "Update the details saved in your recent history."
                    )

                    fieldsCard
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .zuvanoContentBackground()
        .confirmationDialog(
            "Discard changes?",
            isPresented: $showDiscardConfirmation,
            titleVisibility: .visible
        ) {
            Button("Discard", role: .destructive) { dismiss() }
            Button("Keep Editing", role: .cancel) {}
        }
    }

    private var editorTopBar: some View {
        HStack {
            Button("Cancel", action: cancel)
                .font(.body.weight(.medium))
                .foregroundStyle(ZuvanoColors.primaryText)
                .frame(minHeight: 44)

            Spacer()

            Button("Save", action: save)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color(.systemBackground))
                .padding(.horizontal, 18)
                .frame(minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: ZuvanoRadius.button, style: .continuous)
                        .fill(ZuvanoColors.primaryText)
                )
                .disabled(!canSave)
                .opacity(canSave ? 1 : 0.4)
                .animation(ZuvanoMotion.emphasis, value: canSave)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }

    private var fieldsCard: some View {
        VStack(spacing: 0) {
            fieldRow(label: "Title") {
                TextField("Title", text: $title)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(ZuvanoColors.primaryText)
            }
            Divider().padding(.leading, 16)

            fieldRow(label: "When") {
                TextField("Add timing", text: $whenText)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(ZuvanoColors.primaryText)
            }
            Divider().padding(.leading, 16)

            fieldRow(label: "Location") {
                TextField("Add location", text: $location)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(ZuvanoColors.primaryText)
            }
        }
        .zuvanoCard(padding: 4)
    }

    private func fieldRow<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(label)
                .font(.body)
                .foregroundStyle(ZuvanoColors.secondaryText)

            Spacer(minLength: 0)

            content()
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var canSave: Bool {
        hasUnsavedChanges && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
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
