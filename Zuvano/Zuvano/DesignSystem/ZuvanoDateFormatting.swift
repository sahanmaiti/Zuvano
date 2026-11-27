import Foundation

/// Shared, user-facing date/time formatting for the redesigned screens.
enum ZuvanoDateFormatting {
    /// A single "when" line for a draft, e.g. "Tomorrow, 1:00 PM" or "About 7:00 PM".
    nonisolated static func whenLine(for draft: ActionDraftSnapshot) -> String? {
        guard let when = draft.when, let start = when.startDate else {
            if draft.actionKind == .calendarEvent { return nil }
            if let raw = draft.when?.rawExpression, !raw.isEmpty { return raw }
            return nil
        }

        let dateText = dayText(for: start)
        let approximate = when.ambiguous || draft.ambiguous

        if when.allDay {
            return dateText
        }

        let timeText = timeRange(start: start, end: when.endDate)
        let time = approximate ? "~\(timeText)" : timeText
        return "\(dateText), \(time)"
    }

    /// Day portion with natural "Today"/"Tomorrow"/"Yesterday" phrasing.
    nonisolated static func dayText(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent

        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInTomorrow(date) { return "Tomorrow" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday" }

        formatter.setLocalizedDateFormatFromTemplate("EEE d MMM")
        return formatter.string(from: date)
    }

    /// Full day, e.g. "Tomorrow, 22 Sep 2026".
    nonisolated static func fullDayText(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.setLocalizedDateFormatFromTemplate("d MMM yyyy")
        let full = formatter.string(from: date)

        if Calendar.current.isDateInToday(date) { return "Today, \(full)" }
        if Calendar.current.isDateInTomorrow(date) { return "Tomorrow, \(full)" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday, \(full)" }
        return full
    }

    nonisolated static func timeRange(start: Date, end: Date?) -> String {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.dateStyle = .none
        formatter.timeStyle = .short

        let startText = formatter.string(from: start)
        guard let end, end > start else { return startText }
        return "\(startText) – \(formatter.string(from: end))"
    }

    nonisolated static func time(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    /// Relative phrasing for Recent rows, e.g. "2 min ago".
    nonisolated static func relative(from date: Date, to now: Date = .now) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.unitsStyle = .abbreviated
        if now.timeIntervalSince(date) < 60 { return "Just now" }
        return formatter.localizedString(for: date, relativeTo: now)
    }
}
