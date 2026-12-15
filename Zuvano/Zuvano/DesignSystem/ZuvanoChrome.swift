import SwiftUI

/// Top bar with an optional circular back button and optional trailing content.
/// Used on screens that hide the system navigation bar and draw their own chrome.
struct ZuvanoTopBar<Trailing: View>: View {
    var onBack: (() -> Void)?
    var backSystemImage: String = "chevron.left"
    @ViewBuilder var trailing: Trailing

    init(
        onBack: (() -> Void)? = nil,
        backSystemImage: String = "chevron.left",
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.onBack = onBack
        self.backSystemImage = backSystemImage
        self.trailing = trailing()
    }

    var body: some View {
        HStack {
            if let onBack {
                ZuvanoCircularButton(systemImage: backSystemImage, action: onBack)
                    .accessibilityLabel("Back")
            }
            Spacer()
            trailing
        }
        .padding(.horizontal, 20)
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
        HStack(spacing: 4) {
            ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                let isSelected = index == selection
                Button {
                    guard selection != index else { return }
                    selection = index
                } label: {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isSelected ? ZuvanoColors.primaryText : ZuvanoColors.secondaryText)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: ZuvanoRadius.innerControl, style: .continuous)
                                    .fill(ZuvanoColors.cardBackground)
                                    .shadow(color: .black.opacity(0.08), radius: 4, y: 1)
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
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: ZuvanoRadius.control, style: .continuous)
                .fill(ZuvanoColors.neutralFill)
        )
    }
}

/// Large, left-aligned in-content title with an optional subtitle, matching the mockups.
struct ZuvanoScreenHeader: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.largeTitle.bold())
                .foregroundStyle(ZuvanoColors.primaryText)
                .accessibilityAddTraits(.isHeader)

            if let subtitle {
                Text(subtitle)
                    .font(.body)
                    .foregroundStyle(ZuvanoColors.secondaryText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
