import SwiftUI

/// Review plans (Figma `6:161`; selection `8:560`/`8:656`/`8:752`; long list `67:8770`; outcomes `43:5507`).
struct ActionReviewView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    let intake: IntakeSnapshot
    let drafts: [ActionDraftSnapshot]
    let deniedPermissionKinds: Set<PermissionKind>
    let canFinish: Bool
    let onSkip: (UUID) -> Void
    let onRestore: (UUID) -> Void
    let onUpdateDraft: (ActionDraftSnapshot) -> Void
    let onCreateAllReady: () -> Void
    let onOpenSettings: () -> Void
    let onDone: () -> Void
    let onDiscard: () -> Void

    @State private var showDiscardConfirmation = false
    @State private var showFinishConfirmation = false
    @State private var timeDraftID: UUID?

    private var includableCount: Int {
        drafts.filter { DraftValidator.canCreate($0) }.count
    }

    private var isSelecting: Bool { ReviewSelection.isSelecting(drafts) }

    /// Two drafts fit as full destination cards; longer lists and saved outcomes use compact rows.
    private var cardStyle: FoundItemCard.Style {
        isSelecting && drafts.count <= 2 ? .detailed : .compact
    }

    var body: some View {
        Group {
            if drafts.isEmpty {
                emptyState
            } else {
                reviewContent
                    .discardConversationConfirmation(
                        isPresented: $showFinishConfirmation,
                        title: "Finish without saving?",
                        message: "\(drafts.count == 1 ? "This draft" : drafts.count == 2 ? "Both drafts" : "All \(drafts.count) drafts") will be discarded. Nothing will be added to Calendar or Reminders.",
                        confirmTitle: "Discard plans",
                        cancelTitle: "Keep reviewing",
                        onDiscard: onDiscard
                    )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ZuvanoColors.paper)
        .toolbar(.hidden, for: .navigationBar)
        .discardConversationConfirmation(
            isPresented: $showDiscardConfirmation,
            title: "Discard these plans?",
            message: "Your unsaved drafts and the original message will be removed from Zuvano.",
            confirmTitle: "Discard plans",
            cancelTitle: "Keep reviewing",
            onDiscard: onDiscard
        )
        .sheet(item: Binding(
            get: { timeDraftID.flatMap { id in drafts.first { $0.id == id } } },
            set: { timeDraftID = $0?.id }
        )) { draft in
            QuickTimeSheet(draft: draft, onApply: onUpdateDraft)
        }
    }

    // MARK: Review content

    private var reviewContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Text("Review plans")
                        .zuvanoTextStyle(.heading)
                        .foregroundStyle(ZuvanoColors.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 12)
                    ZuvanoCircularButton(systemImage: "xmark", action: handleClose)
                        .accessibilityLabel("Close")
                }

                if !deniedPermissionKinds.isEmpty {
                    permissionNotice
                        .padding(.top, 20)
                        .transition(ZuvanoMotion.reveal(reduced: reduceMotion))
                }

                if let text = intake.extractedText, !text.isEmpty {
                    NavigationLink(value: ZuvanoRoute.sourceText) {
                        SourceMessageCard(text: text, drafts: drafts)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Shows the full message.")
                    .padding(.top, 26)
                }

                if isSelecting {
                    selectionBar.padding(.top, 6)
                }

                VStack(spacing: 14) {
                    ForEach(drafts) { draft in
                        FoundItemCard(
                            draft: draft,
                            style: cardStyle,
                            accessDenied: deniedPermissionKinds.contains(draft.actionKind == .calendarEvent ? .calendar : .reminders),
                            onSkip: { onSkip(draft.id) },
                            onRestore: { onRestore(draft.id) },
                            onAdjustTime: { timeDraftID = draft.id }
                        )
                    }
                }
                .padding(.top, isSelecting ? 9 : 24)
                .zuvanoEntrance(followsHeader: true)

                // At accessibility sizes a pinned footer would cover most of the list.
                if typeSize.isAccessibilitySize {
                    footer.padding(.horizontal, -24).padding(.top, 24)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .animation(reduceMotion ? nil : ZuvanoMotion.content, value: deniedPermissionKinds)
            .animation(reduceMotion ? nil : ZuvanoMotion.content, value: isSelecting)
        }
        .safeAreaInset(edge: .bottom) {
            if !typeSize.isAccessibilitySize { footer }
        }
    }

    @ViewBuilder
    private var selectionBar: some View {
        let selected = drafts.filter(ReviewSelection.isIncluded).count
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
        layout {
            Text("\(selected) of \(drafts.count) selected")
                .zuvanoTextStyle(.medium)
                .foregroundStyle(ZuvanoColors.body)
                .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(selected)))
            if !typeSize.isAccessibilitySize { Spacer() }
            if let action = ReviewSelection.bulkAction(for: drafts) {
                Button(action.title) {
                    for id in ReviewSelection.ids(for: action, in: drafts) {
                        action == .selectAll ? onRestore(id) : onSkip(id)
                    }
                }
                .buttonStyle(ZuvanoTextButtonStyle())
            }
        }
        .frame(minHeight: 44)
        .animation(reduceMotion ? ZuvanoMotion.fade : ZuvanoMotion.selection, value: selected)
    }

    // MARK: Footer

    private var footer: some View {
        VStack(spacing: 12) {
            Rectangle().fill(ZuvanoColors.line).frame(height: 1)
                .padding(.bottom, 16)

            if includableCount > 0 {
                Button(action: onCreateAllReady) {
                    Text(ReviewSelection.saveTitle(for: drafts))
                        .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(includableCount)))
                }
                .buttonStyle(ZuvanoPrimaryButtonStyle())
                .accessibilityHint("Adds the selected items to Calendar and Reminders.")
            } else if isSelecting {
                Button("Finish without saving") { showFinishConfirmation = true }
                    .buttonStyle(ZuvanoPrimaryButtonStyle())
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

            if let summary = ReviewSelection.summary(for: drafts) {
                Text(summary)
                    .zuvanoTextStyle(.meta)
                    .foregroundStyle(ZuvanoColors.body)
                    .multilineTextAlignment(.center)
                    .contentTransition(.opacity)
            }
        }
        .animation(reduceMotion ? ZuvanoMotion.fade : ZuvanoMotion.selection, value: includableCount)
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
        .background(ZuvanoColors.paper)
    }

    private var permissionNotice: some View {
        let calendar = deniedPermissionKinds.contains(.calendar)
        let reminders = deniedPermissionKinds.contains(.reminders)
        let names = calendar && reminders ? "Calendar and Reminders" : calendar ? "Calendar" : "Reminders"
        return HStack(alignment: .firstTextBaseline, spacing: 11) {
            Image(systemName: "lock")
                .foregroundStyle(ZuvanoColors.warningInk)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("\(names) access \(calendar && reminders ? "are" : "is") off.")
                    .zuvanoTextStyle(.medium)
                    .foregroundStyle(ZuvanoColors.ink)
                Text("Allow \(names) access for Zuvano in iPhone Settings.")
                    .zuvanoTextStyle(.small)
                    .foregroundStyle(ZuvanoColors.body)
                Button("Open Settings", action: onOpenSettings)
                    .buttonStyle(ZuvanoTextButtonStyle())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .background(ZuvanoColors.sand, in: RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous))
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
        GeometryReader { proxy in
            ScrollView {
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
                            .accessibilityAddTraits(.isHeader)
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
                .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

/// "Original message" card (Figma "Source / Message", `4:153`). Each draft's `sourcePhrase` is
/// tinted by destination (D5); the rest of the message is plain.
struct SourceMessageCard: View {
    let text: String
    let drafts: [ActionDraftSnapshot]
    var lineLimit: Int? = 4

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Original message", systemImage: "text.bubble")
                .zuvanoTextStyle(.caption)
                .foregroundStyle(ZuvanoColors.body)
            Text(highlighted)
                .zuvanoTextStyle(.detail)
                .foregroundStyle(ZuvanoColors.ink)
                .lineLimit(lineLimit)
                .multilineTextAlignment(.leading)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ZuvanoColors.card, in: RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var highlighted: AttributedString {
        var result = AttributedString(text)
        for draft in drafts where !draft.sourcePhrase.isEmpty {
            guard let range = result.range(of: draft.sourcePhrase, options: .caseInsensitive) else { continue }
            result[range].foregroundColor = draft.actionKind == .calendarEvent ? ZuvanoColors.event : ZuvanoColors.link
            result[range].font = ZuvanoTextStyle.medium.font
        }
        return result
    }
}
