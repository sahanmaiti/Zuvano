import Foundation
import Testing
@testable import Zuvano

struct ReviewGuidanceTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func draft(
        _ kind: ActionKind,
        state: ConfirmationState = .pending,
        execution: ExecutionState = .notStarted,
        start: Date?? = nil,
        end: Date? = nil,
        ambiguous: Bool = false,
        error: FailureReason? = nil
    ) -> ActionDraftSnapshot {
        let begin = start ?? self.start
        return ActionDraftSnapshot(
            intakeID: UUID(),
            intentKind: kind == .calendarEvent ? .meeting : .task,
            actionKind: kind,
            title: kind == .calendarEvent ? "Picnic" : "Pick up peaches",
            sourcePhrase: "around five",
            when: begin.map { ActionDateTime(rawExpression: "", startDate: $0, endDate: end, ambiguous: ambiguous) },
            confidence: .high,
            ambiguous: ambiguous,
            confirmationState: state,
            executionState: execution,
            nativeIdentifier: execution == .executed ? "native" : nil,
            executionError: error
        )
    }

    private func guide(_ drafts: [ActionDraftSnapshot], denied: Set<PermissionKind> = [], dismissed: Set<UUID> = [], canFinish: Bool = false) -> ReviewGuidance {
        ReviewGuidance.make(drafts: drafts, deniedKinds: denied, dismissedFailureIDs: dismissed, canFinish: canFinish)
    }

    @Test func plainSelectionKeepsReviewPlans() {
        let g = guide([draft(.calendarEvent), draft(.reminder)])
        #expect(g.title == "Review plans")
        #expect(g.subtitle == nil)
        #expect(g.primary == .save("Save 2 items"))
        #expect(g.secondary == nil)
    }

    /// Between two writes one item is done and the next is still pending; the footer must not offer to save or skip it.
    @Test func runningBatchStaysOnSavingBetweenItems() {
        let next = draft(.reminder)
        let done = draft(.calendarEvent, state: .confirmed, execution: .executed)
        for drafts in [[draft(.calendarEvent), next], [done, next]] {
            let g = ReviewGuidance.make(drafts: drafts, deniedKinds: [], dismissedFailureIDs: [], savingIDs: Set(drafts.map(\.id)), canFinish: false)
            #expect(g.title == "Saving items…")
            #expect(g.primary == .saving)
            #expect(g.secondary == nil)
        }
    }

    @Test func singleEventWithoutTimeAsksForOne() {
        let event = draft(.calendarEvent, start: .some(nil))
        let g = guide([event])
        #expect(g.title == "Check the time")
        #expect(g.subtitle == "This event needs a start time.")
        #expect(g.primary == .edit("Set time", id: event.id))
        #expect(g.secondary == .skip("Skip event", ids: [event.id]))
    }

    @Test func singleApproximateTimeOffersQuickEdit() {
        let event = draft(.calendarEvent, end: start + 3600, ambiguous: true)
        let g = guide([event])
        #expect(g.title == "Check the time")
        #expect(g.subtitle == "The message says “around five.”")
        #expect(g.notice?.hasSuffix("is an estimate. Edit the time if you know when it starts.") == true)
        #expect(g.primary == .save("Add to Calendar"))
        #expect(g.secondary == .adjustTime("Edit time", id: event.id))
    }

    @Test func incompleteItemAmongReadyOnesStillLetsTheRestSave() {
        let event = draft(.calendarEvent, start: .some(nil))
        let reminder = draft(.reminder)
        let g = guide([event, reminder])
        #expect(g.subtitle == "One item still needs your attention.")
        #expect(g.notice == "Open the event to finish the missing details. You can add the reminder now.")
        #expect(g.primary == .save("Add to Reminders"))
        #expect(g.secondary == .edit("Review event", id: event.id))
    }

    @Test func savingDisablesTheFooter() {
        let g = guide([draft(.calendarEvent, state: .confirmed, execution: .executing), draft(.reminder, state: .rejected)])
        #expect(g.title == "Saving items…")
        #expect(g.subtitle == "You can check the results here.")
        #expect(g.primary == .saving)
    }

    @Test func nothingSavedSaysSoPlainly() {
        let g = guide([
            draft(.calendarEvent, state: .confirmed, execution: .failed, error: .calendarFailed),
            draft(.reminder, state: .confirmed, execution: .failed, error: .reminderFailed),
        ])
        #expect(g.title == "Couldn’t save")
        #expect(g.subtitle == "Neither item was added.")
    }

    @Test func oneSavedOtherWaitingNamesBoth() {
        let event = draft(.calendarEvent)
        let g = guide([event, draft(.reminder, state: .confirmed, execution: .executed)])
        #expect(g.title == "Reminder added")
        #expect(g.subtitle == "Your event is still ready to review.")
        #expect(g.secondary == .skip("Skip event", ids: [event.id]))
    }

    @Test func savedPlansOnlyWhenEveryKeptItemIsIn() {
        let saved = draft(.calendarEvent, state: .confirmed, execution: .executed)
        #expect(ReviewGuidance.savedPlans(in: [saved, draft(.reminder, state: .rejected)]) == [saved])
        #expect(ReviewGuidance.savedPlans(in: [saved, draft(.reminder)]) == nil)
        #expect(ReviewGuidance.savedPlans(in: [saved, draft(.reminder, state: .confirmed, execution: .failed, error: .reminderFailed)]) == nil)
        #expect(ReviewGuidance.savedPlans(in: [draft(.reminder, state: .rejected)]) == nil)
        // A failed save the user skipped counts as skipped.
        let failed = draft(.reminder, state: .confirmed, execution: .failed, error: .reminderFailed)
        #expect(ReviewGuidance.savedPlans(in: [saved, failed], dismissedFailureIDs: [failed.id]) == [saved])
        #expect(ReviewGuidance.savedPlans(in: [failed], dismissedFailureIDs: [failed.id]) == nil)
    }

    @Test func savedCopyNamesWhatWasSaved() {
        #expect(SavedPlansView.subtitle(for: [draft(.calendarEvent), draft(.reminder)]) == "Your event and reminder are saved.")
        #expect(SavedPlansView.subtitle(for: [draft(.reminder)]) == "Your reminder is in Reminders.")
        #expect(AppFlowCoordinator.savedSummary(for: [.calendarEvent, .reminder]) == "Event and reminder saved")
        #expect(AppFlowCoordinator.savedSummary(for: [.calendarEvent]) == "Event saved to Calendar")
        #expect(AppFlowCoordinator.savedSummary(for: [.reminder, .reminder, .calendarEvent]) == "3 plans saved")
        #expect(AppFlowCoordinator.savedSummary(for: []) == nil)
    }

    @Test func retryableFailureOffersTryAgainAndSkip() {
        let saved = draft(.calendarEvent, state: .confirmed, execution: .executed)
        let failed = draft(.reminder, state: .confirmed, execution: .failed, error: .reminderFailed)
        let g = guide([saved, failed])
        #expect(g.title == "One item left")
        #expect(g.subtitle == "Your event is in Calendar. Try the reminder again.")
        #expect(g.notice == "Couldn’t save to Reminders.")
        #expect(g.primary == .retry(ids: [failed.id]))
        guard case .dismissFailures(let title, let ids, let prompt) = g.secondary else {
            Issue.record("Expected a skip with confirmation"); return
        }
        #expect(title == "Skip reminder")
        #expect(ids == [failed.id])
        #expect(prompt.title == "Skip this reminder?")
        #expect(prompt.message == "Your event is in Calendar. “Pick up peaches” won’t be added.")
    }

    @Test func unknownOutcomeIsNeverOfferedForRetry() {
        let interrupted = draft(.reminder, state: .confirmed, execution: .failed, error: .interrupted)
        let g = guide([interrupted], canFinish: true)
        #expect(g.primary == .done(enabled: true))
    }

    @Test func dismissedFailureLetsReviewFinish() {
        let saved = draft(.calendarEvent, state: .confirmed, execution: .executed)
        let failed = draft(.reminder, state: .confirmed, execution: .failed, error: .reminderFailed)
        let g = guide([saved, failed], dismissed: [failed.id], canFinish: true)
        #expect(g.primary == .done(enabled: true))
        #expect(g.subtitle == "Your event is in Calendar.")
    }

    @Test func deniedAccessLeadsToSettings() {
        let event = draft(.calendarEvent, state: .confirmed)
        let reminder = draft(.reminder, state: .confirmed)
        let g = guide([event, reminder], denied: [.calendar, .reminders])
        #expect(g.subtitle == "Your items are still here.")
        #expect(g.footnote == "Your drafts will be here when you return.")
        #expect(g.primary == .openSettings)
        #expect(g.secondary == .resume("Try again", ids: [event.id, reminder.id]))
    }

    @Test func deniedAfterPartialSaveNamesWhatIsLeft() {
        let event = draft(.calendarEvent, state: .confirmed, execution: .executed)
        let reminder = draft(.reminder, state: .confirmed)
        let g = guide([event, reminder], denied: [.reminders])
        #expect(g.subtitle == "Your event is in Calendar.")
        #expect(g.footnote == "Only the reminder still needs to be saved.")
        #expect(g.primary == .openSettings)
    }

    @Test func invalidItemAfterPartialSaveOffersFixOrSkip() {
        let event = draft(.calendarEvent, end: start - 600)
        let reminder = draft(.reminder, state: .confirmed, execution: .executed)
        let g = guide([event, reminder])
        #expect(g.subtitle == "Your reminder is in Reminders.")
        #expect(g.notice == "The end time is earlier than the start. Set a later time to add the event.")
        #expect(g.primary == .edit("Fix event", id: event.id))
        #expect(g.secondary == .skip("Skip event", ids: [event.id]))
    }

    @Test func allDoneFinishes() {
        let g = guide([draft(.calendarEvent, state: .confirmed, execution: .executed), draft(.reminder, state: .rejected)], canFinish: true)
        #expect(g.primary == .done(enabled: true))
        #expect(g.secondary == nil)
    }
}
