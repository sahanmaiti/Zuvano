import EventKit
import Foundation
import SwiftData
import Testing
@testable import Zuvano

@MainActor
final class MockEventKitExecutionStore: EventKitExecutionStore {
    var eventAuthorization: EKAuthorizationStatus = .fullAccess
    var reminderAuthorization: EKAuthorizationStatus = .fullAccess
    var requestEventsGranted = true
    var requestRemindersGranted = true

    private(set) var syncCallCount = 0
    private(set) var refreshCallCount = 0
    private(set) var saveEventCallCount = 0
    private(set) var saveReminderCallCount = 0
    private(set) var savedEvent: (start: Date, end: Date, allDay: Bool)?
    private(set) var savedEventCalendarIdentifier: String?
    private(set) var savedReminderDue: DateComponents?
    private(set) var savedReminderNotes: String?
    private(set) var savedReminderTitle: String?
    private(set) var reconnectCount = 0
    private(set) var maxConcurrentSaves = 0
    private var inFlightSaves = 0

    private var preparedEventAuthorization: EKAuthorizationStatus = .notDetermined
    private var preparedReminderAuthorization: EKAuthorizationStatus = .notDetermined

    var eventEnvironment = EventKitContainerEnvironment(
        defaultCalendarIdentifier: "default-event",
        calendars: [
            EventKitCalendarSnapshot(
                calendarIdentifier: "default-event",
                title: "Default",
                allowsContentModifications: true,
                sourceIdentifier: "local",
                sourceTypeRawValue: EKSourceType.local.rawValue
            )
        ],
        sources: [
            EventKitSourceSnapshot(
                sourceIdentifier: "local",
                sourceTypeRawValue: EKSourceType.local.rawValue
            )
        ]
    )

    var reminderEnvironment = EventKitContainerEnvironment(
        defaultCalendarIdentifier: "default-reminder",
        calendars: [
            EventKitCalendarSnapshot(
                calendarIdentifier: "default-reminder",
                title: "Reminders",
                allowsContentModifications: true,
                sourceIdentifier: "local",
                sourceTypeRawValue: EKSourceType.local.rawValue
            )
        ],
        sources: [
            EventKitSourceSnapshot(
                sourceIdentifier: "local",
                sourceTypeRawValue: EKSourceType.local.rawValue
            )
        ]
    )

    var omitSavedIdentifier = false
    var saveEventError: Error?
    var saveReminderError: Error?
    var saveEventDelayNanoseconds: UInt64 = 0

    func authorizationStatus(for entityType: EKEntityType) -> EKAuthorizationStatus {
        entityType == .event ? eventAuthorization : reminderAuthorization
    }

    func requestFullAccessToEvents() async throws -> Bool {
        if requestEventsGranted {
            eventAuthorization = .fullAccess
        } else {
            eventAuthorization = .denied
        }
        return requestEventsGranted
    }

    func requestFullAccessToReminders() async throws -> Bool {
        if requestRemindersGranted {
            reminderAuthorization = .fullAccess
        } else {
            reminderAuthorization = .denied
        }
        return requestRemindersGranted
    }

    func syncStoreAfterAuthorizationIfNeeded() async {
        syncCallCount += 1
        let eventTransition = eventAuthorization == .fullAccess && preparedEventAuthorization != .fullAccess
        let reminderTransition = reminderAuthorization == .fullAccess && preparedReminderAuthorization != .fullAccess
        preparedEventAuthorization = eventAuthorization
        preparedReminderAuthorization = reminderAuthorization
        if eventTransition || reminderTransition {
            reconnectCount += 1
        }
    }

    func refreshSourcesIfNecessary() async {
        refreshCallCount += 1
    }

    func containerEnvironment(for entityType: EKEntityType) -> EventKitContainerEnvironment {
        entityType == .event ? eventEnvironment : reminderEnvironment
    }

