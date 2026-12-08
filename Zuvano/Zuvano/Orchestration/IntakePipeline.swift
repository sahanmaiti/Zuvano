import Foundation

struct IntakePipeline: Sendable {
    typealias ProgressHandler = @Sendable (IntakeSnapshot) async -> Void

    /// Matches the Share Extension's limit so on-device processing stays bounded.
    nonisolated static let maxTextLength = 100_000

    private let store: ActionStore
    private let extractor: any TextExtracting
    private let understandingEngine: any UnderstandingEngine
    private let now: @Sendable () -> Date

    nonisolated init(
        store: ActionStore,
        extractor: any TextExtracting = VisionTextExtractor(),
        understandingEngine: any UnderstandingEngine = CompositeUnderstandingEngine(),
        now: @escaping @Sendable () -> Date = { .now }
    ) {
        self.store = store
        self.extractor = extractor
        self.understandingEngine = understandingEngine
        self.now = now
    }

    nonisolated func startIntake(
        from source: Source,
        handoffToken: UUID? = nil,
        progress: @escaping ProgressHandler = { _ in }
    ) async throws -> ReviewOutcome {
        try Task.checkCancellation()
        let text: String?
        let image: Data?
        switch source.type {
        case .text, .shareText:
            text = source.text?.trimmingCharacters(in: .whitespacesAndNewlines)
            image = nil
            guard let text, !text.isEmpty, text.count <= Self.maxTextLength else { throw PipelineError.invalidInput }
        case .image, .shareImage:
            text = nil
            image = source.imageData
            guard image?.isEmpty == false else { throw PipelineError.invalidInput }
        }

        let snapshot = try await store.createIntake(
            sourceType: source.type,
            imageData: image,
            sourceText: text,
            createdAt: now(),
            handoffToken: handoffToken
        )
        do {
            await progress(snapshot)
            try Task.checkCancellation()
            let extracting = try await store.updateIntake(id: snapshot.id, processingState: .extracting)
            await progress(extracting)
            let extracted = try await runExtraction(intakeID: snapshot.id, source: source, progress: progress)
            if extracted.processingState == .failed {
                return ReviewOutcome(snapshot: extracted, drafts: [])
            }
            return try await runUnderstanding(intake: extracted, progress: progress)
        } catch is CancellationError {
            try? await store.purgeIntake(id: snapshot.id)
            throw CancellationError()
        }
    }

    nonisolated func continueUnderstanding(
        intakeID: UUID,
        progress: @escaping ProgressHandler = { _ in }
    ) async throws -> ReviewOutcome {
        guard let intake = try await store.snapshot(for: intakeID) else {
            throw PipelineError.intakeNotFound
        }

        guard intake.processingState == .understanding else { throw PipelineError.invalidRetry }
        return try await runUnderstanding(intake: intake, progress: progress)
    }

    nonisolated func loadDrafts(for intakeID: UUID) async throws -> [ActionDraftSnapshot] {
        try await recoverDraftExecutionStates(for: intakeID)
    }

    /// Repairs interrupted execution states on launch. Never calls EventKit.
    nonisolated func recoverDraftExecutionStates(for intakeID: UUID) async throws -> [ActionDraftSnapshot] {
        let drafts = try await store.fetchDrafts(for: intakeID)
        var recovered: [ActionDraftSnapshot] = []

        for draft in drafts {
            guard draft.executionState == .executing else {
                recovered.append(draft)
                continue
            }

            let repaired: ActionDraftSnapshot
            if draft.nativeIdentifier != nil {
                repaired = draft.updating(
                    executionState: .executed,
                    executionError: nil
                )
            } else {
                repaired = draft.updating(
                    executionState: .failed,
                    executionError: .interrupted
                )
            }

            let persisted = try await store.updateDraft(repaired)
            recovered.append(persisted)
        }

        return recovered
    }

    nonisolated func retryUnderstanding(
        intakeID: UUID,
        progress: @escaping ProgressHandler = { _ in }
    ) async throws -> ReviewOutcome {
        guard let intake = try await store.snapshot(for: intakeID) else {
            throw PipelineError.intakeNotFound
        }

        guard intake.failedStage == .understanding || intake.processingState == .understanding,
              intake.extractedText?.isEmpty == false else {
            throw PipelineError.invalidRetry
        }

        let resumed = try await store.updateIntake(
            id: intakeID,
            processingState: .understanding,
            failedStage: .some(nil),
            failureReason: .some(nil)
        )
        await progress(resumed)

        return try await runUnderstanding(intake: resumed, progress: progress)
    }

