import SwiftUI

/// Top bar with an optional circular back button and optional trailing content.
/// Used on screens that hide the system navigation bar and draw their own chrome.
struct ZuvanoTopBar<Trailing: View>: View {
    var title: String?
    var onBack: (() -> Void)?
    var backSystemImage: String = "chevron.left"
    @ViewBuilder var trailing: Trailing

    init(
        title: String? = nil,
        onBack: (() -> Void)? = nil,
        backSystemImage: String = "chevron.left",
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.title = title
        self.onBack = onBack
        self.backSystemImage = backSystemImage
        self.trailing = trailing()
    }

    var body: some View {
        // Centered navigation title (Figma "Calendar event", "Edit event"); in the layout, not an
        // overlay, so it can wrap at large text sizes.
        ZStack {
            if let title {
                Text(title)
                    .zuvanoTextStyle(.medium)
                    .foregroundStyle(ZuvanoColors.ink)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 56)
                    .accessibilityAddTraits(.isHeader)
            }
            HStack {
                if let onBack {
                    ZuvanoCircularButton(systemImage: backSystemImage, action: onBack)
                        .accessibilityLabel(backSystemImage == "xmark" ? "Close" : "Back")
                }
                Spacer()
                trailing
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }
}

/// Soft, layered illustration for empty and error states: a glassy symbol card with a
/// small gradient badge. An SF Symbol substitute for the bespoke 3D art in the mockups.
struct ZuvanoIllustration: View {
    let primarySymbol: String
    let badgeSymbol: String
    var badgeColors: [Color] = [ZuvanoColors.LogoGradient.violet, ZuvanoColors.indigo]

    var body: some View {
        ZStack(alignment: .topTrailing) {
            // Backing bubbles
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(ZuvanoColors.LogoGradient.periwinkle.opacity(0.12))
                .frame(width: 120, height: 120)
                .rotationEffect(.degrees(-8))
                .offset(x: -10, y: 8)

            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(ZuvanoColors.cardBackground)
                .frame(width: 120, height: 120)
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(ZuvanoColors.cardBorder, lineWidth: 0.5)
                )
                .overlay(
                    Image(systemName: primarySymbol)
                        .font(.system(size: 48, weight: .regular))
                        .foregroundStyle(ZuvanoColors.LogoGradient.periwinkle)
                        .symbolRenderingMode(.hierarchical)
                )
                .shadow(color: .black.opacity(0.06), radius: 12, y: 6)

            Circle()
                .fill(
                    LinearGradient(colors: badgeColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .frame(width: 46, height: 46)
                .overlay(
                    Image(systemName: badgeSymbol)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.white)
                )
                .offset(x: 18, y: -10)
        }
        .frame(width: 150, height: 150)
        .zuvanoEntrance()
        .accessibilityHidden(true)
    }
}

/// Pill segmented control with a white selected segment on a neutral track.
struct ZuvanoSegmentedControl: View {
    @Binding var selection: Int
    let titles: [String]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                let isSelected = index == selection
                Button {
                    guard selection != index else { return }
                    selection = index
                } label: {
                    Text(title)
                        .zuvanoTextStyle(.link)
                        .foregroundStyle(isSelected ? ZuvanoColors.ink : ZuvanoColors.body)
                        // One word per segment: shrink a little rather than break mid-word at AX sizes.
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 42)
                        .contentShape(Rectangle())
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: ZuvanoRadius.innerControl, style: .continuous)
                                    .fill(ZuvanoColors.card)
                                    .zuvanoShadow(.card)
                                    .matchedGeometryEffect(id: "segment", in: namespace)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
            }
        }
        .animation(reduceMotion ? nil : ZuvanoMotion.selection, value: selection)
        .zuvanoFeedback(.selection, trigger: selection)
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: ZuvanoRadius.control, style: .continuous)
                .fill(ZuvanoColors.soft)
        )
    }
}

/// Large, left-aligned in-content title with an optional subtitle, matching the mockups.
struct ZuvanoScreenHeader: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .zuvanoTextStyle(.heading)
                .foregroundStyle(ZuvanoColors.ink)
                .accessibilityAddTraits(.isHeader)

            if let subtitle {
                Text(subtitle)
                    .zuvanoTextStyle(.detail)
                    .foregroundStyle(ZuvanoColors.body)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
