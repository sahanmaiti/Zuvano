import SwiftUI

/// The centered "something to tell you" layout used by recovery screens (Figma `9:1637`, `9:1684`,
/// `65:7457`, `65:7496`, `65:7535`): X, symbol, serif title, copy, then a primary button and a link.
struct ZuvanoOutcomeScreen<Art: View, Actions: View>: View {
    let title: String
    let message: String
    let onClose: () -> Void
    @ViewBuilder var art: Art
    @ViewBuilder var actions: Actions

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                art
                    .padding(.top, 66)
                    .zuvanoEntrance()
                Text(title)
                    .zuvanoTextStyle(.heading)
                    .foregroundStyle(ZuvanoColors.ink)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    // The 40 pt serif breaks single words ("Unsupporte-d") past AX2; body copy still scales fully.
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .padding(.top, 56)
                Text(message)
                    .zuvanoTextStyle(.copy)
                    .foregroundStyle(ZuvanoColors.body)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 330)
                    .padding(.top, 38)
                if typeSize.isAccessibilitySize { footer.padding(.horizontal, -24).padding(.top, 32) }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ZuvanoColors.paper)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: onClose, backSystemImage: "xmark")
                .background(ZuvanoColors.paper)
        }
        .safeAreaInset(edge: .bottom) {
            if !typeSize.isAccessibilitySize { footer }
        }
    }

    private var footer: some View {
        VStack(spacing: 13) { actions }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .background(ZuvanoColors.paper)
    }
}

/// The sand symbol tile at the top of a recovery screen.
struct ZuvanoOutcomeSymbol: View {
    let systemImage: String

    var body: some View {
        RoundedRectangle(cornerRadius: 24, style: .continuous)
            .fill(ZuvanoColors.sand)
            .frame(width: 72, height: 72)
            .overlay(
                Image(systemName: systemImage)
                    .font(.system(size: 30, weight: .regular))
                    .foregroundStyle(ZuvanoColors.warningInk)
            )
            .accessibilityHidden(true)
    }
}