    func saveEvent(
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        location: String?,
        notes: String?,
        calendarIdentifier: String
    ) async throws -> String {
        beginSave()
        defer { endSave() }
        saveEventCallCount += 1
        savedEvent = (startDate, endDate, isAllDay)
        savedEventCalendarIdentifier = calendarIdentifier
        if saveEventDelayNanoseconds > 0 {
            try await Task.sleep(nanoseconds: saveEventDelayNanoseconds)
        }
        if let saveEventError {
            throw saveEventError
        }
        return omitSavedIdentifier ? "" : "event-\(calendarIdentifier)"
    }

    func saveReminder(
        title: String,
        dueDateComponents: DateComponents?,
        notes: String?,
        calendarIdentifier: String
    ) async throws -> String {
        beginSave()
        defer { endSave() }
        saveReminderCallCount += 1
        savedReminderDue = dueDateComponents
        savedReminderNotes = notes
        savedReminderTitle = title
        if let saveReminderError {
            throw saveReminderError
        }
        return omitSavedIdentifier ? "" : "reminder-\(calendarIdentifier)"
    }

    private func beginSave() {
        inFlightSaves += 1
        maxConcurrentSaves = max(maxConcurrentSaves, inFlightSaves)
    }

    private func endSave() {
        inFlightSaves -= 1
    }
}

struct DraftExecutionServiceTests {
    private func sampleDraft(
        actionKind: ActionKind = .calendarEvent,
        confirmationState: ConfirmationState = .confirmed,
        executionState: ExecutionState = .notStarted
    ) -> ActionDraftSnapshot {
        ActionDraftSnapshot(
            intakeID: UUID(),
            intentKind: actionKind == .calendarEvent ? .meeting : .reminder,
            actionKind: actionKind,
            title: actionKind == .calendarEvent ? "Meeting" : "Call Sam",
            sourcePhrase: "Sample phrase",
            when: ActionDateTime(
                rawExpression: "Friday 7 PM",
                startDate: Date(timeIntervalSince1970: 1_700_000_000)
            ),
            confidence: .high,
            confirmationState: confirmationState,
            executionState: executionState
        )
    }

    @Test @MainActor func dateOnlyReminderOmitsClockComponents() async throws {
        let mock = MockEventKitExecutionStore()
        let service = DraftExecutionService(store: mock)
        let day = Calendar.current.startOfDay(for: .now)
        let draft = scheduledDraft(.reminder, start: day, allDay: true)
        _ = try await service.execute(draft)
        let due = try #require(mock.savedReminderDue)
        #expect(due.year == Calendar.current.component(.year, from: day))
        #expect(due.hour == nil)
        #expect(due.minute == nil)
        #expect(due.timeZone == nil)
    }

    @Test @MainActor func timedReminderPreservesItsInstant() async throws {
        let mock = MockEventKitExecutionStore()
        let service = DraftExecutionService(store: mock)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        _ = try await service.execute(scheduledDraft(.reminder, start: start))
        #expect(mock.savedReminderDue?.date == start)
    }

    @Test @MainActor func allDayEventUsesAnExclusiveNextDayEnd() async throws {
        let mock = MockEventKitExecutionStore()
        let service = DraftExecutionService(store: mock)
        let start = Calendar.current.startOfDay(for: .now)
        _ = try await service.execute(scheduledDraft(.calendarEvent, start: start, allDay: true))
        let event = try #require(mock.savedEvent)
        #expect(event.start == start)
        #expect(event.end == Calendar.current.date(byAdding: .day, value: 1, to: start))
        #expect(event.allDay)
    }

