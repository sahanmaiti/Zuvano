import Foundation
import Testing
@testable import Zuvano

/// Failure reason and stage → recovery screen (Figma `65:7457`, `9:1684`, `65:7496`, `65:7535`).
@MainActor
struct PipelineFailureCopyTests {
    private func view(_ source: SourceType, _ stage: PipelineStage?, _ reason: FailureReason?) -> PipelineFailureView {
        PipelineFailureView(
            intake: IntakeSnapshot(id: UUID(), sourceType: source, extractedText: nil, temporaryImageRef: nil,
                                   processingState: .failed, failedStage: stage, failureReason: reason,
                                   createdAt: .now, updatedAt: .now),
            onRetry: {}, onEnterText: {}, onDiscard: {}
        )
    }

    @Test func interruptedProcessingCanBeRetried() {
        let v = view(.text, .understanding, .interrupted)
        #expect(v.failureTitle == "Processing stopped")
        #expect(v.symbol == "clock.arrow.circlepath")
        #expect(v.showsRetry)
        #expect(!v.showsManualTextEntry)
    }

    @Test func unreadableScreenshotOffersRetryAndTranscription() {
        for source in [SourceType.image, .shareImage] {
            let v = view(source, .extraction, .ocrFailed)
            #expect(v.failureTitle == "Hard to read")
            #expect(v.failureDescription.contains("enter the message yourself"))
            #expect(v.showsRetry)
            #expect(v.showsManualTextEntry)
        }
    }

    @Test func unreadableTextIsRetryableWithoutTranscription() {
        let v = view(.shareText, .extraction, .invalidInput)
        #expect(v.failureTitle == "Couldn’t read this")
        #expect(v.showsRetry)
        #expect(!v.showsManualTextEntry)
    }

    @Test func understandingFailuresRetryTheirStage() {
        for stage in [PipelineStage.understanding, .draftGeneration] {
            let v = view(.text, stage, .aiExtractionFailed)
            #expect(v.failureTitle == "Couldn’t find details")
            #expect(v.symbol == "text.viewfinder")
            #expect(v.showsRetry)
            #expect(!v.showsManualTextEntry)
        }
    }

    @Test func unsupportedInputHasNoRetry() {
        let v = view(.image, nil, .unsupportedInput)
        #expect(v.failureTitle == "Unsupported input")
        #expect(v.symbol == "exclamationmark.triangle")
        #expect(!v.showsRetry)
        #expect(!v.showsManualTextEntry)
    }
}
