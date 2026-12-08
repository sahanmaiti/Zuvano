import SwiftUI

struct RecentActionItemsView: View {
    let store: RecentActionStore

    @Environment(\.dismiss) private var dismiss
    @State private var editingItem: RecentActionItem?
    @State private var deletionCandidate: RecentActionItem?

    private var items: [RecentActionItem] {
        store.items
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZuvanoSpacing.section) {
                ZuvanoScreenHeader(
                    title: "Previous Actions",
                    subtitle: "Your last 20 items added from Zuvano on this iPhone. Editing or deleting here changes only this list, not Calendar or Reminders."
                )

                if items.isEmpty {
                    Text("Nothing here yet.")
                        .font(.body)
                        .foregroundStyle(ZuvanoColors.secondaryText)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 40)
                } else {
                    VStack(spacing: 0) {
                        ForEach(items) { item in
                            NavigationLink(value: ZuvanoRoute.recentDetail(item)) {
                                RecentActionRow(item: item)
                                    .padding(.vertical, 12)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button {
                                    editingItem = item
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }

                                Button(role: .destructive) {
                                    deletionCandidate = item
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                            .accessibilityAction(named: Text("Edit")) {
                                editingItem = item
                            }
                            .accessibilityAction(named: Text("Delete")) {
                                deletionCandidate = item
                            }

                            if item.id != items.last?.id {
                                Divider()
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous)
                            .fill(ZuvanoColors.cardBackground)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous)
                            .strokeBorder(ZuvanoColors.cardBorder, lineWidth: 0.5)
                    )
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, ZuvanoSpacing.emptyStateVertical)
        }
        .zuvanoContentBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: { dismiss() }) {
                clearRecentsMenu
            }
        }
        .sheet(item: $editingItem) { item in
            RecentActionEditSheet(item: item) { updatedItem in
                store.update(updatedItem)
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .confirmationDialog(
            "Delete \(deletionCandidate?.title ?? "this action")?",
            isPresented: Binding(
                get: { deletionCandidate != nil },
                set: { if !$0 { deletionCandidate = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let deletionCandidate {
                    store.delete(deletionCandidate)
                }
                deletionCandidate = nil
            }
            Button("Cancel", role: .cancel) {
                deletionCandidate = nil
            }
        } message: {
            Text("This removes the action from your recent history.")
        }
    }

    private var clearRecentsMenu: some View {
        Menu {
            Section("Clear For") {
                ForEach(RecentActionClearRange.allCases, id: \.self) { range in
                    Button(role: .destructive) {
                        store.clear(range)
                    } label: {
                        Label(range.title, systemImage: range.systemImage)
                    }
                }
            }
        } label: {
            Label("Clear Recents", systemImage: "trash")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ZuvanoColors.primaryText)
                .frame(minHeight: 40)
                .padding(.horizontal, 14)
                .background(
                    Capsule(style: .continuous)
                        .fill(ZuvanoColors.cardBackground)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(ZuvanoColors.cardBorder, lineWidth: 0.5)
                )
        }
        .disabled(items.isEmpty)
        .accessibilityLabel("Clear Recents")
        .accessibilityHint("Choose a time range of past actions to remove.")
    }

}
