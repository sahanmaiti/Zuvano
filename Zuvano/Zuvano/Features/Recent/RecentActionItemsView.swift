import SwiftUI

/// Recently saved (Figma `9:743`, `9:1164`, `9:1877`; empty `64:6040`). Edits and deletes change only
/// Zuvano's local copy; Calendar and Reminders are never touched from here.
struct RecentActionItemsView: View {
    let store: RecentActionStore

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    @State private var removalCount = 0
    @State private var editingItem: RecentActionItem?
    /// Kept after the sheet closes so its message doesn't blank out while it slides away.
    @State private var deletionCandidate: RecentActionItem?
    @State private var showDeletion = false
    @State private var showClearHistory = false
    @State private var didUpdate = false

    private var items: [RecentActionItem] { store.items }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ZuvanoScreenHeader(title: "Recently saved", subtitle: "Items you’ve added through Zuvano.")
                    .padding(.top, 14)

                if items.isEmpty {
                    emptyState
                        .padding(.top, 120)
                        .transition(ZuvanoMotion.reveal(reduced: reduceMotion))
                } else {
                    ForEach(Self.sections(for: items), id: \.title) { section in
                        // Uppercased in the string: `.textCase` hides the scalable font from accessibility
                        // (the audit reports "Dynamic Type partially unsupported").
                        Text(section.title.localizedUppercase)
                            .zuvanoTextStyle(.overline)
                            .foregroundStyle(ZuvanoColors.hint)
                            .accessibilityLabel(section.title)
                            .accessibilityAddTraits(.isHeader)
                            .padding(.top, 35)
                            .padding(.bottom, 13)
                        ForEach(section.items) { item in
                            row(item)
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .animation(reduceMotion ? nil : ZuvanoMotion.card, value: items.map(\.id))
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(ZuvanoColors.paper)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: { dismiss() }) {
                Button("Clear") { showClearHistory = true }
                    .buttonStyle(ZuvanoTextButtonStyle(color: items.isEmpty ? ZuvanoColors.hint : ZuvanoColors.link))
                    .frame(minWidth: 72)
                    .disabled(items.isEmpty)
                    .accessibilityLabel("Clear history")
                    .accessibilityHint("Choose a time range of saved items to remove from Zuvano.")
            }
            .background(ZuvanoColors.paper)
        }
        .safeAreaInset(edge: .bottom) { footer }
        .zuvanoFeedback(.discarded, trigger: removalCount)
        .sheet(item: $editingItem) { item in
            RecentActionEditSheet(item: item) { updatedItem in
                store.update(updatedItem)
                didUpdate = true
                AccessibilityNotification.Announcement("Updated in Zuvano").post()
            }
        }
        .sheet(isPresented: $showClearHistory) {
            RecentClearHistorySheet(onClear: { range in removeItems { store.clear(range) } })
        }
        .discardConversationConfirmation(
            isPresented: $showDeletion,
            title: "Delete saved item?",
            message: deletionCandidate.map(Self.deletionMessage),
            confirmTitle: "Delete",
            cancelTitle: "Cancel",
            onDiscard: {
                if let deletionCandidate { removeItems { store.delete(deletionCandidate) } }
            }
        )
    }

    private func row(_ item: RecentActionItem) -> some View {
        VStack(spacing: 0) {
            NavigationLink(value: ZuvanoRoute.recentDetail(item)) {
                RecentActionRow(item: item)
            }
            .buttonStyle(ZuvanoCardButtonStyle())
            .contextMenu {
                Button("Edit", systemImage: "pencil") { editingItem = item }
                Button("Delete", systemImage: "trash", role: .destructive) { deletionCandidate = item; showDeletion = true }
            }
            .accessibilityAction(named: Text("Edit")) { editingItem = item }
            .accessibilityAction(named: Text("Delete")) { deletionCandidate = item; showDeletion = true }

            Rectangle()
                .fill(ZuvanoColors.line)
                .frame(height: 1)
                .padding(.leading, 60)
        }
        .transition(.opacity)
    }

    @ViewBuilder
    private var footer: some View {
        if !items.isEmpty {
            Group {
                if didUpdate {
                    Text("Updated in Zuvano")
                        .foregroundStyle(ZuvanoColors.green)
                } else {
                    Label("Only saved details appear here.", systemImage: "lock")
                        .foregroundStyle(ZuvanoColors.body)
                }
            }
            .zuvanoTextStyle(.caption)
            .frame(maxWidth: .infinity, minHeight: 36)
            .padding(.vertical, 8)
            .background(ZuvanoColors.paper)
        } else {
            Button("Back to Home") { dismiss() }
                .buttonStyle(ZuvanoSecondaryButtonStyle())
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
                .background(ZuvanoColors.paper)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 0) {
            Image(decorative: "PaperBoat")
                .frame(width: 140, height: 112)
            Text("Nothing saved yet")
                .zuvanoTextStyle(.section)
                .foregroundStyle(ZuvanoColors.ink)
                .multilineTextAlignment(.center)
                .padding(.top, 54)
            // Narrow measure reproduces Figma's two balanced lines (`64:6040`).
            Text("Events and reminders you add with Zuvano will appear here.")
                .zuvanoTextStyle(.detail)
                .foregroundStyle(ZuvanoColors.body)
                .multilineTextAlignment(.center)
                .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 270)
                .padding(.top, 20)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func removeItems(_ action: () -> Void) {
        let previous = items.count
        action()
        if items.count < previous { removalCount += 1 }
    }

    static func deletionMessage(for item: RecentActionItem) -> String {
        "Remove “\(item.title)” from Zuvano? The \(item.actionKind == .calendarEvent ? "event" : "reminder") will stay in \(item.destinationName)."
    }

    // MARK: Day sections

    /// "Today", "Yesterday", or the day ("May 12").
    nonisolated static func dayName(for date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return "Today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return "Yesterday"
        }
        return date.formatted(.dateTime.month(.wide).day())
    }

