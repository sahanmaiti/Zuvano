#if targetEnvironment(simulator)
import EventKit
import Foundation
import SwiftData
import Testing
@testable import Zuvano

/// Opt-in because these cases write and verify records in the simulator's EventKit database.
@Suite(.serialized)
@MainActor
struct NativeEventKitReliabilityTests {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["ZUVANO_NATIVE_SIM_TEST"] == "1"),
          arguments: [ActionKind.calendarEvent, .reminder])
    func nativeCommitAcrossInterruptedDraftRecovery(kind: ActionKind) async throws {
        let nativeStore = EKEventStore()
        let entity: EKEntityType = kind == .calendarEvent ? .event : .reminder
        try #require(EKEventStore.authorizationStatus(for: entity) == .fullAccess,
                     "Grant Calendar and Reminders access on the disposable simulator.")

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let configuration = ModelConfiguration(url: directory.appendingPathComponent("test.store"))

        func openStore() throws -> ActionStore {
            let container = try ModelContainer(for: IntakeRecord.self, ActionDraftRecord.self,
                                               configurations: configuration)
            return ActionStore(modelContainer: container)
        }

        let first = try openStore()
        let pipeline = IntakePipeline(store: first, understandingEngine: FallbackUnderstandingEngine())
        let identifier = UUID().uuidString.replacingOccurrences(of: "[0-9]", with: "x", options: .regularExpression)
            .replacingOccurrences(of: "-", with: "")
        let marker = "reliability-\(identifier)"
        let source = kind == .calendarEvent
            ? "Let's meet at \(marker) tomorrow at 3 PM."
            : "Remind me to check \(marker) tomorrow at 3 PM."
        let review = try await pipeline.startIntake(from: .pastedText(source))
        try #require(review.drafts.count == 1)
        let pending = try #require(review.drafts.first)
        #expect(pending.confirmationState == .pending)
        #expect(pending.actionKind == kind)
        let executing = try await first.updateDraft(
            pending.updating(confirmationState: .confirmed, executionState: .executing)
        )
        let service = DraftExecutionService(eventStore: nativeStore)
        let saved = try await service.execute(executing)
        defer {
            switch kind {
            case .calendarEvent:
                if let event = nativeStore.event(withIdentifier: saved.nativeIdentifier) {
                    try? nativeStore.remove(event, span: .thisEvent)
                }
            case .reminder:
                if let reminder = nativeStore.calendarItem(withIdentifier: saved.nativeIdentifier) as? EKReminder {
                    try? nativeStore.remove(reminder, commit: true)
                }
            }
        }

        // EventKit has committed. Leave SwiftData in its last durable pre-save state.
        let restarted = try openStore()
        let coordinator = AppFlowCoordinator(
            pipeline: IntakePipeline(store: restarted), store: restarted,
            executionService: DraftExecutionService(eventStore: EKEventStore()),
            handoffStore: ShareHandoffStore(handoffDirectoryURL: directory.appendingPathComponent("handoff"))
        )
        await coordinator.recoverOnLaunch()
        #expect(coordinator.drafts.first?.executionError == .interrupted)
        #expect(coordinator.canFinishReview)
        await coordinator.retryExecution(ids: [executing.id])
        await coordinator.retryExecution(ids: [executing.id])

        switch kind {
        case .calendarEvent:
            let date = try #require(pending.when?.startDate)
            let event = try #require(nativeStore.event(withIdentifier: saved.nativeIdentifier))
            let calendar = try #require(event.calendar)
            let predicate = nativeStore.predicateForEvents(
                withStart: date.addingTimeInterval(-3600), end: date.addingTimeInterval(7200), calendars: [calendar]
            )
            let matches = nativeStore.events(matching: predicate).filter { $0.title == pending.title }
            #expect(matches.map(\.eventIdentifier) == [saved.nativeIdentifier])
            #expect(event.startDate == date)
        case .reminder:
            let reminder = try #require(nativeStore.calendarItem(withIdentifier: saved.nativeIdentifier) as? EKReminder)
            let calendar = try #require(reminder.calendar)
            let predicate = nativeStore.predicateForReminders(in: [calendar])
            let title = pending.title
            let matches: [String] = try await withCheckedThrowingContinuation { continuation in
                _ = nativeStore.fetchReminders(matching: predicate) { reminders in
                    guard let reminders else {
                        continuation.resume(throwing: CocoaError(.fileReadUnknown))
                        return
                    }
                    continuation.resume(returning: reminders.filter { $0.title == title }.map(\.calendarItemIdentifier))
                }
            }
            #expect(matches == [saved.nativeIdentifier])
            #expect(reminder.dueDateComponents?.date == pending.when?.startDate)
        }
    }
}
#endif
