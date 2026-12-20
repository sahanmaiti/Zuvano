import SwiftUI

/// The lake seen through a round window, with a progress arc that circles while work runs
/// (Figma "Porthole" + "Progress", `65:7297`/`65:7305`).
struct ProcessingPorthole: View {
    let isSpinning: Bool
    var diameter: CGFloat = 262

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        ZStack {
            // In Figma the 244 pt window shows a 274 pt image shifted up and left.
            Image(decorative: "AlpineLake")
                .resizable()
                .scaledToFill()
                .frame(width: diameter * 274 / 262, height: diameter * 274 / 262)
                .offset(y: -diameter * 11 / 262)
                .frame(width: diameter * 244 / 262, height: diameter * 244 / 262)
                .clipShape(Circle())
                .opacity(appeared ? 1 : 0)
                .scaleEffect(appeared || reduceMotion ? 1 : 0.96)

            ProcessingSpinningArc(
                trim: 0.62,
                lineWidth: 3,
                period: 1,
                isSpinning: isSpinning && !reduceMotion
            )
            .rotationEffect(.degrees(-132))
            .frame(width: diameter - 3, height: diameter - 3)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(reduceMotion ? ZuvanoMotion.fade : .timingCurve(0.23, 1, 0.32, 1, duration: 0.25)) {
                appeared = true
            }
        }
    }
}

/// A rotating arc in the link color. Stops at its start angle when not spinning (Reduce Motion, idle).
struct ProcessingSpinningArc: View {
    let trim: CGFloat
    let lineWidth: CGFloat
    let period: Double
    let isSpinning: Bool

    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TimelineView(.animation(paused: !isSpinning || scenePhase != .active)) { context in
            let turns = isSpinning ? context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period : 0
            Circle()
                .trim(from: 0, to: trim)
                .stroke(ZuvanoColors.link, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(turns * 360))
        }
    }
}

/// The 20 pt marker in front of each pipeline step (Figma "Icon / circle-check", "loader-circle", "Pending").
struct ProcessingStepIcon: View {
    let state: PhaseRowState
    let isSpinning: Bool

    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 20

    var body: some View {
        Group {
            switch state {
            case .done:
                Image(systemName: "checkmark.circle")
                    .resizable()
                    .fontWeight(.medium)
                    .foregroundStyle(ZuvanoColors.green)
            case .active:
                ProcessingSpinningArc(trim: 0.75, lineWidth: 2, period: 1, isSpinning: isSpinning)
                    .padding(2)
            case .pending:
                Circle()
                    .strokeBorder(ZuvanoColors.hint, lineWidth: 1.5)
                    .padding(0.5)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
