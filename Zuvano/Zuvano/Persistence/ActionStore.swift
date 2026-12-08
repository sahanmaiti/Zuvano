import Foundation
import SwiftData

@ModelActor
actor ActionStore {
    private var imageStore = TemporaryImageStore()

    func setImageStoreDirectory(_ url: URL) {
        imageStore = TemporaryImageStore(directoryURL: url)
    }

    func createIntake(
        sourceType: SourceType,
        imageData: Data?,
        sourceText: String? = nil,
        createdAt: Date = .now,
        handoffToken: UUID? = nil
    ) throws -> IntakeSnapshot {
        let intake = IntakeRecord(
            sourceType: sourceType,
            extractedText: sourceText,
            createdAt: createdAt,
            handoffToken: handoffToken
        )
        if let imageData {
            let ref = try imageStore.save(imageData: imageData, intakeID: intake.id)
            intake.temporaryImageRef = ref
        }
        modelContext.insert(intake)
        do {
            try modelContext.save()
            return intake.snapshot()
        } catch {
            deleteTemporaryImage(fileName: intake.temporaryImageRef)
            modelContext.rollback()
            throw error
        }
    }

    func snapshot(for id: UUID) throws -> IntakeSnapshot? {
        try fetchIntake(id: id)?.snapshot()
    }

    func fetchActiveSnapshots() throws -> [IntakeSnapshot] {
        let descriptor = FetchDescriptor<IntakeRecord>(
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        return try modelContext.fetch(descriptor)
            .filter { $0.processingState != .discarded }
            .map { $0.snapshot() }
    }

    func updateIntake(
        id: UUID,
        processingState: ProcessingState? = nil,
        expectedState: ProcessingState? = nil,
        extractedText: String?? = nil,
        temporaryImageRef: String?? = nil,
        failedStage: PipelineStage?? = nil,
        failureReason: FailureReason?? = nil,
        ocrConfidence: Double?? = nil
    ) throws -> IntakeSnapshot {
        guard let intake = try fetchIntake(id: id) else {
            throw StoreError.intakeNotFound
        }

        if let expectedState, intake.processingState != expectedState {
            throw StoreError.invalidIntakeState
        }
        if let processingState {
            intake.processingState = processingState
        }
        if let extractedText {
            intake.extractedText = extractedText
        }
        if let temporaryImageRef {
            intake.temporaryImageRef = temporaryImageRef
        }
        if let failedStage {
            intake.failedStage = failedStage
        }
        if let failureReason {
            intake.failureReason = failureReason
        }
        if let ocrConfidence {
            intake.ocrConfidence = ocrConfidence
        }
        intake.updatedAt = .now
        do {
            try modelContext.save()
            return intake.snapshot()
        } catch {
            modelContext.rollback()
            throw error
        }
    }

    func hasIntake(handoffToken: UUID) throws -> Bool {
        let token: UUID? = handoffToken
        var descriptor = FetchDescriptor<IntakeRecord>(
            predicate: #Predicate { $0.handoffToken == token }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetchCount(descriptor) > 0
    }

    /// Removes OCR images that no stored intake references, such as those left by a termination mid-import.
    func deleteUnreferencedTemporaryImages() throws {
        let referenced = Set(try modelContext.fetch(FetchDescriptor<IntakeRecord>()).compactMap(\.temporaryImageRef))
        for fileName in imageStore.fileNames() where !referenced.contains(fileName) {
            imageStore.delete(fileName: fileName)
        }
    }

    func loadTemporaryImage(fileName: String) throws -> Data {
        try imageStore.load(fileName: fileName)
    }

    func deleteTemporaryImage(fileName: String?) {
        imageStore.delete(fileName: fileName)
    }

    func purgeIntake(id: UUID) throws {
        guard let intake = try fetchIntake(id: id) else { return }
        let imageRef = intake.temporaryImageRef
        modelContext.delete(intake)
        do {
            try modelContext.save()
            deleteTemporaryImage(fileName: imageRef)
        } catch {
            modelContext.rollback()
            throw error
        }
    }

    func fetchDrafts(for intakeID: UUID) throws -> [ActionDraftSnapshot] {
        guard let intake = try fetchIntake(id: intakeID) else {
            throw StoreError.intakeNotFound
        }
        return intake.drafts
            .sorted { $0.createdAt < $1.createdAt }
            .map { $0.snapshot() }
    }

    func replaceDrafts(
        for intakeID: UUID,
        drafts: [ActionDraftSnapshot],
        completingIntake: Bool = false
    ) throws -> [ActionDraftSnapshot] {
        guard let intake = try fetchIntake(id: intakeID) else {
            throw StoreError.intakeNotFound
        }

        try Task.checkCancellation()
        if completingIntake && intake.processingState != .generatingDrafts {
            throw StoreError.invalidIntakeState
        }
        for draft in intake.drafts {
            modelContext.delete(draft)
        }
        intake.drafts.removeAll()

        for snapshot in drafts {
            let record = ActionDraftRecord.from(snapshot: snapshot)
            modelContext.insert(record)
            record.intake = intake
        }

        if completingIntake {
            intake.processingState = .readyForReview
            intake.failedStage = nil
            intake.failureReason = nil
        }
        intake.updatedAt = .now
        do {
            try modelContext.save()
            return drafts
        } catch {
            modelContext.rollback()
            throw error
        }
    }

    func updateDraft(_ snapshot: ActionDraftSnapshot) throws -> ActionDraftSnapshot {
        guard let draft = try fetchDraft(id: snapshot.id) else {
            throw StoreError.draftNotFound
        }
        draft.apply(snapshot: snapshot)
        do {
            try modelContext.save()
            return draft.snapshot()
        } catch {
            modelContext.rollback()
            throw error
        }
    }

    func deleteDrafts(for intakeID: UUID) throws {
        guard let intake = try fetchIntake(id: intakeID) else {
            throw StoreError.intakeNotFound
        }
        for draft in intake.drafts {
            modelContext.delete(draft)
        }
        intake.drafts.removeAll()
        intake.updatedAt = .now
        try modelContext.save()
    }

    private func fetchDraft(id: UUID) throws -> ActionDraftRecord? {
        let descriptor = FetchDescriptor<ActionDraftRecord>(
            predicate: #Predicate { $0.id == id }
        )
        return try modelContext.fetch(descriptor).first
    }

    private func fetchIntake(id: UUID) throws -> IntakeRecord? {
        let descriptor = FetchDescriptor<IntakeRecord>(
            predicate: #Predicate { $0.id == id }
        )
        return try modelContext.fetch(descriptor).first
    }

    enum StoreError: Error {
        case intakeNotFound
        case draftNotFound
        case invalidIntakeState
    }
}
