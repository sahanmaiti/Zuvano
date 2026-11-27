import Foundation

struct IntakePipeline: Sendable {
    typealias ProgressHandler = @Sendable (IntakeSnapshot) async -> Void

    private let store: ActionStore
    private let extractor: any TextExtracting
    private let understandingEngine: any UnderstandingEngine

    nonisolated init(
        store: ActionStore,
        extractor: any TextExtracting = VisionTextExtractor(),
        understandingEngine: any UnderstandingEngine = CompositeUnderstandingEngine()
    ) {
        self.store = store
        self.extractor = extractor
        self.understandingEngine = understandingEngine
    }

    nonisolated func startIntake(
        from source: Source,
        progress: @escaping ProgressHandler = { _ in }
    ) async throws -> ReviewOutcome {
        let trimmedText = source.text?.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasText = trimmedText?.isEmpty == false
        let hasImage = source.imageData != nil

        guard hasText || hasImage else {
            throw PipelineError.invalidInput
        }

        let snapshot = try await store.createIntake(
            sourceType: source.type,
            imageData: source.imageData
        )
        await progress(snapshot)

        let extracting = try await store.updateIntake(id: snapshot.id, processingState: .extracting)
        await progress(extracting)
        let afterExtraction = try await runExtraction(intakeID: snapshot.id, source: source, progress: progress)

        if afterExtraction.processingState == .failed {
            return ReviewOutcome(snapshot: afterExtraction, drafts: [])
        }

        guard let text = afterExtraction.extractedText, !text.isEmpty else {
            throw PipelineError.invalidInput
        }

        return try await runUnderstanding(intakeID: afterExtraction.id, text: text, progress: progress)
    }

    nonisolated func continueUnderstanding(
        intakeID: UUID,
        progress: @escaping ProgressHandler = { _ in }
    ) async throws -> ReviewOutcome {
        guard let intake = try await store.snapshot(for: intakeID) else {
            throw PipelineError.intakeNotFound
        }

        guard let text = intake.extractedText, !text.isEmpty else {
            throw PipelineError.invalidRetry
        }

        return try await runUnderstanding(intakeID: intakeID, text: text, progress: progress)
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
              let text = intake.extractedText,
              !text.isEmpty else {
            throw PipelineError.invalidRetry
        }

        let resumed = try await store.updateIntake(
            id: intakeID,
            processingState: .understanding,
            failedStage: .some(nil),
            failureReason: .some(nil)
        )
        await progress(resumed)

        return try await runUnderstanding(intakeID: intakeID, text: text, progress: progress)
    }

    nonisolated func retryDraftGeneration(
        intakeID: UUID,
        progress: @escaping ProgressHandler = { _ in }
    ) async throws -> ReviewOutcome {
        guard let intake = try await store.snapshot(for: intakeID) else {
            throw PipelineError.intakeNotFound
        }

        guard intake.failedStage == .draftGeneration,
              let text = intake.extractedText,
              !text.isEmpty else {
            throw PipelineError.invalidRetry
        }

        let resumed = try await store.updateIntake(
            id: intakeID,
            processingState: .understanding,
            failedStage: .some(nil),
            failureReason: .some(nil)
        )
        await progress(resumed)

        return try await runUnderstanding(intakeID: intakeID, text: text, progress: progress)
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

        let source = try await sourceForRetry(intake: intake)
        let afterExtraction = try await runExtraction(intakeID: intakeID, source: source, progress: progress)

        if afterExtraction.processingState == .failed {
            return ReviewOutcome(snapshot: afterExtraction, drafts: [])
        }

        guard let text = afterExtraction.extractedText, !text.isEmpty else {
            throw PipelineError.invalidRetry
        }

        return try await runUnderstanding(intakeID: intakeID, text: text, progress: progress)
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

        await store.deleteTemporaryImage(fileName: intake.temporaryImageRef)

        let updated = try await store.updateIntake(
            id: intakeID,
            processingState: .understanding,
            extractedText: .some(trimmed),
            temporaryImageRef: .some(nil),
            failedStage: .some(nil),
            failureReason: .some(nil)
        )
        await progress(updated)

        return try await runUnderstanding(intakeID: intakeID, text: trimmed, progress: progress)
    }

    nonisolated func updateDraft(_ draft: ActionDraftSnapshot) async throws -> ActionDraftSnapshot {
        try await store.updateDraft(draft)
    }

