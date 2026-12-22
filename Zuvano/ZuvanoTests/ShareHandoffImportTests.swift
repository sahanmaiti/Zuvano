import Foundation
import SwiftData
import Testing
@testable import Zuvano

/// Share extensions can't reliably open Zuvano, so the app picks their handoff up when it becomes active.
@MainActor
@Suite struct ShareHandoffImportTests {
    private struct Fixture {
        let coordinator: AppFlowCoordinator
        let store: ActionStore
        let handoff: ShareHandoffStore
        let directory: URL
    }

    private func makeFixture() throws -> Fixture {
        let container = try ModelContainer(
            for: IntakeRecord.self, ActionDraftRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let store = ActionStore(modelContainer: container)
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("zuvano-import-tests-\(UUID().uuidString)", isDirectory: true)
        let handoff = ShareHandoffStore(handoffDirectoryURL: directory)
        let coordinator = AppFlowCoordinator(
            pipeline: IntakePipeline(store: store, understandingEngine: FallbackUnderstandingEngine()),
            store: store,
            executionService: DraftExecutionService(store: MockEventKitExecutionStore()),
            handoffStore: handoff
        )
        return Fixture(coordinator: coordinator, store: store, handoff: handoff, directory: directory)
    }

    private func seedOpenReview(in fixture: Fixture) async throws -> UUID {
        let intake = try await fixture.store.createIntake(sourceType: .text, imageData: nil)
        _ = try await fixture.store.updateIntake(
            id: intake.id, processingState: .readyForReview, extractedText: .some("Open review.")
        )
        return intake.id
    }

    @Test func importsAPendingShareWhenTheAppBecomesActive() async throws {
        let fixture = try makeFixture()
        defer { try? FileManager.default.removeItem(at: fixture.directory) }
        await fixture.coordinator.recoverOnLaunch()
        #expect(fixture.coordinator.flow == .home)

        _ = try fixture.handoff.write(source: .sharedText("Lunch with Ana on Friday at noon."))
        await fixture.coordinator.importPendingHandoffs()

        #expect(fixture.coordinator.flow == .actionReview)
        #expect(fixture.coordinator.activeIntake?.extractedText == "Lunch with Ana on Friday at noon.")
        #expect(fixture.handoff.pendingTokens().isEmpty)
    }

    @Test func doesNothingBeforeLaunchRecoveryHasRun() async throws {
        let fixture = try makeFixture()
        defer { try? FileManager.default.removeItem(at: fixture.directory) }
        _ = try fixture.handoff.write(source: .sharedText("Too early."))

        await fixture.coordinator.importPendingHandoffs()

        #expect(fixture.coordinator.flow == .home)
        #expect(fixture.handoff.pendingTokens().count == 1)
    }

    @Test func importsOnlyTheNewestShareAndDropsOlderOnes() async throws {
        let fixture = try makeFixture()
        defer { try? FileManager.default.removeItem(at: fixture.directory) }
        await fixture.coordinator.recoverOnLaunch()

        let older = try fixture.handoff.write(source: .sharedText("Older share.")).token
        let olderManifest = fixture.directory.appendingPathComponent("\(older.uuidString).json")
        try FileManager.default.setAttributes(
            [.modificationDate: Date.now.addingTimeInterval(-60)], ofItemAtPath: olderManifest.path
        )
        _ = try fixture.handoff.write(source: .sharedText("Newest share."))

        await fixture.coordinator.importPendingHandoffs()

        #expect(fixture.coordinator.activeIntake?.extractedText == "Newest share.")
        #expect(fixture.handoff.pendingTokens().isEmpty)
    }

    @Test func aShareWaitsInsteadOfReplacingAReviewInProgress() async throws {
        let fixture = try makeFixture()
        defer { try? FileManager.default.removeItem(at: fixture.directory) }
        let reviewID = try await seedOpenReview(in: fixture)
        await fixture.coordinator.recoverOnLaunch()
        #expect(fixture.coordinator.flow == .actionReview)

        _ = try fixture.handoff.write(source: .sharedText("New share."))
        await fixture.coordinator.importPendingHandoffs()

        #expect(fixture.coordinator.waitingShareToken != nil)
        #expect(fixture.coordinator.activeIntake?.id == reviewID)
        #expect(fixture.coordinator.flow == .actionReview)
        #expect(fixture.handoff.pendingTokens().count == 1)
        #expect(try await fixture.store.fetchActiveSnapshots().map(\.id) == [reviewID])
    }

    @Test func reviewingAWaitingShareReplacesTheOpenReview() async throws {
        let fixture = try makeFixture()
        defer { try? FileManager.default.removeItem(at: fixture.directory) }
        let reviewID = try await seedOpenReview(in: fixture)
        await fixture.coordinator.recoverOnLaunch()
        _ = try fixture.handoff.write(source: .sharedText("New share."))
        await fixture.coordinator.importPendingHandoffs()

        fixture.coordinator.reviewWaitingShare()
        for _ in 0..<100 where fixture.coordinator.activeIntake?.id == reviewID {
            try await Task.sleep(for: .milliseconds(20))
        }

        #expect(fixture.coordinator.waitingShareToken == nil)
        #expect(fixture.coordinator.activeIntake?.extractedText == "New share.")
        #expect(fixture.handoff.pendingTokens().isEmpty)
    }

    @Test func decliningAWaitingShareKeepsTheReviewAndStopsAsking() async throws {
        let fixture = try makeFixture()
        defer { try? FileManager.default.removeItem(at: fixture.directory) }
        let reviewID = try await seedOpenReview(in: fixture)
        await fixture.coordinator.recoverOnLaunch()
        _ = try fixture.handoff.write(source: .sharedText("New share."))
        await fixture.coordinator.importPendingHandoffs()

        fixture.coordinator.deferWaitingShare()
        await fixture.coordinator.importPendingHandoffs()

        #expect(fixture.coordinator.waitingShareToken == nil)
        #expect(fixture.coordinator.activeIntake?.id == reviewID)
        // Still on disk, so the next launch can offer it again until it expires.
        #expect(fixture.handoff.pendingTokens().count == 1)
    }

    @Test func aBrokenShareDuringAReviewKeepsTheReviewOnScreen() async throws {
        let fixture = try makeFixture()
        defer { try? FileManager.default.removeItem(at: fixture.directory) }
        let reviewID = try await seedOpenReview(in: fixture)
        await fixture.coordinator.recoverOnLaunch()
        try FileManager.default.createDirectory(at: fixture.directory, withIntermediateDirectories: true)

        let token = UUID()
        try Data("{\"sourceType\":\"not-a-source\"}".utf8)
            .write(to: fixture.directory.appendingPathComponent("\(token.uuidString).json"))
        fixture.coordinator.handleHandoffURL(fixture.handoff.handoffURL(for: token))
        // A review is open, so the broken share only waits; accepting it surfaces the error without leaving the review.
        for _ in 0..<100 where fixture.coordinator.waitingShareToken == nil {
            try await Task.sleep(for: .milliseconds(20))
        }
        fixture.coordinator.reviewWaitingShare()
        for _ in 0..<100 where fixture.coordinator.alertMessage == nil {
            try await Task.sleep(for: .milliseconds(20))
        }

        #expect(fixture.coordinator.alertMessage != nil)
        #expect(fixture.coordinator.activeIntake?.id == reviewID)
        #expect(fixture.coordinator.flow == .actionReview)
    }
}
