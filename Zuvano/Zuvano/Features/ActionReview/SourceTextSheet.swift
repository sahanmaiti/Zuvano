import SwiftUI

/// Read-only view of the text Zuvano extracted from the conversation.
/// Shows the extracted text exactly as stored — it does not reconstruct speakers or timestamps.
struct SourceTextView: View {
    let extractedText: String

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: ZuvanoSpacing.section) {
                    ZuvanoScreenHeader(
                        title: "Source Text",
                        subtitle: "This is the extracted text from your conversation."
                    )

                    Text(extractedText)
                        .font(.body)
                        .foregroundStyle(ZuvanoColors.primaryText)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .zuvanoCard()
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }

            Button("Done") { dismiss() }
                .buttonStyle(ZuvanoPrimaryButtonStyle())
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .zuvanoContentBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: { dismiss() })
        }
    }
}
