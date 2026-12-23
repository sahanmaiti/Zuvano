import SwiftUI

/// Saved event or reminder (Figma `9:828`, `9:916`, `9:980`, `9:1279`). The local record stores one
/// "when" line, so Date and Time share a row.
struct RecentActionDetailView: View {
    let store: RecentActionStore
    /// The item as it was when the page opened; kept so the page doesn't blank out while it closes after a delete.
    let savedItem: RecentActionItem

    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @State private var showDeletion = false
    @State private var didDelete = false

    private var item: RecentActionItem { store.items.first { $0.id == savedItem.id } ?? savedItem }

    private var isEvent: Bool { item.actionKind == .calendarEvent }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ZuvanoKindBadge(kind: item.actionKind, size: 72)
                    .padding(.top, 64)
                Text(item.title)
                    .zuvanoTextStyle(.section)
                    .foregroundStyle(ZuvanoColors.ink)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 33)

                ZuvanoGroupedCard {
                    if let whenText = item.whenText, !whenText.isEmpty {
                        ZuvanoRow(systemImage: "clock", title: isEvent ? "When" : "Due", value: whenText)
                    }
                    if let location = item.location, !location.isEmpty {
                        ZuvanoRow(systemImage: "mappin", title: "Place", value: location)
                    }
                    ZuvanoRow(systemImage: isEvent ? "calendar" : "bell", title: "Saved to", value: item.destinationName)
                }
                .padding(.top, 49)

                Label("Added \(RecentActionItemsView.dayName(for: item.createdAt).localizedLowercase)", systemImage: "checkmark.circle")
                    .zuvanoTextStyle(.caption)
                    .foregroundStyle(ZuvanoColors.green)
                    .padding(.top, 30)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(ZuvanoColors.paper)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(title: isEvent ? "Saved event" : "Saved reminder", onBack: { dismiss() }) {
                Menu {
                    Button("Edit", systemImage: "pencil") { isEditing = true }
                    Button("Delete", systemImage: "trash", role: .destructive) { showDeletion = true }
                } label: {
                    ZuvanoCircularIcon(systemImage: "ellipsis")
                }
                .buttonStyle(ZuvanoCardButtonStyle())
                .accessibilityLabel("More")
            }
            .background(ZuvanoColors.paper)
        }
        .zuvanoFeedback(.discarded, trigger: didDelete)
        .sheet(isPresented: $isEditing) {
            RecentActionEditSheet(item: item) { updatedItem in
                store.update(updatedItem)
                AccessibilityNotification.Announcement("Updated in Zuvano").post()
            }
        }
        .discardConversationConfirmation(
            isPresented: $showDeletion,
            title: "Delete saved item?",
            message: RecentActionItemsView.deletionMessage(for: item),
            confirmTitle: "Delete",
            cancelTitle: "Cancel",
            onDiscard: {
                store.delete(item)
                didDelete = true
                dismiss()
            }
        )
    }
}
