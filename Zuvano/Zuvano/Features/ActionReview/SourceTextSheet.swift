import SwiftUI

/// Original message (Figma `8:988`): the extracted text exactly as stored, and the items found in it.
/// It does not reconstruct speakers or timestamps.
struct SourceTextView: View {
    let extractedText: String
    var drafts: [ActionDraftSnapshot] = []

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ZuvanoScreenHeader(
                    title: "Original message",
                    subtitle: "Check each item against the wording."
                )

                Text(extractedText)
                    .zuvanoTextStyle(.lead)
                    .foregroundStyle(ZuvanoColors.ink)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .zuvanoCard(padding: 18)
                    .padding(.top, 28)

                if !drafts.isEmpty {
                    Text("Found in this message")
                        .zuvanoTextStyle(.section)
                        .foregroundStyle(ZuvanoColors.ink)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 40)

                    VStack(spacing: 0) {
                        ForEach(Array(drafts.enumerated()), id: \.element.id) { index, draft in
                            if index > 0 {
                                Rectangle().fill(ZuvanoColors.line).frame(height: 1).padding(.leading, 60)
                            }
                            HStack(spacing: 14) {
                                ZuvanoKindBadge(kind: draft.actionKind)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(draft.title.isEmpty ? "Untitled" : draft.title)
                                        .zuvanoTextStyle(.button)
                                        .foregroundStyle(ZuvanoColors.ink)
                                    if let when = ZuvanoDateFormatting.whenLine(for: draft) {
                                        Text(when)
                                            .zuvanoTextStyle(.small)
                                            .foregroundStyle(ZuvanoColors.body)
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 14)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.top, 10)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Back to review") { dismiss() }
                .buttonStyle(ZuvanoPrimaryButtonStyle())
                .padding(.horizontal, 24)
                .padding(.vertical, 8)
                .background(ZuvanoColors.paper)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ZuvanoColors.paper)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: { dismiss() }, backSystemImage: "xmark")
        }
    }
}
