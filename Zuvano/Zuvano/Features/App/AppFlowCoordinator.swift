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
    var isCelebrating = false
    var activeIntake: IntakeSnapshot?
    var drafts: [ActionDraftSnapshot] = []
    var isWorking = false
    var alertTitle = "Something went wrong"
    var alertMessage: String?
    var deniedPermissionKinds: Set<PermissionKind> = []
    var showPermissionPreAlert = false
    var pendingPermissionActionKinds: Set<ActionKind> = []
    var pendingCreateDraftIDs: [UUID] = []
    var lastExecutionAnnouncement: String?
    /// Increments for every announcement so repeated identical messages are still spoken.
    var executionAnnouncementSequence = 0
    var dismissedFailedDraftIDs: Set<UUID> = []
    /// Approximate drafts the person deliberately included in the batch.
    var acknowledgedDraftIDs: Set<UUID> = []
    /// Saved shares waiting behind the current review.
    var pendingShareCount = 0
    /// False while a screen is pushed on top of Home, so a share doesn't dismiss it.
    var allowsShareImport = true
    /// Default calendar and list names, when access allows reading them.
    var destinationNames: [ActionKind: String] = [:]

    let recentStore: RecentActionStore
    private let pipeline: IntakePipeline
    private let store: ActionStore
    private let executionService: DraftExecutionService
    private let handoffStore: ShareHandoffStore
    private var consumedHandoffTokens: Set<UUID> = []
    private var executingDraftIDs: Set<UUID> = []
    private var runningCreateOperation: Task<Void, Never>?
    private var intakeTask: Task<Void, Never>?
    private var intakeEpoch = 0
    private var hasCompletedLaunchRecovery = false
    /// Set while a review is being closed, so a tap during the wait cannot start another save.
    private var isClosingReview = false
    private var isDrainingHandoffs = false
    private var notifiedPendingShareCount = 0
    private var suppressesItemAnnouncements = false
    /// Intakes whose drafts couldn't be read. They are kept for a later launch instead of being purged.
    private var protectedIntakeIDs: Set<UUID> = []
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

    /// Included in "Add All": addable, and approximate drafts only once the person included them.
    func isIncludedInBatch(_ draft: ActionDraftSnapshot) -> Bool {
        guard DraftExecutionEligibility.isAddable(draft) else { return false }
        guard draft.confirmationState == .pending, DraftValidator.needsCheckBeforeBatch(draft) else { return true }
        return acknowledgedDraftIDs.contains(draft.id)
    }

    func recoverOnLaunch() async {
        handoffStore.deleteStale()
        guard await recoverExistingSession() else { return }
        await pipeline.deleteUnreferencedTemporaryImages()
        hasCompletedLaunchRecovery = true
        await drainPendingHandoffs()
    }

    /// Shares are imported from the App Group queue; the URL only signals that one may be waiting.
    func handleHandoffURL(_ url: URL) {
        // Any app can open this scheme, so a malformed URL is ignored rather than reported.
        guard ShareHandoffStore.parseHandoffToken(from: url) != nil else { return }
        Task { await drainPendingHandoffs() }
    }

    func handleSceneActivation() async {
        refreshDeniedPermissions()
        await drainPendingHandoffs()
    }

    func dismissFailedDraft(id: UUID) {
        guard let draft = drafts.first(where: { $0.id == id }),
              draft.executionState == .failed else {
            return
        }
        dismissedFailedDraftIDs.insert(id)
    }

    /// Imports saved shares oldest first, one at a time, and never over an open review or editor.
    func drainPendingHandoffs() async {
        guard hasCompletedLaunchRecovery, !isDrainingHandoffs else { return }
        isDrainingHandoffs = true
        defer { isDrainingHandoffs = false }

        var hadUnreadableShare = false
        while true {
            var waiting: [UUID] = []
            for token in handoffStore.pendingTokens() {
                if consumedHandoffTokens.contains(token) {
                    handoffStore.delete(token: token)
                    continue
                }
                let accepted: Bool
                do {
                    accepted = try await pipeline.hasAcceptedHandoff(token: token)
                } catch {
                    // A failed lookup must not import a share that may already be stored.
                    continue
                }
                if accepted {
                    handoffStore.delete(token: token)
                } else {
                    waiting.append(token)
                }
            }
            pendingShareCount = waiting.count

            guard let token = waiting.first else { break }
            guard canStartQueuedShare else {
                notifyWaitingSharesIfNeeded()
                break
            }

            let source: Source
            do {
                source = try handoffStore.load(token: token)
            } catch {
                handoffStore.delete(token: token)
                hadUnreadableShare = true
                if handoffStore.pendingTokens().contains(token) {
                    break
                }
                continue
            }
            pendingShareCount = waiting.count - 1
            notifiedPendingShareCount = min(notifiedPendingShareCount, pendingShareCount)
            await startIntake(from: source, handoffToken: token)
            break
        }

        if hadUnreadableShare {
            showShareHandoffFailure()
        }
    }

    private var canStartQueuedShare: Bool {
        allowsShareImport && flow == .home && activeIntake == nil && !isWorking && !showPermissionPreAlert
    }

    private func notifyWaitingSharesIfNeeded() {
        guard pendingShareCount > notifiedPendingShareCount, alertMessage == nil else { return }
        notifiedPendingShareCount = pendingShareCount
        alertTitle = pendingShareCount == 1 ? "New share saved" : "\(pendingShareCount) shares saved"
        alertMessage = pendingShareCount == 1
            ? "Zuvano will open it after you finish or close what you're working on. Nothing was replaced."
            : "Zuvano will open them after you finish or close what you're working on. Nothing was replaced."
    }

    private func showShareHandoffFailure() {
        alertTitle = "Couldn't open that share"
        alertMessage = "Try sharing it again, or copy the text and paste it instead."
    }

    func handlePastedText(_ text: String) {
        alertMessage = nil
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            alertTitle = "Couldn't paste"
            alertMessage = "No text was pasted. Copy a conversation in another app and try again."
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
        alertTitle = "That content can't be used"
        alertMessage = "Try choosing another photo, pasting the conversation text, or entering it manually."
    }

    func dismissAlert() {
        alertMessage = nil
    }

    func startIntake(from source: Source, handoffToken: UUID? = nil) async {
        let epoch = beginIntakeOperation()
        await runningCreateOperation?.value
        guard intakeEpoch == epoch else { return }
        await purgeSupersededIntakes(for: epoch)
        guard intakeEpoch == epoch else { return }

        isWorking = true
        flow = .processing
        activeIntake = nil
        drafts = []
        deniedPermissionKinds = []
        acknowledgedDraftIDs = []

        let task = Task { @MainActor [self] in
            do {
                let outcome = try await self.pipeline.startIntake(
                    from: source,
                    handoffToken: handoffToken,
                    progress: self.processingProgressHandler(for: epoch, acceptingHandoff: handoffToken)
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

    /// Waits for an in-flight save so a native item is never written for a review that no longer exists.
    func discardActiveIntake() async {
        beginIntakeOperation()
        isClosingReview = true
        defer { isClosingReview = false }
        await waitForCreatesToSettle()
        await purgeActiveIntake()
        returnToHome()
        scheduleHandoffDrain()
    }

    func finishReview() async {
        isClosingReview = true
        defer { isClosingReview = false }
        await waitForCreatesToSettle()
        guard canFinishReview else { return }
        await purgeActiveIntake()
        returnToHome()
        scheduleHandoffDrain()
    }

    private func purgeActiveIntake() async {
        guard let intakeID = activeIntake?.id else { return }
        do {
            try await pipeline.discard(intakeID: intakeID)
        } catch {
            alertTitle = "Couldn't remove this conversation"
            alertMessage = "It will be shown again the next time you open Zuvano."
        }
    }

    func updateDraft(_ draft: ActionDraftSnapshot) async {
        do {
            let updated = try await pipeline.updateDraft(draft)
            if let index = drafts.firstIndex(where: { $0.id == updated.id }) {
                drafts[index] = updated
            }
            refreshDeniedPermissions()
        } catch {
            alertTitle = "Couldn't save changes"
            alertMessage = "Try editing again."
        }
    }

    /// Applies the editor's fields to the latest stored draft. Runs in the same queue as saves,
    /// so an edit never lands mid-save or rolls a saved item back to an older state.
    func saveEdits(_ edited: ActionDraftSnapshot) async {
        await serializedCreateOperation { [self] in
            guard let current = self.drafts.first(where: { $0.id == edited.id }),
                  !self.executingDraftIDs.contains(current.id),
                  DraftExecutionEligibility.isEditable(current) else {
                self.alertTitle = "Couldn't save changes"
                self.alertMessage = "This item was already added or is being added, so it can't be edited here."
                return
            }
            await self.updateDraft(current.applyingEdits(from: edited))
        }
    }

    func skipDraft(id: UUID) async {
        guard let index = drafts.firstIndex(where: { $0.id == id }) else { return }
        let draft = drafts[index]
        guard draft.confirmationState == .pending
            || (draft.confirmationState == .confirmed && draft.executionState == .notStarted) else {
            return
        }
        acknowledgedDraftIDs.remove(id)
        await updateDraft(draft.updating(confirmationState: .rejected))
    }

    func restoreDraft(id: UUID) async {
        guard let index = drafts.firstIndex(where: { $0.id == id }) else { return }
        let draft = drafts[index]
        guard draft.confirmationState == .rejected else { return }
        acknowledgedDraftIDs.insert(id)
        await updateDraft(draft.updating(confirmationState: .pending))
    }

    /// Include or exclude a draft from "Add All". An approximate draft starts unchecked and must be
    /// deliberately included or excluded before the review can finish.
    func toggleInclusion(id: UUID) async {
        guard let draft = drafts.first(where: { $0.id == id }) else { return }
        if isIncludedInBatch(draft) {
            await skipDraft(id: id)
        } else if draft.confirmationState == .rejected {
            await restoreDraft(id: id)
        } else if DraftExecutionEligibility.isAddable(draft) {
            acknowledgedDraftIDs.insert(id)
        }
    }

    func createDraft(id: UUID) async {
        await serializedCreateOperation { [self] in
            await self.createDrafts(ids: [id])
        }
    }

    func createAllReady() async {
        await serializedCreateOperation { [self] in
            let ids = self.drafts.filter { self.isIncludedInBatch($0) }.map(\.id)
            await self.createDrafts(ids: ids)
        }
    }

    func createSelected(ids: [UUID]) async {
        await serializedCreateOperation { [self] in
            await self.createDrafts(ids: ids)
        }
    }

    func retryExecution(id: UUID) async {
        await serializedCreateOperation { [self] in
            self.dismissedFailedDraftIDs.remove(id)
            guard let draft = self.drafts.first(where: { $0.id == id }) else { return }
            if DraftExecutionEligibility.isAwaitingExecution(draft) {
                await self.createDrafts(ids: [id])
            } else if DraftExecutionEligibility.canRetry(draft) {
                await self.executeDraft(draft)
            }
        }
    }

    /// After an interrupted save, the person checked the destination and the item isn't there.
    func addAgainAfterCheckingDestination(id: UUID) async {
        await serializedCreateOperation { [self] in
            guard let draft = self.drafts.first(where: { $0.id == id }),
                  DraftExecutionEligibility.requiresCheckingDestination(draft) else {
                return
            }
            let checked = draft.updating(
                executionError: .some(DraftExecutionFailureMapping.genericFailure(for: draft.actionKind))
            )
            guard let persisted = await self.persistDraftAndUpdate(checked) else { return }
            await self.executeDraft(persisted)
        }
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
        scheduleHandoffDrain()
    }

    func returnToHome() {
        activeIntake = nil
        drafts = []
        deniedPermissionKinds = []
        dismissedFailedDraftIDs = []
        acknowledgedDraftIDs = []
        isWorking = false
        isCelebrating = false
        flow = .home
    }

    private func scheduleHandoffDrain() {
        Task { await drainPendingHandoffs() }
    }

    /// Returns false when saved work couldn't be read, so nothing new replaces it this launch.
    private func recoverExistingSession() async -> Bool {
        let recovered: [IntakeSnapshot]
        do {
            recovered = try await pipeline.recoverSessions()
        } catch {
            alertTitle = "Couldn't open your saved work"
            alertMessage = "Nothing was deleted. Close Zuvano and open it again to retry."
            return false
        }
        guard let latest = recovered.first else { return true }
        activeIntake = latest
        await resumeIntake(latest)
        return true
    }

    /// Waits out saves that were already queued, including ones that stand down because the review is closing.
    private func waitForCreatesToSettle() async {
        var waited: Task<Void, Never>?
        while let operation = runningCreateOperation, operation != waited {
            waited = operation
            await operation.value
        }
    }

    private func serializedCreateOperation(_ operation: @escaping () async -> Void) async {
        guard !isClosingReview else { return }
        let previous = runningCreateOperation
        let task = Task { @MainActor in
            await previous?.value
            guard !self.isClosingReview else { return }
            await operation()
        }
        runningCreateOperation = task
        await task.value
    }

    private func createDrafts(ids: [UUID]) async {
        let eligibleIDs = ids.filter { id in
            guard let draft = drafts.first(where: { $0.id == id }) else { return false }
            return DraftExecutionEligibility.isAddable(draft)
        }
        guard !eligibleIDs.isEmpty else { return }

        let actionKinds = Set(eligibleIDs.compactMap { id in
            drafts.first(where: { $0.id == id })?.actionKind
        })

        // The explanation precedes only a system prompt that will actually appear.
        let undetermined = executionService.undeterminedKinds(for: actionKinds)
        if !undetermined.isEmpty {
            pendingCreateDraftIDs = eligibleIDs
            pendingPermissionActionKinds = Set(actionKinds.filter {
                undetermined.contains(DraftExecutionService.permissionKind(for: $0))
            })
            showPermissionPreAlert = true
            return
        }

        await performCreate(draftIDs: eligibleIDs, actionKinds: actionKinds)
    }

    private func performCreate(draftIDs: [UUID], actionKinds: Set<ActionKind>) async {
        let permissionOutcome = await executionService.ensurePermissions(for: actionKinds)
        deniedPermissionKinds = permissionOutcome.deniedKinds
        refreshDeniedPermissions()

        let isBatch = draftIDs.count > 1
        suppressesItemAnnouncements = isBatch
        defer { suppressesItemAnnouncements = false }

        for id in draftIDs {
            guard let current = drafts.first(where: { $0.id == id }),
                  DraftExecutionEligibility.isAddable(current) else {
                continue
            }

            var approved = current
            if current.confirmationState == .pending {
                approved = current.updating(
                    confirmationState: .confirmed,
                    executionState: .notStarted,
                    executionError: .some(nil)
                )
                guard let persisted = await persistDraftAndUpdate(approved) else { continue }
                approved = persisted
            }

            let permissionKind = DraftExecutionService.permissionKind(for: approved.actionKind)
            if permissionOutcome.deniedKinds.contains(permissionKind) {
                continue
            }

            await executeDraft(drafts.first(where: { $0.id == id }) ?? approved)
        }

        refreshDeniedPermissions()
        suppressesItemAnnouncements = false
        if isBatch {
            announceBatchOutcome(for: draftIDs)
        } else if let id = draftIDs.first,
                  let draft = drafts.first(where: { $0.id == id }),
                  DraftExecutionEligibility.isAwaitingExecution(draft) {
            announce(waitingForAccessMessage(for: draft.actionKind))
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
            announceFailure(for: current.updating(executionState: .failed, executionError: .some(reason)))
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
            unpersistedNativeIdentifiers.removeValue(forKey: current.id)
            announceSuccess(for: persisted)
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
    private func processingProgressHandler(
        for epoch: Int,
        acceptingHandoff handoffToken: UUID? = nil
    ) -> IntakePipeline.ProgressHandler {
        { [weak self] snapshot in
            await self?.applyProcessingProgress(snapshot, for: epoch, acceptingHandoff: handoffToken)
        }
    }

    private func applyProcessingProgress(_ snapshot: IntakeSnapshot, for epoch: Int, acceptingHandoff handoffToken: UUID?) {
        // The intake (and its handoff token) is stored before the first progress report,
        // so the shared payload is no longer needed.
        if let handoffToken, consumedHandoffTokens.insert(handoffToken).inserted {
            handoffStore.delete(token: handoffToken)
        }
        guard intakeEpoch == epoch else { return }
        activeIntake = snapshot
        isCelebrating = false
        flow = .processing
    }

    private func purgeSupersededIntakes(for epoch: Int) async {
        guard let snapshots = try? await store.fetchActiveSnapshots() else { return }
        for snapshot in snapshots where !protectedIntakeIDs.contains(snapshot.id) {
            guard intakeEpoch == epoch else { return }
            try? await pipeline.discard(intakeID: snapshot.id)
        }
    }

    private func refreshDeniedPermissions() {
        let waitingKinds = Set(
            drafts
                .filter { $0.confirmationState == .confirmed && $0.executionState == .notStarted }
                .map(\.actionKind)
        )
        deniedPermissionKinds = executionService.currentDeniedKinds(for: waitingKinds)

        var names: [ActionKind: String] = [:]
        for kind in Set(drafts.map(\.actionKind)) {
            names[kind] = executionService.destinationName(for: kind)
        }
        destinationNames = names
    }

    private func announce(_ message: String) {
        lastExecutionAnnouncement = message
        executionAnnouncementSequence += 1
    }

    private func announceSuccess(for draft: ActionDraftSnapshot) {
        ZuvanoHaptics.success()
        recentStore.record(draft)
        guard !suppressesItemAnnouncements else { return }
        let destination = draft.actionKind == .calendarEvent ? "Calendar" : "Reminders"
        let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        announce("Added \(title) to \(destination).")
    }

    private func announceFailure(for draft: ActionDraftSnapshot) {
        ZuvanoHaptics.failure()
        guard !suppressesItemAnnouncements else { return }
        let destination = draft.actionKind == .calendarEvent ? "Calendar" : "Reminders"
        announce("Couldn't add to \(destination).")
    }

    private func announceBatchOutcome(for ids: [UUID]) {
        let outcomes = ids.compactMap { id in drafts.first(where: { $0.id == id }) }
        let added = outcomes.filter { $0.executionState == .executed }.count
        let waiting = outcomes.filter(DraftExecutionEligibility.isAwaitingExecution).count
        let failed = outcomes.filter { $0.executionState == .failed }.count

        var parts: [String] = []
        if added > 0 { parts.append("Added \(added) item\(added == 1 ? "" : "s").") }
        if waiting > 0 { parts.append("\(waiting) need\(waiting == 1 ? "s" : "") access before \(waiting == 1 ? "it" : "they") can be added.") }
        if failed > 0 { parts.append("\(failed) couldn't be added.") }
        guard !parts.isEmpty else { return }
        announce(parts.joined(separator: " "))
    }

    private func waitingForAccessMessage(for kind: ActionKind) -> String {
        kind == .calendarEvent
            ? "Not added. Calendar access is needed."
            : "Not added. Reminders access is needed."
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
                    self.applyOutcome(outcome)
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
            do {
                drafts = try await pipeline.loadDrafts(for: snapshot.id)
                activeIntake = snapshot
                refreshDeniedPermissions()
                route(for: snapshot)
            } catch {
                // An empty review here could be finished and purge drafts that still exist.
                protectedIntakeIDs.insert(snapshot.id)
                activeIntake = nil
                drafts = []
                flow = .home
                alertTitle = "Couldn't open your last review"
                alertMessage = "Nothing was deleted. Close Zuvano and open it again to retry."
            }
        default:
            route(for: snapshot)
        }
    }

    private func applyOutcome(_ outcome: ReviewOutcome) {
        let wasProcessing = flow == .processing
        let reachedReview = outcome.snapshot.processingState == .readyForReview
        if wasProcessing && reachedReview {
            ZuvanoHaptics.selection()
        }
        activeIntake = outcome.snapshot
        drafts = outcome.drafts
        refreshDeniedPermissions()

        // Play the brief "All set!" celebration before revealing found items.
        if wasProcessing && reachedReview && !outcome.drafts.isEmpty {
            celebrateThenRoute(for: outcome.snapshot)
        } else {
            route(for: outcome.snapshot)
        }
    }

    private func celebrateThenRoute(for snapshot: IntakeSnapshot) {
        let epoch = intakeEpoch
        isCelebrating = true
        ZuvanoHaptics.success()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1100))
            guard self.intakeEpoch == epoch, self.flow == .processing else {
                self.isCelebrating = false
                return
            }
            self.isCelebrating = false
            self.route(for: snapshot)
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
