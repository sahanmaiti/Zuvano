import Foundation

/// Pure rules behind the Review selection controls and footer, kept apart so they can be unit tested.
/// Selection itself stays in the coordinator: these only decide which ids to skip or restore.
nonisolated enum ReviewSelection {
    /// A pending draft that can be created: it will be saved by "Save".
    static func isIncluded(_ draft: ActionDraftSnapshot) -> Bool {
        draft.confirmationState == .pending && DraftValidator.canCreate(draft)
    }

    /// The quick time sheet (D6) only shifts a timed start; all-day and saved items go through edit.
    static func canAdjustTime(_ draft: ActionDraftSnapshot) -> Bool {
        draft.confirmationState == .pending && draft.when?.startDate != nil && draft.when?.allDay != true
    }

    static func isExcluded(_ draft: ActionDraftSnapshot) -> Bool {
        draft.confirmationState == .rejected
    }

    /// Selection controls show until the first save starts; after that the list shows outcomes.
    static func isSelecting(_ drafts: [ActionDraftSnapshot]) -> Bool {
        !drafts.contains { $0.confirmationState == .confirmed }
    }

    /// "Select all" when anything is excluded, otherwise "Deselect all"; nil when nothing can toggle.
    static func bulkAction(for drafts: [ActionDraftSnapshot]) -> BulkAction? {
        if drafts.contains(where: isExcluded) { return .selectAll }
        if drafts.contains(where: isIncluded) { return .deselectAll }
        return nil
    }

    /// The ids to send to `restoreDrafts` (select all) or `skipDrafts` (deselect all). Never touches
    /// drafts that are incomplete or already confirmed.
    static func ids(for action: BulkAction, in drafts: [ActionDraftSnapshot]) -> [UUID] {
        switch action {
        case .selectAll: drafts.filter(isExcluded).map(\.id)
        case .deselectAll: drafts.filter(isIncluded).map(\.id)
        }
    }

    enum BulkAction: Equatable {
        case selectAll
        case deselectAll

        var title: String {
            switch self {
            case .selectAll: "Select all"
            case .deselectAll: "Deselect all"
            }
        }
    }

    // MARK: Footer

    /// Primary label when something is included: one item names its destination.
    static func saveTitle(for drafts: [ActionDraftSnapshot]) -> String {
        let included = drafts.filter(isIncluded)
        guard included.count == 1, let only = included.first else { return "Save \(included.count) items" }
        return only.actionKind == .calendarEvent ? "Add to Calendar" : "Add to Reminders"
    }

    /// The line under the primary button.
    static func summary(for drafts: [ActionDraftSnapshot]) -> String? {
        let included = drafts.filter(isIncluded)
        let excluded = drafts.filter(isExcluded)

        if included.isEmpty {
            guard !excluded.isEmpty, isSelecting(drafts) else { return nil }
            return "You’ll be asked before discarding \(draftsPhrase(excluded.count))."
        }
        if excluded.count == 1, let only = excluded.first {
            return "The \(only.actionKind == .calendarEvent ? "event" : "reminder") won’t be added."
        }
        if excluded.count > 1 {
            return "\(excluded.count) items won’t be added."
        }
        let events = included.filter { $0.actionKind == .calendarEvent }.count
        let reminders = included.count - events
        var parts: [String] = []
        if events > 0 { parts.append("\(count(events, "event")) in Calendar") }
        if reminders > 0 { parts.append("\(count(reminders, "reminder")) in Reminders") }
        let sentence = parts.joined(separator: " and ")
        return sentence.prefix(1).uppercased() + sentence.dropFirst() + "."
    }

    private static func count(_ n: Int, _ noun: String) -> String {
        n == 1 ? "one \(noun)" : "\(n) \(noun)s"
    }

    private static func draftsPhrase(_ n: Int) -> String {
        switch n {
        case 1: "the draft"
        case 2: "both drafts"
        default: "all \(n) drafts"
        }
    }
}
