import SwiftUI

struct ActionReviewView: View {
    let intake: IntakeSnapshot
    let drafts: [ActionDraftSnapshot]
    let deniedPermissionKinds: Set<PermissionKind>
    let canFinish: Bool
    let onSkip: (UUID) -> Void
    let onRestore: (UUID) -> Void
    let onCreateAllReady: () -> Void
    let onOpenSettings: () -> Void
    let onDone: () -> Void
    let onDiscard: () -> Void

    @State private var showDiscardConfirmation = false

    private var includableCount: Int {
        drafts.filter { DraftValidator.canCreate($0) }.count
    }

    private var foundCount: Int {
        drafts.count
    }

    var body: some View {
        Group {
            if drafts.isEmpty {
                emptyState
            } else {
                reviewContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .zuvanoContentBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            if !drafts.isEmpty {
                ZuvanoTopBar(onBack: { showDiscardConfirmation = true }) {
                    Button("Close", action: handleClose)
                        .font(.body.weight(.medium))
                        .foregroundStyle(ZuvanoColors.primaryText)
                }
            }
        }
        .discardConversationConfirmation(
            isPresented: $showDiscardConfirmation,
            cancelTitle: "Keep Reviewing",
            onDiscard: onDiscard
        )
    }

    // MARK: Review content

    private var reviewContent: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: ZuvanoSpacing.section) {
                    ZuvanoScreenHeader(
                        title: "Found \(foundCount) item\(foundCount == 1 ? "" : "s")",
                        subtitle: "Review and add to your apps."
                    )

                    if !deniedPermissionKinds.isEmpty {
                        permissionBanner
                    }

                    VStack(spacing: 12) {
                        ForEach(drafts) { draft in
                            FoundItemCard(
                                draft: draft,
                                onSkip: { onSkip(draft.id) },
                                onRestore: { onRestore(draft.id) }
                            )
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }

            bottomBar
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 8) {
            if includableCount > 0 {
                Button("Add \(includableCount) Item\(includableCount == 1 ? "" : "s")", action: onCreateAllReady)
                    .buttonStyle(ZuvanoPrimaryButtonStyle())
                    .accessibilityHint("Adds the included items to Calendar and Reminders.")

                if let firstID = firstIncludableID {
                    NavigationLink(value: ZuvanoRoute.actionDetail(firstID)) {
                        Text("Edit Individually")
                    }
                    .font(.headline)
                    .foregroundStyle(ZuvanoColors.secondaryText)
                    .frame(minHeight: ZuvanoSpacing.minimumTouchTarget)
                }
            } else {
                Button("Done", action: onDone)
                    .buttonStyle(ZuvanoPrimaryButtonStyle(isEnabled: canFinish))
                    .disabled(!canFinish)
                    .accessibilityHint(
                        canFinish
                            ? "Returns home and removes this conversation."
                            : "Finish adding or resolving items first."
                    )
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
    }

    private var permissionBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            if deniedPermissionKinds.contains(.calendar) {
                Text("Calendar access is off.")
                    .font(.subheadline)
                    .foregroundStyle(ZuvanoColors.secondaryText)
            }
            if deniedPermissionKinds.contains(.reminders) {
                Text("Reminders access is off.")
                    .font(.subheadline)
                    .foregroundStyle(ZuvanoColors.secondaryText)
            }
            Button("Open Settings", action: onOpenSettings)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ZuvanoColors.accent)
                .frame(minHeight: ZuvanoSpacing.minimumTouchTarget)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .zuvanoCard()
    }

    private var firstIncludableID: UUID? {
        drafts.first(where: { DraftValidator.canCreate($0) })?.id
    }

    private func handleClose() {
        if canFinish {
            onDone()
        } else {
            showDiscardConfirmation = true
        }
    }

    // MARK: Empty state

    private var emptyState: some View {
        VStack(spacing: 0) {
            Spacer()

            ZuvanoIllustration(
                primarySymbol: "text.bubble.fill",
                badgeSymbol: "magnifyingglass"
            )
            .padding(.bottom, 28)

            VStack(spacing: 12) {
                Text("Nothing actionable found")
                    .font(.largeTitle.bold())
                    .foregroundStyle(ZuvanoColors.primaryText)
                    .multilineTextAlignment(.center)

                Text("We couldn't find any events, tasks or reminders in this conversation.")
                    .font(.body)
                    .foregroundStyle(ZuvanoColors.secondaryText)
                    .multilineTextAlignment(.center)

                Text("This might be a casual chat or a conversation without specific plans or commitments.")
                    .font(.subheadline)
                    .foregroundStyle(ZuvanoColors.tertiaryText)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 28)

            Spacer()

            Button("Done", action: onDone)
                .buttonStyle(ZuvanoPrimaryButtonStyle())
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
        }
        .padding(.top, 40)
    }
}
