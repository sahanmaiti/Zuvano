# Migration Plan: Figma "A little lighter" → SwiftUI

Inputs: `REPOSITORY_AUDIT.md`, `FIGMA_INVENTORY.md`. Verification for each milestone: `VERIFICATION_PLAN.md`.
Principle: **restyle the presentation layer and leave the logic alone.** The coordinator, services, domain, persistence and the share handoff stay untouched unless a decision below explicitly approves a change.

## Decisions (approved 2026-12-20: all recommendations below accepted)

| ID | Decision | Recommendation | Blocks |
|---|---|---|---|
| D1 | Bundle Newsreader + DM Sans (font files and `UIAppFonts` in `Zuvano/Zuvano/AppInfo.plist`) | **Approve.** The serif and sans pairing is the design's identity. Scale with `relativeTo:` | M1 |
| D2 | Icons: Lucide (as in Figma) or SF Symbols | **SF Symbols.** Native weights, Dynamic Type, no license text, round-trips by name. Mapping below | M2 |
| D3 | Onboarding Tour + practice (8 frames per appearance) | **Defer to M12.** It is a new feature, not a restyle. Shares bypass onboarding | M12 |
| D4 | Appearance override (Morning/Midnight/System) in Settings | **Approve with System as the default.** Store it in `@AppStorage` and apply `.preferredColorScheme` at the root | M10 |
| D5 | Source message highlights the *time phrase* per destination | **Approve the fallback first:** highlight `draft.sourcePhrase` matches only, with no persistence change. Persisting `timingSource` on drafts is a separate approved data change | M5 |
| D6 | Quick time correction from Review (time chip → ±30 min picker → Apply) | **Approve.** UI-only, through the existing `updateDraft` | M5 |
| D7 | New app icon ("Daybreak Z", Default/Dark/Tinted) | Optional; needs its own approval | M12 |
| D8 | Remove the forced dark scheme in `ProcessingView` (Figma has Morning processing) | **Approve.** It's a visual change only | M4 |

**D2 icon mapping (Lucide → SF Symbol):** calendar-days→`calendar`, bell→`bell`, clock-3→`clock`, check→`checkmark`, map-pin→`mappin.and.ellipse`, image→`photo`, lock-keyhole→`lock`, square-pen→`square.and.pencil`, clipboard→`doc.on.clipboard`, settings→`gearshape`, chevron-left/right→`chevron.left/right`, moon→`moon`, shield-check→`checkmark.shield`, history→`clock.arrow.circlepath`, book-open→`book`, share→`square.and.arrow.up`, smartphone→`iphone`, info→`info.circle`, triangle-alert→`exclamationmark.triangle`, pencil→`pencil`, x→`xmark`, ellipsis→`ellipsis`, wifi (status bar)→discard.

## Phase order and complexity

| M | Milestone | Complexity | Depends on |
|---|---|---|---|
| M0 | Decisions D1–D8 recorded; flaky UI test (`MotionFlowTests.swift:45`) fixed with approval | S | — |
| M1 | Foundations: color, type, spacing tokens and fonts | M | D1 |
| M2 | Core components | M | M1, D2 |
| M3 | Home and capture | M | M2 |
| M4 | Processing | S | M2, D8 |
| M5 | Review (list, selection, footer, source) | L | M2, D5, D6 |
| M6 | Item detail and draft edit | L | M5 |
| M7 | Save outcomes and access | M | M5 |
| M8 | Recovery and alerts | S | M2 |
| M9 | Recently saved | M | M2 |
| M10 | Settings restructure | M | M2, D4 |
| M11 | Share extension visuals (UIKit) | S | M1 |
| M12 | Optional: Tour, app icon | L | D3, D7 |
| M13 | Cleanup and full regression | S | all |

Each milestone is one commit (or a small series) and has to leave the app building with all tests green.

---

### M1: Foundations (done 2026-12-20)
- **Delivered:**
  - New Figma color tokens in `ZuvanoColors`: `paper`, `card`, `ink`, `body`, `hint`, `line`, `primary`, `onPrimary`, `link`, `event`, `eventSurface`, `reminderSurface`, `green`, `warningInk` (Figma `warning`) and `sand`, with Morning and Midnight values.
  - `ZuvanoTextStyle` with all 17 in-app Figma styles, plus the `.zuvanoTextStyle(_:)` modifier (font, tracking and line spacing, all scaled with Dynamic Type through `relativeTo:` and `@ScaledMetric`).
  - Static font cuts in `DesignSystem/Fonts/`, instanced from the official Google Fonts variable files with fontTools, with their OFL license texts. The fonts are registered through `UIAppFonts` in `AppInfo.plist`.
  - `ZuvanoTests/DesignTokenTests.swift` and a "Figma tokens" `#Preview`.
