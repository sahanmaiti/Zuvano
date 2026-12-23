import Foundation
import Observation
import SwiftData
import UIKit

enum AppFlow: Equatable {
    case home
    case processing
    case actionReview
    case pipelineFailure
    case manualTextEntry
    case homeTextEntry
}

@Observable
@MainActor
final class AppFlowCoordinator {
    var flow: AppFlow = .home
    var activeIntake: IntakeSnapshot?
    var drafts: [ActionDraftSnapshot] = []
    var isWorking = false
    var alertTitle = "Something went wrong"
    var alertMessage: String?
    var deniedPermissionKinds: Set<PermissionKind> = []
    var showPermissionPreAlert = false
    var pendingPermissionActionKinds: Set<ActionKind> = []
    var pendingCreateDraftIDs: [UUID] = []
    /// Every draft in the running save, from before the first write until after the last, so Review
    /// shows one steady saving state instead of flipping back to its buttons between items.
    private(set) var savingDraftIDs: Set<UUID> = []
    /// Lets Processing name the right first step before the intake exists.
    private(set) var incomingSourceType: SourceType = .text
    private(set) var feedback: ZuvanoFeedback?
    private(set) var lastExecutionAnnouncement: String?
    @ObservationIgnored private var creationFeedback = CreationFeedback()
    var dismissedFailedDraftIDs: Set<UUID> = []
    /// What the last finished review added, shown on Home until the next intake (Figma `8:1241`).
    private(set) var lastSavedSummary: String?

    let recentStore: RecentActionStore
    private let pipeline: IntakePipeline
    private let store: ActionStore
    private let executionService: DraftExecutionService
    private let handoffStore: ShareHandoffStore
    private var hasShownPermissionPreAlert = false
    private var consumedHandoffTokens: Set<UUID> = []
    private var deferredHandoffTokens: Set<UUID> = []
    private var hasRecovered = false
    /// A share that arrived while a review was open; Root asks the user whether it should replace that review.
    private(set) var waitingShareToken: UUID?
    private var executingDraftIDs: Set<UUID> = []
    private var runningCreateOperation: Task<Void, Never>?
    private var intakeTask: Task<Void, Never>?
    private var intakeEpoch = 0
    /// EventKit succeeded but SwiftData did not persist `nativeIdentifier`; Retry re-persists only.
    private var unpersistedNativeIdentifiers: [UUID: String] = [:]

    /// Test-only hook to simulate persistence failures after EventKit success.
    var updateDraftOverride: ((ActionDraftSnapshot) async throws -> ActionDraftSnapshot)?

    init(modelContainer: ModelContainer) {
        let store = ActionStore(modelContainer: modelContainer)
        self.store = store
        self.pipeline = IntakePipeline(store: store)
        self.executionService = DraftExecutionService()
        self.handoffStore = ShareHandoffStore()
        self.recentStore = RecentActionStore()
    }

    init(
        pipeline: IntakePipeline,
        store: ActionStore,
        executionService: DraftExecutionService,
        handoffStore: ShareHandoffStore = ShareHandoffStore(),
        recentStore: RecentActionStore = RecentActionStore()
    ) {
        self.pipeline = pipeline
        self.store = store
        self.executionService = executionService
        self.handoffStore = handoffStore
        self.recentStore = recentStore
    }

    var canFinishReview: Bool {
        guard !drafts.isEmpty else { return true }
        return drafts.allSatisfy { draft in
            DraftExecutionEligibility.isTerminal(
                draft,
                failureDismissed: dismissedFailedDraftIDs.contains(draft.id)
            )
        }
    }

    func recoverOnLaunch() async {
        await recoverExistingSession()
        hasRecovered = true
        await importPendingHandoffs()
    }