    nonisolated func retryDraftGeneration(
        intakeID: UUID,
        progress: @escaping ProgressHandler = { _ in }
    ) async throws -> ReviewOutcome {
        guard let intake = try await store.snapshot(for: intakeID) else {
            throw PipelineError.intakeNotFound
        }

        guard intake.failedStage == .draftGeneration,
              intake.extractedText?.isEmpty == false else {
            throw PipelineError.invalidRetry
        }

        let resumed = try await store.updateIntake(
            id: intakeID,
            processingState: .understanding,
            failedStage: .some(nil),
            failureReason: .some(nil)
        )
        await progress(resumed)

        return try await runUnderstanding(intake: resumed, progress: progress)
    }

    nonisolated func retryExtraction(
        intakeID: UUID,
        progress: @escaping ProgressHandler = { _ in }
    ) async throws -> ReviewOutcome {
        guard let intake = try await store.snapshot(for: intakeID) else {
            throw PipelineError.intakeNotFound
        }

        guard intake.failedStage == .extraction || intake.processingState == .extracting else {
            throw PipelineError.invalidRetry
        }

        let retrying = try await store.updateIntake(
            id: intakeID,
            processingState: .extracting,
            failedStage: .some(nil),
            failureReason: .some(nil)
        )
        await progress(retrying)

        let source = Source(type: intake.sourceType, text: intake.extractedText, imageData: nil)
        let extracted = try await runExtraction(intakeID: intakeID, source: source, progress: progress)
        if extracted.processingState == .failed {
            return ReviewOutcome(snapshot: extracted, drafts: [])
        }
        return try await runUnderstanding(intake: extracted, progress: progress)
    }

    nonisolated func applyManualText(
        intakeID: UUID,
        text: String,
        progress: @escaping ProgressHandler = { _ in }
    ) async throws -> ReviewOutcome {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw PipelineError.invalidInput
        }

        guard let intake = try await store.snapshot(for: intakeID) else {
            throw PipelineError.intakeNotFound
        }

        guard intake.failedStage == .extraction || intake.failedStage == .understanding
                || intake.failedStage == .draftGeneration else { throw PipelineError.invalidRetry }
        try Task.checkCancellation()

        let updated = try await store.updateIntake(
            id: intakeID,
            processingState: .understanding,
            extractedText: .some(trimmed),
            temporaryImageRef: .some(nil),
            failedStage: .some(nil),
            failureReason: .some(nil),
            ocrConfidence: .some(nil)
        )
        await store.deleteTemporaryImage(fileName: intake.temporaryImageRef)
        await progress(updated)

