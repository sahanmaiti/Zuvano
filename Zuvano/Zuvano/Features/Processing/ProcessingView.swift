import SwiftUI

/// Processing (Figma `65:7182`–`65:7353`, Night `10:1844`). Steps advance only from `processingState`.
struct ProcessingView: View {
    let processingState: ProcessingState
    let sourceType: SourceType
    var isWorking = true
    let onCancel: () -> Void

    /// Long enough that a normal run never shows the note.
    private static let longWait = Duration.seconds(8)
    private static let longWaitNote = "Still working. This can take a moment."

    @State private var announcedPhase: ProcessingState?
    @State private var showsLongWaitNote = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var isSpinning: Bool { isWorking && processingState.isInProgress }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ProcessingPorthole(isSpinning: isSpinning, diameter: typeSize.isAccessibilitySize ? 180 : 262)
                    .padding(.top, typeSize.isAccessibilitySize ? 24 : 88)

                Text(headline)
                    .zuvanoTextStyle(.heading)
                    .foregroundStyle(ZuvanoColors.ink)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    // Swap at once: steps can pass faster than a fade, which would leave the headline blank.
                    .contentTransition(.identity)
                    .animation(nil, value: headline)
                    .padding(.top, 26)

                VStack(spacing: 0) {
                    ForEach(Array(ProcessingPhase.allCases.enumerated()), id: \.element) { index, phase in
                        phaseRow(phase, state: state(for: index))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 2)
                .background(ZuvanoColors.card, in: RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous)
                        .strokeBorder(ZuvanoColors.line, lineWidth: 0.8)
                }
                .accessibilityElement(children: .contain)
                .padding(.top, 31)

                ZuvanoPrivacyNote()
                    .padding(.top, 23)

                if showsLongWaitNote {
                    Text(Self.longWaitNote)
                        .zuvanoTextStyle(.small)
                        .foregroundStyle(ZuvanoColors.body)
                        .multilineTextAlignment(.center)
                        .padding(.top, 12)
                        .transition(ZuvanoMotion.reveal(reduced: reduceMotion))
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(ZuvanoColors.paper)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom) {
            Button("Cancel", action: onCancel)
                .buttonStyle(ZuvanoTextButtonStyle(color: ZuvanoColors.body))
                .frame(maxWidth: .infinity)
                .padding(.bottom, 8)
                .background(ZuvanoColors.paper)
                .accessibilityHint("Stops processing and discards this conversation.")
        }
        // At accessibility sizes a headline that gains a line would slide the card over its own text.
        .animation(reduceMotion || typeSize.isAccessibilitySize ? nil : ZuvanoMotion.content, value: activeIndex)
        .onChange(of: activeIndex, initial: true) { _, _ in
            announcePhaseIfNeeded(processingState)
        }
        .task {
            try? await Task.sleep(for: Self.longWait)
            guard !Task.isCancelled, isSpinning else { return }
            withAnimation(reduceMotion ? ZuvanoMotion.fade : ZuvanoMotion.content) { showsLongWaitNote = true }
            AccessibilityNotification.Announcement(Self.longWaitNote).post()
        }
    }

    private func phaseRow(_ phase: ProcessingPhase, state: PhaseRowState) -> some View {
        HStack(spacing: 14) {
            ProcessingStepIcon(state: state, isSpinning: isSpinning && !reduceMotion)

            Text(phase.label(for: sourceType))
                .zuvanoTextStyle(state == .active ? .medium : .detail)
                .foregroundStyle(rowColor(state))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 49)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(phase.label(for: sourceType)). \(state.accessibilityWord)")
    }

    private func rowColor(_ state: PhaseRowState) -> Color {
        switch state {
        case .done: ZuvanoColors.green
        case .active: ZuvanoColors.ink
        case .pending: ZuvanoColors.hint
        }
    }

    private var headline: String {
        switch processingState {
        case .importing, .extracting: return "Reading…"
        case .understanding: return "Finding plans…"
        default: return "Almost ready…"
        }
    }

    private var activeIndex: Int {
        Self.activeIndex(for: processingState)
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
        guard isWorking, phase.isInProgress, announcedPhase != phase else { return }
        announcedPhase = phase
        AccessibilityNotification.Announcement(statusCopy).post()
    }

    private var statusCopy: String {
        switch processingState {
        case .importing, .extracting: return sourceType.isImage ? "Reading the screenshot." : "Reading your message."
        case .understanding: return "Finding dates and tasks."
        case .generatingDrafts: return "Preparing suggestions."
        case .readyForReview: return "Your suggestions are ready to review."
        default: return "Finishing up."
        }
    }
}

extension IntakeSnapshot {
    /// The step to show while work runs. A retry starts from a failed snapshot, so show the stage it is redoing.
    var displayedProcessingState: ProcessingState {
        guard !processingState.isInProgress, processingState != .readyForReview else { return processingState }
        switch failedStage {
        case .understanding: return .understanding
        case .draftGeneration: return .generatingDrafts
        case .extraction, .none: return .extracting
        }
    }
}

extension ProcessingState {
    var isInProgress: Bool {
        switch self {
        case .importing, .extracting, .understanding, .generatingDrafts: true
        case .readyForReview, .failed, .discarded: false
        }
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
        case .reading: return sourceType.isImage ? "Read the screenshot" : "Read your message"
        case .understanding: return "Find dates and tasks"
        case .organizing: return "Prepare suggestions"
        }
    }
}

#Preview("Text input") {
    ProcessingView(processingState: .understanding, sourceType: .text, onCancel: {})
}

#Preview("Screenshot, dark") {
    ProcessingView(processingState: .generatingDrafts, sourceType: .image, onCancel: {})
    .preferredColorScheme(.dark)
}

#Preview("Large type") {
    ProcessingView(processingState: .extracting, sourceType: .text, onCancel: {})
    .dynamicTypeSize(.accessibility3)
}
