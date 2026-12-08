import Foundation

enum DraftValidator {
    nonisolated static func validationConcern(for draft: ActionDraftSnapshot) -> DraftValidationConcern {
        let trimmedTitle = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else {
            return .needsTitle
        }

        switch draft.actionKind {
        case .calendarEvent:
            guard let start = draft.when?.startDate, start.timeIntervalSinceReferenceDate.isFinite else {
                return .needsStartTime
            }
            if let end = draft.when?.endDate, !end.timeIntervalSinceReferenceDate.isFinite || end <= start {
                return .invalidEndTime
            }
            if draft.ambiguous || draft.when?.ambiguous == true {
                return .ambiguousReady
            }
            return .ready

        case .reminder:
            if let due = draft.when?.startDate, !due.timeIntervalSinceReferenceDate.isFinite {
                return .needsStartTime
            }
            if draft.ambiguous || draft.when?.ambiguous == true {
                return .ambiguousReady
            }
            return .ready
        }
    }

    nonisolated static func canCreate(_ draft: ActionDraftSnapshot) -> Bool {
        guard draft.confirmationState == .pending else { return false }
        return hasRequiredFields(draft)
    }

    /// An approximate or uncertain draft can still be added, but only after the person
    /// deliberately includes it or adds it on its own, never by default in a batch.
    nonisolated static func needsCheckBeforeBatch(_ draft: ActionDraftSnapshot) -> Bool {
        draft.confidence == .low || validationConcern(for: draft) == .ambiguousReady
    }

    nonisolated static func hasRequiredFields(_ draft: ActionDraftSnapshot) -> Bool {
        switch validationConcern(for: draft) {
        case .ready, .ambiguousReady:
            return true
        case .needsTitle, .needsStartTime, .invalidEndTime:
            return false
        }
    }

    nonisolated static func validationFootnote(for draft: ActionDraftSnapshot) -> String? {
        switch validationConcern(for: draft) {
        case .needsStartTime:
            return "Add a start time to create this event."
        case .needsTitle:
            return "Add a title to create this action."
        case .invalidEndTime:
            return "Choose an end time after the start."
        case .ambiguousReady:
            if let when = draft.when, !when.allDay, let start = when.startDate {
                let formatter = DateFormatter()
                formatter.timeStyle = .short
                formatter.dateStyle = .none
                let timeStr = formatter.string(from: start)
                return "About \(timeStr), check before creating."
            }
            return "Check details before creating."
        case .ready:
            return nil
        }
    }
}
