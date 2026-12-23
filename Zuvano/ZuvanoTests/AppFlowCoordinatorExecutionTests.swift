import EventKit
import Foundation
import Observation
import SwiftData
import Testing
@testable import Zuvano

@MainActor
struct AppFlowCoordinatorExecutionTests {
    private func makeCoordinator(
        executionService: DraftExecutionService
    ) throws -> (AppFlowCoordinator, ActionStore) {
        let container = try ModelContainer(
            for: IntakeRecord.self, ActionDraftRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let store = ActionStore(modelContainer: container)
        let pipeline = IntakePipeline(store: store, understandingEngine: FallbackUnderstandingEngine())
        let coordinator = AppFlowCoordinator(
            pipeline: pipeline,
            store: store,
            executionService: executionService
        )
        return (coordinator, store)
    }

    private func sampleDraft(
        intakeID: UUID,
        id: UUID = UUID(),
        actionKind: ActionKind = .calendarEvent,
        confirmationState: ConfirmationState = .pending,
        executionState: ExecutionState = .notStarted,
        executionError: FailureReason? = nil
    ) -> ActionDraftSnapshot {
        ActionDraftSnapshot(
            id: id,
            intakeID: intakeID,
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
            executionState: executionState,
            executionError: executionError
        )
    }

    private func makeCoordinatorWithPipeline(
        pipeline: IntakePipeline,
        store: ActionStore,
        executionService: DraftExecutionService
    ) -> AppFlowCoordinator {
        AppFlowCoordinator(pipeline: pipeline, store: store, executionService: executionService)
    }

    @discardableResult
    private func seedReview(
        coordinator: AppFlowCoordinator,
        store: ActionStore,
        makeDrafts: (UUID) -> [ActionDraftSnapshot]
    ) async throws -> UUID {
        let intake = try await store.createIntake(sourceType: .text, imageData: nil)
        let drafts = makeDrafts(intake.id)
        _ = try await store.updateIntake(id: intake.id, processingState: .readyForReview)
        _ = try await store.replaceDrafts(for: intake.id, drafts: drafts)
        coordinator.activeIntake = try await store.snapshot(for: intake.id)
        coordinator.drafts = try await store.fetchDrafts(for: intake.id)
        coordinator.flow = .actionReview
        return intake.id
    }

    @Test @MainActor func createAllExecutesMultipleDraftsToTerminalStates() async throws {
        let mock = MockEventKitExecutionStore()
        let service = DraftExecutionService(store: mock)
        let (coordinator, store) = try makeCoordinator(executionService: service)

        let intakeID = try await seedReview(
            coordinator: coordinator,
            store: store,
            makeDrafts: { intakeID in
                [
                    sampleDraft(intakeID: intakeID, actionKind: .calendarEvent),
                    sampleDraft(intakeID: intakeID, actionKind: .reminder)
                ]
            }
        )

        await coordinator.createAllReady()

        let loaded = try await store.fetchDrafts(for: intakeID)
        #expect(loaded.count == 2)
        #expect(loaded.allSatisfy { $0.executionState == .executed })
        #expect(loaded.allSatisfy { $0.nativeIdentifier != nil })
        #expect(coordinator.canFinishReview)
        let result = try #require(coordinator.feedback)
        #expect(result.haptic == .success)
        #expect(result.announcement == "Added 1 event to Calendar. Added 1 reminder to Reminders.")
        await coordinator.createAllReady()
        #expect(coordinator.feedback == result)
        #expect(mock.saveEventCallCount == 1)
        #expect(mock.saveReminderCallCount == 1)
    }

    /// The whole batch counts as saving through every write, and stops counting once it ends.
    @Test func batchStaysMarkedAsSavingUntilTheLastWrite() async throws {
        let (coordinator, store) = try makeCoordinator(executionService: DraftExecutionService(store: MockEventKitExecutionStore()))
        try await seedReview(coordinator: coordinator, store: store) { intake in
            [sampleDraft(intakeID: intake), sampleDraft(intakeID: intake, actionKind: .reminder)]
        }
        let ids = Set(coordinator.drafts.map(\.id))
        var seen: [Set<UUID>] = []
        coordinator.updateDraftOverride = { draft in
            seen.append(coordinator.savingDraftIDs)
            return try await store.updateDraft(draft)
        }

        await coordinator.createAllReady()

        #expect(seen.count >= 4)
        #expect(seen.allSatisfy { $0 == ids })
        #expect(coordinator.savingDraftIDs.isEmpty)
    }

    @Test func deselectingEverythingIsOneUpdateWithOneHaptic() async throws {
        let (coordinator, store) = try makeCoordinator(executionService: DraftExecutionService(store: MockEventKitExecutionStore()))
        let intakeID = try await seedReview(coordinator: coordinator, store: store) { intake in
            [sampleDraft(intakeID: intake), sampleDraft(intakeID: intake, actionKind: .reminder)]
        }
        let ids = coordinator.drafts.map(\.id)
        let changes = ChangeCounter()
        changes.track { _ = coordinator.feedback }

        await coordinator.skipDrafts(ids: ids)

        #expect(coordinator.drafts.allSatisfy { $0.confirmationState == .rejected })
        #expect(coordinator.feedback?.haptic == .selection)
        #expect(changes.count == 1)
        #expect(try await store.fetchDrafts(for: intakeID).allSatisfy { $0.confirmationState == .rejected })

        await coordinator.restoreDrafts(ids: ids)
        #expect(coordinator.drafts.allSatisfy { $0.confirmationState == .pending })
        #expect(changes.count == 2)
    }

    @Test func retryingSeveralFailuresIsOneSaveWithOneResult() async throws {
        let mock = MockEventKitExecutionStore()
        mock.saveEventError = NSError(domain: "EKErrorDomain", code: 1)
        mock.saveReminderError = NSError(domain: "EKErrorDomain", code: 1)
        let (coordinator, store) = try makeCoordinator(executionService: DraftExecutionService(store: mock))
        try await seedReview(coordinator: coordinator, store: store) { intake in
            [sampleDraft(intakeID: intake), sampleDraft(intakeID: intake, actionKind: .reminder)]
        }
        await coordinator.createAllReady()
        let ids = coordinator.drafts.filter { $0.executionState == .failed }.map(\.id)
        #expect(ids.count == 2)

        mock.saveEventError = nil
        mock.saveReminderError = nil
        var seen: [Set<UUID>] = []
        coordinator.updateDraftOverride = { draft in
            seen.append(coordinator.savingDraftIDs)
            return try await store.updateDraft(draft)
        }
        await coordinator.retryExecution(ids: ids)

        #expect(!seen.isEmpty && seen.allSatisfy { $0 == Set(ids) })
        #expect(coordinator.savingDraftIDs.isEmpty)
        #expect(coordinator.feedback?.announcement == "Added 1 event to Calendar. Added 1 reminder to Reminders.")
    }

    @Test func partialBatchWarnsThenOnlyRetriesFailedItem() async throws {
        let mock = MockEventKitExecutionStore()
        mock.saveReminderError = NSError(domain: "EKErrorDomain", code: 1)
        let (coordinator, store) = try makeCoordinator(executionService: DraftExecutionService(store: mock))
        try await seedReview(coordinator: coordinator, store: store) { intake in
            [sampleDraft(intakeID: intake), sampleDraft(intakeID: intake, actionKind: .reminder)]
        }

        await coordinator.createAllReady()
        let result = try #require(coordinator.feedback)
        #expect(result.haptic == .warning)
        #expect(result.announcement?.contains("Added 1 event to Calendar") == true)
        #expect(result.announcement?.contains("Added 1 reminder") == false)
        let failed = try #require(coordinator.drafts.first { $0.executionState == .failed })
        mock.saveReminderError = nil
        await coordinator.retryExecution(ids: [failed.id])
        let retry = try #require(coordinator.feedback)
        #expect(retry.haptic == .success)
        #expect(retry.announcement == "Added 1 reminder to Reminders.")
        await coordinator.retryExecution(ids: [failed.id])
        #expect(coordinator.feedback == retry)
        #expect(mock.saveEventCallCount == 1)
        #expect(mock.saveReminderCallCount == 2)
    }

    @Test func reviewIsImmediateAndSelectionOnlySignalsPersistedChanges() async throws {
        let mock = MockEventKitExecutionStore()
        let (coordinator, _) = try makeCoordinator(executionService: DraftExecutionService(store: mock))
        await coordinator.startIntake(from: .pastedText("Remind me to call Nia tomorrow."))
        #expect(coordinator.flow == .actionReview)
        #expect(coordinator.feedback?.haptic == .imported)
        let draft = try #require(coordinator.drafts.first)
        await coordinator.skipDrafts(ids: [draft.id])
        let excluded = try #require(coordinator.feedback)
        #expect(excluded.haptic == .selection)
        await coordinator.skipDrafts(ids: [draft.id])
        #expect(coordinator.feedback == excluded)
        await coordinator.restoreDrafts(ids: [draft.id])
        #expect(coordinator.feedback?.haptic == .selection)
        #expect(coordinator.feedback != excluded)
        #expect(mock.saveReminderCallCount == 0)
    }

    @Test func failedProcessingOnlySignalsAgainOnExplicitRetry() async throws {
        let container = try ModelContainer(
            for: IntakeRecord.self, ActionDraftRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let store = ActionStore(modelContainer: container)
        let pipeline = IntakePipeline(
            store: store,
            understandingEngine: MockUnderstandingEngine(result: .failure(.extractionFailed))
        )
        let coordinator = makeCoordinatorWithPipeline(
            pipeline: pipeline, store: store,
            executionService: DraftExecutionService(store: MockEventKitExecutionStore())
        )
        await coordinator.startIntake(from: .sharedText("Try this conversation."))
        #expect(coordinator.flow == .pipelineFailure)
        let failure = try #require(coordinator.feedback)
        #expect(failure.haptic == .error)
        await coordinator.retryFromFailure()
        #expect(coordinator.flow == .pipelineFailure)
        #expect(coordinator.feedback?.haptic == .error)
        #expect(coordinator.feedback != failure)
        #expect(!coordinator.isWorking)
    }

    @Test func feedbackCanBeMutedAndNeverSignalsUncertainSuccess() {
        for signal in [ZuvanoHaptics.imported, .discarded, .selection, .warning, .error, .success] {
            #expect(signal.feedback(enabled: false) == nil)
            #expect(signal.feedback(enabled: true) != nil)
        }
        var batch = CreationFeedback()
        #expect(batch.result == nil)
        batch.needsVerification = true
        #expect(batch.result?.haptic == .warning)
        #expect(!ProcessingState.failed.isInProgress)
        #expect(!ProcessingState.readyForReview.isInProgress)
        #expect(!ProcessingState.discarded.isInProgress)
        #expect(ProcessingState.understanding.isInProgress)
    }

    @Test @MainActor func saveFailurePersistsFailedNotExecuting() async throws {
        let mock = MockEventKitExecutionStore()
        mock.saveEventError = NSError(domain: "EKErrorDomain", code: 1)
        let service = DraftExecutionService(store: mock)
        let (coordinator, store) = try makeCoordinator(executionService: service)

        let intakeID = try await seedReview(
            coordinator: coordinator,
            store: store,
            makeDrafts: { intakeID in
                [sampleDraft(intakeID: intakeID, actionKind: .calendarEvent)]
            }
        )

        await coordinator.createAllReady()

        let loaded = try await store.fetchDrafts(for: intakeID)[0]
        #expect(loaded.executionState == .failed)
        #expect(loaded.executionError == .calendarSaveFailed)
        #expect(coordinator.feedback?.haptic == .error)
        #expect(loaded.nativeIdentifier == nil)
        #expect(DraftExecutionEligibility.canRetry(loaded))
    }

    @Test @MainActor func permissionDeniedAfterPreAlertDoesNotPersistExecuting() async throws {
        let mock = MockEventKitExecutionStore()
        mock.eventAuthorization = .denied
        mock.requestEventsGranted = false
        let service = DraftExecutionService(store: mock)
        let (coordinator, store) = try makeCoordinator(executionService: service)

        _ = try await seedReview(
            coordinator: coordinator,
            store: store,
            makeDrafts: { intakeID in
                [sampleDraft(intakeID: intakeID, actionKind: .calendarEvent)]
            }
        )

        await coordinator.createAllReady()
        #expect(coordinator.showPermissionPreAlert)
        #expect(coordinator.feedback == nil)
        await coordinator.continueAfterPermissionPreAlert()
        #expect(coordinator.feedback?.haptic == .warning)

        let loaded = coordinator.drafts[0]
        #expect(loaded.executionState == .notStarted)
        #expect(loaded.confirmationState == .confirmed)
    }

    @Test @MainActor func accessScreenKnowsWhichKindsWereRefused() async throws {
        let mock = MockEventKitExecutionStore()
        mock.eventAuthorization = .denied
        mock.reminderAuthorization = .notDetermined
        let (coordinator, store) = try makeCoordinator(executionService: DraftExecutionService(store: mock))
        try await seedReview(coordinator: coordinator, store: store) { intake in
            [sampleDraft(intakeID: intake), sampleDraft(intakeID: intake, actionKind: .reminder)]
        }

        await coordinator.createAllReady()
        #expect(coordinator.showPermissionPreAlert)
        #expect(coordinator.refusedPermissionKinds == [.calendar])

        // Limited access can still be upgraded by an iOS prompt; turning it on in Settings clears the refusal.
        mock.eventAuthorization = .writeOnly
        #expect(coordinator.refusedPermissionKinds.isEmpty)
        mock.reminderAuthorization = .restricted
        #expect(coordinator.refusedPermissionKinds == [.reminders])
    }

    @Test @MainActor func overlappingCreateAllRunsSeriallyWithoutExecutingStuckState() async throws {
        let mock = MockEventKitExecutionStore()
        mock.saveEventDelayNanoseconds = 100_000_000
        let service = DraftExecutionService(store: mock)
        let (coordinator, store) = try makeCoordinator(executionService: service)

        let intakeID = try await seedReview(
            coordinator: coordinator,
            store: store,
            makeDrafts: { intakeID in
                [
                    sampleDraft(intakeID: intakeID, actionKind: .calendarEvent),
                    sampleDraft(intakeID: intakeID, actionKind: .calendarEvent)
                ]
            }
        )

        async let first: Void = coordinator.createAllReady()
        async let second: Void = coordinator.createAllReady()
        _ = await (first, second)

        let loaded = try await store.fetchDrafts(for: intakeID)
        #expect(loaded.allSatisfy { $0.executionState != .executing })
    }

    @Test @MainActor func relaunchRecoveryMarksInterruptedExecution() async throws {
        let store = try ActionStore(
            modelContainer: ModelContainer(
                for: IntakeRecord.self, ActionDraftRecord.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: true)
            )
        )
        let pipeline = IntakePipeline(store: store, understandingEngine: FallbackUnderstandingEngine())

        let intake = try await store.createIntake(sourceType: .text, imageData: nil)
        _ = try await store.updateIntake(id: intake.id, processingState: .readyForReview)
        let stuck = sampleDraft(
            intakeID: intake.id,
            actionKind: .calendarEvent,
            confirmationState: .confirmed,
            executionState: .executing
        )
        _ = try await store.replaceDrafts(for: intake.id, drafts: [stuck])

        let recovered = try await pipeline.recoverDraftExecutionStates(for: intake.id)
        #expect(recovered[0].executionState == .failed)
        #expect(recovered[0].executionError == .interrupted)
        #expect(recovered[0].nativeIdentifier == nil)
    }

    @Test(arguments: [ActionKind.calendarEvent, .reminder])
    func restartAfterNativeCommitDoesNotCreateAgain(kind: ActionKind) async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        func openStore() throws -> ActionStore {
            let configuration = ModelConfiguration(url: directory.appendingPathComponent("recovery.store"))
            let container = try ModelContainer(for: IntakeRecord.self, ActionDraftRecord.self, configurations: configuration)
            return ActionStore(modelContainer: container)
        }

        let eventKit = MockEventKitExecutionStore()
        let firstProcess = try openStore()
        let intake = try await firstProcess.createIntake(sourceType: .text, imageData: nil)
        _ = try await firstProcess.updateIntake(id: intake.id, processingState: .readyForReview)
        let draft = sampleDraft(
            intakeID: intake.id, actionKind: kind, confirmationState: .confirmed, executionState: .executing
        )
        _ = try await firstProcess.replaceDrafts(for: intake.id, drafts: [draft])
        _ = try await DraftExecutionService(store: eventKit).execute(draft)
        // Leave the stored draft at .executing, as after a kill before the identifier write.

        let restartedStore = try openStore()
        let coordinator = AppFlowCoordinator(
            pipeline: IntakePipeline(store: restartedStore), store: restartedStore,
            executionService: DraftExecutionService(store: eventKit),
            handoffStore: ShareHandoffStore(handoffDirectoryURL: directory.appendingPathComponent("handoff"))
        )
        await coordinator.recoverOnLaunch()
        try #require(coordinator.drafts.count == 1)
        #expect(coordinator.drafts[0].executionState == .failed)
        #expect(coordinator.drafts[0].executionError == .interrupted)
        #expect(coordinator.canFinishReview)
        await coordinator.retryExecution(ids: [draft.id])
        await coordinator.retryExecution(ids: [draft.id])
        #expect(eventKit.saveEventCallCount + eventKit.saveReminderCallCount == 1)
        #expect(coordinator.feedback == nil)
    }