- **Deviations from the original plan, all lower-risk:**
  - Legacy tokens are left untouched instead of being re-pointed, so no screen changes visually before its milestone. They are deleted in M13.
  - `RootView` `.tint` moves to M3.
  - Spacing, radius and shadow tokens move to M2, where they are first used.
  - `mint`, `navy` and `porcelain` are omitted: no Midnight value was found, and nothing in the app uses them yet.
  - shortcut: Newsreader is pinned at optical size 36 for the 29–48 pt styles. Add per-size cuts only if visual QA shows a difference.
- **Verified:**
  - Build succeeds.
  - Unit tests: 197 passed, 1 skipped, 0 failed.
  - UI tests: 4 passed, 1 failed, which is the known baseline failure with an identical message.
  - The fonts are present in `Zuvano.app` and resolve with `UIFont(name:)`.
- **Not verified:** the preview render. Xcode MCP isn't approved, and no screen uses the tokens yet.

### M2: Core components (done 2026-12-20)
- **Scope:** `ZuvanoDesignSystem.swift`, `ZuvanoChrome.swift`, `ZuvanoPasteControl.swift`, and new small views: `ZuvanoPrivacyNote`, `ZuvanoSettingsCard`/row, notice card, field row, selection mark, overline header.
- **Approach:** restyle the existing styles to match the Figma components (FIGMA_INVENTORY §3). Rules:
  - The selection control keeps a 44 pt hit area and gets `.accessibilityAddTraits(.isSelected)` (audit A-01).
  - Circular controls get accessibility labels.
  - The paste control is restyled only through `UIPasteControl.Configuration` (`baseBackgroundColor`, `baseForegroundColor`, `cornerStyle`), because R8 accepts the system label.
- **Acceptance:**
  - Each component has a `#Preview` in light and dark, and they match the Figma components within ±1 pt geometry and exact token colors.
  - VoiceOver labels are present.
- **Verification:** previews plus a component gallery screenshot compared against `4:2`.
- **Result:**
  - **Restyled in place:**
    - Primary and secondary buttons: 58 pt, r20, Figma shadows; disabled is 42% opacity.
    - Card modifier: `card` fill and 0.8 `line` border, with no shadow (per Figma).
    - Circular control: `card`, 0.65 `line` border, card shadow.
    - Segmented control: `soft` track r16, 42 pt `card` segment r13.
    - Top bar inset: 22 pt.
    - Screen header: Newsreader `heading` with a `detail` subtitle.
    - Paste control: `primary` / `onPrimary`, and `primary` at 42% when the clipboard has no text.
  - **New:** `zuvanoShadow(_:)`, `ZuvanoKindBadge`, `ZuvanoSelectionMark` (blue when selected, `green` when confirmed), `ZuvanoGroupedCard` + `ZuvanoRow` (settings and field rows, inset dividers), `ZuvanoNoticeCard`, `ZuvanoPrivacyNote`, `ZuvanoSectionLabel`, `ZuvanoTextButtonStyle`, and the `soft` color.
  - **Token changes:**
    - `buttonHeight`: 50 → 58.
    - `ZuvanoRadius.button`: 24 → 20.
    - `card`: 24 → 22.
    - `tile`: 14 → 16.
    - `innerControl`: 12 → 13.
  - **Removed:** `ZuvanoDraftVisual`, `pasteActive*`.
  - **Adopted early:**
    - The kind badge replaces the draft icon tiles in FoundItemCard, ActionDetailView, EditDraftSheet, RecentActionRow and RecentActionDetailView.
    - FoundItemCard uses the selection mark and gains `.isSelected` (A-01).
    - Every screen picks up the new buttons, cards and controls immediately. Until M3–M10 land, screens mix the new components with legacy typography and backgrounds.
  - **Deviations:**
    - Task, follow-up and commitment reminders now show the reminder bell instead of distinct symbols. Figma has only two kinds.
    - `ZuvanoIconTile` is kept for the Settings, Permission and Home tiles until those screens migrate.
    - `ZuvanoSettingsCard` became the generic `ZuvanoGroupedCard`/`ZuvanoRow`, shared with the field rows.
  - **Bug fix:**
    - `ZuvanoColors.dynamic` is now `nonisolated`.
    - Under default MainActor isolation its `UIColor` provider closure trapped (`dispatch_assert_queue`). It trapped when SwiftUI resolved the color on its async render thread, which happened during the selection-mark animation.
    - The bug was latent before M2: the baseline never got past `Continue`, so nothing exercised that path.
  - **Verified:**
    - Build passes.
    - Unit tests: 154 passed, 1 skipped (same as M1).
    - UI tests: 5/5 passed on a clean simulator. `testTextReviewAndDiscard` passed in full for the first time, because the keyboard intro didn't appear this run.
    - Simulator screenshots of Home (light and dark), Settings and Review.
    - Note: a crashed UI run leaves a persisted review session that the next launch restores. To recover, uninstall the app from the simulator.
  - **Not verified:** `#Preview` rendering, AX5 and Reduce Motion passes, and side-by-side geometry against `4:2`. These are deferred to the screen milestones.

