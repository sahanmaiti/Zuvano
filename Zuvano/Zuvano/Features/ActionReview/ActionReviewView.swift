import SwiftUI

/// Review plans (Figma `6:161`; selection `8:560`/`8:656`/`8:752`; long list `67:8770`; outcomes `43:5507`).
struct ActionReviewView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    let intake: IntakeSnapshot
    let drafts: [ActionDraftSnapshot]
    let deniedPermissionKinds: Set<PermissionKind>
    let canFinish: Bool
    let dismissedFailureIDs: Set<UUID>
    let onSkip: (UUID) -> Void
    let onRestore: (UUID) -> Void
    let onUpdateDraft: (ActionDraftSnapshot) -> Void
    let onCreateAllReady: () -> Void
    let onResume: (UUID) -> Void
    let onRetry: (UUID) -> Void
    let onDismissFailure: (UUID) -> Void
    let onOpenSettings: () -> Void
    let onDone: () -> Void
    let onDiscard: () -> Void

    @State private var showDiscardConfirmation = false
    @State private var showFinishConfirmation = false
    @State private var timeDraftID: UUID?
    @State private var skipPrompt: (prompt: ReviewGuidance.Prompt, ids: [UUID])?

    private var includableCount: Int {
        drafts.filter { DraftValidator.canCreate($0) }.count
    }

    private var guidance: ReviewGuidance {
        ReviewGuidance.make(drafts: drafts, deniedKinds: deniedPermissionKinds, dismissedFailureIDs: dismissedFailureIDs, canFinish: canFinish)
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
            } else if canFinish, let saved = ReviewGuidance.savedPlans(in: drafts) {
                SavedPlansView(saved: saved, onDone: onDone)
                    .transition(.opacity)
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
        .discardConversationConfirmation(
            isPresented: Binding(get: { skipPrompt != nil }, set: { if !$0 { skipPrompt = nil } }),
            title: skipPrompt?.prompt.title ?? "",
            message: skipPrompt?.prompt.message,
            confirmTitle: skipPrompt?.prompt.confirm ?? "",
            cancelTitle: "Go back",
            onDiscard: { skipPrompt?.ids.forEach(onDismissFailure) }
        )
    }

    // MARK: Review content

    private var reviewContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Text(guidance.title)
                        .zuvanoTextStyle(.heading)
                        .foregroundStyle(ZuvanoColors.ink)
                        .accessibilityAddTraits(.isHeader)
                        .contentTransition(.opacity)
                    Spacer(minLength: 12)
                    ZuvanoCircularButton(systemImage: "xmark", action: handleClose)
                        .accessibilityLabel("Close")
                }

                if let subtitle = guidance.subtitle {
                    Text(subtitle)
                        .zuvanoTextStyle(.detail)
                        .foregroundStyle(ZuvanoColors.body)
                        .padding(.top, 6)
                        .transition(ZuvanoMotion.reveal(reduced: reduceMotion))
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

                // One item has nothing to choose between (Figma `9:2120`, `43:5382`).
                if isSelecting && drafts.count > 1 {
                    selectionBar.padding(.top, 6)
                }

                VStack(spacing: 14) {
                    ForEach(drafts) { draft in
                        FoundItemCard(
                            draft: draft,
                            style: cardStyle,
                            accessDenied: deniedPermissionKinds.contains(draft.actionKind == .calendarEvent ? .calendar : .reminders),
                            batchSaving: drafts.contains { $0.executionState == .executing },
                            onSkip: { onSkip(draft.id) },
                            onRestore: { onRestore(draft.id) },
                            onAdjustTime: { timeDraftID = draft.id }
                        )
                    }
                }
                .padding(.top, isSelecting && drafts.count > 1 ? 9 : 24)
                .zuvanoEntrance(followsHeader: true)

                if let notice = guidance.notice {
                    attentionNotice(notice)
                        .padding(.top, 16)
                        .transition(ZuvanoMotion.reveal(reduced: reduceMotion))
                }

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
            .animation(reduceMotion ? nil : ZuvanoMotion.content, value: guidance)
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

            let guidance = guidance
            if let secondary = guidance.secondary, guidance.primary.isSave {
                actionButton(secondary, primary: false)
            }
            actionButton(guidance.primary, primary: true)
            if let secondary = guidance.secondary, !guidance.primary.isSave {
                actionButton(secondary, primary: false)
            }

            if let summary = guidance.footnote ?? (isSelecting || guidance.primary.isSave ? ReviewSelection.summary(for: drafts) : nil) {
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
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .background(ZuvanoColors.sand, in: RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// Sand notice explaining the one thing that still needs the user (Figma `43:5382`, `72:9868`).
    private func attentionNotice(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 11) {
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(ZuvanoColors.warningInk)
                .accessibilityHidden(true)
            Text(text)
                .zuvanoTextStyle(.detail)
                .foregroundStyle(ZuvanoColors.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .background(ZuvanoColors.sand, in: RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Needs attention. \(text)")
    }

    @ViewBuilder
    private func actionButton(_ action: ReviewGuidance.Action, primary: Bool) -> some View {
        let style = ZuvanoPrimaryButtonStyle()
        switch action {
        case .save(let title):
            Button(action: onCreateAllReady) {
                Text(title).contentTransition(reduceMotion ? .opacity : .numericText(value: Double(includableCount)))
            }
            .buttonStyle(style)
            .accessibilityHint("Adds the selected items to Calendar and Reminders.")
        case .finishWithoutSaving:
            button("Finish without saving", primary: primary) { showFinishConfirmation = true }
        case .done(let enabled):
            Button("Done", action: onDone)
                .buttonStyle(ZuvanoPrimaryButtonStyle(isEnabled: enabled))
                .disabled(!enabled)
                .accessibilityHint(enabled ? "Returns home and removes this conversation." : "Finish adding or resolving items first.")
        case .saving:
            Button("Saving…") {}
                .buttonStyle(ZuvanoPrimaryButtonStyle(isEnabled: false))
                .disabled(true)
        case .openSettings:
            button("Open Settings", primary: primary, action: onOpenSettings)
                .accessibilityHint("Opens Zuvano in the Settings app.")
        case .resume(let title, let ids):
            button(title, primary: primary) { ids.forEach(onResume) }
        case .retry(let ids):
            button("Try again", primary: primary) { ids.forEach(onRetry) }
        case .edit(let title, let id):
            if primary {
                NavigationLink(title, value: ZuvanoRoute.editDraft(id)).buttonStyle(style)
            } else {
                NavigationLink(title, value: ZuvanoRoute.editDraft(id)).buttonStyle(ZuvanoTextButtonStyle()).frame(minHeight: 44)
            }
        case .adjustTime(let title, let id):
            button(title, primary: primary) { timeDraftID = id }
        case .skip(let title, let ids):
            button(title, primary: primary) { ids.forEach(onSkip) }
        case .dismissFailures(let title, let ids, let prompt):
            button(title, primary: primary) { skipPrompt = (prompt, ids) }
        }
    }

    @ViewBuilder
    private func button(_ title: String, primary: Bool, action: @escaping () -> Void) -> some View {
        if primary {
            Button(title, action: action).buttonStyle(ZuvanoPrimaryButtonStyle())
        } else {
            Button(title, action: action).buttonStyle(ZuvanoTextButtonStyle()).frame(minHeight: 44)
        }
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
