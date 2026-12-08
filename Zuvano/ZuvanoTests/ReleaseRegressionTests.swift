import EventKit
import Foundation
import SwiftData
import SwiftUI
import Testing
import UIKit
@testable import Zuvano

/// Regressions for the December 2026 release audit: permission recovery, interrupted and
/// concurrent native saves, stale edits, share handoff replay and draft preservation.
@MainActor
struct ReleaseRegressionTests {
    private struct Harness {
        let coordinator: AppFlowCoordinator
        let store: ActionStore
        let handoff: ShareHandoffStore
        let handoffDirectory: URL
        let eventKit: MockEventKitExecutionStore
    }

    private func makeHarness(
        container: ModelContainer? = nil,
        handoffDirectory: URL? = nil,
        eventKit: MockEventKitExecutionStore? = nil
    ) throws -> Harness {
        let eventKit = eventKit ?? MockEventKitExecutionStore()
        let container = try container ?? ModelContainer(
            for: IntakeRecord.self, ActionDraftRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let directory = handoffDirectory ?? FileManager.default.temporaryDirectory
            .appendingPathComponent("zuvano-release-handoff-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let store = ActionStore(modelContainer: container)
        let handoff = ShareHandoffStore(handoffDirectoryURL: directory)
        let coordinator = AppFlowCoordinator(
            pipeline: IntakePipeline(
                store: store,
                extractor: PassthroughTextExtractor(),
                understandingEngine: FallbackUnderstandingEngine()
            ),
            store: store,
            executionService: DraftExecutionService(store: eventKit),
            handoffStore: handoff,
            recentStore: RecentActionStore(defaults: UserDefaults(suiteName: "zuvano-tests-\(UUID().uuidString)")!)
        )
        return Harness(
            coordinator: coordinator, store: store, handoff: handoff,
            handoffDirectory: directory, eventKit: eventKit
        )
    }

    private func draft(
        intakeID: UUID,
        id: UUID = UUID(),
        kind: ActionKind,
        title: String? = nil,
        ambiguous: Bool = false,
        confirmationState: ConfirmationState = .pending,
        executionState: ExecutionState = .notStarted,
        nativeIdentifier: String? = nil,
        executionError: FailureReason? = nil
    ) -> ActionDraftSnapshot {
        ActionDraftSnapshot(
            id: id,
            intakeID: intakeID,
            intentKind: kind == .calendarEvent ? .meeting : .reminder,
            actionKind: kind,
            title: title ?? (kind == .calendarEvent ? "Meet the locksmith" : "Send the lock photo"),
            sourcePhrase: "Sample phrase",
            when: ActionDateTime(
                rawExpression: "tomorrow 1 PM",
                startDate: Date(timeIntervalSince1970: 1_900_000_000),
                ambiguous: ambiguous
            ),
            confidence: .high,
            ambiguous: ambiguous,
            confirmationState: confirmationState,
            executionState: executionState,
            nativeIdentifier: nativeIdentifier,
            executionError: executionError
        )
    }

    @discardableResult
    private func seedReview(_ harness: Harness, drafts makeDrafts: (UUID) -> [ActionDraftSnapshot]) async throws -> UUID {
        let intake = try await harness.store.createIntake(sourceType: .text, imageData: nil, sourceText: "Conversation")
        _ = try await harness.store.updateIntake(id: intake.id, processingState: .readyForReview)
        _ = try await harness.store.replaceDrafts(for: intake.id, drafts: makeDrafts(intake.id))
        harness.coordinator.activeIntake = try await harness.store.snapshot(for: intake.id)
        harness.coordinator.drafts = try await harness.store.fetchDrafts(for: intake.id)
        harness.coordinator.flow = .actionReview
        return intake.id
    }

    private func writeShare(_ text: String, to harness: Harness, age: TimeInterval) throws -> UUID {
        let result = try harness.handoff.write(source: .sharedText(text))
        let date = Date().addingTimeInterval(-age)
        let envelope = harness.handoffDirectory.appendingPathComponent("\(result.token.uuidString).json")
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: envelope.path)
        return result.token
    }

    private func waitUntil(_ condition: @MainActor () -> Bool) async throws {
        for _ in 0..<200 where !condition() {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(condition())
    }

    // MARK: Mixed permissions

    @Test(arguments: [ActionKind.reminder, .calendarEvent])
    func deniedKindCanBeAddedAfterAccessIsRestored(blocked: ActionKind) async throws {
        let eventKit = MockEventKitExecutionStore()
        if blocked == .reminder {
            eventKit.reminderAuthorization = .denied
            eventKit.requestRemindersGranted = false
        } else {
            eventKit.eventAuthorization = .denied
            eventKit.requestEventsGranted = false
        }
        let harness = try makeHarness(eventKit: eventKit)
        let intakeID = try await seedReview(harness) { id in
            [draft(intakeID: id, kind: .calendarEvent), draft(intakeID: id, kind: .reminder)]
        }

        await harness.coordinator.createAllReady()

        #expect(!harness.coordinator.showPermissionPreAlert)
        let blockedDraft = try #require(harness.coordinator.drafts.first { $0.actionKind == blocked })
        #expect(DraftExecutionEligibility.isAwaitingExecution(blockedDraft))
        #expect(harness.coordinator.isIncludedInBatch(blockedDraft))
        #expect(!harness.coordinator.canFinishReview)
        #expect(harness.coordinator.deniedPermissionKinds == [DraftExecutionService.permissionKind(for: blocked)])

        // The person allows access in Settings and returns.
        if blocked == .reminder {
            eventKit.reminderAuthorization = .fullAccess
        } else {
            eventKit.eventAuthorization = .fullAccess
        }
        await harness.coordinator.handleSceneActivation()
        #expect(harness.coordinator.deniedPermissionKinds.isEmpty)

        await harness.coordinator.createAllReady()

        let stored = try await harness.store.fetchDrafts(for: intakeID)
        #expect(stored.allSatisfy { $0.executionState == .executed && $0.nativeIdentifier != nil })
        #expect(eventKit.saveEventCallCount == 1)
        #expect(eventKit.saveReminderCallCount == 1)
        #expect(harness.coordinator.canFinishReview)
    }

    @Test func strandedApprovedDraftFromAnEarlierLaunchCanBeAdded() async throws {
        let container = try ModelContainer(
            for: IntakeRecord.self, ActionDraftRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let harness = try makeHarness(container: container)
        let stuckID = UUID()
        let intakeID = try await seedReview(harness) { id in
            [
                draft(intakeID: id, kind: .calendarEvent, confirmationState: .confirmed,
                      executionState: .executed, nativeIdentifier: "event-1"),
                draft(intakeID: id, id: stuckID, kind: .reminder, confirmationState: .confirmed)
            ]
        }

        let relaunched = try makeHarness(container: container, eventKit: harness.eventKit)
        await relaunched.coordinator.recoverOnLaunch()
        #expect(relaunched.coordinator.flow == .actionReview)
        #expect(!relaunched.coordinator.canFinishReview)

        await relaunched.coordinator.createDraft(id: stuckID)

        let stored = try await relaunched.store.fetchDrafts(for: intakeID)
        #expect(stored.allSatisfy { $0.executionState == .executed })
        #expect(harness.eventKit.saveReminderCallCount == 1)
        #expect(harness.eventKit.saveEventCallCount == 0)
        #expect(relaunched.coordinator.canFinishReview)
    }

    @Test func deniedAccessSkipsThePreAlertAndLeavesTheDraftWaiting() async throws {
        let eventKit = MockEventKitExecutionStore()
        eventKit.eventAuthorization = .denied
        eventKit.requestEventsGranted = false
        let harness = try makeHarness(eventKit: eventKit)
        try await seedReview(harness) { [draft(intakeID: $0, kind: .calendarEvent)] }

        await harness.coordinator.createAllReady()

        #expect(!harness.coordinator.showPermissionPreAlert)
        #expect(DraftExecutionEligibility.isAwaitingExecution(harness.coordinator.drafts[0]))
        #expect(eventKit.saveEventCallCount == 0)
        #expect(harness.coordinator.lastExecutionAnnouncement == "Not added. Calendar access is needed.")
    }

    // MARK: Stale edits and concurrent operations

    @Test func staleEditorCopyCannotRollBackASavedItem() async throws {
        let harness = try makeHarness()
        let id = UUID()
        let intakeID = try await seedReview(harness) { [draft(intakeID: $0, id: id, kind: .calendarEvent)] }
        let editorCopy = harness.coordinator.drafts[0]

        await harness.coordinator.createAllReady()
        let renamed = ActionDraftSnapshot(
            id: editorCopy.id, intakeID: editorCopy.intakeID, intentKind: editorCopy.intentKind,
            actionKind: editorCopy.actionKind, title: "Renamed", sourcePhrase: editorCopy.sourcePhrase,
            when: editorCopy.when, confidence: editorCopy.confidence,
            confirmationState: editorCopy.confirmationState, executionState: editorCopy.executionState,
            nativeIdentifier: editorCopy.nativeIdentifier
        )
        await harness.coordinator.saveEdits(renamed)

        let stored = try await harness.store.fetchDrafts(for: intakeID)[0]
        #expect(stored.executionState == .executed)
        #expect(stored.nativeIdentifier == "event-default-event")
        #expect(stored.title == "Meet the locksmith")
        #expect(harness.coordinator.alertMessage != nil)

        await harness.coordinator.retryExecution(id: id)
        await harness.coordinator.createAllReady()
        #expect(harness.eventKit.saveEventCallCount == 1)
    }

    @Test func editMergesFieldsWithoutResettingApproval() async throws {
        let eventKit = MockEventKitExecutionStore()
        eventKit.reminderAuthorization = .denied
        eventKit.requestRemindersGranted = false
        let harness = try makeHarness(eventKit: eventKit)
        let intakeID = try await seedReview(harness) { [draft(intakeID: $0, kind: .reminder)] }
        let editorCopy = harness.coordinator.drafts[0]
        await harness.coordinator.createAllReady()

        let edited = ActionDraftSnapshot(
            id: editorCopy.id, intakeID: editorCopy.intakeID, intentKind: editorCopy.intentKind,
            actionKind: .reminder, title: "Send both lock photos", sourcePhrase: editorCopy.sourcePhrase,
            when: editorCopy.when, location: "Front door", confidence: editorCopy.confidence,
            confirmationState: .pending
        )
        await harness.coordinator.saveEdits(edited)

        let stored = try await harness.store.fetchDrafts(for: intakeID)[0]
        #expect(stored.title == "Send both lock photos")
        #expect(stored.location == "Front door")
        #expect(stored.confirmationState == .confirmed)
        #expect(stored.executionState == .notStarted)
    }

    @Test func editDuringSaveWaitsAndIsRejected() async throws {
        let harness = try makeHarness()
        harness.eventKit.saveEventDelayNanoseconds = 200_000_000
        let intakeID = try await seedReview(harness) { [draft(intakeID: $0, kind: .calendarEvent)] }
        let editorCopy = harness.coordinator.drafts[0]

        async let saving: Void = harness.coordinator.createAllReady()
        try await Task.sleep(for: .milliseconds(30))
        let renamed = editorCopy.applyingEdits(from: ActionDraftSnapshot(
            intakeID: editorCopy.intakeID, intentKind: .meeting, actionKind: .calendarEvent,
            title: "Renamed", sourcePhrase: "", when: editorCopy.when, confidence: .high
        ))
        async let editing: Void = harness.coordinator.saveEdits(renamed)
        _ = await (saving, editing)

        let stored = try await harness.store.fetchDrafts(for: intakeID)[0]
        #expect(stored.executionState == .executed)
        #expect(stored.title == "Meet the locksmith")
        #expect(harness.eventKit.saveEventCallCount == 1)
    }

    @Test func discardDropsASaveTappedWhileItIsClosing() async throws {
        let harness = try makeHarness()
        harness.eventKit.saveEventDelayNanoseconds = 250_000_000
        let firstID = UUID()
        let secondID = UUID()
        try await seedReview(harness) { intakeID in
            [
                draft(intakeID: intakeID, id: firstID, kind: .calendarEvent),
                draft(intakeID: intakeID, id: secondID, kind: .reminder)
            ]
        }

        async let saving: Void = harness.coordinator.createDraft(id: firstID)
        try await Task.sleep(for: .milliseconds(30))
        async let discarding: Void = harness.coordinator.discardActiveIntake()
        try await Task.sleep(for: .milliseconds(30))
        async let second: Void = harness.coordinator.createDraft(id: secondID)
        _ = await (saving, discarding, second)

        #expect(harness.eventKit.saveEventCallCount == 1)
        #expect(harness.eventKit.saveReminderCallCount == 0)
        #expect(harness.coordinator.flow == .home)
    }

    @Test func clearingApproximateTimeKeepsALowConfidenceDraftOutOfTheBatch() async throws {
        let harness = try makeHarness()
        let id = UUID()
        let intakeID = try await seedReview(harness) { intakeID in
            [
                ActionDraftSnapshot(
                    id: id, intakeID: intakeID, intentKind: .reminder, actionKind: .reminder,
                    title: "Wire the deposit", sourcePhrase: "example", confidence: .low, ambiguous: true
                )
            ]
        }
        let current = harness.coordinator.drafts[0]
        let edited = ActionDraftSnapshot(
            id: current.id, intakeID: current.intakeID, intentKind: current.intentKind,
            actionKind: current.actionKind, title: current.title, sourcePhrase: current.sourcePhrase,
            when: current.when, confidence: current.confidence, ambiguous: false
        )
        await harness.coordinator.saveEdits(edited)

        let stored = try await harness.store.fetchDrafts(for: intakeID)[0]
        #expect(stored.ambiguous == false)
        #expect(stored.confidence == .low)
        #expect(DraftValidator.needsCheckBeforeBatch(stored))
        #expect(!harness.coordinator.isIncludedInBatch(stored))
    }

    @Test func discardWaitsForAnInFlightSave() async throws {
        let harness = try makeHarness()
        harness.eventKit.saveEventDelayNanoseconds = 200_000_000
        let intakeID = try await seedReview(harness) { [draft(intakeID: $0, kind: .calendarEvent)] }

        async let saving: Void = harness.coordinator.createAllReady()
        try await Task.sleep(for: .milliseconds(30))
        async let discarding: Void = harness.coordinator.discardActiveIntake()
        _ = await (saving, discarding)

        #expect(harness.eventKit.saveEventCallCount == 1)
        #expect(harness.coordinator.alertMessage == nil)
        #expect(harness.coordinator.flow == .home)
        #expect(try await harness.store.snapshot(for: intakeID) == nil)
        #expect(harness.coordinator.recentStore.items.count == 1)
    }

    @Test func interruptedSaveNeedsAnExplicitCheckBeforeAddingAgain() async throws {
        let harness = try makeHarness()
        let id = UUID()
        let intakeID = try await seedReview(harness) { intakeID in
            [draft(intakeID: intakeID, id: id, kind: .reminder, confirmationState: .confirmed,
                   executionState: .failed, executionError: .interrupted)]
        }

        await harness.coordinator.createAllReady()
        await harness.coordinator.retryExecution(id: id)
        #expect(harness.eventKit.saveReminderCallCount == 0)

        await harness.coordinator.addAgainAfterCheckingDestination(id: id)
        await harness.coordinator.addAgainAfterCheckingDestination(id: id)

        let stored = try await harness.store.fetchDrafts(for: intakeID)[0]
        #expect(stored.executionState == .executed)
        #expect(harness.eventKit.saveReminderCallCount == 1)
    }

    // MARK: Approximate drafts

    @Test func approximateDraftStaysOutOfTheBatchUntilIncluded() async throws {
        let harness = try makeHarness()
        let approximateID = UUID()
        let intakeID = try await seedReview(harness) { id in
            [
                draft(intakeID: id, kind: .reminder),
                draft(intakeID: id, id: approximateID, kind: .calendarEvent, ambiguous: true)
            ]
        }
        let approximate = try #require(harness.coordinator.drafts.first { $0.id == approximateID })
        #expect(DraftValidator.canCreate(approximate))
        #expect(!harness.coordinator.isIncludedInBatch(approximate))

        await harness.coordinator.createAllReady()
        #expect(harness.eventKit.saveEventCallCount == 0)
        #expect(harness.eventKit.saveReminderCallCount == 1)
        #expect(!harness.coordinator.canFinishReview)

        await harness.coordinator.toggleInclusion(id: approximateID)
        await harness.coordinator.createAllReady()
        #expect(harness.eventKit.saveEventCallCount == 1)
        let stored = try await harness.store.fetchDrafts(for: intakeID)
        #expect(stored.allSatisfy { $0.executionState == .executed })
    }

    @Test func approximateDraftCanBeExcludedToFinish() async throws {
        let harness = try makeHarness()
        let id = UUID()
        try await seedReview(harness) { [draft(intakeID: $0, id: id, kind: .calendarEvent, ambiguous: true)] }

        await harness.coordinator.toggleInclusion(id: id)
        #expect(harness.coordinator.isIncludedInBatch(harness.coordinator.drafts[0]))
        await harness.coordinator.toggleInclusion(id: id)
        #expect(harness.coordinator.drafts[0].confirmationState == .rejected)
        #expect(harness.coordinator.canFinishReview)
        #expect(harness.eventKit.saveEventCallCount == 0)
    }

    // MARK: Share handoff queue

    @Test func queuedSharesOpenOldestFirstAndNeverReplaceAnOpenReview() async throws {
        let container = try ModelContainer(
            for: IntakeRecord.self, ActionDraftRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let first = try makeHarness(container: container)
        _ = try writeShare("Remind me to water the plants tomorrow.", to: first, age: 120)
        let newer = try writeShare("Remind me to call the florist on Friday.", to: first, age: 60)

        await first.coordinator.recoverOnLaunch()
        #expect(first.coordinator.activeIntake?.extractedText == "Remind me to water the plants tomorrow.")
        #expect(first.handoff.pendingTokens() == [newer])
        #expect(first.coordinator.pendingShareCount == 1)

        // Relaunch twice: the open review survives and the newer share keeps waiting.
        for _ in 0..<2 {
            let relaunched = try makeHarness(container: container, handoffDirectory: first.handoffDirectory)
            await relaunched.coordinator.recoverOnLaunch()
            #expect(relaunched.coordinator.activeIntake?.extractedText == "Remind me to water the plants tomorrow.")
            #expect(relaunched.coordinator.flow == .actionReview)
            #expect(relaunched.handoff.pendingTokens() == [newer])
            #expect(relaunched.coordinator.alertMessage != nil)
        }

        let last = try makeHarness(container: container, handoffDirectory: first.handoffDirectory)
        await last.coordinator.recoverOnLaunch()
        await last.coordinator.discardActiveIntake()
        try await waitUntil { last.coordinator.activeIntake?.extractedText == "Remind me to call the florist on Friday." }
        try await waitUntil { last.coordinator.flow == .actionReview }
        #expect(last.handoff.pendingTokens().isEmpty)
        let active = try await last.store.fetchActiveSnapshots()
        #expect(active.count == 1)
    }

    @Test func alreadyAcceptedShareIsNotImportedTwice() async throws {
        let harness = try makeHarness()
        let token = try writeShare("Remind me to water the plants tomorrow.", to: harness, age: 10)
        // A termination after the intake was stored but before the payload was deleted.
        let accepted = try await harness.store.createIntake(
            sourceType: .shareText, imageData: nil, sourceText: "Remind me to water the plants tomorrow.",
            handoffToken: token
        )
        _ = try await harness.store.updateIntake(id: accepted.id, processingState: .understanding)

        await harness.coordinator.recoverOnLaunch()

        #expect(harness.handoff.pendingTokens().isEmpty)
        let active = try await harness.store.fetchActiveSnapshots()
        #expect(active.map(\.id) == [accepted.id])
    }

    @Test func shareOpensWhenTheAppReturnsToTheForeground() async throws {
        let harness = try makeHarness()
        await harness.coordinator.recoverOnLaunch()
        #expect(harness.coordinator.flow == .home)

        _ = try writeShare("Remind me to water the plants tomorrow.", to: harness, age: 1)
        await harness.coordinator.handleSceneActivation()

        #expect(harness.coordinator.activeIntake?.sourceType == .shareText)
        #expect(harness.coordinator.flow == .actionReview || harness.coordinator.flow == .processing)
        #expect(harness.handoff.pendingTokens().isEmpty)
    }

    @Test func shareWaitsWhileTypingAndOpensAfterCancel() async throws {
        let harness = try makeHarness()
        await harness.coordinator.recoverOnLaunch()
        harness.coordinator.showHomeTextEntry()

        let token = try writeShare("Remind me to water the plants tomorrow.", to: harness, age: 1)
        await harness.coordinator.handleSceneActivation()
        #expect(harness.coordinator.flow == .homeTextEntry)
        #expect(harness.handoff.pendingTokens() == [token])

        harness.coordinator.cancelHomeTextEntry()
        try await waitUntil { harness.handoff.pendingTokens().isEmpty }
        try await waitUntil { harness.coordinator.activeIntake?.sourceType == .shareText }
    }

    @Test func unreadableShareIsRemovedAndTheNextOneStillOpens() async throws {
        let harness = try makeHarness()
        let broken = UUID()
        let brokenURL = harness.handoffDirectory.appendingPathComponent("\(broken.uuidString).json")
        try Data("{\"sourceType\":\"shareImage\"}".utf8).write(to: brokenURL)
        try FileManager.default.setAttributes(
            [.modificationDate: Date().addingTimeInterval(-120)], ofItemAtPath: brokenURL.path
        )
        _ = try writeShare("Remind me to water the plants tomorrow.", to: harness, age: 60)

        await harness.coordinator.recoverOnLaunch()

        #expect(harness.handoff.pendingTokens().isEmpty)
        #expect(harness.coordinator.activeIntake?.sourceType == .shareText)
        #expect(harness.coordinator.alertTitle == "Couldn't open that share")
    }

    @Test func oversizedTextIsRejectedBeforeAnythingIsStored() async throws {
        let harness = try makeHarness()
        let pipeline = IntakePipeline(store: harness.store, understandingEngine: FallbackUnderstandingEngine())
        let huge = String(repeating: "a", count: IntakePipeline.maxTextLength + 1)
        await #expect(throws: IntakePipeline.PipelineError.self) {
            _ = try await pipeline.startIntake(from: .sharedText(huge))
        }
        #expect(try await harness.store.fetchActiveSnapshots().isEmpty)
    }

    // MARK: Storage

    @Test func launchRemovesOrphanedTemporaryImagesButKeepsReferencedOnes() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("zuvano-release-images-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let harness = try makeHarness()
        await harness.store.setImageStoreDirectory(directory)
        let kept = try await harness.store.createIntake(sourceType: .image, imageData: Data("kept".utf8))
        _ = try await harness.store.updateIntake(
            id: kept.id, processingState: .failed, failedStage: .some(.extraction), failureReason: .some(.ocrFailed)
        )
        let orphan = directory.appendingPathComponent("\(UUID().uuidString).img")
        try Data("orphan".utf8).write(to: orphan)

        await harness.coordinator.recoverOnLaunch()

        #expect(!FileManager.default.fileExists(atPath: orphan.path))
        let keptRef = try #require(kept.temporaryImageRef)
        #expect(FileManager.default.fileExists(atPath: directory.appendingPathComponent(keptRef).path))
    }

    // MARK: Rendering

    @Test func dynamicColorsResolveOffTheMainThread() async {
        let resolved = await Task.detached {
            let dark = UITraitCollection(userInterfaceStyle: .dark)
            return [
                ZuvanoColors.canvas, ZuvanoColors.cardBackground, ZuvanoColors.cardBorder, ZuvanoColors.neutralFill
            ].map { UIColor($0).resolvedColor(with: dark) }
        }.value
        #expect(resolved.count == 4)
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        #expect(resolved[0].getRed(&red, green: &green, blue: &blue, alpha: &alpha))
        #expect(abs(red * 255 - 20) < 0.5 && abs(green * 255 - 19) < 0.5 && abs(blue * 255 - 17) < 0.5)
    }
}