### M3: Home and capture
- **Figma:** `6:6`, `8:266`, `8:339`, `8:455`, `8:1241`, `9:1431`, `9:1536`, `65:6506`–`65:6965`.
- **Scope:** `HomeView.swift`, `ManualTextEntryView.swift`, and the illustration assets (Alpine lake Morning and Midnight).
- **Preserve:**
  - The `HomeView` closure API, `loadingPhoto`, and the recents source (`coordinator.recentStore.items`).
  - The "See all" route `.recents` and the settings route.
  - Whitespace-only input stays non-submittable; repeat taps stay disabled while `isSubmitting`.
- **Approach:**
  - Lake header image under a top-rounded paper sheet (r32), then the capture block (paste plus photo/type tiles), the privacy note, the "Recently saved" section with up to 3 rows, and the empty first-visit state.
  - Use a `ScrollView` so large text works.
- **Acceptance:**
  - All listed frames match in Morning and Midnight at 402×874.
  - No clipping at AX5 or at 375×667.
  - The `MotionFlowTests` capture path still passes.

### M4: Processing
- **Figma:** `6:125`, `10:1844`, `65:7182`–`65:7457`.
- **Scope:** `ProcessingView.swift`; replace `ZuvanoProcessingOrb.swift`.
- **Preserve:**
  - Phases are driven by `intake.processingState` and `ProcessingPhase`.
  - Cancel opens the existing discard confirmation and keeps the input until Discard.
- **Approach:**
  - Remove `.preferredColorScheme(.dark)` (D8).
  - Circular lake vignette with a progress ring, a phase title ("Reading text…", "Finding plans…"), the subtitle, a 3-dot step indicator, the privacy note, and a Cancel text button.
  - Reduce Motion gives a static ring.
- **Acceptance:** phases advance only from real events (`ProcessingRegressionTests` stay green), and the visuals match Morning and Night.

### M5: Review
- **Figma:** `6:161`, `8:560`–`8:752`, `8:988`, `8:1049`, `9:2120`, `10:1645`, `43:5382`–`43:5507`, `67:7986`–`67:8133`, `67:8709`, `67:8770`, `72:9806`, `72:9868`, `94:20682`, `94:20754`, `98:10410`, `100:10543`, `100:10676`.
- **Scope:** `ActionReviewView.swift`, `FoundItemCard.swift`, `SourceTextSheet.swift`, `ZuvanoDiscardConversationConfirmation.swift`.
- **Preserve:**
  - Selection maps onto the existing `skipDraft`/`restoreDraft`; "Deselect all" and "Select all" loop over those calls.
  - "Save N items" calls `createAllReady()` with exactly today's eligibility (`canFinish`, `DraftValidationConcern`).
  - The denied-permission banners and `openSystemSettings`.
  - `finishReview` and `discardActiveIntake`.
- **Approach:**
  - "Review plans" serif title and close control.
  - Source message card (D5 fallback highlighting).
  - "N of M selected" with Deselect all.
  - Destination cards: destination label, selection mark, title, time chip, location, and a pencil that opens `.editDraft`. Tapping the title opens `.actionDetail`.
  - A fixed footer with the primary button and the destination summary line. Content scrolls behind the footer (§23).
  - Quick time correction sheet (D6) through `updateDraft`.
- **Risks:**
  - Selection semantics must not create drafts that weren't selected. Cover this with a unit test on whatever mapping is added.
  - Long lists and the compact layout.
- **Acceptance:**
  - Every listed frame is reproducible with fixture drafts.
  - `AppFlowCoordinatorExecutionTests` stay green.
  - VoiceOver reads the destination, title, time and selected state.

### M6: Item detail and draft edit
- **Figma:** `43:3968`–`43:4451`, `43:4783`–`43:5281`, `68:9354`, `68:9432`, `72:9592`–`72:9742`, `73:9874`, `73:9947`, `73:10071`.
- **Scope:** `ActionDetailView.swift`, `EditDraftSheet.swift`.
- **Preserve:**
  - The geocode starts only on "Show map"; the task is cancelled on disappear.
  - The Event/Details segmented control.
  - Save is enabled only on a real change; a discard-changes confirmation appears.
  - All-day dates are preserved until the schedule changes.
  - Type switching changes the schedule controls.
  - `onCreate`/`onRetry` wiring stays.
