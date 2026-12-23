import Foundation
import Testing
@testable import Zuvano

struct ReviewSelectionTests {
    private func draft(
        _ kind: ActionKind,
        state: ConfirmationState = .pending,
        execution: ExecutionState = .notStarted,
        start: Date? = Date(timeIntervalSince1970: 1_800_000_000)
    ) -> ActionDraftSnapshot {
        ActionDraftSnapshot(
            intakeID: UUID(),
            intentKind: kind == .calendarEvent ? .meeting : .task,
            actionKind: kind,
            title: kind == .calendarEvent ? "Picnic" : "Peaches",
            sourcePhrase: "",
            when: start.map { ActionDateTime(rawExpression: "", startDate: $0) },
            confidence: .high,
            confirmationState: state,
            executionState: execution
        )
    }

    @Test func deselectAllSkipsOnlyIncludedDrafts() {
        let included = draft(.calendarEvent)
        let incomplete = draft(.calendarEvent, start: nil)
        let saved = draft(.reminder, state: .confirmed, execution: .executed)
        let drafts = [included, incomplete, saved]

        #expect(ReviewSelection.bulkAction(for: drafts) == .deselectAll)
        #expect(ReviewSelection.ids(for: .deselectAll, in: drafts) == [included.id])
    }

    @Test func selectAllRestoresOnlyExcludedDrafts() {
        let included = draft(.calendarEvent)
        let excluded = draft(.reminder, state: .rejected)
        let incomplete = draft(.calendarEvent, start: nil)
        let drafts = [included, excluded, incomplete]

        #expect(ReviewSelection.bulkAction(for: drafts) == .selectAll)
        #expect(ReviewSelection.ids(for: .selectAll, in: drafts) == [excluded.id])
    }

    @Test func movingTheStartKeepsTheLengthUnlessTheEndWasWrong() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(EditDraftView.endDate(start + 3600, movedWithStartFrom: start, to: start + 86_400) == start + 90_000)
        #expect(EditDraftView.endDate(start - 3600, movedWithStartFrom: start, to: start - 7200) == start - 3600)
    }

    @Test func nothingToToggleHasNoBulkAction() {
        #expect(ReviewSelection.bulkAction(for: [draft(.calendarEvent, start: nil)]) == nil)
    }

    @Test func includedMatchesCreateEligibility() {
        let drafts = [
            draft(.calendarEvent), draft(.reminder, start: nil), draft(.calendarEvent, start: nil),
            draft(.reminder, state: .rejected), draft(.reminder, state: .confirmed, execution: .executed),
        ]
        for item in drafts {
            #expect(ReviewSelection.isIncluded(item) == DraftValidator.canCreate(item))
        }
    }

    @Test func saveTitleNamesSingleDestination() {
        #expect(ReviewSelection.saveTitle(for: [draft(.calendarEvent), draft(.reminder, state: .rejected)]) == "Add to Calendar")
        #expect(ReviewSelection.saveTitle(for: [draft(.reminder)]) == "Add to Reminders")
        #expect(ReviewSelection.saveTitle(for: [draft(.calendarEvent), draft(.reminder)]) == "Save 2 items")
    }

    @Test func summaryDescribesWhatWillHappen() {
        #expect(ReviewSelection.summary(for: [draft(.calendarEvent), draft(.reminder)])
            == "One event in Calendar and one reminder in Reminders.")
        #expect(ReviewSelection.summary(for: [draft(.calendarEvent), draft(.reminder, state: .rejected)])
            == "The reminder won’t be added.")
        #expect(ReviewSelection.summary(for: [draft(.calendarEvent, state: .rejected), draft(.reminder, state: .rejected)])
            == "You’ll be asked before discarding both drafts.")
        #expect(ReviewSelection.summary(for: [draft(.reminder), draft(.reminder), draft(.reminder)])
            == "3 reminders in Reminders.")
    }

    @Test func selectionEndsOnceSavingStarts() {
        #expect(ReviewSelection.isSelecting([draft(.calendarEvent), draft(.reminder, state: .rejected)]))
        #expect(!ReviewSelection.isSelecting([draft(.calendarEvent, state: .confirmed, execution: .executing)]))
    }

    @Test func quickTimeOffersHalfHourEitherSide() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(QuickTimeSheet.options(around: start) == [start - 1800, start, start + 1800])
    }
}
