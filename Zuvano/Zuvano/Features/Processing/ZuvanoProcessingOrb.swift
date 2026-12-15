import SwiftUI

/// The processing focal point. It takes the visual language of Zuvano's source cards and gives
/// it one restrained, meaningful motion: the active marker gently breathes while work is running.
struct ZuvanoProcessingIllustration: View {
    let sourceType: SourceType
    let state: ProcessingState
    let isWorking: Bool
    @Environment(\.scenePhase) private var scenePhase

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var sourceSymbol: String {
        sourceType.isImage ? "viewfinder" : "text.alignleft"
    }

    private var phaseSymbol: String {
        switch state {
        case .importing, .extracting: return sourceType.isImage ? "text.viewfinder" : "text.magnifyingglass"
        case .understanding: return "sparkle.magnifyingglass"
        case .generatingDrafts: return "checklist"
        default: return "ellipsis"
        }
    }

    private var accent: Color {
        ZuvanoColors.LogoGradient.periwinkle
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
                    VStack(alignment: .leading, spacing: 8) {
                        Capsule().fill(accent.opacity(0.45)).frame(width: 76, height: 6)
                        Capsule().fill(ZuvanoColors.neutralFill).frame(width: 52, height: 6)
                        Capsule().fill(ZuvanoColors.neutralFill).frame(width: 64, height: 6)
                    }
                    .padding(22)
                }
                .shadow(color: .black.opacity(0.06), radius: 14, y: 8)

            ZuvanoProcessingStateBadge(
                symbol: phaseSymbol,
                tint: accent,
                isActive: isWorking && state.isInProgress && scenePhase == .active,
                reduceMotion: reduceMotion
            )
            .offset(x: 15, y: 13)
        }
        .frame(width: 184, height: 184)
        .accessibilityHidden(true)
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
        case .active:
            ZuvanoProcessingStateBadge(
                symbol: "ellipsis",
                tint: ZuvanoColors.LogoGradient.periwinkle,
                isActive: false,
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

    private var size: CGFloat { compact ? 24 : 48 }

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: compact ? 12 : 19, weight: .semibold))
            .foregroundStyle(.white)
            .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
            .symbolEffect(.pulse, isActive: isActive && !reduceMotion)
            .symbolEffectsRemoved(reduceMotion || !isActive)
            .frame(width: size, height: size)
            .background(Circle().fill(tint))
            .overlay {
                Circle()
                    .strokeBorder(.white.opacity(0.65), lineWidth: 1)
            }
            .shadow(color: tint.opacity(0.22), radius: 5, y: 3)
    }
}
