import SwiftUI

struct PipelineFailureView: View {
    let intake: IntakeSnapshot
    let onRetry: () -> Void
    let onEnterText: () -> Void
    let onDiscard: () -> Void

    @State private var showDiscardConfirmation = false

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    Spacer()

                    ZuvanoIllustration(
                        primarySymbol: "text.bubble.fill",
                        badgeSymbol: "exclamationmark",
                        badgeColors: [Color(.systemPink), ZuvanoColors.error]
                    )
                    .padding(.bottom, 28)

                    VStack(spacing: 12) {
                        Text(failureTitle)
                            .font(.largeTitle.bold())
                            .accessibilityAddTraits(.isHeader)
                            .foregroundStyle(ZuvanoColors.primaryText)
                            .multilineTextAlignment(.center)

                        Text(failureDescription)
                            .font(.body)
                            .foregroundStyle(ZuvanoColors.secondaryText)
                            .multilineTextAlignment(.center)

                        Text("This might be due to an unclear image, unsupported format, or transcription error.")
                            .font(.subheadline)
                            .foregroundStyle(ZuvanoColors.tertiaryText)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 28)

                    Spacer()

                    VStack(spacing: 10) {
                        if showsRetry {
                            Button("Try Again", systemImage: "arrow.clockwise", action: onRetry)
                                .buttonStyle(ZuvanoPrimaryButtonStyle())
                                .accessibilityHint(retryAccessibilityHint)
                        }

                        if showsManualTextEntry {
                            Button("Enter Text Manually", systemImage: "square.and.pencil", action: onEnterText)
                                .buttonStyle(ZuvanoSecondaryButtonStyle())
                                .accessibilityHint("Type the conversation text manually.")
                        }

                        Button("Discard", systemImage: "trash", role: .destructive) {
                            showDiscardConfirmation = true
                        }
                        .buttonStyle(ZuvanoSecondaryButtonStyle(role: .destructive))
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
                }
                .padding(.top, 40)
                .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .zuvanoContentBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: { showDiscardConfirmation = true })
        }
        .discardConversationConfirmation(
            isPresented: $showDiscardConfirmation,
            cancelTitle: "Keep",
            onDiscard: onDiscard
        )
    }

    private var failureTitle: String {
        if intake.failureReason == .interrupted {
            return "Processing was interrupted"
        }
        switch intake.failedStage {
        case .extraction:
            return "Couldn't read the screenshot"
        case .understanding, .draftGeneration:
            return "Couldn't process this conversation"
        case .none:
            return "That content can't be used"
        }
    }

    private var failureDescription: String {
        if intake.failureReason == .interrupted {
            return "We stopped before finishing. Try again when you're ready, or discard this conversation."
        }
        switch intake.failedStage {
        case .extraction:
            return "We ran into an issue reading this screenshot."
        case .understanding, .draftGeneration:
            return "We ran into an issue while trying to extract events, tasks and reminders from this content."
        case .none:
            return "We couldn't use this content."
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