    /// Imports the newest share the extension left behind. Run on launch and whenever the app becomes active,
    /// because a share extension can't reliably open its app.
    func importPendingHandoffs() async {
        // Launch recovery decides first whether a review is open; otherwise a share would replace it unasked.
        guard hasRecovered else { return }
        handoffStore.deleteStale()

        let pending = handoffStore.pendingTokens().filter { !consumedHandoffTokens.contains($0) }
        guard let newest = pending.last else { return }
        // The newest share supersedes older ones; dropping them stops them resurfacing on a later activation.
        for older in pending.dropLast() { handoffStore.delete(token: older) }
        await receiveHandoff(token: newest)
    }

    func handleHandoffURL(_ url: URL) {
        guard let token = ShareHandoffStore.parseHandoffToken(from: url) else {
            showShareHandoffFailure()
            return
        }

        Task {
            await receiveHandoff(token: token)
        }
    }

    /// "Review it now" on the waiting-share alert. Clears the token synchronously so the alert's dismissal can't defer it.
    func reviewWaitingShare() {
        guard let token = waitingShareToken else { return }
        waitingShareToken = nil
        Task { await ingestHandoff(token: token) }
    }

    /// "Later": keep the share on disk (it expires after `handoffMaxAge`) but stop asking until the next launch.
    func deferWaitingShare() {
        guard let token = waitingShareToken else { return }
        waitingShareToken = nil
        deferredHandoffTokens.insert(token)
    }

    /// Whether a review, processing run or recoverable failure is on screen that a new share would discard.
    private var hasWorkInProgress: Bool {
        switch flow {
        case .processing, .actionReview, .pipelineFailure, .manualTextEntry: true
        case .home, .homeTextEntry: false
        }
    }

    private func receiveHandoff(token: UUID) async {
        guard !consumedHandoffTokens.contains(token) else { return }
        guard hasWorkInProgress else {
            await ingestHandoff(token: token)
            return
        }
        guard !deferredHandoffTokens.contains(token) else { return }
        waitingShareToken = token
    }

    func dismissFailedDraft(id: UUID) {
        guard let draft = drafts.first(where: { $0.id == id }),
              draft.executionState == .failed else {
            return
        }
        dismissedFailedDraftIDs.insert(id)
    }

    @discardableResult
    private func ingestHandoff(token: UUID) async -> Bool {
        guard !consumedHandoffTokens.contains(token) else { return true }

        do {
            let source = try handoffStore.load(token: token)
            consumedHandoffTokens.insert(token)
            handoffStore.delete(token: token)
            await startIntake(from: source)
            return true
        } catch {
            handoffStore.delete(token: token)
            showShareHandoffFailure()
            return false
        }
    }

    private func showShareHandoffFailure() {
        feedback = ZuvanoFeedback(haptic: .error)
        // A broken share must not knock the user out of a review they have open.
        if !hasWorkInProgress { flow = .home }
        alertTitle = "Couldn't open that share"
        alertMessage = "Try pasting the text instead."
    }

    func handlePastedText(_ text: String) {
        alertMessage = nil
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            feedback = ZuvanoFeedback(haptic: .warning)
            alertTitle = "Couldn't paste"
            alertMessage = "There’s no text to paste. Copy a message and try again."
            return
        }

