import SwiftUI

/// A calm, legible account of the work Zuvano is doing with a conversation.
/// Progress is expressed by the steps themselves; the illustration only provides a gentle focal point.
struct ProcessingView: View {
    let intake: IntakeSnapshot
    var isCelebrating: Bool = false
    let onCancel: () -> Void

    @State private var showDiscardConfirmation = false
    @State private var announcedPhase: ProcessingState?
    @State private var hasAppeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ZuvanoProcessingIllustration(
                    sourceType: intake.sourceType,
                    state: intake.processingState,
                    isComplete: isCelebrating
                )
                .padding(.top, 52)
                .padding(.bottom, 30)
                .opacity(hasAppeared ? 1 : 0)
                .scaleEffect(hasAppeared ? 1 : 0.94)
                .offset(y: hasAppeared ? 0 : 14)
                .animation(entryAnimation.delay(0.04), value: hasAppeared)

                VStack(spacing: 10) {
                    Text(headline)
                        .font(.title.bold())
                        .foregroundStyle(ZuvanoColors.primaryText)
                        .multilineTextAlignment(.center)
                        .contentTransition(reduceMotion ? .identity : .opacity)
                        .accessibilityAddTraits(.isHeader)

                    Text(detail)
                        .font(.body)
                        .foregroundStyle(ZuvanoColors.secondaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(reduceMotion ? .identity : .opacity)
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 32)
                .opacity(hasAppeared ? 1 : 0)
                .offset(y: hasAppeared ? 0 : 12)
                .animation(entryAnimation.delay(0.12), value: hasAppeared)

                VStack(spacing: 0) {
                    ForEach(Array(ProcessingPhase.allCases.enumerated()), id: \.element) { index, phase in
                        phaseRow(phase, index: index, state: state(for: index))

                        if index < ProcessingPhase.allCases.count - 1 {
                            Divider()
                                .padding(.leading, 58)
                        }
                    }
                }
                .zuvanoCard()
                .padding(.horizontal, 20)
                .opacity(isCelebrating ? 0.72 : 1)
                .accessibilityElement(children: .contain)
                .opacity(hasAppeared ? 1 : 0)
                .offset(y: hasAppeared ? 0 : 16)
                .animation(entryAnimation.delay(0.2), value: hasAppeared)

                Text("Extracting on this iPhone. Not uploaded to Zuvano.")
                    .font(.footnote)
                    .foregroundStyle(ZuvanoColors.tertiaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                    .padding(.top, 20)
                    .padding(.bottom, ZuvanoSpacing.emptyStateVertical)
                    .opacity(hasAppeared ? 1 : 0)
                    .animation(entryAnimation.delay(0.28), value: hasAppeared)
            }
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .zuvanoContentBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            HStack {
                Button("Cancel") { showDiscardConfirmation = true }
                    .font(.body)
                    .foregroundStyle(ZuvanoColors.primaryText)
                    .frame(minHeight: ZuvanoSpacing.minimumTouchTarget)
                    .accessibilityHint("Stops processing and discards this conversation.")
                    .opacity(isCelebrating ? 0 : 1)
                    .disabled(isCelebrating)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .background(ZuvanoColors.canvas)
        }
        .discardConversationConfirmation(
            isPresented: $showDiscardConfirmation,
            cancelTitle: "Keep Processing",
            onDiscard: onCancel
        )
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: intake.processingState)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: isCelebrating)
        .onChange(of: intake.processingState) { _, newPhase in
            announcePhaseIfNeeded(newPhase)
        }
        .onAppear {
            announcePhaseIfNeeded(intake.processingState)
            guard !hasAppeared else { return }
            if reduceMotion {
                hasAppeared = true
            } else {
                withAnimation(entryAnimation) { hasAppeared = true }
            }
        }
    }

    private func phaseRow(_ phase: ProcessingPhase, index: Int, state: PhaseRowState) -> some View {
        HStack(spacing: 16) {
            ZuvanoProcessingStepIndicator(state: state)
                .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 3) {
                Text(phase.label(for: intake.sourceType))
                    .font(.body.weight(state == .active ? .semibold : .regular))
                    .foregroundStyle(state == .pending ? ZuvanoColors.secondaryText : ZuvanoColors.primaryText)

                if state == .active {
                    Text(phase.detail(for: intake.sourceType))
                        .font(.footnote)
                        .foregroundStyle(ZuvanoColors.secondaryText)
                        .transition(reduceMotion ? .identity : .opacity)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, state == .active ? 16 : 15)
        .background {
            if state == .active {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(ZuvanoColors.LogoGradient.periwinkle.opacity(0.08))
                    .padding(.horizontal, 8)
                    .transition(reduceMotion ? .identity : .opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: state)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(phase.label(for: intake.sourceType)). \(state.accessibilityWord)")
    }

    private var headline: String {
        if isCelebrating { return "Ready to review" }
        switch intake.processingState {
        case .importing, .extracting: return "Reading your input"
        case .understanding: return "Understanding the details"
        case .generatingDrafts: return "Organizing what matters"
        default: return "Finishing up"
        }
    }

    private var detail: String {
        if isCelebrating { return "Your suggested events and reminders are ready to check." }
        switch intake.processingState {
        case .importing, .extracting:
            return intake.sourceType.isImage ? "Turning your screenshot into readable text." : "Looking through the conversation you shared."
        case .understanding:
            return "Separating your commitments from the rest of the conversation."
        case .generatingDrafts:
            return "Preparing suggestions for your review."
        default:
            return "Just a moment."
        }
    }

    private var activeIndex: Int {
        Self.activeIndex(for: intake.processingState)
    }

    private static func activeIndex(for state: ProcessingState) -> Int {
        switch state {
        case .importing, .extracting: return 0
        case .understanding: return 1
        case .generatingDrafts: return 2
        case .readyForReview: return ProcessingPhase.allCases.count
        default: return 0
        }
    }

    private func state(for index: Int) -> PhaseRowState {
        if index < activeIndex { return .done }
        if index == activeIndex { return .active }
        return .pending
    }

    private func announcePhaseIfNeeded(_ phase: ProcessingState) {
        guard announcedPhase != phase else { return }
        announcedPhase = phase
        AccessibilityNotification.Announcement(statusCopy).post()
    }

    private var statusCopy: String {
        switch intake.processingState {
        case .importing, .extracting: return intake.sourceType.isImage ? "Reading the screenshot." : "Reading your conversation."
        case .understanding: return "Understanding the details."
        case .generatingDrafts: return "Organizing suggested events and reminders."
        case .readyForReview: return "Your suggestions are ready to review."
        default: return "Finishing up."
        }
    }

    private var entryAnimation: Animation {
        .spring(duration: 0.58, bounce: 0.12)
    }
}

extension SourceType {
    var isImage: Bool {
        self == .image || self == .shareImage
    }
}

enum PhaseRowState: Equatable {
    case done
    case active
    case pending

    var accessibilityWord: String {
        switch self {
        case .done: "Done"
        case .active: "In progress"
        case .pending: "Pending"
        }
    }
}

enum ProcessingPhase: CaseIterable, Hashable {
    case reading
    case understanding
    case organizing

    func label(for sourceType: SourceType) -> String {
        switch self {
        case .reading: return sourceType.isImage ? "Read the screenshot" : "Read the conversation"
        case .understanding: return "Understand the details"
        case .organizing: return "Prepare your suggestions"
        }
    }

    func detail(for sourceType: SourceType) -> String {
        switch self {
        case .reading: return sourceType.isImage ? "Recognizing text and context" : "Identifying the conversation context"
        case .understanding: return "Looking for commitments, dates, and next steps"
        case .organizing: return "Creating events and reminders for review"
        }
    }
}

#Preview("Text input") {
    ProcessingView(
        intake: IntakeSnapshot(
            id: UUID(),
            sourceType: .text,
            extractedText: nil,
            temporaryImageRef: nil,
            processingState: .understanding,
            failedStage: nil,
            failureReason: nil,
            createdAt: .now,
            updatedAt: .now
        ),
        onCancel: {}
    )
}

#Preview("Screenshot — dark") {
    ProcessingView(
        intake: IntakeSnapshot(
            id: UUID(),
            sourceType: .image,
            extractedText: nil,
            temporaryImageRef: nil,
            processingState: .generatingDrafts,
            failedStage: nil,
            failureReason: nil,
            createdAt: .now,
            updatedAt: .now
        ),
        onCancel: {}
    )
    .preferredColorScheme(.dark)
}

#Preview("Large type") {
    ProcessingView(
        intake: IntakeSnapshot(
            id: UUID(),
            sourceType: .text,
            extractedText: nil,
            temporaryImageRef: nil,
            processingState: .extracting,
            failedStage: nil,
            failureReason: nil,
            createdAt: .now,
            updatedAt: .now
        ),
        onCancel: {}
    )
    .dynamicTypeSize(.accessibility3)
}