    @Test @MainActor func invalidEventEndFailsBeforeNativeSave() async {
        let mock = MockEventKitExecutionStore()
        let service = DraftExecutionService(store: mock)
        let start = Date.now
        let draft = scheduledDraft(.calendarEvent, start: start, end: start.addingTimeInterval(-60))
        #expect(DraftValidator.validationConcern(for: draft) == .invalidEndTime)
        #expect(!DraftExecutionEligibility.canExecute(draft))
        await #expect(throws: ExecutionFailure.invalidDraft) {
            try await service.execute(draft)
        }
        #expect(mock.saveEventCallCount == 0)
    }

    private func scheduledDraft(
        _ kind: ActionKind, start: Date, end: Date? = nil, allDay: Bool = false
    ) -> ActionDraftSnapshot {
        ActionDraftSnapshot(
            intakeID: UUID(), intentKind: kind == .calendarEvent ? .meeting : .reminder,
            actionKind: kind, title: "Project planning", sourcePhrase: "Project planning",
            when: ActionDateTime(rawExpression: "Friday", startDate: start, endDate: end, allDay: allDay),
            confidence: .high, confirmationState: .confirmed
        )
    }

    @MainActor @Test(arguments: [ActionKind.calendarEvent, .reminder])
    func emptyNativeIdentifierIsAnUnknownSave(kind: ActionKind) async {
        let mock = MockEventKitExecutionStore()
        mock.omitSavedIdentifier = true
        let service = DraftExecutionService(store: mock)
        let draft = sampleDraft(actionKind: kind)
        await #expect(throws: ExecutionFailure.saveOutcomeUnknown) {
            try await service.execute(draft)
        }
        let failure = service.persistableFailureReason(for: ExecutionFailure.saveOutcomeUnknown, actionKind: kind)
        #expect(failure == .interrupted)
        let interrupted = draft.updating(executionState: .failed, executionError: .some(failure))
        #expect(!DraftExecutionEligibility.canRetry(interrupted))
        await #expect(throws: ExecutionFailure.invalidDraft) {
            try await service.execute(interrupted)
        }
        #expect(mock.saveEventCallCount + mock.saveReminderCallCount == 1)
    }

    @Test @MainActor func permissionDeniedMapsToPermissionDenied() async {
        let mock = MockEventKitExecutionStore()
        mock.eventAuthorization = .denied
        mock.requestEventsGranted = false
        let service = DraftExecutionService(store: mock)

        let outcome = await service.ensurePermissions(for: [.calendarEvent])
        #expect(outcome.deniedKinds.contains(.calendar))

        let draft = sampleDraft()
        do {
            _ = try await service.execute(draft)
            Issue.record("Expected permissionDenied")
        } catch ExecutionFailure.permissionDenied {
            #expect(service.failureReason(for: ExecutionFailure.permissionDenied, actionKind: .calendarEvent) == .permissionDenied)
        } catch {
            Issue.record("Unexpected error \(error)")
        }
        #expect(mock.saveEventCallCount == 0)
    }

    @Test @MainActor func grantedPermissionSyncsStoreAfterTransition() async {
        let mock = MockEventKitExecutionStore()
        mock.eventAuthorization = .notDetermined
        mock.requestEventsGranted = true
        let service = DraftExecutionService(store: mock)

        _ = await service.ensurePermissions(for: [.calendarEvent])

        #expect(mock.syncCallCount >= 1)
        #expect(mock.reconnectCount == 1)
    }

    @Test @MainActor func executeUsesWritableDefaultCalendar() async throws {
        let mock = MockEventKitExecutionStore()
        let service = DraftExecutionService(store: mock)
        let draft = sampleDraft(actionKind: .calendarEvent)

        let result = try await service.execute(draft)

        #expect(result.nativeIdentifier == "event-default-event")
        #expect(mock.saveEventCallCount == 1)
        #expect(mock.savedEventCalendarIdentifier == "default-event")
    }

    @Test @MainActor func executeCompletesWhenDraftAlreadyMarkedExecuting() async throws {
        let mock = MockEventKitExecutionStore()
        let service = DraftExecutionService(store: mock)
        let draft = sampleDraft(actionKind: .calendarEvent, executionState: .executing)

        let result = try await service.execute(draft)

        #expect(result.nativeIdentifier == "event-default-event")
        #expect(DraftExecutionEligibility.canExecute(draft) == false)
    }

    @Test @MainActor func readOnlyDefaultFailsInsteadOfUsingAnotherAccount() async throws {
        let mock = MockEventKitExecutionStore()
        mock.eventEnvironment = EventKitContainerEnvironment(
            defaultCalendarIdentifier: "readonly-default",
            calendars: [
                EventKitCalendarSnapshot(
                    calendarIdentifier: "readonly-default",
                    title: "Default",
                    allowsContentModifications: false,
                    sourceIdentifier: "local",
                    sourceTypeRawValue: EKSourceType.local.rawValue
                ),
                EventKitCalendarSnapshot(
                    calendarIdentifier: "writable-other",
                    title: "Work",
                    allowsContentModifications: true,
                    sourceIdentifier: "local",
                    sourceTypeRawValue: EKSourceType.local.rawValue
                )
            ],
            sources: mock.eventEnvironment.sources
        )
        let service = DraftExecutionService(store: mock)
        await #expect(throws: ExecutionFailure.noWritableCalendar) {
            try await service.execute(sampleDraft(actionKind: .calendarEvent))
        }
        #expect(mock.saveEventCallCount == 0)
    }

    @Test @MainActor func noWritableCalendarThrowsTypedFailure() async {
        let mock = MockEventKitExecutionStore()
        mock.eventEnvironment = EventKitContainerEnvironment(
            defaultCalendarIdentifier: nil,
            calendars: [],
            sources: []
        )
        let service = DraftExecutionService(store: mock)

        do {
            _ = try await service.execute(sampleDraft(actionKind: .calendarEvent))
            Issue.record("Expected noWritableCalendar")
        } catch ExecutionFailure.noWritableCalendar {
            #expect(service.failureReason(for: ExecutionFailure.noWritableCalendar, actionKind: .calendarEvent) == .noWritableCalendar)
        } catch {
            Issue.record("Unexpected error \(error)")
        }
    }

    @Test @MainActor func noWritableReminderListThrowsTypedFailure() async {
        let mock = MockEventKitExecutionStore()
        mock.reminderEnvironment = EventKitContainerEnvironment(
            defaultCalendarIdentifier: nil,
            calendars: [],
            sources: []
        )
        let service = DraftExecutionService(store: mock)

        do {
            _ = try await service.execute(sampleDraft(actionKind: .reminder))
            Issue.record("Expected noWritableReminderList")
        } catch ExecutionFailure.noWritableReminderList {
            #expect(service.failureReason(for: ExecutionFailure.noWritableReminderList, actionKind: .reminder) == .noWritableReminderList)
        } catch {
            Issue.record("Unexpected error \(error)")
        }
    }

    @Test @MainActor func noDefaultNeverCreatesOrPicksACalendar() async {
        let mock = MockEventKitExecutionStore()
        mock.eventEnvironment = EventKitContainerEnvironment(
            defaultCalendarIdentifier: nil,
            calendars: [
                EventKitCalendarSnapshot(
                    calendarIdentifier: "zuvano-existing",
                    title: "Zuvano",
                    allowsContentModifications: true,
                    sourceIdentifier: "local",
                    sourceTypeRawValue: EKSourceType.local.rawValue
                )
            ],
            sources: mock.eventEnvironment.sources
        )
        let service = DraftExecutionService(store: mock)
        await #expect(throws: ExecutionFailure.noWritableCalendar) {
            try await service.execute(sampleDraft(actionKind: .calendarEvent))
        }
        #expect(mock.saveEventCallCount == 0)
    }

    @Test @MainActor func reminderLocationIsSavedInNotes() async throws {
        let mock = MockEventKitExecutionStore()
        let service = DraftExecutionService(store: mock)
        let draft = ActionDraftSnapshot(
            intakeID: UUID(), intentKind: .reminder, actionKind: .reminder,
            title: "Pick up keys", sourcePhrase: "Pick up keys",
            location: "12 Harbour Street", person: "Mira", notes: "Spare set",
            confidence: .high, confirmationState: .confirmed
        )
        _ = try await service.execute(draft)
        #expect(mock.savedReminderTitle == "Pick up keys")
        #expect(mock.savedReminderNotes == "Spare set\nLocation: 12 Harbour Street\nWith: Mira")
    }

    @Test @MainActor func destinationNameNeedsFullAccess() {
        let mock = MockEventKitExecutionStore()
        mock.eventEnvironment = EventKitContainerEnvironment(
            defaultCalendarIdentifier: "home",
            calendars: [
                EventKitCalendarSnapshot(
                    calendarIdentifier: "home", title: "Home", allowsContentModifications: true,
                    sourceIdentifier: "icloud", sourceTypeRawValue: EKSourceType.calDAV.rawValue, sourceTitle: "iCloud"
                )
            ],
            sources: []
        )
        let service = DraftExecutionService(store: mock)
        #expect(service.destinationName(for: .calendarEvent) == "Home (iCloud)")
        mock.eventAuthorization = .writeOnly
        #expect(service.destinationName(for: .calendarEvent) == nil)
    }

    @Test @MainActor func onlyUndeterminedAccessGetsThePreAlert() {
        let mock = MockEventKitExecutionStore()
        mock.eventAuthorization = .denied
        mock.reminderAuthorization = .notDetermined
        let service = DraftExecutionService(store: mock)
        #expect(service.undeterminedKinds(for: [.calendarEvent, .reminder]) == [.reminders])
    }

    @Test @MainActor func calendarSaveErrorMapsToCalendarSaveFailed() async {
        let mock = MockEventKitExecutionStore()
        mock.saveEventError = NSError(domain: "EKErrorDomain", code: 1)
        let service = DraftExecutionService(store: mock)

        do {
            _ = try await service.execute(sampleDraft(actionKind: .calendarEvent))
            Issue.record("Expected calendarSaveFailed")
        } catch ExecutionFailure.calendarSaveFailed {
            #expect(service.failureReason(for: ExecutionFailure.calendarSaveFailed, actionKind: .calendarEvent) == .calendarSaveFailed)
        } catch {
            Issue.record("Unexpected error \(error)")
        }
    }

    @Test @MainActor func reminderSaveErrorMapsToReminderSaveFailed() async {
        let mock = MockEventKitExecutionStore()
        mock.saveReminderError = NSError(domain: "EKErrorDomain", code: 2)
        let service = DraftExecutionService(store: mock)

        do {
            _ = try await service.execute(sampleDraft(actionKind: .reminder))
            Issue.record("Expected reminderSaveFailed")
        } catch ExecutionFailure.reminderSaveFailed {
            #expect(service.failureReason(for: ExecutionFailure.reminderSaveFailed, actionKind: .reminder) == .reminderSaveFailed)
        } catch {
            Issue.record("Unexpected error \(error)")
        }
    }

    @Test @MainActor func alreadyInFlightFailureReasonIsNil() {
        let service = DraftExecutionService(store: MockEventKitExecutionStore())
        #expect(service.failureReason(for: ExecutionFailure.alreadyInFlight, actionKind: .calendarEvent) == nil)
    }

    @Test @MainActor func failedDraftRemainsRetryable() async throws {
        let mock = MockEventKitExecutionStore()
        mock.saveEventError = NSError(domain: "EKErrorDomain", code: 9)
        let service = DraftExecutionService(store: mock)
        let draft = sampleDraft(actionKind: .calendarEvent)

        do {
            _ = try await service.execute(draft)
        } catch {
            // expected
        }

        let failed = draft.updating(executionState: .failed)
        #expect(DraftExecutionEligibility.canRetry(failed))

        mock.saveEventError = nil
        let result = try await service.execute(failed)
        #expect(result.nativeIdentifier == "event-default-event")
    }

    @Test func legacyFailureReasonRawValuesStillDecode() async throws {
        let container = try ModelContainer(
            for: IntakeRecord.self, ActionDraftRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let store = ActionStore(modelContainer: container)
        let intake = try await store.createIntake(sourceType: .text, imageData: nil)

        let calendarFailed = ActionDraftSnapshot(
            intakeID: intake.id,
            intentKind: .meeting,
            actionKind: .calendarEvent,
            title: "Legacy",
            sourcePhrase: "phrase",
            confidence: .high,
            confirmationState: .confirmed,
            executionState: .failed,
            executionError: .calendarFailed
        )
        _ = try await store.replaceDrafts(for: intake.id, drafts: [calendarFailed])
        let loaded = try await store.fetchDrafts(for: intake.id)
        #expect(loaded[0].executionError == .calendarFailed)
    }
}