        Task {
            await startIntake(from: .pastedText(trimmed))
        }
    }

    func showHomeTextEntry() {
        flow = .homeTextEntry
    }

    func submitHomeText(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        Task {
            await startIntake(from: .pastedText(trimmed))
        }
    }

    func showPhotoImportError() {
        feedback = ZuvanoFeedback(haptic: .error)
        alertTitle = "Can’t use that photo"
        alertMessage = "Try another photo or paste the text instead."
    }

    func dismissAlert() {
        alertMessage = nil
    }

    func startIntake(from source: Source) async {
        lastSavedSummary = nil
        let epoch = beginIntakeOperation()
        await runningCreateOperation?.value
        guard intakeEpoch == epoch else { return }
        await purgeSupersededIntakes(for: epoch)
        guard intakeEpoch == epoch else { return }

        isWorking = true
        incomingSourceType = source.type
        flow = .processing
        activeIntake = nil
        drafts = []
        deniedPermissionKinds = []

        let task = Task { @MainActor [self] in
            do {
                let outcome = try await self.pipeline.startIntake(
                    from: source,
                    progress: self.processingProgressHandler(for: epoch)
                )
                guard self.intakeEpoch == epoch else {
                    try? await self.pipeline.discard(intakeID: outcome.snapshot.id)
                    return
                }
                self.applyOutcome(outcome)
            } catch is CancellationError {
                return
            } catch {
                guard self.intakeEpoch == epoch else { return }
                self.activeIntake = nil
                self.drafts = []
                self.flow = .home
                self.feedback = ZuvanoFeedback(haptic: .error)
                self.alertTitle = "That content can't be used"
                self.alertMessage = "Try copying the conversation again or entering the text manually."
            }
            if self.intakeEpoch == epoch {
                self.isWorking = false
            }
        }
        intakeTask = task
        await task.value
    }

    func retryFromFailure() async {
        guard let intake = activeIntake else { return }

        switch intake.failedStage {
        case .extraction:
            await retryExtraction()
        case .understanding:
            await retryUnderstanding()
        case .draftGeneration:
            await retryDraftGeneration()
        case .none:
            break
        }
    }

    func retryUnderstanding() async {
        guard let intakeID = activeIntake?.id else { return }
        let epoch = beginIntakeOperation()
        await runIntakePipelineTask { [self] in
            self.isWorking = true
            self.flow = .processing
            do {
                let outcome = try await self.pipeline.retryUnderstanding(
                    intakeID: intakeID,
                    progress: self.processingProgressHandler(for: epoch)
                )
                guard self.intakeEpoch == epoch else {
                    try? await self.pipeline.discard(intakeID: outcome.snapshot.id)
                    return
                }
                self.applyOutcome(outcome)
            } catch is CancellationError {
                return
            } catch {
                guard self.intakeEpoch == epoch else { return }
                if let snapshot = try? await self.pipeline.snapshot(for: intakeID) {
                    self.activeIntake = snapshot
                    self.route(for: snapshot)
                }
            }
            if self.intakeEpoch == epoch {
                self.isWorking = false
            }
        }
    }

    func retryDraftGeneration() async {
        guard let intakeID = activeIntake?.id else { return }
        let epoch = beginIntakeOperation()
        await runIntakePipelineTask { [self] in
            self.isWorking = true
            self.flow = .processing
            do {
                let outcome = try await self.pipeline.retryDraftGeneration(
                    intakeID: intakeID,
                    progress: self.processingProgressHandler(for: epoch)
                )
                guard self.intakeEpoch == epoch else {
                    try? await self.pipeline.discard(intakeID: outcome.snapshot.id)
                    return
                }
                self.applyOutcome(outcome)
            } catch is CancellationError {
                return
            } catch {
                guard self.intakeEpoch == epoch else { return }
                if let snapshot = try? await self.pipeline.snapshot(for: intakeID) {
                    self.activeIntake = snapshot
                    self.route(for: snapshot)
                }
            }
            if self.intakeEpoch == epoch {
                self.isWorking = false
            }
        }
    }

    func retryExtraction() async {
        guard let intakeID = activeIntake?.id else { return }
        let epoch = beginIntakeOperation()
        await runIntakePipelineTask { [self] in
            self.isWorking = true
            self.flow = .processing
            do {
                let outcome = try await self.pipeline.retryExtraction(
                    intakeID: intakeID,
                    progress: self.processingProgressHandler(for: epoch)
                )
                guard self.intakeEpoch == epoch else {
                    try? await self.pipeline.discard(intakeID: outcome.snapshot.id)
                    return
                }
                self.applyOutcome(outcome)
            } catch is CancellationError {
                return
            } catch {
                guard self.intakeEpoch == epoch else { return }
                if let snapshot = try? await self.pipeline.snapshot(for: intakeID) {
                    self.activeIntake = snapshot
                    self.route(for: snapshot)
                }
            }
            if self.intakeEpoch == epoch {
                self.isWorking = false
            }
        }
    }

    func submitManualText(_ text: String) async {
        guard let intakeID = activeIntake?.id else { return }
        let epoch = beginIntakeOperation()
        await runIntakePipelineTask { [self] in
            self.isWorking = true
            self.flow = .processing
            do {
                let outcome = try await self.pipeline.applyManualText(
                    intakeID: intakeID,
                    text: text,
                    progress: self.processingProgressHandler(for: epoch)
                )
                guard self.intakeEpoch == epoch else {
                    try? await self.pipeline.discard(intakeID: outcome.snapshot.id)
                    return
                }
                self.applyOutcome(outcome)
            } catch is CancellationError {
                return
            } catch {
                guard self.intakeEpoch == epoch else { return }
                self.flow = .manualTextEntry
            }
            if self.intakeEpoch == epoch {
                self.isWorking = false
            }
        }
    }

    func discardActiveIntake() async {
        beginIntakeOperation()
        if let intakeID = activeIntake?.id {
            try? await pipeline.discard(intakeID: intakeID)
        }
        feedback = ZuvanoFeedback(haptic: .discarded)
        returnToHome()
    }

    func finishReview() async {
        guard canFinishReview else { return }
        lastSavedSummary = Self.savedSummary(for: drafts.filter { $0.nativeIdentifier != nil }.map(\.actionKind))

        guard let intakeID = activeIntake?.id else {
            returnToHome()
            return
        }

        try? await pipeline.discard(intakeID: intakeID)
        returnToHome()
    }

    /// "Event and reminder saved", "Event saved to Calendar", "3 reminders saved to Reminders", "4 plans saved".
    nonisolated static func savedSummary(for kinds: [ActionKind]) -> String? {
        let events = kinds.filter { $0 == .calendarEvent }.count
        let reminders = kinds.count - events
        switch (events, reminders) {
        case (0, 0): return nil
        case (1, 0): return "Event saved to Calendar"
        case (0, 1): return "Reminder saved to Reminders"
        case (_, 0): return "\(events) events saved to Calendar"
        case (0, _): return "\(reminders) reminders saved to Reminders"
        case (1, 1): return "Event and reminder saved"
        default: return "\(kinds.count) plans saved"
        }
    }

    func updateDraft(_ draft: ActionDraftSnapshot) async {
        do {
            let updated = try await pipeline.updateDraft(draft)
            if let index = drafts.firstIndex(where: { $0.id == updated.id }) {
                let changedSelection = drafts[index].confirmationState != updated.confirmationState
                drafts[index] = updated
                if changedSelection { feedback = ZuvanoFeedback(haptic: .selection) }
            }
            refreshDeniedPermissions()
        } catch {
            showDraftUpdateFailure()
        }
    }

    func skipDrafts(ids: [UUID]) async {
        await updateSelection(drafts.filter { draft in
            ids.contains(draft.id) && (draft.confirmationState == .pending
                || (draft.confirmationState == .confirmed && draft.executionState == .notStarted))
        }.map { $0.updating(confirmationState: .rejected) })
    }

    func restoreDrafts(ids: [UUID]) async {
        await updateSelection(drafts.filter { ids.contains($0.id) }.map { $0.updating(confirmationState: .pending) })
    }

    /// Stores every change first, then shows them together, so "Select all" is one update and one haptic.
    private func updateSelection(_ changes: [ActionDraftSnapshot]) async {
        let before = drafts
        var stored: [ActionDraftSnapshot] = []
        var failed = false
        for change in changes {
            do { stored.append(try await pipeline.updateDraft(change)) } catch { failed = true }
        }
        var changedSelection = false
        for draft in stored {
            // A save that started meanwhile has newer state; keep it.
            guard let index = drafts.firstIndex(where: { $0.id == draft.id }), before.contains(drafts[index]) else { continue }
            if drafts[index].confirmationState != draft.confirmationState { changedSelection = true }
            drafts[index] = draft
        }
        refreshDeniedPermissions()
        if failed {
            showDraftUpdateFailure()
        } else if changedSelection {
            feedback = ZuvanoFeedback(haptic: .selection)
        }
    }

    private func showDraftUpdateFailure() {
        alertTitle = "Couldn't save changes"
        alertMessage = "Try editing again."
        feedback = ZuvanoFeedback(haptic: .error)
    }

    func createDraft(id: UUID) async {
        await serializedCreateOperation { [self] in
            if let draft = self.drafts.first(where: { $0.id == id }),
               draft.confirmationState == .confirmed,
               draft.executionState == .notStarted {
                await self.resumeExecution(ids: [id])
                return
            }
            await self.createDrafts(ids: [id])
        }
    }

    /// "Finish saving": writes drafts that were confirmed but never started, as one save.
    func resumeDrafts(ids: [UUID]) async {
        await serializedCreateOperation { [self] in
            await self.resumeExecution(ids: ids)
        }
    }

    func createAllReady() async {
        await serializedCreateOperation { [self] in
            let ids = self.drafts.filter { DraftValidator.canCreate($0) }.map(\.id)
            await self.createDrafts(ids: ids)
        }
    }

    func createSelected(ids: [UUID]) async {
        await serializedCreateOperation { [self] in
            await self.createDrafts(ids: ids)
        }
    }

    func retryExecution(ids: [UUID]) async {
        await serializedCreateOperation { [self] in
            self.dismissedFailedDraftIDs.subtract(ids)
            await self.executeBatch(self.drafts.filter {
                ids.contains($0.id) && (DraftExecutionEligibility.canRetry($0) || self.canResumeExecution($0))
            })
        }
    }

    private func resumeExecution(ids: [UUID]) async {
        let resumable = drafts.filter { ids.contains($0.id) && canResumeExecution($0) }
        guard !resumable.isEmpty else { return }

        let outcome = await executionService.ensurePermissions(for: Set(resumable.map(\.actionKind)))
        deniedPermissionKinds = outcome.deniedKinds
        refreshDeniedPermissions()

        let allowed = resumable.filter {
            !outcome.deniedKinds.contains(DraftExecutionService.permissionKind(for: $0.actionKind))
        }
        if allowed.count < resumable.count { creationFeedback.denied = true }
        await executeBatch(allowed)
    }

    /// Writes one at a time, counted as a single save on screen.
    private func executeBatch(_ batch: [ActionDraftSnapshot]) async {
        savingDraftIDs = Set(batch.map(\.id))
        defer { savingDraftIDs = [] }
        for draft in batch { await executeDraft(draft) }
    }

    private func canResumeExecution(_ draft: ActionDraftSnapshot) -> Bool {
        draft.confirmationState == .confirmed
            && draft.executionState == .notStarted
            && draft.nativeIdentifier == nil
            && DraftExecutionEligibility.canExecute(draft)
    }

    func continueAfterPermissionPreAlert() async {
        showPermissionPreAlert = false
        let ids = pendingCreateDraftIDs
        pendingCreateDraftIDs = []
        let kinds = pendingPermissionActionKinds
        pendingPermissionActionKinds = []

        await serializedCreateOperation { [self] in
            await self.performCreate(draftIDs: ids, actionKinds: kinds)
        }
    }

    /// Read when the access screen draws, so it is current after a trip to Settings.
    var refusedPermissionKinds: Set<PermissionKind> {
        executionService.refusedKinds(for: pendingPermissionActionKinds)
    }

    func cancelPermissionPreAlert() {
        showPermissionPreAlert = false
        pendingCreateDraftIDs = []
        pendingPermissionActionKinds = []
    }

    func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    func showManualTextEntry() {
        flow = .manualTextEntry
    }

    func cancelHomeTextEntry() {
        flow = .home
    }

    func returnToHome() {
        activeIntake = nil
        drafts = []
        deniedPermissionKinds = []
        dismissedFailedDraftIDs = []
        isWorking = false
        flow = .home
    }

    private func recoverExistingSession() async {
        let recovered = await pipeline.recoverSessionsOnLaunch()
        guard let latest = recovered.first else { return }
        activeIntake = latest
        await resumeIntake(latest)
    }

    private func serializedCreateOperation(_ operation: @escaping () async -> Void) async {
        let previous = runningCreateOperation
        let task = Task { @MainActor in
            await previous?.value
            self.creationFeedback = CreationFeedback()
            await operation()
            if let result = self.creationFeedback.result, self.flow == .actionReview {
                self.lastExecutionAnnouncement = result.announcement
                self.feedback = result
            }
        }
        runningCreateOperation = task
        await task.value
    }

    private func createDrafts(ids: [UUID]) async {
        let eligibleIDs = ids.filter { id in
            guard let draft = drafts.first(where: { $0.id == id }) else { return false }
            return DraftValidator.canCreate(draft)
        }
        guard !eligibleIDs.isEmpty else { return }

        let actionKinds = Set(eligibleIDs.compactMap { id in
            drafts.first(where: { $0.id == id })?.actionKind
        })

        let currentlyDenied = executionService.currentDeniedKinds(for: actionKinds)

        if !currentlyDenied.isEmpty && !hasShownPermissionPreAlert {
            hasShownPermissionPreAlert = true
            pendingCreateDraftIDs = eligibleIDs
            pendingPermissionActionKinds = actionKinds
            showPermissionPreAlert = true
            return
        }

        await performCreate(draftIDs: eligibleIDs, actionKinds: actionKinds)
    }

    private func performCreate(draftIDs: [UUID], actionKinds: Set<ActionKind>) async {
        let permissionOutcome = await executionService.ensurePermissions(for: actionKinds)
        deniedPermissionKinds = permissionOutcome.deniedKinds
        refreshDeniedPermissions()

        savingDraftIDs = Set(drafts.filter {
            draftIDs.contains($0.id)
                && !permissionOutcome.deniedKinds.contains(DraftExecutionService.permissionKind(for: $0.actionKind))
        }.map(\.id))
        defer { savingDraftIDs = [] }

        for id in draftIDs {
            guard let index = drafts.firstIndex(where: { $0.id == id }),
                  DraftValidator.canCreate(drafts[index]) else {
                continue
            }

            let draft = drafts[index]
            let confirmed = draft.updating(
                confirmationState: .confirmed,
                executionState: .notStarted,
                executionError: .some(nil)
            )
            await persistDraft(confirmed)
            refreshDeniedPermissions()

            let permissionKind = DraftExecutionService.permissionKind(for: draft.actionKind)
            if permissionOutcome.deniedKinds.contains(permissionKind) {
                creationFeedback.denied = true
                continue
            }

            await executeDraft(drafts.first(where: { $0.id == id }) ?? confirmed)
        }
    }

    private func executeDraft(_ draft: ActionDraftSnapshot) async {
        if let nativeIdentifier = unpersistedNativeIdentifiers[draft.id] {
            await completeUnpersistedNativeIdentifier(draftID: draft.id, nativeIdentifier: nativeIdentifier)
            return
        }

        guard beginExecutionClaim(for: draft) else { return }
        defer { endExecutionClaim(draft.id) }

        let baseline = drafts.first(where: { $0.id == draft.id }) ?? draft

        guard baseline.nativeIdentifier == nil else { return }
        guard DraftExecutionEligibility.canExecute(baseline) || DraftExecutionEligibility.canRetry(baseline) else {
            return
        }

        let executing = baseline.updating(
            confirmationState: .confirmed,
            executionState: .executing,
            executionError: .some(nil)
        )
        await persistDraft(executing)

        guard let current = drafts.first(where: { $0.id == draft.id }) else {
            await persistExecutionFailure(
                for: baseline,
                reason: .persistenceFailed
            )
            return
        }

        if current.executionState == .executed {
            return
        }

        if let nativeIdentifier = current.nativeIdentifier {
            await finishExecutedDraft(current, nativeIdentifier: nativeIdentifier)
            return
        }

        guard current.executionState == .executing else {
            await persistExecutionFailure(
                for: current,
                reason: .persistenceFailed
            )
            return
        }

        do {
            try Task.checkCancellation()
            let result = try await executionService.execute(current)
            await finishExecutedDraft(current, nativeIdentifier: result.nativeIdentifier)
        } catch {
            let reason = executionService.persistableFailureReason(
                for: error,
                actionKind: current.actionKind
            )
            await persistExecutionFailure(for: current, reason: reason)
            if reason == .interrupted {
                creationFeedback.needsVerification = true
            } else {
                creationFeedback.failed = true
            }
        }
    }

    private func beginExecutionClaim(for draft: ActionDraftSnapshot) -> Bool {
        guard !executingDraftIDs.contains(draft.id) else { return false }
        guard DraftExecutionEligibility.canExecute(draft) || DraftExecutionEligibility.canRetry(draft) else {
            return false
        }
        executingDraftIDs.insert(draft.id)
        return true
    }

    private func endExecutionClaim(_ draftID: UUID) {
        executingDraftIDs.remove(draftID)
    }

    private func persistExecutionFailure(
        for draft: ActionDraftSnapshot,
        reason: FailureReason
    ) async {
        EventKitExecutionDiagnostics.boundary(
            "persistFailure.before",
            draftID: draft.id,
            entity: draft.actionKind == .calendarEvent ? "event" : "reminder"
        )
        if reason == .persistenceFailed { creationFeedback.persistenceFailed = true }
        let latest = drafts.first(where: { $0.id == draft.id }) ?? draft
        guard latest.executionState == .executing else { return }

        let failed = latest.updating(
            executionState: .failed,
            executionError: .some(reason)
        )
        await persistDraft(failed)
        EventKitExecutionDiagnostics.boundary(
            "persistFailure.after",
            draftID: draft.id,
            entity: draft.actionKind == .calendarEvent ? "event" : "reminder"
        )
    }

    private func persistDraft(_ draft: ActionDraftSnapshot) async {
        _ = await persistDraftAndUpdate(draft)
    }

    private func persistDraftToStore(_ draft: ActionDraftSnapshot) async throws -> ActionDraftSnapshot {
        if let updateDraftOverride {
            return try await updateDraftOverride(draft)
        }
        return try await pipeline.updateDraft(draft)
    }

    @discardableResult
    private func persistDraftAndUpdate(_ draft: ActionDraftSnapshot) async -> ActionDraftSnapshot? {
        do {
            let updated = try await persistDraftToStore(draft)
            if let index = drafts.firstIndex(where: { $0.id == updated.id }) {
                drafts[index] = updated
            }
            return updated
        } catch {
            alertTitle = "Couldn't save changes"
            alertMessage = "Try again."
            creationFeedback.persistenceFailed = true
            return nil
        }
    }

    private func finishExecutedDraft(
        _ current: ActionDraftSnapshot,
        nativeIdentifier: String
    ) async {
        let executed = current.updating(
            executionState: .executed,
            nativeIdentifier: .some(nativeIdentifier),
            executionError: .some(nil)
        )
        if let persisted = await persistDraftAndUpdate(executed) {
            if unpersistedNativeIdentifiers.removeValue(forKey: current.id) != nil {
                creationFeedback.repaired = true
            }
            recentStore.record(persisted)
            if persisted.executionState == .executed, persisted.nativeIdentifier != nil {
                creationFeedback.record(persisted.actionKind)
            }
        } else {
            unpersistedNativeIdentifiers[current.id] = nativeIdentifier
            let inMemory = current.updating(
                executionState: .failed,
                executionError: .some(.persistenceFailed)
            )
            if let index = drafts.firstIndex(where: { $0.id == current.id }) {
                drafts[index] = inMemory
            }
        }
    }

    private func completeUnpersistedNativeIdentifier(draftID: UUID, nativeIdentifier: String) async {
        guard let current = drafts.first(where: { $0.id == draftID }) else { return }
        await finishExecutedDraft(current, nativeIdentifier: nativeIdentifier)
    }

    @discardableResult
    private func beginIntakeOperation() -> Int {
        intakeTask?.cancel()
        intakeEpoch += 1
        return intakeEpoch
    }

    private func runIntakePipelineTask(
        operation: @escaping @MainActor () async -> Void
    ) async {
        let task = Task { @MainActor in
            await operation()
        }
        intakeTask = task
        await task.value
    }

    /// Bridges durable pipeline stages into the main-actor state SwiftUI observes.
    /// The epoch check prevents a discarded or superseded intake from repainting the screen.
    private func processingProgressHandler(for epoch: Int) -> IntakePipeline.ProgressHandler {
        { [weak self] snapshot in
            await self?.applyProcessingProgress(snapshot, for: epoch)
        }
    }

    private func applyProcessingProgress(_ snapshot: IntakeSnapshot, for epoch: Int) {
        guard intakeEpoch == epoch else { return }
        activeIntake = snapshot
        flow = .processing
    }

    private func purgeSupersededIntakes(for epoch: Int) async {
        guard let snapshots = try? await store.fetchActiveSnapshots() else { return }
        for snapshot in snapshots {
            guard intakeEpoch == epoch else { return }
            try? await pipeline.discard(intakeID: snapshot.id)
        }
    }

    private func refreshDeniedPermissions() {
        let actionKinds = Set(
            drafts
                .filter { $0.confirmationState == .confirmed && $0.executionState == .notStarted }
                .map(\.actionKind)
        )
        deniedPermissionKinds = executionService.currentDeniedKinds(for: actionKinds)
    }

    private func resumeIntake(_ snapshot: IntakeSnapshot) async {
        switch snapshot.processingState {
        case .understanding:
            let epoch = beginIntakeOperation()
            await runIntakePipelineTask { [self] in
                self.isWorking = true
                self.flow = .processing
                do {
                    let outcome = try await self.pipeline.continueUnderstanding(
                        intakeID: snapshot.id,
                        progress: self.processingProgressHandler(for: epoch)
                    )
                    guard self.intakeEpoch == epoch else {
                        try? await self.pipeline.discard(intakeID: outcome.snapshot.id)
                        return
                    }
                    self.applyOutcome(outcome, recovered: true)
                } catch is CancellationError {
                    return
                } catch {
                    guard self.intakeEpoch == epoch else { return }
                    self.activeIntake = snapshot
                    self.route(for: snapshot)
                }
                if self.intakeEpoch == epoch {
                    self.isWorking = false
                }
            }
        case .readyForReview:
            activeIntake = snapshot
            do {
                drafts = try await pipeline.loadDrafts(for: snapshot.id)
                refreshDeniedPermissions()
            } catch {
                drafts = []
            }
            route(for: snapshot)
        default:
            route(for: snapshot)
        }
    }

    private func applyOutcome(_ outcome: ReviewOutcome, recovered: Bool = false) {
        activeIntake = outcome.snapshot
        drafts = outcome.drafts
        refreshDeniedPermissions()
        route(for: outcome.snapshot)

        guard !recovered else { return }
        switch flow {
        case .actionReview:
            let count = drafts.count
            let message = count == 0 ? "No plans found." : "Found \(count) \(count == 1 ? "item" : "items") to review."
            feedback = ZuvanoFeedback(haptic: .imported, announcement: message)
        case .pipelineFailure:
            feedback = ZuvanoFeedback(haptic: .error, announcement: "Processing failed. Review your options.")
        default:
            break
        }
    }

    private func route(for snapshot: IntakeSnapshot) {
        switch snapshot.processingState {
        case .readyForReview:
            flow = .actionReview
        case .failed:
            flow = .pipelineFailure
        case .understanding, .extracting, .importing, .generatingDrafts:
            flow = .processing
        default:
            flow = .home
        }
    }
}
