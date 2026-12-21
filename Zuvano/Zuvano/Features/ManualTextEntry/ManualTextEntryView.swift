import SwiftUI

/// Enter text (Figma `8:339`).
struct ManualTextEntryView: View {
    @ScaledMetric(relativeTo: .body) private var fieldHeight: CGFloat = 188
    @State private var text = ""
    @FocusState private var isEditorFocused: Bool
    @State private var showDiscardConfirmation = false

    let isSubmitting: Bool
    /// Typing out a screenshot that couldn't be read (Figma `67:9217`); its original stays retryable.
    var isTranscribing = false
    let onSubmit: (String) -> Void
    let onCancel: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ZuvanoScreenHeader(
                    title: "Enter text",
                    subtitle: isTranscribing ? "Type the message from your screenshot." : "Type or paste a message to find plans."
                )

                field
                    .padding(.top, 27)

                Button {
                    onSubmit(text)
                } label: {
                    if isSubmitting {
                        ProgressView()
                            .tint(ZuvanoColors.onPrimary)
                    } else {
                        Text("Find plans")
                    }
                }
                .buttonStyle(ZuvanoPrimaryButtonStyle(isEnabled: canSubmit))
                .disabled(!canSubmit)
                .accessibilityHint(
                    canSubmit
                        ? "Finds plans in the entered text."
                        : "Enter conversation text to continue."
                )
                .padding(.top, 31)

                ZuvanoPrivacyNote()
                    .frame(maxWidth: .infinity)
                    .padding(.top, 9)
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ZuvanoColors.paper)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: handleCancel, backSystemImage: "xmark")
        }
        .disabled(isSubmitting)
        .discardConversationConfirmation(
            isPresented: $showDiscardConfirmation,
            title: "Discard this text?",
            message: isTranscribing ? "You can still retry the original screenshot." : nil,
            cancelTitle: "Keep editing",
            onDiscard: onCancel
        )
        .onAppear {
            isEditorFocused = true
        }
    }

    private var field: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text("Paste or type a conversation…")
                        .zuvanoTextStyle(.copy)
                        .foregroundStyle(ZuvanoColors.hint)
                        .padding(.top, 8)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }

                TextEditor(text: $text)
                    .focused($isEditorFocused)
                    .zuvanoTextStyle(.copy)
                    .foregroundStyle(ZuvanoColors.ink)
                    .scrollContentBackground(.hidden)
                    .accessibilityLabel("Conversation text")
                    .accessibilityHint("Enter the conversation text to continue.")
            }
            .frame(maxHeight: .infinity)

            Label {
                Text("Message").zuvanoTextStyle(.caption)
            } icon: {
                Image(systemName: "text.alignleft").font(.system(size: 14))
            }
            .foregroundStyle(ZuvanoColors.body)
            .frame(minHeight: 40)
            .accessibilityHidden(true)
        }
        .padding(.horizontal, 12)
        .padding(.top, 9)
        .frame(maxWidth: .infinity)
        .frame(height: fieldHeight)
        .background(
            RoundedRectangle(cornerRadius: ZuvanoRadius.button, style: .continuous)
                .fill(ZuvanoColors.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: ZuvanoRadius.button, style: .continuous)
                .strokeBorder(
                    isEditorFocused ? ZuvanoColors.link : ZuvanoColors.line,
                    lineWidth: isEditorFocused ? 1.4 : 0.8
                )
        )
        .animation(ZuvanoMotion.fade, value: isEditorFocused)
    }

    private var canSubmit: Bool {
        !isSubmitting && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func handleCancel() {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            onCancel()
        } else {
            showDiscardConfirmation = true
        }
    }
}
