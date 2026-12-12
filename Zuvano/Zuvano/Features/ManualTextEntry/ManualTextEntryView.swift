import SwiftUI

struct ManualTextEntryView: View {
    @State private var text = ""
    @FocusState private var isEditorFocused: Bool
    @State private var showDiscardConfirmation = false

    let isSubmitting: Bool
    let onSubmit: (String) -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: ZuvanoSpacing.section) {
                ZuvanoScreenHeader(
                    title: "Enter Text",
                    subtitle: "Paste or type a conversation. Zuvano reads it on this iPhone and does not upload it."
                )

                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("Paste or type a conversation…")
                            .font(.body)
                            .foregroundStyle(ZuvanoColors.tertiaryText)
                            .padding(.top, 8)
                            .padding(.leading, 5)
                            .allowsHitTesting(false)
                    }

                    TextEditor(text: $text)
                        .focused($isEditorFocused)
                        .font(.body)
                        .foregroundStyle(ZuvanoColors.primaryText)
                        .scrollContentBackground(.hidden)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .accessibilityLabel("Conversation text")
                        .accessibilityHint("Enter the conversation text to continue.")
                }
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous)
                        .fill(ZuvanoColors.cardBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous)
                        .strokeBorder(ZuvanoColors.cardBorder, lineWidth: 0.5)
                )
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 16)

            HStack(spacing: 12) {
                Button("Cancel", action: handleCancel)
                    .buttonStyle(ZuvanoSecondaryButtonStyle())
                    .frame(maxWidth: 140)

                Button(action: { onSubmit(text) }) {
                    if isSubmitting {
                        ProgressView()
                            .tint(Color(.systemBackground))
                    } else {
                        Text("Continue")
                    }
                }
                .buttonStyle(ZuvanoPrimaryButtonStyle(isEnabled: canSubmit))
                .disabled(!canSubmit)
                .accessibilityHint(
                    canSubmit
                        ? "Continues with the entered text."
                        : "Enter conversation text to continue."
                )
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .zuvanoContentBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: handleCancel)
        }
        .disabled(isSubmitting)
        .confirmationDialog(
            "Discard entered text?",
            isPresented: $showDiscardConfirmation,
            titleVisibility: .visible
        ) {
            Button("Discard", role: .destructive, action: onCancel)
            Button("Keep Editing", role: .cancel) {}
        }
        .onAppear {
            isEditorFocused = true
        }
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
