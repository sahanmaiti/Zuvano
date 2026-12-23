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

### M3: Home and capture (done 2026-12-21)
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
- **Result:**
  - **Home:**
    - Lake header (`AlpineLake` asset with Morning and Midnight appearances, from `1:2`/`1:3` raw images converted to JPEG).
    - r32 paper sheet; paste, Photo and Type text actions; privacy note; divider.
    - "Recently saved" with "See all" and up to 3 rows with inset dividers.
    - First-visit empty state using the `PaperBoat` vector (`4:74`, parent background stripped). The same asset serves Midnight.
    - The closure API, `loadingPhoto` and the routes are unchanged.
  - **Enter text:**
    - X close (labelled "Close"), heading, 188 pt field with a focused `link` border and "Message" tag, "Find plans" and the privacy note.
    - The discard confirmation, whitespace guard and in-flight disable are unchanged.
  - **Recent row:** title `button`, date `small`, `hint` chevron, 72 pt. This also applies to the Recents list.
  - **Shared:** `ZuvanoCircularIcon` (label for the Settings `NavigationLink`); the privacy-note lock scales with Dynamic Type.
  - **Tests:** the UI-test queries follow the new labels ("Type text", "Find plans"). This also removes the old ambiguous-`Continue` failure.
  - **Deviations:**
    - "Try an example" is omitted. It starts the Tour, which is deferred to M12 (D3).
    - The Paste control shows the system "Paste" label (R8).
    - The Enter text Cancel button is gone; the X does the same thing.
    - Recent rows no longer show the relative "Just now" time; VoiceOver still reads it.
    - Home no longer shows the "share from another app" footer. The first-visit copy covers it.
    - Dates keep the existing `ZuvanoDateFormatting` format.
  - **Verified:**
    - Full suite: 160 tests, 159 passed, 1 skipped, 0 failed.
    - Screenshots:
      - Home with recents (light).
      - Home empty: light, dark and AX5.
      - Home on iPhone SE (375×667), with no clipping.
      - Enter text, compared against `6:6`, `8:266`, `10:2142` and `8:339`.
  - **Follow-up verification (2026-12-21):**
    - Midnight Enter text matches `10:2215` (the keyboard is native).
    - **Reduce Motion:** checked on the simulator with recordings, comparing the setting on and off. With it on, Home fades in with no slide. The code paths were also checked: the entrance offset, the recents reveal, the recents list animation and the selection-mark animation all respect Reduce Motion; the focus border and photo spinner only cross-fade.
    - **Bug found and fixed:** during a screen fade, SwiftUI fades each layer on its own, so the lake under the sheet showed through the translucent sheet as a band. The lake is now masked to the area above the sheet and its rounded corners (`SheetCornerNotches`), so the layers no longer overlap. The fix was confirmed by recording, and the corners were checked in light and dark. `.compositingGroup()` was avoided because it would wrap `UIPasteControl`, whose paste permission depends on being plainly visible.
    - **`8:1241` / `9:1431` / `9:1536` are not just recents variants:** after a save, Home replaces the privacy note with a green status line ("Event and reminder saved", "Event saved to Calendar", "Reminder saved to Reminders"). The app currently reports saves only on the review screen, through an announcement and a haptic (`CreationFeedback`). Moved to **M7** (needs the coordinator to give Home the last save outcome; tied to Q3).
    - **`8:455` "Use this photo?" is a new flow step:** a preview of the chosen screenshot with "Find plans" and "Choose another photo". Today, picking a photo goes straight to processing (`RootView.handlePhotoSelection`). This is a behavior change; approved 2026-12-21 as its own milestone, **M3b** (Q8).

### M3b: Photo preview (done 2026-12-21)
- **Figma:** `8:455` (Night: `10:2330`).
- **Scope:** a "Use this photo?" step between choosing a photo and processing it. The heading reads "Check that the message is easy to read." The step shows a preview of the chosen image, then "Find plans", "Choose another photo" and the privacy note. The X closes it without processing.
- **Preserve:**
  - Nothing is processed until "Find plans" is tapped.
  - The existing photo loading, error handling and share-extension path stay unchanged; shares stay direct.