        return try await runUnderstanding(intake: updated, progress: progress)
    }

    nonisolated func updateDraft(_ draft: ActionDraftSnapshot) async throws -> ActionDraftSnapshot {
        try await store.updateDraft(draft)
    }

    nonisolated func discard(intakeID: UUID) async throws {
        try await store.purgeIntake(id: intakeID)
    }

    nonisolated func hasAcceptedHandoff(token: UUID) async throws -> Bool {
        try await store.hasIntake(handoffToken: token)
    }

    nonisolated func deleteUnreferencedTemporaryImages() async {
        try? await store.deleteUnreferencedTemporaryImages()
    }

    /// Resumes or recovers in-flight intakes after launch.
    nonisolated func recoverSessionsOnLaunch() async -> [IntakeSnapshot] {
        (try? await recoverSessions()) ?? []
    }

    /// Throws when the store can't be read, so callers never mistake a storage failure for "no sessions".
    nonisolated func recoverSessions() async throws -> [IntakeSnapshot] {
        do {
            let intakes = try await store.fetchActiveSnapshots()
            var recovered: [IntakeSnapshot] = []

            for intake in intakes {
                switch intake.processingState {
                case .readyForReview:
                    recovered.append(intake)
                case .understanding:
                    if let text = intake.extractedText, !text.isEmpty {
                        recovered.append(intake)
                    } else {
                        let snapshot = try await store.updateIntake(
                            id: intake.id,
                            processingState: .failed,
                            failedStage: .some(.understanding),
                            failureReason: .some(.interrupted)
                        )
                        recovered.append(snapshot)
                    }
                case .generatingDrafts:
                    let snapshot = try await store.updateIntake(
                        id: intake.id,
                        processingState: .failed,
                        failedStage: .some(.draftGeneration),
                        failureReason: .some(.interrupted)
                    )
                    recovered.append(snapshot)
                case .importing, .extracting:
                    let snapshot = try await store.updateIntake(
                        id: intake.id,
                        processingState: .failed,
                        failedStage: .some(.extraction),
                        failureReason: .some(.interrupted)
                    )
                    recovered.append(snapshot)
                case .failed:
                    recovered.append(intake)
                default:
                    continue
                }
            }

            return recovered.sorted { $0.updatedAt > $1.updatedAt }
        }
    }

    nonisolated func snapshot(for intakeID: UUID) async throws -> IntakeSnapshot {
        guard let snapshot = try await store.snapshot(for: intakeID) else {
            throw PipelineError.intakeNotFound
        }
        return snapshot
    }

    nonisolated private func runUnderstanding(
        intake: IntakeSnapshot,
        progress: @escaping ProgressHandler
    ) async throws -> ReviewOutcome {
        guard let text = intake.extractedText, !text.isEmpty else { throw PipelineError.invalidRetry }
        try Task.checkCancellation()

        let result: UnderstandingResult
        do {
            result = try await understandingEngine.understand(text)
        } catch {
            try Task.checkCancellation()
            if error is CancellationError { throw error }
            let failed = try await store.updateIntake(
                id: intake.id,
                processingState: .failed,
                expectedState: .understanding,
                failedStage: .some(.understanding),
                failureReason: .some(Self.failureReason(for: error))
            )
            await progress(failed)
            return ReviewOutcome(snapshot: failed, drafts: [])
        }
        try Task.checkCancellation()
        return try await runDraftGeneration(
            intake: intake,
            intents: SourceFraming.markQuestionable(UserActionableFilter.filter(result.intents), in: text),
            progress: progress
        )
    }

    @concurrent
    nonisolated private func runDraftGeneration(
        intake: IntakeSnapshot,
        intents: [Intent],
        progress: @escaping ProgressHandler
    ) async throws -> ReviewOutcome {
        let generatingDrafts = try await store.updateIntake(
            id: intake.id, processingState: .generatingDrafts, expectedState: .understanding
        )
        await progress(generatingDrafts)

        let persisted: [ActionDraftSnapshot]
        do {
            try Task.checkCancellation()
            let normalized = IntentNormalizer.normalize(intents, referenceDate: intake.createdAt)
            let draftSnapshots = DraftMapper.map(normalized, intakeID: intake.id, ocrConfidence: intake.ocrConfidence)
            persisted = try await store.replaceDrafts(for: intake.id, drafts: draftSnapshots, completingIntake: true)
        } catch {
            try Task.checkCancellation()
            if error is CancellationError { throw error }
            let failed = try await store.updateIntake(
                id: intake.id,
                processingState: .failed,
                expectedState: .generatingDrafts,
                failedStage: .some(.draftGeneration),
                failureReason: .some(.draftGenerationFailed)
            )
            await progress(failed)
            return ReviewOutcome(snapshot: failed, drafts: [])
        }
        let snapshot = try await self.snapshot(for: intake.id)
        await progress(snapshot)
        return ReviewOutcome(snapshot: snapshot, drafts: persisted)
    }

    nonisolated private static func failureReason(for error: Error) -> FailureReason {
        if let understandingError = error as? UnderstandingError {
            switch understandingError {
            case .unavailable:
                return .aiUnavailable
            case .malformedOutput:
                return .malformedOutput
            case .extractionFailed:
                return .aiExtractionFailed
            }
        }
        return .aiExtractionFailed
    }

    nonisolated private func runExtraction(
        intakeID: UUID,
        source: Source,
        progress: @escaping ProgressHandler
    ) async throws -> IntakeSnapshot {
        let extracted: ExtractedText
        do {
            try Task.checkCancellation()
            let resolved = try await resolvedSource(source: source, intakeID: intakeID)
            extracted = try await extractor.extract(from: resolved)
            guard !extracted.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw ExtractionError.emptyResult
            }
        } catch {
            try Task.checkCancellation()
            if error is CancellationError { throw error }
            let failed = try await store.updateIntake(
                id: intakeID,
                processingState: .failed,
                failedStage: .some(.extraction),
                failureReason: .some(.ocrFailed)
            )
            await progress(failed)
            return failed
        }

        try Task.checkCancellation()
        let previous = try await store.snapshot(for: intakeID)
        let snapshot = try await store.updateIntake(
            id: intakeID,
            processingState: .understanding,
            extractedText: .some(extracted.text),
            temporaryImageRef: .some(nil),
            failedStage: .some(nil),
            failureReason: .some(nil),
            ocrConfidence: .some(extracted.ocrConfidence)
        )
        await store.deleteTemporaryImage(fileName: previous?.temporaryImageRef)
        await progress(snapshot)
        return snapshot
    }

    nonisolated private func resolvedSource(source: Source, intakeID: UUID) async throws -> Source {
        if source.imageData != nil || source.text != nil {
            return source
        }

        guard let intake = try await store.snapshot(for: intakeID),
              let ref = intake.temporaryImageRef else {
            throw ExtractionError.invalidImage
        }

        let imageData = try await store.loadTemporaryImage(fileName: ref)
        return Source(type: intake.sourceType, text: nil, imageData: imageData)
    }

    enum PipelineError: Error {
        case invalidInput
        case intakeNotFound
        case invalidRetry
    }
}
