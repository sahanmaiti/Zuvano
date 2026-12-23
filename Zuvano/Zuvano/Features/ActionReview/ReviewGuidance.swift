import Foundation

/// What the Review screen asks of the user right now: title, subtitle, an optional notice and the
/// footer actions. Pure, so every state can be unit tested (Figma `9:2120`, `43:5382`, `43:5438`,
/// `67:7986`, `67:8060`, `67:8133`, `72:9806`, `72:9868`).
nonisolated struct ReviewGuidance: Equatable {
    /// A confirmation shown before an action that drops a draft for good.
    struct Prompt: Equatable {
        let title: String
        let message: String
        let confirm: String
    }

    enum Action: Equatable {
        /// `createAllReady`.
        case save(String)
        /// Confirm, then discard the conversation.
        case finishWithoutSaving
        case done(enabled: Bool)
        /// Disabled while drafts are being written.
        case saving
        case openSettings
        /// `resumeDrafts` for drafts already confirmed but not written (e.g. after access was off).
        case resume(String, ids: [UUID])
        /// `retryExecution` for failed writes that are safe to retry.
        case retry(ids: [UUID])
        /// Opens the editor for one draft.
        case edit(String, id: UUID)
        /// Opens the quick time sheet for one draft.
        case adjustTime(String, id: UUID)
        /// `skipDrafts` for drafts that were never written.
        case skip(String, ids: [UUID])
        /// Confirm, then `dismissFailedDraft`.
        case dismissFailures(String, ids: [UUID], prompt: Prompt)

        /// The primary save reads as the main action; a link beside it sits above it (Figma `43:5382`).
        var isSave: Bool { if case .save = self { true } else { false } }
    }

    var title = "Review plans"
    var subtitle: String?
    var notice: String?
    var footnote: String?
    var primary: Action
    var secondary: Action?

    /// Every kept item is in Calendar or Reminders: the review ends on "All set" (Q3: shown for each such review).
    static func savedPlans(in drafts: [ActionDraftSnapshot], dismissedFailureIDs: Set<UUID> = []) -> [ActionDraftSnapshot]? {
        let saved = drafts.filter { $0.confirmationState == .confirmed && $0.executionState == .executed && $0.nativeIdentifier != nil }
        let skipped = { (d: ActionDraftSnapshot) in d.confirmationState == .rejected || dismissedFailureIDs.contains(d.id) }
        guard !saved.isEmpty, drafts.allSatisfy({ saved.contains($0) || skipped($0) }) else { return nil }
        return saved
    }

    static func make(
        drafts: [ActionDraftSnapshot],
        deniedKinds: Set<PermissionKind>,
        dismissedFailureIDs: Set<UUID>,
        savingIDs: Set<UUID> = [],
        canFinish: Bool
    ) -> ReviewGuidance {
        let included = drafts.filter(ReviewSelection.isIncluded)
        let needsFix = drafts.filter { $0.confirmationState == .pending && !DraftValidator.canCreate($0) }
        let saveAction = Action.save(ReviewSelection.saveTitle(for: drafts))

        let saving = drafts.filter { savingIDs.contains($0.id) || ($0.confirmationState == .confirmed && $0.executionState == .executing) }
        if !saving.isEmpty {
            // Figma `67:8213`; with an incomplete item left behind, `72:9806` says what is saving first.
            let subtitle = needsFix.isEmpty
                ? "You can check the results here."
                : "Saving the \(saving.count == 1 ? noun(saving[0]) : "other items") first."
            return ReviewGuidance(title: "Saving items…", subtitle: subtitle, primary: .saving)
        }

        if ReviewSelection.isSelecting(drafts) {
            return selecting(drafts: drafts, included: included, needsFix: needsFix, saveAction: saveAction)
        }

        let confirmed = drafts.filter { $0.confirmationState == .confirmed }
        let saved = confirmed.filter { $0.executionState == .executed }
        let savedLine = savedSentence(saved)

        let failed = confirmed.filter {
            $0.executionState == .failed
                && !dismissedFailureIDs.contains($0.id)
                && !DraftExecutionEligibility.requiresCheckingDestination($0)
        }
        if !failed.isEmpty {
            let retryable = failed.filter(DraftExecutionEligibility.canRetry).map(\.id)
            let one = failed.count == 1 ? failed[0] : nil
            let target = one.map { "the \(noun($0))" } ?? "these items"
            let dismiss = Action.dismissFailures(
                one.map { "Skip \(noun($0))" } ?? "Skip these items",
                ids: failed.map(\.id),
                prompt: Prompt(
                    title: one.map { "Skip this \(noun($0))?" } ?? "Skip these items?",
                    message: [savedLine.map(staysLine), one.map { "“\($0.title)” won’t be added." } ?? "They won’t be added."]
                        .compactMap { $0 }.joined(separator: " "),
                    confirm: one.map { "Skip \(noun($0))" } ?? "Skip items"
                )
            )
            let remaining = drafts.filter { !DraftExecutionEligibility.isTerminal($0, failureDismissed: dismissedFailureIDs.contains($0.id)) }
            // Nothing saved yet (Figma `67:8439`): say plainly that nothing was added.
            let nothingAdded = failed.count == 2 ? "Neither item was added."
                : one.map { "The \(noun($0)) wasn’t added." } ?? "\(failed.count) items weren’t added."
            return ReviewGuidance(
                title: saved.isEmpty ? "Couldn’t save" : one != nil && remaining.count == 1 ? "One item left" : "Review plans",
                subtitle: saved.isEmpty ? nothingAdded : [savedLine, "Try \(target) again."].compactMap { $0 }.joined(separator: " "),
                notice: one.map { "Couldn’t save to \(destination($0))." } ?? "\(failed.count) items couldn’t be saved.",
                primary: retryable.isEmpty ? dismiss : .retry(ids: retryable),
                secondary: retryable.isEmpty ? nil : dismiss
            )
        }

        let waiting = confirmed.filter { $0.executionState == .notStarted && $0.nativeIdentifier == nil }
        if !waiting.isEmpty {
            let blocked = waiting.contains { deniedKinds.contains(permissionKind($0)) }
            guard blocked else {
                return ReviewGuidance(subtitle: savedLine, primary: .resume("Finish saving", ids: waiting.map(\.id)))
            }
            let rest = waiting.count == 1 ? "Only the \(noun(waiting[0])) still needs" : "\(waiting.count) items still need"
            return ReviewGuidance(
                subtitle: savedLine ?? "Your items are still here.",
                footnote: saved.isEmpty ? "Your drafts will be here when you return." : "\(rest) to be saved.",
                primary: .openSettings,
                secondary: .resume("Try again", ids: waiting.map(\.id))
            )
        }

        if let fix = needsFix.first {
            return ReviewGuidance(
                subtitle: savedLine,
                notice: fixNotice(fix),
                primary: .edit("Fix \(noun(fix))", id: fix.id),
                secondary: .skip("Skip \(noun(fix))", ids: [fix.id])
            )
        }

        if !included.isEmpty {
            // One item saved, the rest still waiting for a decision (Figma `67:8322`).
            guard saved.count == 1 else { return ReviewGuidance(subtitle: savedLine, primary: saveAction) }
            let rest = included.count == 1 ? "Your \(noun(included[0])) is" : "Your other items are"
            return ReviewGuidance(
                title: "\(noun(saved[0]).capitalized) added",
                subtitle: "\(rest) still ready to review.",
                primary: saveAction,
                secondary: .skip(included.count == 1 ? "Skip \(noun(included[0]))" : "Skip the rest", ids: included.map(\.id))
            )
        }

        return ReviewGuidance(subtitle: savedLine, primary: .done(enabled: canFinish))
    }

    // MARK: Before anything is saved

    private static func selecting(
        drafts: [ActionDraftSnapshot],
        included: [ActionDraftSnapshot],
        needsFix: [ActionDraftSnapshot],
        saveAction: Action
    ) -> ReviewGuidance {
        if drafts.count == 1, let only = drafts.first {
            if needsFix.contains(only) {
                let concern = DraftValidator.validationConcern(for: only)
                let subtitle = switch concern {
                case .needsTitle: "This \(noun(only)) needs a title."
                case .invalidEndTime: "The end time is earlier than the start."
                default: "This \(noun(only)) needs a start time."
                }
                return ReviewGuidance(
                    title: concern == .needsTitle ? "Add a title" : "Check the time",
                    subtitle: subtitle,
                    primary: .edit(concern == .needsTitle ? "Add title" : concern == .invalidEndTime ? "Fix time" : "Set time", id: only.id),
                    secondary: .skip("Skip \(noun(only))", ids: [only.id])
                )
            }
            if included.contains(only), DraftValidator.validationConcern(for: only) == .ambiguousReady,
               let start = only.when?.startDate, only.when?.allDay != true {
                let phrase = only.sourcePhrase.trimmingCharacters(in: .whitespacesAndNewlines)
                return ReviewGuidance(
                    title: "Check the time",
                    subtitle: phrase.isEmpty ? "The message doesn’t give an exact time." : "The message says “\(phrase).”",
                    notice: "\(start.formatted(date: .omitted, time: .shortened)) is an estimate. Edit the time if you know when it starts.",
                    primary: saveAction,
                    secondary: ReviewSelection.canAdjustTime(only) ? .adjustTime("Edit time", id: only.id) : .edit("Edit time", id: only.id)
                )
            }
        }

        if let fix = needsFix.first {
            let others = included.count == 1 ? "the \(noun(included[0]))" : "the others"
            return ReviewGuidance(
                subtitle: needsFix.count == 1 ? "One item still needs your attention." : "\(needsFix.count) items still need your attention.",
                notice: "Open the \(noun(fix)) to finish the missing details." + (included.isEmpty ? "" : " You can add \(others) now."),
                primary: included.isEmpty ? .edit("Review \(noun(fix))", id: fix.id) : saveAction,
                secondary: included.isEmpty ? .skip("Skip \(noun(fix))", ids: [fix.id]) : .edit("Review \(noun(fix))", id: fix.id)
            )
        }

        return ReviewGuidance(primary: included.isEmpty ? .finishWithoutSaving : saveAction)
    }

    // MARK: Copy

    private static func noun(_ draft: ActionDraftSnapshot) -> String {
        draft.actionKind == .calendarEvent ? "event" : "reminder"
    }

    private static func destination(_ draft: ActionDraftSnapshot) -> String {
        draft.actionKind == .calendarEvent ? "Calendar" : "Reminders"
    }

    private static func permissionKind(_ draft: ActionDraftSnapshot) -> PermissionKind {
        draft.actionKind == .calendarEvent ? .calendar : .reminders
    }

    /// "Your event is in Calendar." for one saved item, "2 items were saved." for more.
    private static func savedSentence(_ saved: [ActionDraftSnapshot]) -> String? {
        switch saved.count {
        case 0: nil
        case 1: "Your \(noun(saved[0])) is in \(destination(saved[0]))."
        default: "\(saved.count) items were saved."
        }
    }

    private static func staysLine(_ savedLine: String) -> String {
        savedLine.hasSuffix("were saved.") ? "Saved items stay where they are." : savedLine
    }

    private static func fixNotice(_ draft: ActionDraftSnapshot) -> String {
        switch DraftValidator.validationConcern(for: draft) {
        case .invalidEndTime: "The end time is earlier than the start. Set a later time to add the \(noun(draft))."
        case .needsTitle: "This \(noun(draft)) needs a title before it can be added."
        default: "This \(noun(draft)) needs a start time before it can be added."
        }
    }
}