- **Acceptance:** matches `8:455` and `10:2330`; the image has an accessibility label; a UI test covers choose → preview → cancel.
- **Result:**
  - `PhotoPreviewView` replaces Home in place (in `RootView`'s `.home` case), not as a cover. The first build used `fullScreenCover`, and when the cover opened while the photo picker was still closing, it got a zero top safe area: the X sat under the status bar. With the in-place swap, the picker is the only modal.
  - "Choose another photo" opens the picker over the preview. Cancelling keeps the current photo. While a new pick loads, "Find plans" shows a spinner and is disabled, so the old photo can't be sent by mistake.
  - A photo that finishes loading after the flow has left Home (for example, a share handoff) is dropped. Any flow change clears the preview.
  - Shares and the coordinator are unchanged; `startIntake(from: .pickedImage)` is now called only from "Find plans".
  - Test `testPickedPhotoNeedsConfirmation`: pick → preview → Choose another → pick → preview → Close → Home, and no processing starts.
  - Verified: full suite 161 tests, 160 passed, 1 skipped. The new test passed in light, in dark (3 runs) and at AX5 (the preview scrolls). Light and dark frames match `8:455` and `10:2330`. The Figma card is a mock chat; real images are shown at their own aspect ratio (fit, top-aligned).
  - Not verified: VoiceOver walk-through on the preview; Reduce Motion (the swap uses the existing fade).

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
- **Result (done 2026-12-21):**
  - **Two Figma variants:** `6:125`/`10:1844` show a subtitle with 3 pulsing dots, while the state frames `65:7182`–`65:7353` show a 3-step checklist. Built the checklist, because it shows which real pipeline event has happened and keeps a VoiceOver label per step ("… Done / In progress / Pending"). There is no Night checklist frame; Night comes from the tokens and the dark lake image (`10:1844` was used for the colors).
  - **Copy:** titles are "Reading…", "Finding plans…" and "Almost ready…". Steps are "Read the screenshot" or "Read your message", "Find dates and tasks" and "Prepare suggestions". Phase announcements use the same words. The old per-step detail line was removed.
  - **Visuals:**
    - `ProcessingPorthole` (replaces `ZuvanoProcessingOrb.swift`): the `AlpineLake` asset is cropped as in Figma, and the arc covers 62% of the ring in `link` and makes one turn per second while work runs.
    - The lake fades and scales in once (0.96 → 1). With Reduce Motion it only fades.
    - With Reduce Motion, or when idle or in the background, the ring and the step spinner stop. Driven by `TimelineView`, so no repeat-forever animation can leak into layout.
    - At AX sizes the ring shrinks to 180 and the page scrolls; Cancel stays pinned at the bottom.
  - **D8:** the forced dark scheme had already been removed; only a `#Preview` used it.
  - **Unchanged:** the phase mapping, the `ProcessingRegressionTests`, and Cancel → the existing discard confirmation.
  - **Moved to later milestones:**
    - `65:7412` "Stop processing?" bottom sheet → **M5**, which owns `ZuvanoDiscardConversationConfirmation.swift`; the dialog is shared with Review.
    - `65:7457` "Processing stopped" (Try again / Discard after an interrupted run) → **M8** recovery.
  - **Verified:**
    - Full suite: 161 tests, 160 passed, 1 skipped.
    - Each phase was rendered with a temporary hosted-window test (not committed) in light, dark and AX5, and compared with `65:7182`, `65:7296` and `65:7353`.
    - The real flow was recorded in dark mode; processing lasts under 200 ms in UI tests.
  - **Not verified:** Reduce Motion at runtime (checked in code only), and VoiceOver announcements on a device.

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
- **Result (done 2026-12-21):**
  - **Review screen:**
    - "Review plans" title with an X. The X keeps today's rule: finish when `canFinish`, otherwise confirm discard.
    - The original-message card tints each draft's `sourcePhrase` by destination (D5) and opens the Original message screen.
    - "N of M selected" with Select all / Deselect all.
    - Footer pinned over the scrolling list, with a summary line. At accessibility sizes it scrolls with the content instead.
  - **Cards (`FoundItemCard`):**
    - Detailed destination cards (`6:161`) are used while selecting with up to two drafts.
    - Compact rows are used for longer lists (`67:8770`) and once saving starts (`43:5507`).
    - Missing start time → a sand "Choose a start time" chip that opens `.editDraft`. An approximate time reads "About 5:00 PM". Denied access → "Calendar access needed".
  - **Selection:** the rules live in `ReviewSelection`, a pure type with 8 unit tests.
    - Select all restores only rejected drafts; Deselect all skips only included drafts. Incomplete or confirmed drafts are never touched.
    - "Included" equals `DraftValidator.canCreate`, so Save creates exactly what `createAllReady()` already creates.
  - **Footer labels:**
    - One included item: "Add to Calendar" or "Add to Reminders". Several: "Save N items".
    - Nothing included and nothing saved: "Finish without saving" → confirmation → `discardActiveIntake`. This is the same outcome as Close → Discard.
    - After a save: "Done", enabled when `canFinish` (unchanged).
  - **Quick time sheet (D6, `QuickTimeSheet`):** offers the start ±30 minutes, keeps an event's length, clears the approximate flag, and saves through `updateDraft`. Only for pending drafts with a timed start; all-day and missing times go to the editor.
  - **Discard confirmation:** now a content-sized bottom sheet with a red confirm button, using the native `.sheet`. Review uses "Discard these plans?" / "Discard plans" / "Keep reviewing". Processing uses "Stop processing?" / "Keep processing" (`65:7412`). Edit and Pipeline-failure keep their old copy until M6 and M8.
  - **Original message (`8:988`):** the full text plus "Found in this message" and "Back to review".
  - **Tokens:** added `ZuvanoColors.red` (#B5322B; Figma has no Night value, so both modes use it), a destructive role for `ZuvanoPrimaryButtonStyle`, and `zuvanoFittedSheet()`.
  - **Tests:** the flow UI test uses the new labels ("Save 2 items", "Add to Reminders", "Keep reviewing", "Discard plans"); it opens a draft by tapping its card instead of "Edit Individually", which was removed.
  - **Verified:**
    - Full suite: 169 tests, 168 passed, 1 skipped.
    - The flow UI test was recorded on the simulator.
    - 13 fixture states were rendered with a temporary hosted-window test (not committed) and compared with `6:161`, `8:560`, `8:752`, `67:8770`, `43:5507`, `94:20682`/`94:20754` and `8:988`. They cover light, dark, a 375×667 screen and AX5.
    - AX5 fixes made during this check: the footer scrolls with the content, and the selection bar stacks.
  - **Not done in M5:** the single-item and recovery layouts (Q9). They were added in M5b, below. "Saved plans" (`98:10410`) → M7.
  - **Not verified in M5:** VoiceOver and Reduce Motion. Both were checked in M5b.
    - Time ranges repeat AM/PM ("5:00 PM – 6:00 PM", where Figma has "5:00 – 6:00 PM"), because `ZuvanoDateFormatting.timeRange` is shared and wasn't changed.
- **M5b, Review guidance (Q9 approved 2026-12-21: "build it, whatever is best for the user experience"):**
  - **`ReviewGuidance`:** one pure type picks the title, subtitle, sand notice, footnote and footer actions for the current state. 12 unit tests cover it.
    - With a save as the primary action, the secondary link sits above the button (`43:5382`). Otherwise it sits below (`9:2120`, `72:9868`).
  - **Before saving:**
    - **One event without a time (`9:2120`):** "Check the time", "Set time" (opens the editor), "Skip event".
    - **One approximate time (`43:5382`):** "Check the time / The message says “…”", an estimate notice, "Edit time" (quick time sheet) above "Add to Calendar".
    - **One incomplete item among ready ones (`43:5438`):** "One item still needs your attention", a notice, "Review event" above the save.
  - **Saving (`72:9806`):** "Saving the reminder…" with a disabled "Saving…" button.
  - **Failed write (`67:8133`):**
    - "One item left / Your event is in Calendar. Try the reminder again.", the notice "Couldn’t save to Reminders.", and "Try again" (`retryExecution`).
    - "Skip reminder" opens a red confirmation sheet ("Skip this reminder?" / "Go back"), then `dismissFailedDraft`.
    - Writes with an unknown outcome are never offered for retry; they stay terminal, as before.
  - **Access off (`67:7986`, `67:8060`):**
    - The footer's primary action is "Open Settings", with "Try again" (`createDraft`, which re-checks access) and a footnote ("Your drafts will be here when you return." / "Only the reminder still needs to be saved.").
    - The lock notice no longer repeats the "Open Settings" link.
    - Deviation: Figma's secondary is "Back to review" / "Finish without reminder". "Try again" was chosen because the screen can't tell when the user comes back from Settings: denied access is only re-checked on an action. Close → "Discard these plans?" remains the way out.
  - **Incomplete item after a partial save (`72:9868`):** "Fix event" (editor) and "Skip event".
  - **Single item:** the "N of M selected" bar is hidden; Figma doesn't show it.
  - **Deviation, header layout:** the subtitle sits under the title, and the X stays at the top right in every state. Figma moves the X to the top left in status frames; switching sides mid-flow would make the Close button jump.
  - **No coordinator, domain or permission-flow changes:** new view closures only call existing `createDraft`, `retryExecution` and `dismissFailedDraft`.
  - **Red in dark mode:** checked on the dark sheet. White text on #B5322B is 6.1:1, and it reads clearly on Night paper, so the shared value stays.
  - **Reduce Motion:**
    - Every Review, card, quick-time and sheet animation uses the reduced variant (opacity or none).
    - The two unguarded animations in `EditDraftSheet` are short opacity fades with no movement, so they were left as they are.
  - **VoiceOver:**
    - New UI test `testReviewAccessibilityAudit` runs `performAccessibilityAudit` on Review. It passes for labels, hit regions, Dynamic Type, traits and clipping.
    - Exempted: the intentionally truncated original-message preview, which opens the full text and whose VoiceOver label is the full message.
    - Contrast is excluded from the audit: it flags the blue destination and time-chip text, which measures 6.8:1 and 5.9:1 in the rendered pixels.
  - **Verified:**
    - Full suite on a clean simulator: 182 tests, 181 passed, 1 skipped.
    - The 12 new states were rendered with a temporary hosted-window test (not committed), in light and dark plus AX5 for "One item left".
  - **Not verified:** VoiceOver with a real screen reader on a device; the audit only checks the accessibility tree.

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
- **Result (done 2026-12-21):**
  - **Item detail (`43:3968`, `43:4057`, `43:4140`):**
    - Centered top-bar title ("Calendar event" / "Reminder"), a kind badge with the title, and "Event|Reminder / Details" tabs.
    - Icon field rows: Date/Due, Time ("All day" for all-day items, "About …" when approximate), Location, and Notes when present.
    - Details tab: Person, Timing ("Exact"/"Approximate"), a "From the message" card, and "View original message".
    - Footer: "Edit" with "Add to Calendar" / "Add to Reminders". The old label was "Add Reminder".
  - **Map card (`43:4272`–`43:4451`):** "Show map" with the Apple Maps disclosure, "Looking up this place…", the map, or "Try again". The geocode still starts only on tap and is cancelled on disappear.
  - **States:**
    - Adding: a full-width disabled "Adding…" with Edit hidden (`43:4540`).
    - Failed: "Try again" (`onRetry`).
    - Unknown outcome (`43:4719`): a "Check Calendar" screen with the item, a notice and "Done". There is no retry, as before.
  - **Editor (`8:846`, `8:927`, `43:4783`):**
    - X with "Edit event" / "Edit reminder", a Title card, a schedule card (toggles, native compact `DatePicker`s, Location), and a Notes card with the "n / 500" counter.
    - Details tab: Type menu, Person, "Approximate time" toggle, an "Original time" card, and "View original message".
    - Footer: "Save changes", enabled only on a real change, with "Cancel".
  - **Discard changes (`43:5014`):** the red bottom sheet: "Discard changes?" / "Your original draft will stay as it was." / "Discard" / "Keep editing". Before, it reused the conversation-discard copy by mistake.
  - **Editor notices (`43:5104`, `43:5180`, `43:5281`):**
    - Driven by `DraftValidator` on the edited draft: "Add a title before creating this event.", "Add a start time…", and "Choose an end time after the start." (the Ends row also turns red).
    - Info notice: "A reminder can be added without a due date."
    - Deviation: notices sit under the schedule card, not under Notes, so they stay visible above the footer and next to the field they concern.
  - **Shared components:**
    - `ZuvanoTopBar(title:)`.
    - `ZuvanoRow(minHeight:)`, which stacks its value under the label at accessibility sizes (Settings benefits too).
    - `zuvanoOutlinedCard()`.
    - `ZuvanoNoticeCard(isWarning:)`.
    - `ZuvanoSegmentedControl` keeps one word per segment and shrinks slightly instead of breaking mid-word.
  - **Kept:** save logic (`editedDraft` is the old `save()` body), the all-day preservation rule, type switching, `onCreate`/`onRetry`, and the 500-character counter (no hard cap, as before).
  - **Accessibility:**
    - `testReviewAccessibilityAudit` now also audits item detail (both tabs) and the editor.
    - The audit caught real truncation of the "From the message" quote at AX5, confirmed with an in-app AX5 screenshot. It was fixed with vertical `fixedSize`, also applied to the editor's Original time card.
    - At accessibility sizes the footers scroll with the content, and the detail buttons stack.
  - **Verified:**
    - Full suite on a clean simulator: 182 tests, 181 passed, 1 skipped.
    - 13 states were rendered with a temporary hosted-window test (not committed) and compared with the frames above, in light and dark, plus AX5 for detail and editor.
  - **Not done:**
    - `10:1583` "Set a time" (a dedicated wheel screen). "Set time" opens the editor's native `DatePicker` instead.
    - The "Original message" card on the detail Event tab (`72:9592`).
    - Location-confirmed card after a save (in `43:4540`).
    - The Details tabs were checked through the UI test and the AX5 screenshot rather than hosted renders.

### M7: Save outcomes and access
- **Figma:** `6:259`, `6:331`, `8:1153`, `8:1201`, `43:4540`–`43:4719`, `67:7878`, `67:7940`, `67:8213`–`67:8439`, `68:9250`, `68:9305`, `73:10019`, `96:10289`–`96:10439`.
- **Scope:** `PermissionAccessView.swift`, `CreationFeedback.swift`, the saved/"All set" presentation, and the check-destination view (currently inside `ActionDetailView`/`FoundItemCard`).
- **Preserve:**
  - Requests only for the needed kinds; iOS owns the prompts.
  - Uncertain writes show "Check Calendar/Reminders" and are never auto-retried (invariant 2).
  - Parallel submits stay disabled (`executingDraftIDs`).
- **Open:** Q3 (when the lake success screen shows).
- **Also:** the Home "saved" status line from `8:1241`, `9:1431` and `9:1536` (moved from M3).
- **Acceptance:**
  - `DraftExecutionServiceTests`, `NativeEventKitReliabilityTests` and `ExecutionTests` stay green.
  - Visual match for the success, partial and failure states.
- **M7 Result (2026-12-21):**
  - **Access (`PermissionAccessView`):**
    - "Save your plans" with one row per destination naming its items (`6:259`), or "Add to Calendar?"/"Add to Reminders?" with the item cards (`67:7878`, `67:7940`).
    - Footer: "Your iPhone will ask for each permission separately." / "…for access next." and Continue.
    - Deviation: an X stays at the top left, because the screen is a full-screen cover and "Not Now" was the only way out. Figma shows no close control.
    - Kept: same coordinator calls, and only the pending kinds are shown.
  - **All set (`SavedPlansView`, new):**
    - Shown in place of Review when every kept item has a native ID and the rest were skipped.
    - Up to two items: the arrival lake (`AlpineLakeArrival`, Morning/Midnight from `7:228`/`10:1578`), check badge, "All set.", the items, and Done (`6:331`, `8:1153`, `8:1201`).
    - Three or more: the "Saved plans" list (`98:10410`).
    - Done calls the same `finishReview` as before.
    - Q3 decision (presentation only): shown at the end of every review that saved everything, not only the first save.
  - **Saving states (`ReviewGuidance`):**
    - "Saving items…" / "You can check the results here." (`67:8213`).
    - Queued rows read "Waiting for Calendar/Reminders", only while another item is saving.
    - "Reminder added" / "Your event is still ready to review." with "Skip event" (`67:8322`).
    - "Couldn’t save" / "Neither item was added." (`67:8439`).
    - "One item left" was already in M5b (`68:9250`).
  - **Item detail:** failed items show a warning notice (`68:9305`). It mentions access only when the failure was a permission denial.
  - **Home:**
    - After Done, the privacy note is replaced by "Event and reminder saved" / "Event saved to Calendar" / … (`8:1241`, `9:1431`).
    - It is cleared at the next intake.
    - The coordinator gained `lastSavedSummary`, a read-only UI state set in `finishReview`.
  - **Unchanged:** `CreationFeedback` (VoiceOver announcement and haptics), the permission request order, the no-auto-retry rule for unknown outcomes, and serialized creates.
  - **Verified:**
    - Full suite on a clean simulator: 186 tests, 185 passed, 1 skipped (4 new unit tests).
    - Access, All set and Saved plans were rendered with a temporary hosted-window test (not committed) in light, dark and AX5, and compared with the frames above.
  - **Not verified:**
    - The real permission prompts and an end-to-end save on the simulator.
    - Visual checks of the saving, partial and failure states (only their copy is unit-tested).
    - `96:10289`–`96:10439` (access restored/restricted) are not built: the app has no "restricted" state and no foreground permission refresh (that arrives with M10).

### M8: Recovery and alerts
- **Figma:** `9:1637`–`9:1790`, `65:7496`–`65:7720`, `67:8513`, `67:8621`, `67:9217`, `67:9334`, `68:9204`.
- **Scope:** `PipelineFailureView.swift`, the alert presentation in `RootView` (copy only).
- **Preserve:**
  - Stage-scoped retry.
  - Manual transcription is offered for OCR failure.
  - Unsupported input has no retry.
  - Alerts stay system alerts (§23 "iOS owns the alert").
- **Acceptance:** the failure-reason → copy mapping is unit-tested if it moves, and the frames match.
- **M8 Result (2026-12-21):**
  - **New `ZuvanoOutcomeScreen`** (DesignSystem): X, a 72 pt sand symbol tile (or art), a serif heading, copy, then a primary button and a link. It is used by the failure screen and the empty Review.
  - **`PipelineFailureView`:** same retry, enter-text and discard rules per stage, with Figma copy.
    - "Processing stopped" (interrupted, `65:7457`): Try again, then Discard.
    - "Hard to read" (image extraction, `9:1684`): Try again, then Enter text.
    - "Couldn’t find details" (understanding or draft generation, `65:7496`): Try again, then Discard.
    - "Unsupported input" (no stage, `65:7535`): Discard only, still no retry.
    - Text extraction failures, which have no frame, read "Couldn’t read this".
    - The discard sheet reads "Discard this input?" / "The original conversation will be removed from Zuvano." / Keep (`65:7568`).
  - **Empty Review → "No plans found"** (`9:1637`):
    - Paper boat, Enter text, and Back to Home.
    - Enter text is an additive shortcut: `finishReview`, then `showHomeTextEntry`, both existing coordinator calls.
    - The VoiceOver announcement changed from "Nothing actionable found." to "No plans found." (test updated).
  - **Manual entry:**
    - From a failed screenshot, the subtitle reads "Type the message from your screenshot." (`67:9217`).
    - Discard uses the house sheet: "Discard this text?" / "You can still retry the original screenshot." / Keep editing (`68:9204`). The Home entry uses the same sheet without the message.
  - **Alerts:** stay system alerts. Copy aligned to `65:7612`/`65:7720`/`67:8513`/`67:8621`:
    - "There’s no text to paste. Copy a message and try again."
    - "Can’t use that photo" / "Try another photo or paste the text instead."
    - The other alerts already matched.
  - **Accessibility:** the 40 pt serif title is capped at AX2 so single words don't break ("Unsupporte-d"). Body copy scales fully, and footers scroll with content at AX sizes.
  - **Verified:**
    - Full suite on a clean simulator: 186 tests, 185 passed, 1 skipped.
    - The 4 failure states, the empty Review and transcription entry were rendered in light, dark and AX5 with a temporary hosted-window test (not committed) and compared with the frames.
  - **Follow-up verification (2026-12-21):**
    - `PipelineFailureCopyTests` (5 tests) covers the failure-reason → title, symbol, retry and transcription mapping.
    - The "Discard this input?" and "Discard this text?" sheets were rendered in light, dark and AX5, and match `65:7568`/`68:9204`.
    - The M7 saving, one-added, couldn’t-save and failed-detail states were rendered and compared with `67:8213`/`67:8322`/`67:8439`/`68:9305`. This found and fixed a bug: queued rows showed a warning icon instead of a spinner.
    - Accepted differences:
      - On "Reminder added", the M5b footer keeps the skip link above "Add to Calendar".
      - "Couldn’t save" shows the generic failure notice unless access was denied.
      - Failed detail keeps the M6 Edit / Try again bar.
  - **Not verified:** `ZuvanoIllustration` is now unused; it is removed in M13.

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
- **M9 Result (2026-12-21):** `RecentActionStore` and `RecentActionItem` are unchanged.
  - **List (`9:743`, `9:1164`, `9:1877`):**
    - "Recently saved" heading, a Clear link (hint color and disabled when empty), and TODAY/YESTERDAY/date overline sections (`dayName`/`sections`, unit-tested).
    - 72 pt rows with a divider inset at 60, and the "Only saved details appear here." footer.
    - Long press or the VoiceOver actions still give Edit and Delete (native context menu).
  - **Edit (`64:5190`–`64:5575`):**
    - Sheet bar with Cancel, "Edit saved item" and Save; Save is disabled until something changes, as before.
    - Lock notice, then stacked Title/When/Location fields.
    - A blank title shows "Enter a title to save." (red).
    - Discard: "Discard changes?" / "The saved item in Zuvano won’t change." / Keep editing.
    - After a save, the footer reads "Updated in Zuvano" (`64:5691`) and VoiceOver announces it.
    - New: swipe-to-dismiss is blocked while there are unsaved edits, so Cancel always asks first.
  - **Delete (`64:5770`):** the house sheet "Delete saved item?" / "Remove “…” from Zuvano? The event will stay in Calendar."
  - **Clear (`64:5858`, `9:2077`, audit M-06):**
    - One sheet: pick Last 15 minutes / Last hour / Last 24 hours / All time, then confirm with "Clear history?", a summary of the range, and the "stay in Calendar and Reminders" notice.
    - Same four `RecentActionClearRange` options; Figma wording lives in `RecentClearHistoryCopy`.
  - **Empty (`64:6040`):** paper boat, "Nothing saved yet", and Back to Home.
  - **Detail (`9:828`, `9:916`):** "Saved event/reminder" bar, 72 pt badge, serif title, grouped When/Place/Saved to rows, and "Added today/yesterday".
  - **Deviations:**
    - One When (or Due) row instead of Date + Time, because the local record stores a single when line and splitting it would mean parsing or a schema change.
    - No "…" menu on detail: the route passes a value snapshot, so edits there would not show without a route change. (Added 2026-12-23: the page now reads the live item from the store.)
    - The `9:2077` confirmation is a sheet step instead of a full screen.
    - The edited-row highlight from `64:5691` is not built.
  - **Accessibility:**
    - Row titles wrap at accessibility sizes (they were cut to one line), which also affects Home's recent rows.
    - The editor bar puts its title under Cancel/Save at accessibility sizes.
  - **Verified:**
    - Full suite on a clean simulator: 193 tests, 192 passed, 1 skipped. This includes the 5 `PipelineFailureCopyTests` and 2 `RecentSectionsTests`.
    - List, empty, both details, edit, blank-title edit, and both clear steps were rendered in light, dark and AX5 with a temporary hosted-window test (not committed). Sheets got the AX5 environment injected directly, because presented sheets don't inherit it in the harness.
  - **End-to-end check (`RecentlySavedFlowTests`):**
    - Types one reminder, then goes through "Add to Reminders?" → Continue → the real iOS prompt → Allow → "All set." → Done.
    - Checks Home's "Reminder saved to Reminders", then Recently saved with the accessibility audit.
    - Exercises the context menu, Edit (Save disabled until a change), Save → "Updated in Zuvano", Cancel with edits → "Discard changes?" → Discard (no change saved), Clear → range → "Clear history?" → Cancel, and Delete → "Delete saved item?" → Delete (row removed).
    - This also covers M7’s open items: the real permission prompt and an end-to-end save.
  - **Bugs found by the end-to-end test, all fixed:**
    - Delete did nothing. The shared confirmation sheet dismissed (clearing `deletionCandidate`) before running its action. Now the sheet runs `onDiscard` first. This also fixes M5b’s "Skip reminder" confirmation for failed items, which had the same bug.
    - The audit reported "Dynamic Type partially unsupported" on the TODAY overline. `.textCase(.uppercase)` hides the scalable font from accessibility, so section titles are now uppercased in the string, and VoiceOver reads the normal word.
    - The audit reported clipped row titles at large sizes, so `RecentActionRow` text now wraps at every size (Home's recent rows too).
  - **Skip reminder follow-up (2026-12-21):**
    - After "Skip reminder" with the other item saved, the review now ends on "All set." like any other skip (`savedPlans(in:dismissedFailureIDs:)`, unit-tested). Before, it stayed on "Review plans" with the failed card.
    - A skipped failure's card reads "Skipped", dimmed like an excluded item, with no warning icon (it kept "Couldn’t add to Reminders" and the warning).
    - The Skip and Delete sheets keep their text while closing: each now has its own `isPresented` flag, so clearing the prompt no longer blanks the title, message and button mid-dismiss.
    - Verified with hosted renders (before, after with a saved item, after with nothing saved; light, dark, AX5) and the full suite: 194 tests, 193 passed, 1 skipped.
    - Running app (`SkipFailedSaveFlowTests`, with the user-approved debug hook `-ZuvanoUITestFailReminderSaves`):
      - "Save 2 items" → "Save your plans" → both iOS prompts → the event saves and the reminder fails: "One item left", "Couldn’t save to Reminders."
      - Try again fails again; Skip reminder → "Skip this reminder?" → Go back keeps it; Skip reminder → confirm → "All set." with only the event (accessibility audit passes); Done → Home "Event saved to Calendar".
      - A screen recording of the run shows both closes (Go back and confirm) keep the sheet's title, message and buttons until it is gone.
    - The hook lives in `LiveEventKitExecutionStore.saveReminder` under `#if DEBUG` and throws before anything is written. A Release build was checked: the argument string is not in the binary.
  - **Not verified:** `RecentActionClearRange.title`/`systemImage` are now unused (the store file is unchanged); they are removed in M13.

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
- **M10 Result (2026-12-21):**
  - **Root (`9:1068`):** PREFERENCES (Appearance, Privacy, Recently saved), ABOUT ZUVANO (Share from other apps), then Access & feedback and About & support, and the "Zuvano" wordmark.
  - **Pushed pages:** `ZuvanoRoute` gains `settingsPrivacy`, `settingsAccess`, `settingsAbout` and `shareGuide` (additive). They share `SettingsPage`/`SettingsGroup`/`SettingsLink` in `SettingsPages.swift`, built on the existing `ZuvanoRow` and `ZuvanoGroupedCard`.
    - **Your privacy (`9:1825`):** four points (on this iPhone, you choose, private history, Show map), and Done. It replaces the old single privacy paragraph and keeps all of its claims.
    - **Access & feedback (`64:6092`–`64:6278`):** Calendar and Reminders rows open iPhone Settings as before. Statuses (Allowed / Limited / Off / Not set) are in body color, refreshed when the app returns to the foreground. The haptics toggle keeps the `zuvano.hapticFeedback` key.
    - **About & support (`64:6340`):** ZUVANO (Website, Privacy Policy, Terms of Use) and HELP (Support, Email support). Missing links are hidden per group, and the root row is hidden when there are none. "Support Email" is renamed "Email support", and the link icons follow Figma.
    - **Share to Zuvano (`9:2180`):** three steps. `ZuvanoCircularIcon` gains a `size` (68 pt here).
  - **D4 Appearance:** a native menu (System, Morning, Midnight) stored in `@AppStorage("zuvano.appearance")` and applied with `.preferredColorScheme` in `ZuvanoApp`. System is the default.
  - **Deferred to M12 (Tour):** "View introduction" on the root and "Try an example" on the Share guide both open the Tour, so they are left out rather than shipped as dead buttons.
  - **Other deviations:**
    - Subpage overlines use `hint` (the house `ZuvanoSectionLabel`) rather than Figma's `body`.
    - The external-link mark is `arrow.up.right.square` (the arrow sits inside the square).
  - **Fixes found while verifying:**
    - A page without a footer rendered blank: a padded, filled `EmptyView` inset covered the screen. The footer inset is now added only when a page has one.
    - At AX5, "Appearance" broke mid-word. `ZuvanoRow` keeps single-word titles on one line and lets them shrink to 80%.
  - **Verified:**
    - Full suite on a clean simulator: 196 tests, 195 passed, 1 skipped.
    - The Settings UI tests navigate the new pages. They check the links (no permission prompts), the access rows and the haptics toggle surviving navigation, and run the accessibility audit on Settings, Privacy, Share guide, About & support and Access & feedback.
    - New `testAppearanceOverride` switches to Midnight (the running app turns dark) and back to System.
    - Hosted renders of all five pages in light, dark and AX5 were compared with the Figma frames (temporary test, not committed).
  - **Not verified:** VoiceOver by hand (only the system audit), and the appearance override across a relaunch.

### M11: Share extension visuals
- **Figma:** `8:502`, `65:7015`, `65:7074`, `65:7114`.
- **Scope:** `ZuvanoShare/ShareViewController.swift`. Colors and fonts only, and the fonts must also be added to the extension target's Info.plist (D1).
- **Preserve:** the handoff writer, the 2 s failure display, and auto-return.
- **Acceptance:** `ShareHandoffTests` stay green; check the extension manually from Messages and Photos.
- **M11 Result (2026-12-21):**
  - **Opening (`65:7015`) and Failure (`65:7074`):** paper background, the paper boat (Opening) or a 72 pt sand tile with a warning triangle (Failure), a Newsreader `section` title and a DM Sans `detail` line. "Couldn't open that share" / "Try pasting the text instead." is now a title and a body line. The failure state cross-fades in and moves VoiceOver focus to its title.
  - **Extension resources:** `ZuvanoShare/Fonts` (Newsreader Medium, DM Sans Regular, copied) with `UIAppFonts` in the extension's `Info.plist` (D1), and `ZuvanoShare/Assets.xcassets` with only the paper boat. Copies keep the extension from carrying the app's photo assets. Colors mirror `ZuvanoColors` in a private `ShareStyle` (the extension can't import the app's design system). Type scales with Dynamic Type and re-renders on text size or appearance changes.
  - **Unchanged:** the handoff writer, the open-URL path, the 2 s failure display and auto-return.
  - **Not built (conflict):** `8:502` shows a confirmation sheet (Original message preview, Open in Zuvano). That adds a step before the handoff, which is a behavior change; the extension still opens Zuvano straight away. `65:7114` is the host app and needs nothing.
  - **Deviations:** the system sizes the extension's sheet, so the content is centered rather than pinned to the top of a 389 pt sheet. In Midnight the boat's navy mast is faint on the dark paper (same art as the app).
  - **Verified:**
    - Build: the fonts and `Assets.car` are in the `.appex`.
    - Temporary hosted renders of Opening and Failure in light, dark and AX5 compared with Figma (not committed).
    - A live share of a photo from Photos on the simulator (temporary UI test, not committed): the extension shows Opening in Newsreader and DM Sans with the boat, then opens Zuvano, which processes the photo.
    - Full suite 197 tests, 196 passed, 1 skipped.
  - **Follow-up checks (2026-12-21):**
    - Messages, simulator: text selected in the message field and shared with Share… from the edit menu (the seeded conversations are empty and the simulator can't send). The extension showed Opening, then Zuvano opened and processed the text.
    - Failure in a live share: the app group's handoff folder was replaced with a plain file so the write failed. The extension cross-faded from Opening to "Couldn't open that share" and closed back to Messages after about 2 s. The folder was restored afterwards.
    - **Fixed:** the processing headline ("Reading…" to "Finding plans…") used an opacity content transition, which drew both headlines on top of each other mid-change. It now uses `ZuvanoMotion.replacement` (the old text goes at once, the new one fades in), as does the review heading, which had the same transition. Confirmed in a rerun of the share.
    - Full suite on a clean install: 197 tests, 196 passed, 1 skipped.
  - **Not verified:** a physical device (none connected), and a long-press share of a received message bubble in Messages.

### M12: Optional features (each needs approval)
- **Tour (D3):** frames `8:232`, `31:3380`–`31:4019`, `67:8923`–`67:9163`. A practice flow that never touches EventKit, shown on first launch, skipped for incoming shares, and reachable from Settings via "View introduction".
- **App icon (D7):** `81:10466`, `81:10473`, `81:10480`.
- **Approved 2026-12-21:** both. The Tour shows once to every install, existing ones included (Q4), with the full practice editor.
- **M12 Tour Result (2026-12-21):**
  - **Flow:** `Features/Tour/` presents as a full-screen cover with its own `NavigationStack`: Welcome (`8:232`) → Pick what to add (`31:3380`, `31:3669` left-out state) → Edit example (`31:3547` event, `31:3612` reminder) → title field (`67:8923`, discard `67:9163`) → Now it's your turn (`31:3478`).
  - **Isolation:** practice items are in-memory labels (`TourItem`). Nothing reaches the coordinator, EventKit or SwiftData until the user leaves through Paste, Photo or Type text, which run the normal Home actions after the cover closes.
  - **When it shows:** after launch recovery, only if the app is on Home and `zuvano.tourSeen` is unset. Finishing or skipping sets it. An incoming share closes the Tour without setting it. Settings "View introduction" opens Welcome; Share guide "Try an example" opens Pick (both restored from M10).
  - **Shared pieces:** Home's Paste/Photo/Type text moved into `CaptureActions` (reused by Your turn). New `ZuvanoElevation.print` (two-layer Figma shadow). Assets `PicnicAtTheLake` (JPEG) and `Cherries` (vector, canvas fill removed).
  - **Motion:** Welcome's staggered entrance follows the Figma timeline once (fade, rise, settle; cherries pop). Reduce Motion fades only.
  - **Deviations:** the Edit example options carry no visible selected mark (as in Figma); selection is announced to VoiceOver and shown in the preview card. Body copy uses a 300 pt width to reproduce Figma's hand line breaks.
  - **Fixes found while verifying:**
    - The audit flagged the step dots (7 pt node): the group now has Figma's 100 × 44 frame.
    - Capping Dynamic Type on the tilted cards failed the audit; they now grow with the text, and the monogram circle grows too.
    - The title field could open with a stale value (the original event title for the reminder). The Tour now sets the typed title each time the field opens; the UI test checks the exact starting value.
    - `ZuvanoPrivacyNote` hides its lock glyph from accessibility (the text already says it).
  - **UI tests:** every existing UI test launches with `-zuvano.tourSeen YES` (`XCUIApplication.zuvano()`). New `TourFlowTests` covers first launch, leave-out, both editors, discard, save, Your turn, no permission prompts, shown-once after relaunch, and both Settings entry points, with the accessibility audit on all four Tour screens.
  - **Verified:** full suite on a clean simulator, 197 tests, 196 passed, 1 skipped. Simulator recordings compared with every Tour frame (light), Welcome in dark and at AX5.
  - **Not verified:** VoiceOver by hand; Night Tour frames individually (tokens only); a share arriving while the Tour is open on a device.
- **M12 App icon Result (2026-12-21):** "Daybreak Z" Default, Dark and Tinted exported at 1024 px from `81:10466`, `81:10473`, `81:10480`, flattened to RGB (no alpha), replacing the iOS appearances in `AppIcon.appiconset` under their existing filenames. The Mac sizes are regenerated from Default. Verified on the simulator home screen (light); Dark and Tinted were not seen on a home screen.

### M13: Cleanup and regression
- Remove the dead tokens and components: `LogoGradient`, `indigo`, `ZuvanoLogoMark`, the old `ZuvanoIllustration`, and the unused aliases.
- Run the full VERIFICATION_PLAN regression and the visual comparison.
- Update `docs/MOTION_IMPLEMENTATION.md` if the transitions changed.
- **Night comparison (2026-12-21):**
  - **Method:** a temporary UI walkthrough (not committed) drove the real flow on the simulator in dark mode: first-visit Home, Settings and its four pages, empty Recently saved, Enter text, Processing, Review, single item, Edit event, event-only selection, Discard confirmation, Original message, Event time, Save your plans, All set, Home after save, Recently saved and Saved event. Each capture was compared with its Night frame (21 frames, including `10:2142`, `10:3538`, `10:4285`, `10:4636`, `64:7582`, `64:7706`, `64:7406`, `10:2215`, `10:1881`, `43:5579`, `10:2717`, `10:2431`, `10:2914`, `10:2855`, `94:20880`, `10:1979`, `10:2051`, `10:3108`, `10:3630`, `10:3298`). The share extension's Night states were checked in M11.
  - **Fixed:**
    - Home first visit (`8:266`, `10:2142`) now has "Try an example", which opens the Tour's practice. It was left out before M12 because the Tour didn't exist, and M12 only wired Settings and the Share guide. `TourFlowTests` covers it when Recents is empty.
    - Empty Recently saved (`64:6040`, `64:7406`): the spacing between header, boat, title and body (96/12/7 pt) now follows Figma (120/54/20 pt), and the body wraps into Figma's two lines.
    - Both empty-state bodies use Figma's narrower measure only at standard sizes, so accessibility sizes keep the full width.
    - Checked in light, dark and AX5.
  - **Matches:** all other compared screens, apart from the recorded deviations: single When row and no "…" menu on Saved event (M9), native date picker in Edit event, the Paste control's system disabled look when the clipboard is empty, the solid red Discard button in Midnight (Q9), the close button on Save your plans, the phase list on Processing (section 19 frames rather than `10:1844`), and source highlights that follow the model's phrases (D5).
  - **Not compared in Night:** the Tour practice screens, recovery and alert screens, history editing and clearing, and the permission and saving variants. Those need states the walkthrough doesn't reach; their Morning frames were compared in their milestones.
  - **Verified:** full suite on a clean install, 197 tests, 196 passed, 1 skipped.

- **M13 Result (2026-12-21):**
  - **Removed (unused):**
    - `ZuvanoLogoMark` and its `ZuvanoLogo` image, `ZuvanoIllustration`, `ZuvanoIconTile`, and `ZuvanoColors.LogoGradient`.
    - Legacy colors: `primaryText`, `secondaryText`, `tertiaryText`, `contentBackground`, `rowBackground`, `canvas`, `cardBackground`, `cardBorder`, `neutralFill`, the four tile tints, `indigo`, `success`, `warning`.
    - `ZuvanoTypography` and its six legacy text modifiers; spacing `emptyStateVertical`, `actionStack`, `footnoteTop` and the `homeActionButtonHeight` alias; radii `captureTile`, `largeTile`, `tile`.
    - `ZuvanoMotion.dialog`, `ZuvanoDateFormatting.fullDayText`, and `RecentActionClearRange.title`/`systemImage` (the store's behavior is unchanged).
  - **Kept, still used:** `accent` (now `Color.primary` directly, same look) as the system-control tint, and `error` (system red) for inline validation. The asset catalog's `AccentColor` stays: the build setting names it.
  - **Re-pointed:** the root background modifier uses `paper` instead of the old warm `canvas`; the increased-contrast and reduce-transparency fallback is unchanged.
  - **Warnings fixed:** the deprecated `Text +` in `QuickTimeSheet` (now interpolation), an unused tuple in `AppFlowCoordinatorExecutionTests`, an isolated `Equatable` conformance in `EventKitCalendarResolutionTests` (suite is `@MainActor`), and the `@Test` arguments in `DesignTokenTests` (font-name constants are `nonisolated`).
  - **Left alone:** `nonisolated(unsafe)` on the `Logger` in `Execution/EventKitExecutionStore.swift`, the only remaining warning. `Execution/` is outside UI work.
  - **Motion doc:** no transitions changed in M13 (`dialog` was never used), so `docs/MOTION_IMPLEMENTATION.md` is unchanged.
  - **Verified:** build with one warning (above); full suite on a clean install, 197 tests, 196 passed, 1 skipped; Home in light and dark after the background change. No changes under `Intelligence/`, `Extraction/`, `Execution/`, `Persistence/`, `Domain/` or `Orchestration/`.
  - **Not verified:** a fresh side-by-side of every Figma frame in both appearances (each milestone compared its own frames), and VoiceOver by hand on the critical flows.

## Out of scope
- Prototype QA shortcuts (§26).
- Any change to extraction, Foundation Models, Vision, EventKit or persistence logic.
- iPad layouts.
- The MapKit illustrative image `40:3964`.