    @Test @MainActor func discardDuringProcessingIgnoresLateOutcome() async throws {
        let container = try ModelContainer(
            for: IntakeRecord.self, ActionDraftRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let store = ActionStore(modelContainer: container)
        let pipeline = IntakePipeline(
            store: store,
            extractor: PassthroughTextExtractor(),
            understandingEngine: SlowUnderstandingEngine(delayNanoseconds: 300_000_000)
        )
        let coordinator = makeCoordinatorWithPipeline(
            pipeline: pipeline,
            store: store,
            executionService: DraftExecutionService(store: MockEventKitExecutionStore())
        )

        async let processing: Void = coordinator.startIntake(from: .pastedText("Remind me tomorrow."))
        try await Task.sleep(nanoseconds: 50_000_000)
        await coordinator.discardActiveIntake()
        await processing

        #expect(coordinator.flow == .home)
        #expect(coordinator.activeIntake == nil)
        #expect(coordinator.isWorking == false)
        #expect(coordinator.feedback?.haptic == .discarded)
        let active = try await store.fetchActiveSnapshots()
        #expect(active.isEmpty)
    }

    @Test @MainActor func processingStagePublishesBeforeUnderstandingCompletes() async throws {
        let container = try ModelContainer(
            for: IntakeRecord.self, ActionDraftRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let store = ActionStore(modelContainer: container)
        let gate = UnderstandingGate()
        let pipeline = IntakePipeline(
            store: store,
            extractor: PassthroughTextExtractor(),
            understandingEngine: BlockingUnderstandingEngine(gate: gate)
        )
        let coordinator = makeCoordinatorWithPipeline(
            pipeline: pipeline,
            store: store,
            executionService: DraftExecutionService(store: MockEventKitExecutionStore())
        )

        async let processing: Void = coordinator.startIntake(
            from: .pastedText("Remind me to call Sam tomorrow.")
        )
        await gate.waitUntilUnderstandingStarts()

        #expect(coordinator.flow == .processing)
        #expect(coordinator.activeIntake?.processingState == .understanding)
        #expect(coordinator.feedback == nil)

        await gate.release()
        await processing
        #expect(coordinator.flow == .actionReview)
        #expect(coordinator.drafts.isEmpty)
        #expect(coordinator.feedback?.announcement == "No plans found.")
        #expect(coordinator.feedback?.haptic == .imported)
    }

    @Test @MainActor func failedShareHandoffRecoversExistingIntake() async throws {
        let container = try ModelContainer(
            for: IntakeRecord.self, ActionDraftRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let store = ActionStore(modelContainer: container)
        let pipeline = IntakePipeline(store: store, understandingEngine: FallbackUnderstandingEngine())

        let previous = try await store.createIntake(sourceType: .text, imageData: nil)
        _ = try await store.updateIntake(
            id: previous.id,
            processingState: .readyForReview,
            extractedText: .some("Saved conversation.")
        )

        let handoffDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("zuvano-handoff-fail-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: handoffDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: handoffDirectory) }

        let token = UUID()
        let envelope = handoffDirectory.appendingPathComponent("\(token.uuidString).json")
        try Data("{\"sourceType\":\"not-a-source\"}".utf8).write(to: envelope)

        let coordinator = AppFlowCoordinator(
            pipeline: pipeline,
            store: store,
            executionService: DraftExecutionService(store: MockEventKitExecutionStore()),
            handoffStore: ShareHandoffStore(handoffDirectoryURL: handoffDirectory)
        )

        await coordinator.recoverOnLaunch()

        // The share waits behind the open review; nothing is discarded or replaced unasked.
        #expect(coordinator.waitingShareToken == token)
        #expect(coordinator.activeIntake?.id == previous.id)
        #expect(coordinator.activeIntake?.extractedText == "Saved conversation.")
        #expect(coordinator.flow == .actionReview)

        // Accepting the broken share reports the failure and still leaves the review in place.
        coordinator.reviewWaitingShare()
        for _ in 0..<100 where coordinator.alertMessage == nil {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(coordinator.alertMessage != nil)
        #expect(coordinator.activeIntake?.id == previous.id)
        #expect(coordinator.flow == .actionReview)
    }

    @Test @MainActor func secondStartPurgesFirstIntake() async throws {
        let container = try ModelContainer(
            for: IntakeRecord.self, ActionDraftRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let store = ActionStore(modelContainer: container)
        let pipeline = IntakePipeline(
            store: store,
            extractor: PassthroughTextExtractor(),
            understandingEngine: SlowUnderstandingEngine(delayNanoseconds: 400_000_000)
        )
        let coordinator = makeCoordinatorWithPipeline(
            pipeline: pipeline,
            store: store,
            executionService: DraftExecutionService(store: MockEventKitExecutionStore())
        )

        async let first: Void = coordinator.startIntake(from: .pastedText("First conversation."))
        try await Task.sleep(nanoseconds: 50_000_000)
        await coordinator.startIntake(from: .pastedText("Second conversation wins."))
        await first

        #expect(coordinator.activeIntake?.extractedText == "Second conversation wins.")
        let active = try await store.fetchActiveSnapshots()
        #expect(active.count == 1)
        #expect(active[0].extractedText == "Second conversation wins.")
    }

    @Test @MainActor func startIntakePurgesPreviousReadyForReviewIntake() async throws {
        let container = try ModelContainer(
            for: IntakeRecord.self, ActionDraftRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let imageDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("zuvano-coordinator-purge-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: imageDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: imageDirectory) }

        let store = ActionStore(modelContainer: container)
        await store.setImageStoreDirectory(imageDirectory)

        let pipeline = IntakePipeline(store: store, understandingEngine: FallbackUnderstandingEngine())
        let coordinator = makeCoordinatorWithPipeline(
            pipeline: pipeline,
            store: store,
            executionService: DraftExecutionService(store: MockEventKitExecutionStore())
        )

        let previous = try await store.createIntake(
            sourceType: .image,
            imageData: Data("screenshot".utf8)
        )
        let imageRef = try #require(previous.temporaryImageRef)
        _ = try await store.updateIntake(
            id: previous.id,
            processingState: .readyForReview,
            extractedText: .some("Old conversation text.")
        )

        await coordinator.startIntake(from: .pastedText("New paste."))

        let active = try await store.fetchActiveSnapshots()
        #expect(active.count == 1)
        #expect(active[0].id != previous.id)
        #expect(active[0].extractedText == "New paste.")
        #expect(try await store.snapshot(for: previous.id) == nil)
        #expect(FileManager.default.fileExists(atPath: imageDirectory.appendingPathComponent(imageRef).path) == false)
    }

    @Test @MainActor func nativeIDPersistenceFailureRetryDoesNotCallEventKitAgain() async throws {
        let mock = MockEventKitExecutionStore()
        let service = DraftExecutionService(store: mock)
        let (coordinator, store) = try makeCoordinator(executionService: service)

        var shouldFailExecutedPersist = true
        coordinator.updateDraftOverride = { draft in
            if shouldFailExecutedPersist,
               draft.executionState == .executed,
               draft.nativeIdentifier != nil {
                shouldFailExecutedPersist = false
                struct PersistError: Error {}
                throw PersistError()
            }
            return try await store.updateDraft(draft)
        }

        let draftID = UUID()
        let intakeID = try await seedReview(
            coordinator: coordinator,
            store: store,
            makeDrafts: { intakeID in
                [sampleDraft(intakeID: intakeID, id: draftID, actionKind: .calendarEvent)]
            }
        )

        await coordinator.createAllReady()

        #expect(mock.saveEventCallCount == 1)
        #expect(coordinator.lastExecutionAnnouncement == nil)
        #expect(coordinator.feedback?.haptic == .error)
        #expect(coordinator.drafts[0].executionError == .persistenceFailed)

        await coordinator.retryExecution(ids: [draftID])

        #expect(mock.saveEventCallCount == 1)
        let loaded = try await store.fetchDrafts(for: intakeID)[0]
        #expect(loaded.executionState == .executed)
        #expect(loaded.nativeIdentifier != nil)
        #expect(coordinator.lastExecutionAnnouncement != nil)
        #expect(coordinator.feedback?.haptic == nil)
    }

    @Test @MainActor func overlappingCreateAndRetrySerializeEventKitSaves() async throws {
        let mock = MockEventKitExecutionStore()
        mock.saveEventDelayNanoseconds = 250_000_000
        let service = DraftExecutionService(store: mock)
        let (coordinator, store) = try makeCoordinator(executionService: service)

        let pendingID = UUID()
        let failedID = UUID()
        _ = try await seedReview(
            coordinator: coordinator,
            store: store,
            makeDrafts: { intakeID in
                [
                    sampleDraft(intakeID: intakeID, id: pendingID, actionKind: .calendarEvent),
                    sampleDraft(
                        intakeID: intakeID,
                        id: failedID,
                        actionKind: .calendarEvent,
                        confirmationState: .confirmed,
                        executionState: .failed,
                        executionError: .calendarSaveFailed
                    )
                ]
            }
        )

        async let createAll: Void = coordinator.createAllReady()
        try await Task.sleep(nanoseconds: 20_000_000)
        async let retry: Void = coordinator.retryExecution(ids: [failedID])
        _ = await (createAll, retry)

        #expect(mock.maxConcurrentSaves == 1)
        #expect(mock.saveEventCallCount == 2)
    }
}

private struct SlowUnderstandingEngine: UnderstandingEngine {
    let delayNanoseconds: UInt64

    nonisolated init(delayNanoseconds: UInt64) {
        self.delayNanoseconds = delayNanoseconds
    }

    nonisolated func understand(_ text: String) async throws -> UnderstandingResult {
        try await Task.sleep(nanoseconds: delayNanoseconds)
        return try await FallbackUnderstandingEngine().understand(text)
    }
}

private actor UnderstandingGate {
    private var understandingStarted = false
    private var isReleased = false
    private var startWaiter: CheckedContinuation<Void, Never>?
    private var releaseWaiter: CheckedContinuation<Void, Never>?

    func waitUntilUnderstandingStarts() async {
        guard !understandingStarted else { return }
        await withCheckedContinuation { startWaiter = $0 }
    }

    func markUnderstandingStarted() {
        understandingStarted = true
        startWaiter?.resume()
        startWaiter = nil
    }

    func waitForRelease() async {
        guard !isReleased else { return }
        await withCheckedContinuation { releaseWaiter = $0 }
    }

    func release() {
        isReleased = true
        releaseWaiter?.resume()
        releaseWaiter = nil
    }
}

private struct BlockingUnderstandingEngine: UnderstandingEngine {
    let gate: UnderstandingGate

    func understand(_ text: String) async throws -> UnderstandingResult {
        _ = text
        await gate.markUnderstandingStarted()
        await gate.waitForRelease()
        return UnderstandingResult(intents: [], engine: .fallback)
    }
}

/// Counts how often an observed value changes, re-arming after each change.
@MainActor
private final class ChangeCounter {
    private(set) var count = 0

    func track(_ read: @escaping @MainActor () -> Void) {
        withObservationTracking(read) {
            MainActor.assumeIsolated {
                self.count += 1
                Task { self.track(read) }
            }
        }
    }
}
