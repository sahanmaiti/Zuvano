import SwiftUI

/// Bottom-sheet confirmation for discarding work (Figma `8:1049`, `65:7412`, `100:10543`).
/// The confirm action is red; the cancel action keeps the current screen.
struct DiscardConversationConfirmationModifier: ViewModifier {
    @Binding var isPresented: Bool
    let title: String
    let message: String?
    let confirmTitle: String
    let cancelTitle: String
    let onDiscard: () -> Void

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .zuvanoTextStyle(.section)
                    .foregroundStyle(ZuvanoColors.ink)
                    .accessibilityAddTraits(.isHeader)

                if let message {
                    Text(message)
                        .zuvanoTextStyle(.detail)
                        .foregroundStyle(ZuvanoColors.body)
                        .padding(.top, 14)
                }

                Button(confirmTitle) {
                    // Act first: a binding derived from optional state (`deletionCandidate != nil`) clears
                    // that state on dismiss, and `onDiscard` usually reads it.
                    onDiscard()
                    isPresented = false
                }
                .buttonStyle(ZuvanoPrimaryButtonStyle(role: .destructive))
                .padding(.top, 28)

                Button(cancelTitle) { isPresented = false }
                    .buttonStyle(ZuvanoTextButtonStyle())
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)
                    .keyboardShortcut(.cancelAction)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 24)
            .padding(.top, 34)
            .zuvanoFittedSheet()
        }
    }
}

/// Sizes a sheet to its content (scrolling when the content is taller than the screen), on paper.
private struct ZuvanoFittedSheetModifier: ViewModifier {
    @State private var height: CGFloat = 300

    func body(content: Content) -> some View {
        ScrollView {
            content.onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(height)])
        .presentationCornerRadius(32)
        .presentationBackground(ZuvanoColors.paper)
        .presentationDragIndicator(.visible)
    }
}

extension View {
    func zuvanoFittedSheet() -> some View {
        modifier(ZuvanoFittedSheetModifier())
    }

    func discardConversationConfirmation(
        isPresented: Binding<Bool>,
        title: String = "Discard this conversation?",
        message: String? = nil,
        confirmTitle: String = "Discard",
        cancelTitle: String,
        onDiscard: @escaping () -> Void
    ) -> some View {
        modifier(
            DiscardConversationConfirmationModifier(
                isPresented: isPresented,
                title: title,
                message: message,
                confirmTitle: confirmTitle,
                cancelTitle: cancelTitle,
                onDiscard: onDiscard
            )
        )
    }
}