    nonisolated func discard(intakeID: UUID) async throws {
        try await store.purgeIntake(id: intakeID)
    }

    /// Resumes or recovers in-flight intakes after launch.
    nonisolated func recoverSessionsOnLaunch() async -> [IntakeSnapshot] {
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
        } catch {
            return []
        }
    }

    nonisolated func snapshot(for intakeID: UUID) async throws -> IntakeSnapshot {
        guard let snapshot = try await store.snapshot(for: intakeID) else {
            throw PipelineError.intakeNotFound
        }
        return snapshot
    }

    nonisolated private func runUnderstanding(
        intakeID: UUID,
        text: String,
        progress: @escaping ProgressHandler
    ) async throws -> ReviewOutcome {
        let understanding = try await store.updateIntake(id: intakeID, processingState: .understanding)
        await progress(understanding)

        do {
            let result = try await understandingEngine.understand(text)
            let filtered = UserActionableFilter.filter(result.intents)
            return try await runDraftGeneration(
                intakeID: intakeID,
                filteredIntents: filtered,
                progress: progress
            )
        } catch {
            let failureReason = Self.failureReason(for: error)
            let snapshot = try await store.updateIntake(
                id: intakeID,
                processingState: .failed,
                failedStage: .some(.understanding),
                failureReason: .some(failureReason)
            )
            await progress(snapshot)
            return ReviewOutcome(snapshot: snapshot, drafts: [])
        }
    }

    nonisolated private func runDraftGeneration(
        intakeID: UUID,
        filteredIntents: [Intent],
        progress: @escaping ProgressHandler
    ) async throws -> ReviewOutcome {
        let generatingDrafts = try await store.updateIntake(id: intakeID, processingState: .generatingDrafts)
        await progress(generatingDrafts)

        do {
            let referenceDate = Date.now
            let normalized = IntentNormalizer.normalize(filteredIntents, referenceDate: referenceDate)
            let draftSnapshots = DraftMapper.map(normalized, intakeID: intakeID)
            let persisted = try await store.replaceDrafts(for: intakeID, drafts: draftSnapshots)

            let snapshot = try await store.updateIntake(
                id: intakeID,
                processingState: .readyForReview,
                failedStage: .some(nil),
                failureReason: .some(nil)
            )
            await progress(snapshot)

            return ReviewOutcome(snapshot: snapshot, drafts: persisted)
        } catch {
            let snapshot = try await store.updateIntake(
                id: intakeID,
                processingState: .failed,
                failedStage: .some(.draftGeneration),
                failureReason: .some(.draftGenerationFailed)
            )
            await progress(snapshot)
            return ReviewOutcome(snapshot: snapshot, drafts: [])
        }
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
        do {
            let resolvedSource = try await resolvedSource(source: source, intakeID: intakeID)
            let extracted = try await extractor.extract(from: resolvedSource)

            let current = try await store.snapshot(for: intakeID)
            await store.deleteTemporaryImage(fileName: current?.temporaryImageRef)

            let snapshot = try await store.updateIntake(
                id: intakeID,
                processingState: .understanding,
                extractedText: .some(extracted.text),
                temporaryImageRef: .some(nil),
                failedStage: .some(nil),
                failureReason: .some(nil)
            )
            await progress(snapshot)
            return snapshot
        } catch {
            let failureReason: FailureReason
            if let extractionError = error as? ExtractionError {
                switch extractionError {
                case .invalidImage, .emptyResult, .ocrFailed:
                    failureReason = .ocrFailed
                }
            } else if error is PipelineError {
                failureReason = .invalidInput
            } else {
                failureReason = .ocrFailed
            }

            let snapshot = try await store.updateIntake(
                id: intakeID,
                processingState: .failed,
                failedStage: .some(.extraction),
                failureReason: .some(failureReason)
            )
            await progress(snapshot)
            return snapshot
        }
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

    nonisolated private func sourceForRetry(intake: IntakeSnapshot) async throws -> Source {
        if let text = intake.extractedText, !text.isEmpty {
            return Source(type: intake.sourceType, text: text, imageData: nil)
        }

        if let ref = intake.temporaryImageRef {
            let imageData = try await store.loadTemporaryImage(fileName: ref)
            return Source(type: intake.sourceType, text: nil, imageData: imageData)
        }

        throw ExtractionError.invalidImage
    }

    enum PipelineError: Error {
        case invalidInput
        case intakeNotFound
        case invalidRetry
    }
}