    /// Newest day first; items keep their saved order inside a day.
    nonisolated static func sections(
        for items: [RecentActionItem],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [(title: String, items: [RecentActionItem])] {
        var result: [(title: String, items: [RecentActionItem])] = []
        for item in items.sorted(by: { $0.createdAt > $1.createdAt }) {
            let title = dayName(for: item.createdAt, now: now, calendar: calendar)
            if result.last?.title == title {
                result[result.count - 1].items.append(item)
            } else {
                result.append((title, [item]))
            }
        }
        return result
    }
}

/// Clear history (Figma `64:5858`, then the confirmation from `9:2077`): pick a range, then confirm.
struct RecentClearHistorySheet: View {
    let onClear: (RecentActionClearRange) -> Void
    /// The confirmation step once a range is picked.
    @State var chosen: RecentActionClearRange?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            if let chosen {
                confirmation(chosen)
                    .transition(ZuvanoMotion.replacement)
            } else {
                rangePicker
                    .transition(ZuvanoMotion.replacement)
            }
        }
        .animation(reduceMotion ? ZuvanoMotion.fade : ZuvanoMotion.content, value: chosen)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 24)
        .padding(.top, 34)
        .padding(.bottom, 8)
        .zuvanoFittedSheet()
    }

    private var rangePicker: some View {
        VStack(spacing: 0) {
            Text("Clear history")
                .zuvanoTextStyle(.section)
                .foregroundStyle(ZuvanoColors.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Only removes items from Zuvano.")
                .zuvanoTextStyle(.detail)
                .foregroundStyle(ZuvanoColors.body)
                .multilineTextAlignment(.center)
                .padding(.top, 8)
            ZuvanoGroupedCard {
                ForEach(RecentActionClearRange.allCases, id: \.self) { range in
                    Button { chosen = range } label: {
                        Label(RecentClearHistoryCopy.title(for: range), systemImage: range == .all ? "trash" : "clock")
                            .zuvanoTextStyle(.medium)
                            .foregroundStyle(ZuvanoColors.red)
                            .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                            .padding(.horizontal, 16)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 24)
            Button("Cancel") { dismiss() }
                .buttonStyle(ZuvanoTextButtonStyle())
                .padding(.top, 12)
        }
    }

    private func confirmation(_ range: RecentActionClearRange) -> some View {
        VStack(spacing: 0) {
            Image(systemName: "trash")
                .font(.system(size: 30))
                .foregroundStyle(ZuvanoColors.red)
                .accessibilityHidden(true)
            Text("Clear history?")
                .zuvanoTextStyle(.section)
                .foregroundStyle(ZuvanoColors.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 16)
            Text(RecentClearHistoryCopy.summary(for: range))
                .zuvanoTextStyle(.detail)
                .foregroundStyle(ZuvanoColors.body)
                .multilineTextAlignment(.center)
                .padding(.top, 8)
            ZuvanoNoticeCard(text: "Your events and reminders stay in Calendar and Reminders.")
                .padding(.top, 20)
            Button("Clear history") {
                onClear(range)
                dismiss()
            }
            .buttonStyle(ZuvanoPrimaryButtonStyle(role: .destructive))
            .padding(.top, 24)
            Button("Cancel") { dismiss() }
                .buttonStyle(ZuvanoTextButtonStyle())
                .padding(.top, 12)
        }
        .overlay(alignment: .topLeading) {
            ZuvanoCircularButton(systemImage: "chevron.left") { chosen = nil }
                .accessibilityLabel("Choose another range")
        }
    }
}

/// Figma wording for `RecentActionClearRange` (the store keeps its own titles).
enum RecentClearHistoryCopy {
    nonisolated static func title(for range: RecentActionClearRange) -> String {
        switch range {
        case .last15Minutes: "Last 15 minutes"
        case .lastHour: "Last hour"
        case .last24Hours: "Last 24 hours"
        case .all: "All time"
        }
    }

    nonisolated static func summary(for range: RecentActionClearRange) -> String {
        switch range {
        case .all: "This removes all recently saved items from Zuvano on this iPhone."
        default: "This removes items saved in the \(title(for: range).lowercased()) from Zuvano on this iPhone."
        }
    }
}