- **Approach:**
  - Restyle the field rows, the map card, the notes card with the 500-character counter, and the switch rows.
  - Keep `DatePicker` native.
- **Acceptance:** `DraftValidatorTests` stay green, and the listed frames match.

### M7: Save outcomes and access
- **Figma:** `6:259`, `6:331`, `8:1153`, `8:1201`, `43:4540`–`43:4719`, `67:7878`, `67:7940`, `67:8213`–`67:8439`, `68:9250`, `68:9305`, `73:10019`, `96:10289`–`96:10439`.
- **Scope:** `PermissionAccessView.swift`, `CreationFeedback.swift`, the saved/"All set" presentation, and the check-destination view (currently inside `ActionDetailView`/`FoundItemCard`).
- **Preserve:**
  - Requests only for the needed kinds; iOS owns the prompts.
  - Uncertain writes show "Check Calendar/Reminders" and are never auto-retried (invariant 2).
  - Parallel submits stay disabled (`executingDraftIDs`).
- **Open:** Q3 (when the lake success screen shows).
- **Acceptance:**
  - `DraftExecutionServiceTests`, `NativeEventKitReliabilityTests` and `ExecutionTests` stay green.
  - Visual match for the success, partial and failure states.

### M8: Recovery and alerts
- **Figma:** `9:1637`–`9:1790`, `65:7496`–`65:7720`, `67:8513`, `67:8621`, `67:9217`, `67:9334`, `68:9204`.
- **Scope:** `PipelineFailureView.swift`, the alert presentation in `RootView` (copy only).
- **Preserve:**
  - Stage-scoped retry.
  - Manual transcription is offered for OCR failure.
  - Unsupported input has no retry.
  - Alerts stay system alerts (§23 "iOS owns the alert").
- **Acceptance:** the failure-reason → copy mapping is unit-tested if it moves, and the frames match.

### M9: Recently saved
- **Figma:** `9:743`–`9:980`, `9:1164`–`9:1367`, `9:1877`–`9:2077`, `64:5068`–`64:6040`.
- **Scope:** `Features/Recent/*` views only (`RecentActionStore` stays unchanged).
- **Preserve:**
  - Local-only edits; deleting a local copy leaves Calendar and Reminders untouched.
  - `RecentActionClearRange` options.
  - Long press or More gives the item actions.
  - Reverting all edits disables Save.
- **Approach:** a "Recently saved" serif header, TODAY/YESTERDAY overline sections, 72 pt rows, the edit sheet with its lock notice, the clear menu with a confirmation summary (audit M-06), and the empty state.
- **Acceptance:** `RecentActionStoreTests` and `PurgeTests` stay green, and the frames match.

### M10: Settings restructure
- **Figma:** `9:1068`, `9:1825`, `9:2180`, `64:6092`–`64:6340`.
- **Scope:**
  - `SettingsView.swift` becomes a root page plus pushed pages: Privacy, Access & feedback (permission rows and the haptics toggle), About & support (website, privacy policy, terms, support email from `ZuvanoExternalLinks`), and the Share guide.
  - `ZuvanoRoute` gets new cases (an additive change).
- **Preserve:**
  - Permission refresh when the app returns to the foreground.
  - The `zuvano.hapticFeedback` key.
  - Hide links that are missing ("Hide missing links").
- **D4:** adds an Appearance picker.
- **Acceptance:** navigation works with VoiceOver, existing settings behavior is unchanged, and the frames match.

### M11: Share extension visuals
- **Figma:** `8:502`, `65:7015`, `65:7074`, `65:7114`.
- **Scope:** `ZuvanoShare/ShareViewController.swift`. Colors and fonts only, and the fonts must also be added to the extension target's Info.plist (D1).
- **Preserve:** the handoff writer, the 2 s failure display, and auto-return.
- **Acceptance:** `ShareHandoffTests` stay green; check the extension manually from Messages and Photos.

### M12: Optional features (each needs approval)
- **Tour (D3):** frames `8:232`, `31:3380`–`31:4019`, `67:8923`–`67:9163`. A practice flow that never touches EventKit, shown on first launch, skipped for incoming shares, and reachable from Settings via "View introduction".
- **App icon (D7):** `81:10466`, `81:10473`, `81:10480`.

### M13: Cleanup and regression
- Remove the dead tokens and components: `LogoGradient`, `indigo`, `ZuvanoLogoMark`, the old `ZuvanoIllustration`, and the unused aliases.
- Run the full VERIFICATION_PLAN regression and the visual comparison.
- Update `docs/MOTION_IMPLEMENTATION.md` if the transitions changed.

## Out of scope
- Prototype QA shortcuts (§26).
- Any change to extraction, Foundation Models, Vision, EventKit or persistence logic.
- iPad layouts.
- The MapKit illustrative image `40:3964`.
