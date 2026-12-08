import SwiftUI

struct ActionReviewView: View {
    let intake: IntakeSnapshot
    let drafts: [ActionDraftSnapshot]
    let deniedPermissionKinds: Set<PermissionKind>
    let destinationNames: [ActionKind: String]
    let canFinish: Bool
    let isIncluded: (ActionDraftSnapshot) -> Bool
    let onToggle: (UUID) -> Void
    let onCreateAllReady: () -> Void
    let onOpenSettings: () -> Void
    let onDone: () -> Void
    let onDiscard: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showDiscardConfirmation = false
    @State private var reducedCoverageMessage = FoundationModelsAvailability.reducedCoverageMessage

    private var includableCount: Int {
        drafts.filter(isIncluded).count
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
                        subtitle: "Nothing is added until you approve it."
                    )

                    if !deniedPermissionKinds.isEmpty {
                        permissionBanner
                    }

                    VStack(spacing: 12) {
                        ForEach(drafts) { draft in
                            FoundItemCard(
                                draft: draft,
                                isIncluded: isIncluded(draft),
                                isWaitingForAccess: isWaitingForAccess(draft),
                                onToggle: { onToggle(draft.id) }
                            )
                        }
                    }

                    destinationLine

                    if let reducedCoverageMessage {
                        coverageNotice(reducedCoverageMessage)
                    }

                    // At accessibility sizes the action follows the items, so they are read before approving.
                    if dynamicTypeSize.isAccessibilitySize {
                        bottomBar
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }

            if !dynamicTypeSize.isAccessibilitySize {
                bottomBar
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
            }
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
                            : "Include or exclude each item first."
                    )
            }
        }
    }

    @ViewBuilder
    private var destinationLine: some View {
        let kinds = Set(drafts.map(\.actionKind))
        let lines = [ActionKind.calendarEvent, .reminder].filter(kinds.contains).map { kind in
            let app = kind == .calendarEvent ? "Calendar" : "Reminders"
            if let name = destinationNames[kind] {
                return "\(app): \(name)"
            }
            return kind == .calendarEvent ? "Calendar: your default calendar" : "Reminders: your default list"
        }
        if !lines.isEmpty {
            Text("Adds to \(lines.joined(separator: " · "))")
                .font(.footnote)
                .foregroundStyle(ZuvanoColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func coverageNotice(_ message: String) -> some View {
        Label {
            Text(message)
                .font(.footnote)
                .foregroundStyle(ZuvanoColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "info.circle")
                .foregroundStyle(ZuvanoColors.secondaryText)
        }
        .accessibilityElement(children: .combine)
    }

    private var permissionBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            if deniedPermissionKinds.contains(.calendar) {
                Text("Zuvano can't add events. Allow Full Access to Calendar in Settings, then come back and tap Add.")
                    .font(.subheadline)
                    .foregroundStyle(ZuvanoColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if deniedPermissionKinds.contains(.reminders) {
                Text("Zuvano can't add reminders. Allow Full Access to Reminders in Settings, then come back and tap Add.")
                    .font(.subheadline)
                    .foregroundStyle(ZuvanoColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button("Open Settings", action: onOpenSettings)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ZuvanoColors.accent)
                .frame(minHeight: ZuvanoSpacing.minimumTouchTarget)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .zuvanoCard()
    }

    private func isWaitingForAccess(_ draft: ActionDraftSnapshot) -> Bool {
        guard DraftExecutionEligibility.isAwaitingExecution(draft) else { return false }
        return deniedPermissionKinds.contains(DraftExecutionService.permissionKind(for: draft.actionKind))
    }

    private var firstIncludableID: UUID? {
        drafts.first(where: isIncluded)?.id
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
            ScrollView {
                VStack(spacing: 0) {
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
                            .accessibilityAddTraits(.isHeader)

                        Text("We couldn't find any events, tasks or reminders in this conversation.")
                            .font(.body)
                            .foregroundStyle(ZuvanoColors.secondaryText)
                            .multilineTextAlignment(.center)

                        Text(reducedCoverageMessage ?? "This might be a casual chat or a conversation without specific plans or commitments.")
                            .font(.subheadline)
                            .foregroundStyle(ZuvanoColors.tertiaryText)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 28)
                }
                .padding(.top, 40)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity)
            }

            Button("Done", action: onDone)
                .buttonStyle(ZuvanoPrimaryButtonStyle())
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
        }
    }
}