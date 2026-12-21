import SwiftUI

struct PipelineFailureView: View {
    let intake: IntakeSnapshot
    let onRetry: () -> Void
    let onEnterText: () -> Void
    let onDiscard: () -> Void

    @State private var showDiscardConfirmation = false

    var body: some View {
        ZuvanoOutcomeScreen(
            title: failureTitle,
            message: failureDescription,
            onClose: { showDiscardConfirmation = true },
            art: { ZuvanoOutcomeSymbol(systemImage: symbol) },
            actions: {
                if showsRetry {
                    Button("Try again", action: onRetry)
                        .buttonStyle(ZuvanoPrimaryButtonStyle())
                        .accessibilityHint(retryAccessibilityHint)
                }
                if showsManualTextEntry {
                    Button("Enter text", action: onEnterText)
                        .buttonStyle(ZuvanoTextButtonStyle())
                        .accessibilityHint("Type the message from your screenshot.")
                } else {
                    Button("Discard") { showDiscardConfirmation = true }
                        .buttonStyle(ZuvanoTextButtonStyle(color: ZuvanoColors.red))
                }
            }
        )
        .discardConversationConfirmation(
            isPresented: $showDiscardConfirmation,
            title: "Discard this input?",
            message: "The original conversation will be removed from Zuvano.",
            cancelTitle: "Keep",
            onDiscard: onDiscard
        )
    }

    // Figma: `65:7457` stopped, `9:1684` hard to read, `65:7496` couldn't find details, `65:7535` unsupported.
    private var symbol: String {
        if intake.failureReason == .interrupted { return "clock.arrow.circlepath" }
        return intake.failedStage == nil ? "exclamationmark.triangle" : "text.viewfinder"
    }

    private var failureTitle: String {
        if intake.failureReason == .interrupted {
            return "Processing stopped"
        }
        switch intake.failedStage {
        case .extraction:
            return showsManualTextEntry ? "Hard to read" : "Couldn’t read this"
        case .understanding, .draftGeneration:
            return "Couldn’t find details"
        case .none:
            return "Unsupported input"
        }
    }

    private var failureDescription: String {
        if intake.failureReason == .interrupted {
            return "Your conversation is still here. Try again to finish finding plans."
        }
        switch intake.failedStage {
        case .extraction:
            return showsManualTextEntry
                ? "Some of the text in this photo is unclear. Try a sharper screenshot or enter the message yourself."
                : "Something went wrong while reading this message. Try again."
        case .understanding, .draftGeneration:
            return "Something went wrong while reading dates and tasks. Try processing this conversation again."
        case .none:
            return "Zuvano needs a message or a screenshot. Discard this item to try something else."
        }
    }

    private var showsRetry: Bool {
        switch intake.failedStage {
        case .extraction, .understanding, .draftGeneration:
            true
        case .none:
            false
        }
    }

    private var showsManualTextEntry: Bool {
        intake.failedStage == .extraction
            && (intake.sourceType == .image || intake.sourceType == .shareImage)
    }

    private var retryAccessibilityHint: String {
        switch intake.failedStage {
        case .extraction:
            if intake.sourceType == .image || intake.sourceType == .shareImage {
                return "Retries reading the screenshot."
            }
            return "Retries reading the content."
        case .understanding, .draftGeneration:
            return "Retries processing the conversation."
        case .none:
            return ""
        }
    }
}
