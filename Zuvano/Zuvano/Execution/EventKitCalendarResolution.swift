import EventKit
import Foundation

struct EventKitCalendarSnapshot: Equatable, Sendable {
    nonisolated let calendarIdentifier: String
    nonisolated let title: String
    nonisolated let allowsContentModifications: Bool
    nonisolated let sourceIdentifier: String
    nonisolated let sourceTypeRawValue: Int
    nonisolated let sourceTitle: String

    nonisolated init(
        calendarIdentifier: String,
        title: String,
        allowsContentModifications: Bool,
        sourceIdentifier: String,
        sourceTypeRawValue: Int,
        sourceTitle: String = ""
    ) {
        self.calendarIdentifier = calendarIdentifier
        self.title = title
        self.allowsContentModifications = allowsContentModifications
        self.sourceIdentifier = sourceIdentifier
        self.sourceTypeRawValue = sourceTypeRawValue
        self.sourceTitle = sourceTitle
    }

    /// "Home (iCloud)" — the calendar plus the account it syncs through.
    nonisolated var displayName: String {
        let account = sourceTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        return account.isEmpty || account == title ? title : "\(title) (\(account))"
    }
}

struct EventKitSourceSnapshot: Equatable, Sendable {
    nonisolated let sourceIdentifier: String
    nonisolated let sourceTypeRawValue: Int

    nonisolated init(sourceIdentifier: String, sourceTypeRawValue: Int) {
        self.sourceIdentifier = sourceIdentifier
        self.sourceTypeRawValue = sourceTypeRawValue
    }
}

enum EventKitWritableContainerDecision: Equatable, Sendable {
    case useCalendar(identifier: String)
    case noWritableContainer
}

/// Zuvano writes only to the default calendar or list the person chose in Settings.
/// It never picks another account's calendar or creates one on its own.
enum EventKitCalendarResolution {
    nonisolated static func writableContainerDecision(
        defaultCalendarIdentifier: String?,
        calendars: [EventKitCalendarSnapshot]
    ) -> EventKitWritableContainerDecision {
        guard let defaultCalendar = defaultCalendar(
            defaultCalendarIdentifier: defaultCalendarIdentifier,
            calendars: calendars
        ) else {
            return .noWritableContainer
        }
        return .useCalendar(identifier: defaultCalendar.calendarIdentifier)
    }

    nonisolated static func defaultCalendar(
        defaultCalendarIdentifier: String?,
        calendars: [EventKitCalendarSnapshot]
    ) -> EventKitCalendarSnapshot? {
        guard let defaultCalendarIdentifier,
              let calendar = calendars.first(where: { $0.calendarIdentifier == defaultCalendarIdentifier }),
              calendar.allowsContentModifications else {
            return nil
        }
        return calendar
    }
}
