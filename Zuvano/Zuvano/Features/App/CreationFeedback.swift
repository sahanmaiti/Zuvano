import Foundation

/// Collected only inside one serialized create request. A no-op or a pre-alert
/// has no result. A partial batch must never end with the all-saved signal.
struct CreationFeedback {
    private var events = 0
    private var reminders = 0
    var denied = false
    var failed = false
    var persistenceFailed = false
    var needsVerification = false
    var repaired = false

    mutating func record(_ kind: ActionKind) {
        if kind == .calendarEvent { events += 1 } else { reminders += 1 }
    }

    var result: ZuvanoFeedback? {
        var messages: [String] = []
        if events > 0 {
            messages.append("Added \(events) \(events == 1 ? "event" : "events") to Calendar.")
        }
        if reminders > 0 {
            messages.append("Added \(reminders) \(reminders == 1 ? "reminder" : "reminders") to Reminders.")
        }
        let saved = !messages.isEmpty
        if denied { messages.append("Access is off. Check Settings.") }
        if failed { messages.append("Couldn’t add every item. Review the failed items.") }
        if needsVerification { messages.append("Check the destination app before adding again.") }
        if persistenceFailed {
            // The existing native alert explains the local error.
            return ZuvanoFeedback(haptic: saved ? .warning : .error)
        }
        guard !messages.isEmpty else { return nil }
        let haptic: ZuvanoHaptics?
        if denied || failed || needsVerification {
            haptic = failed && !saved ? .error : .warning
        } else {
            haptic = repaired ? nil : .success
        }
        return ZuvanoFeedback(haptic: haptic, announcement: messages.joined(separator: " "))
    }
}
