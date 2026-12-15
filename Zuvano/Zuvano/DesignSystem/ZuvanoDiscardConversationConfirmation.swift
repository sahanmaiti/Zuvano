import SwiftUI

/// Centered discard confirmation matching native iOS alert layout (title + destructive + cancel rows).
struct DiscardConversationConfirmationModifier: ViewModifier {
    @Binding var isPresented: Bool
    let cancelTitle: String
    let onDiscard: () -> Void

    @AccessibilityFocusState private var headingFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .accessibilityHidden(isPresented)
            .allowsHitTesting(!isPresented)
            .overlay {
                ZStack {
                    if isPresented {
                        Color.black.opacity(0.25)
                            .ignoresSafeArea()
                            .accessibilityHidden(true)
                            .transition(.opacity)

                        confirmationCard
                            .transition(ZuvanoMotion.dialog(reduced: reduceMotion))
                            .accessibilityElement(children: .contain)
                            .accessibilityAddTraits(.isModal)
                            .accessibilityAction(.escape) { isPresented = false }
                            .onAppear { headingFocused = true }
                    }
                }
                .animation(reduceMotion ? ZuvanoMotion.fade : ZuvanoMotion.confirmation, value: isPresented)
                .allowsHitTesting(isPresented)
                .accessibilityHidden(!isPresented)
            }
    }

    private var confirmationCard: some View {
        VStack(spacing: 0) {
            Text("Discard this conversation?")
                .font(.headline)
                .foregroundStyle(ZuvanoColors.primaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16)
                .padding(.vertical, 18)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($headingFocused)

            Divider()

            Button {
                isPresented = false
                onDiscard()
            } label: {
                Text("Discard")
                    .font(.body)
                    .foregroundStyle(ZuvanoColors.error)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: ZuvanoSpacing.minimumTouchTarget)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Discards this conversation and returns home.")

            Divider()

            Button {
                isPresented = false
            } label: {
                Text(cancelTitle)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ZuvanoColors.accent)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: ZuvanoSpacing.minimumTouchTarget)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .accessibilityHint("Returns to the current screen without discarding.")
        }
        .frame(maxWidth: 300)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .shadow(color: .black.opacity(0.12), radius: 24, y: 8)
    }
}

extension View {
    func discardConversationConfirmation(
        isPresented: Binding<Bool>,
        cancelTitle: String,
        onDiscard: @escaping () -> Void
    ) -> some View {
        modifier(
            DiscardConversationConfirmationModifier(
                isPresented: isPresented,
                cancelTitle: cancelTitle,
                onDiscard: onDiscard
            )
        )
    }
}
