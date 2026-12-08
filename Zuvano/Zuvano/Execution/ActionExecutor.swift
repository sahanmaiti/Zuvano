import Foundation

struct ExecutionResult: Sendable, Equatable {
    nonisolated let nativeIdentifier: String

    nonisolated init(nativeIdentifier: String) {
        self.nativeIdentifier = nativeIdentifier
    }
}

enum ExecutionFailure: Error, Sendable, Equatable {
    case permissionDenied
    case calendarFailed
    case reminderFailed
    case noWritableCalendar
    case noWritableReminderList
    case calendarSaveFailed
    case reminderSaveFailed
    case saveOutcomeUnknown
    case invalidDraft
    case alreadyInFlight
}

protocol ActionExecutor: Sendable {
    func execute(_ draft: ActionDraftSnapshot) async throws -> ExecutionResult
}

enum DraftExecutionEligibility {
    nonisolated static func canExecute(_ draft: ActionDraftSnapshot) -> Bool {
        guard draft.confirmationState == .confirmed else { return false }
        guard draft.nativeIdentifier == nil, !requiresCheckingDestination(draft) else { return false }
        guard draft.executionState == .notStarted || draft.executionState == .failed else {
            return false
        }

        return DraftValidator.hasRequiredFields(draft)
    }

    /// An interrupted save may have committed before its identifier reached SwiftData.
    nonisolated static func requiresCheckingDestination(_ draft: ActionDraftSnapshot) -> Bool {
        draft.executionState == .failed && draft.executionError == .interrupted && draft.nativeIdentifier == nil
    }

    /// Approved but never started, for example because access was off. Adding it again needs another tap.
    nonisolated static func isAwaitingExecution(_ draft: ActionDraftSnapshot) -> Bool {
        draft.confirmationState == .confirmed
            && draft.executionState == .notStarted
            && draft.nativeIdentifier == nil
            && DraftValidator.hasRequiredFields(draft)
    }

    /// Can still be added from review: a pending draft, or an approved one that never started.
    nonisolated static func isAddable(_ draft: ActionDraftSnapshot) -> Bool {
        DraftValidator.canCreate(draft) || isAwaitingExecution(draft)
    }

    /// Edits never apply to an item that is being saved or may already exist natively.
    nonisolated static func isEditable(_ draft: ActionDraftSnapshot) -> Bool {
        guard draft.nativeIdentifier == nil, !requiresCheckingDestination(draft) else { return false }
        switch draft.executionState {
        case .notStarted, .failed: return true
        case .executing, .executed: return false
        }
    }

    nonisolated static func canRetry(_ draft: ActionDraftSnapshot) -> Bool {
        draft.confirmationState == .confirmed
            && draft.executionState == .failed
            && draft.nativeIdentifier == nil
            && canExecute(draft)
    }

    nonisolated static func isTerminal(_ draft: ActionDraftSnapshot, failureDismissed: Bool = false) -> Bool {
        switch draft.confirmationState {
        case .rejected:
            return true
        case .pending:
            return false
        case .confirmed:
            switch draft.executionState {
            case .executed:
                return true
            case .failed:
                return failureDismissed || requiresCheckingDestination(draft)
            case .notStarted, .executing:
                return false
            }
        }
    }
}
