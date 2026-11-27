import SwiftUI

/// The processing focal point. It takes the visual language of Zuvano's source cards and gives
/// it one restrained, meaningful motion: the active marker gently breathes while work is running.
struct ZuvanoProcessingIllustration: View {
    let sourceType: SourceType
    let state: ProcessingState
    let isComplete: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var sourceSymbol: String {
        sourceType.isImage ? "viewfinder" : "text.alignleft"
    }

    private var phaseSymbol: String {
        if isComplete { return "checkmark" }
        switch state {
        case .importing, .extracting: return sourceType.isImage ? "text.viewfinder" : "text.magnifyingglass"
        case .understanding: return "sparkle.magnifyingglass"
        case .generatingDrafts: return "checklist"
        default: return "checkmark"
        }
    }

    private var accent: Color {
        isComplete ? ZuvanoColors.success : ZuvanoColors.LogoGradient.periwinkle
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(accent.opacity(0.12))
                .frame(width: 148, height: 154)
                .rotationEffect(.degrees(-7))
                .offset(x: -8, y: 8)

            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(ZuvanoColors.cardBackground)
                .frame(width: 148, height: 154)
                .overlay {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(ZuvanoColors.cardBorder, lineWidth: 0.75)
                }
                .overlay(alignment: .topLeading) {
                    Image(systemName: sourceSymbol)
                        .font(.system(size: 31, weight: .regular))
                        .foregroundStyle(accent)
                        .padding(22)
                }
                .overlay(alignment: .bottomLeading) {
                    ZuvanoProcessingSourceLines(
                        accent: accent,
                        isWorking: !isComplete,
                        phase: state,
                        reduceMotion: reduceMotion
                    )
                    .padding(22)
                }
                .shadow(color: .black.opacity(0.06), radius: 14, y: 8)

            ZuvanoProcessingStateBadge(
                symbol: phaseSymbol,
                tint: accent,
                isActive: !isComplete,
                reduceMotion: reduceMotion
            )
            .offset(x: 15, y: 13)
        }
        .frame(width: 184, height: 184)
        .accessibilityHidden(true)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: state)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: isComplete)
    }
}

struct ZuvanoProcessingStepIndicator: View {
    let state: PhaseRowState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        switch state {
        case .done:
            Image(systemName: "checkmark")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(Circle().fill(ZuvanoColors.success))
                .symbolEffect(.bounce, isActive: !reduceMotion && state == .done)
        case .active:
            ZuvanoProcessingStateBadge(
                symbol: "ellipsis",
                tint: ZuvanoColors.LogoGradient.periwinkle,
                isActive: true,
                reduceMotion: reduceMotion,
                compact: true
            )
        case .pending:
            Circle()
                .strokeBorder(ZuvanoColors.cardBorder, lineWidth: 1.5)
                .frame(width: 24, height: 24)
        }
    }
}

private struct ZuvanoProcessingStateBadge: View {
    let symbol: String
    let tint: Color
    let isActive: Bool
    let reduceMotion: Bool
    var compact = false

    @State private var isBreathing = false

    private var size: CGFloat { compact ? 24 : 48 }

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: compact ? 12 : 19, weight: .semibold))
            .foregroundStyle(.white)
            .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
            .frame(width: size, height: size)
            .background(Circle().fill(tint))
            .overlay {
                Circle()
                    .strokeBorder(.white.opacity(0.65), lineWidth: 1)
            }
            .shadow(color: tint.opacity(0.22), radius: isBreathing ? 9 : 5, y: 3)
            .scaleEffect(isBreathing ? 1.06 : 1)
            .onAppear {
                guard isActive, !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                    isBreathing = true
                }
            }
            .onChange(of: isActive) { _, active in
                guard !reduceMotion else { return }
                if active {
                    withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                        isBreathing = true
                    }
                } else {
                    isBreathing = false
                }
            }
            .onChange(of: reduceMotion) { _, shouldReduceMotion in
                if shouldReduceMotion {
                    isBreathing = false
                } else if isActive {
                    withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                        isBreathing = true
                    }
                }
            }
    }
}

private struct ZuvanoProcessingSourceLines: View {
    let accent: Color
    let isWorking: Bool
    let phase: ProcessingState
    let reduceMotion: Bool

    @State private var isAccented = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Capsule()
                .fill(isWorking ? accent.opacity(isAccented ? 0.68 : 0.24) : ZuvanoColors.neutralFill)
                .frame(width: isWorking && isAccented ? 76 : 52, height: 6)
            Capsule().fill(ZuvanoColors.neutralFill).frame(width: 52, height: 6)
            Capsule().fill(ZuvanoColors.neutralFill).frame(width: 64, height: 6)
        }
        .onAppear { animateAccent() }
        .onChange(of: phase) { _, _ in animateAccent() }
        .onChange(of: reduceMotion) { _, shouldReduceMotion in
            if shouldReduceMotion { isAccented = false }
        }
    }

    private func animateAccent() {
        guard isWorking, !reduceMotion else {
            isAccented = false
            return
        }
        isAccented = false
        withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
            isAccented = true
        }
    }
}
