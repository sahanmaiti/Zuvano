import Foundation

/// A privacy-safe record of an action the user confirmed and Zuvano created.
///
/// This stores only the outcome the user themselves approved — title, when, location, kind —
/// and never conversation text, source phrases, or notes. It is not a transcript or history of
/// imported conversations.
struct RecentActionItem: Identifiable, Codable, Equatable, Hashable, Sendable {
    var id: UUID
    var title: String
    var whenText: String?
    var location: String?
    var actionKind: ActionKind
    var intentKind: IntentKind
    var createdAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        whenText: String?,
        location: String?,
        actionKind: ActionKind,
        intentKind: IntentKind,
        createdAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.whenText = whenText
        self.location = location
        self.actionKind = actionKind
        self.intentKind = intentKind
        self.createdAt = createdAt
    }

    var subtitle: String? {
        if let whenText, !whenText.isEmpty { return whenText }
        if let location, !location.isEmpty { return location }
        return nil
    }

    var destinationName: String {
        actionKind == .calendarEvent ? "Calendar" : "Reminders"
    }
}
