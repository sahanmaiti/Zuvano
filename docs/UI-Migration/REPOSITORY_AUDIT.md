# Repository Audit: Figma-to-SwiftUI Migration

Audit date: 2026-12-20. Baseline commit: `93a0632` (main, clean).
Legend: **[V]** verified in this session, **[R]** recommendation, **[A]** assumption still to be verified.

## 1. Project facts

| Item | Value |
|---|---|
| Project | `Zuvano/Zuvano.xcodeproj` (the repo root holds docs, eval, assets) [V] |
| Targets | `Zuvano` (app), `ZuvanoShare` (share extension, UIKit), `ZuvanoTests`, `ZuvanoUITests` [V] |
| Schemes | `Zuvano`, `ZuvanoShare`. No `.xctestplan`; both test targets are `parallelizable = YES` [V] |
| Deployment target | App and share extension iOS 26.0; test targets iOS 27.0 [V] |
| Swift | App and extension Swift 6.0, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, strict concurrency `complete`, approachable concurrency. Test targets Swift 5.0 [V] |
| Device family | App iPhone only (`1`) [V] |
| Toolchain | Xcode 27.2 (27B52), iOS 27.2 simulators (iPhone 17, 17e, Air, 18 Pro, 18 Pro Max) [V] |
| Dependencies | None. Native frameworks only (SwiftUI, Observation, SwiftData, Vision, Foundation Models, EventKit, MapKit, PhotosUI) [V] |

## 2. Architecture map

The authoritative architecture contract is `docs/02_SYSTEM_ARCHITECTURE.md`. Only the parts that affect the migration are summarized here.

```
Presentation (Features/*, DesignSystem/*)
   └─ RootView  ── owns NavigationStack(path:[ZuvanoRoute]), photo picker, alerts, permission cover
        └─ AppFlowCoordinator (@Observable, 871 lines): single owner of flow + drafts + intake
              ├─ Orchestration / Intelligence / Extraction / Validation
              ├─ Execution (DraftExecutionService, EventKit store/worker)
              └─ Persistence (SwiftData: IntakeRecord, ActionDraftRecord) + RecentActionStore
```

- **Flow state:** `AppFlow` has the cases `home`, `homeTextEntry`, `processing`, `actionReview`, `pipelineFailure` and `manualTextEntry`. `RootView.rootContent` swaps whole screens on `coordinator.flow` [V].
- **Pushes:** `ZuvanoRoute` has the cases `settings`, `recents`, `recentDetail(RecentActionItem)`, `actionDetail(UUID)`, `editDraft(UUID)` and `sourceText`. The path is cleared whenever the flow changes [V].
- **Views are mostly dumb.** They take value snapshots (`ActionDraftSnapshot`, `IntakeSnapshot`) and closures, and the coordinator's async methods do all the work. This is the main migration enabler: screens can be restyled without touching their callers [V].
- **View-local state exists in a few views.** `ActionDetailView` runs a geocode task and the map lookup, `EditDraftSheet` holds a form copy, and `SettingsView`/`ZuvanoHaptics` use `@AppStorage("zuvano.hapticFeedback")` [V].

### Presentation inventory (5.7k lines)

| Area | Files |
|---|---|
| App/flow | `Features/App/RootView.swift`, `AppFlowCoordinator.swift`, `ZuvanoRoute.swift`, `CreationFeedback.swift` |
| Home/capture | `Features/Home/HomeView.swift`, `ZuvanoPasteControl.swift` (wraps **UIPasteControl**), `Features/ManualTextEntry/ManualTextEntryView.swift` |
| Processing | `Features/Processing/ProcessingView.swift` (forces `.preferredColorScheme(.dark)` at line 269), `ZuvanoProcessingOrb.swift` |
| Review | `Features/ActionReview/ActionReviewView.swift`, `FoundItemCard.swift`, `ActionDetailView.swift` (MapKit, "Show map"), `EditDraftSheet.swift`, `SourceTextSheet.swift` |
| Recovery/permission | `Features/PipelineFailure/PipelineFailureView.swift`, `Features/Permission/PermissionAccessView.swift` |
| Recents | `Features/Recent/*` (store, row, list, detail, edit sheet, `RecentActionClearRange`) |
| Settings | `Features/Settings/SettingsView.swift` (one screen: permissions, haptics toggle, privacy copy) |
| Design system | `DesignSystem/ZuvanoColors`, `ZuvanoTypography` (system text styles), `ZuvanoSpacing`/`ZuvanoRadius`, `ZuvanoDesignSystem` (card modifier, icon tile, primary/secondary button styles, circular button, `ZuvanoDraftVisual`), `ZuvanoChrome` (top bar, illustration, segmented control, screen header), `ZuvanoMotion`, `ZuvanoHaptics`, `ZuvanoAdaptiveBackground`, `ZuvanoLogoMark`, `ZuvanoDiscardConversationConfirmation` |
| Share extension | `ZuvanoShare/ShareViewController.swift` (UIKit), `ShareHandoffWriter.swift` |
| Assets | `Zuvano/Assets.xcassets`: `AppIcon`, `AccentColor`, `ZuvanoLogo` only. No custom fonts, no illustrations [V] |

### Retain, adapt, replace or remove

| Component | Decision | Why |
|---|---|---|
| `AppFlowCoordinator`, `ZuvanoRoute`, `RootView` routing | **Retain** | Figma flows map onto the existing flows and routes |
| `ZuvanoPasteControl` (UIPasteControl) | **Adapt** | The Figma note says "Leave clipboard detection to UIPasteControl". Restyle through its configuration only |
| `ZuvanoColors` | **Replace contents, keep the type** | New palette (paper, ink, body, hint, line, card, primary, event, reminder, green, mint, sand) with Morning and Midnight values |
| `ZuvanoTypography` | **Replace contents** | Newsreader and DM Sans scale, using `Font.custom(_:size:relativeTo:)` |
| `ZuvanoSpacing` / `ZuvanoRadius` | **Adapt** | Align to the Figma gap/radius variables (6/10/14/16/18; 14/16/20/22/24/32) |
| Button styles, card modifier, icon tile, circular button, segmented control | **Adapt** | They match Figma components 1:1 (see FIGMA_INVENTORY §3) |
| `ZuvanoProcessingOrb` | **Replace** | Figma uses a circular lake vignette with a progress ring |
| `ZuvanoLogoMark`, `LogoGradient` | **Replace/remove** | The wordmark becomes Newsreader text, and the gradient mark is unused in Figma |
| `ZuvanoIllustration`, `ZuvanoAdaptiveBackground` | **Replace** | Alpine-lake raster headers and a paper surface |
| `ZuvanoDiscardConversationConfirmation` | **Adapt** | Figma "Discard confirmation" frames. Audit M-01 recommends system dialog behavior |
| `ZuvanoMotion`, `ZuvanoHaptics` | **Retain** | The motion and haptics work (commits `7d363bb`, `93a0632`) is recent and already supports Reduce Motion |

## 3. Functional invariants (must not change)

1. **AI proposes, user confirms.** Nothing reaches `DraftExecutionService` without an explicit confirm (`createDraft`, `createAllReady`, `createSelected`). A redesigned "Save N items" button must call the same coordinator methods.
2. **Uncertain writes are never retried automatically.** `ActionExecutor.swift:39-41` treats `.failed` + `.interrupted` with no native identifier as "may have committed". The Figma "Check destination" frames are the UI for this existing rule.
3. **Retry is scoped to the failed stage only:** `retryFromFailure` → extraction, understanding or draft generation. Unsupported input is not retryable.
4. **Permissions are requested only for kinds that are pending,** through the pre-alert in `PermissionAccessView` and `continueAfterPermissionPreAlert`.
5. **Persistence contracts.** `ActionDraftSnapshot`, `IntakeRecord`, `ActionDraftRecord` and the recents store schema stay unchanged unless a change is explicitly approved (see open decision D5).
6. **Share handoff.** The app-group handoff file and URL (`handleHandoffURL`), launch recovery (`recoverOnLaunch`) and purge behavior stay as they are.
7. **Privacy.** The map lookup runs only after "Show map". Recents store only the saved details, never the conversation text (Figma §05 agrees).
8. **Validation.** `DraftValidationConcern` (`needsTitle`, `needsStartTime`, `invalidEndTime`, `ambiguousReady`) gates eligibility. Figma §13 agrees with this exactly.

## 4. Baseline verification (2026-12-20)

Command (run from `Zuvano/`):
`xcodebuild test -project Zuvano.xcodeproj -scheme Zuvano -destination 'platform=iOS Simulator,name=iPhone 17'`

| Check | Result |
|---|---|
| Build (app + share extension + tests) | **Succeeded** [V] |
| Unit + UI tests | 156 tests passed (195 runs incl. parameterized), 1 skipped, **1 failed** [V] |
| Failure | `ZuvanoUITests/MotionFlowTests/testTextReviewAndDiscard`. `app.buttons["Continue"]` at `MotionFlowTests.swift:45` matched two elements: the app's Continue button and the keyboard's first-run QuickPath intro "Continue" button. **Classification: pre-existing test fragility, triggered by the environment (fresh simulator clone).** It is not an app defect and is unrelated to the migration. |
| Isolated re-run | Two single-test runs failed earlier, at launch: the simulator denied launching `ZuvanoUITests.xctrunner` (`FBSOpenApplicationServiceErrorDomain`, `RequestDenied`). This is an environment limit, not a test result. |
| Xcode MCP (`xcode-integration`) | Present, but not yet approved for this agent: it asks for `XcodeOpenWorkspace` approval first. Unused here; `xcodebuild` covered every check [V] |
| XcodeBuildMCP | Not installed. Not needed, because `xcodebuild` plus `simctl` cover build, test and screenshots [R] |

Recommended fix for the flaky test (needs approval, not done): scope the query to the app's own window, or dismiss the QuickPath intro before asserting.

## 5. Stale or contradictory documentation

- `.cursor/rules/zuvano-build-workflow.mdc` lists `docs/UI_UX_INSTRUCTIONS.md` as a frozen contract. **That file does not exist** [V].
- `UI_UX_AUDIT.md` (2026-11-27) was written without a working simulator. Its findings were spot-checked against the code, not re-run. The Figma design addresses A-01 (44 pt selection hit area with a "2 of 2 selected" summary), H-05 (the "Save 2 items" footer with a destination summary), M-07 (per-destination permission rows), M-08 (the map gated behind "Show map") and L-02 (a recents empty state). Treat the remaining audit findings as historical until they are re-verified.
- `docs/MOTION_IMPLEMENTATION.md` describes the current motion system, which this plan keeps.

## 6. Migration-specific risks

| # | Risk | Impact | Mitigation |
|---|---|---|---|
| R1 | Custom fonts (Newsreader, DM Sans) need bundled files and `UIAppFonts` in `AppInfo.plist` | Project config change, plus Dynamic Type scaling | Approval gate D1. Use `Font.custom(_:size:relativeTo:)` and test at AX5 |
| R2 | Figma uses **Lucide** icons, not SF Symbols | License attribution and no Dynamic Type or weight matching | Decision D2. Recommend SF Symbol equivalents |
| R3 | Raster Alpine-lake illustrations (Morning, Midnight, arrival variants) | App size, dark variants, Reduce Transparency | Export at 2x/3x as appearance-aware image sets; the image is decorative, so hide it from VoiceOver |
| R4 | `ProcessingView` forces dark mode, while Figma has Morning and Night processing | Visual mismatch | Remove the forced scheme in M4 |
| R5 | Figma hides the native nav bar (custom circular back/close controls, serif large titles) | Losing the swipe-back gesture or accessibility | Keep `NavigationStack` pushes. Restyle through toolbar items and keep the interactive pop gesture working |
| R6 | Review source-text highlighting needs the *time phrase* per draft, but drafts only carry `sourcePhrase` | A persistence or data-contract change | Decision D5 |
| R7 | New features in Figma: onboarding tour/practice, Appearance override, quick time correction, Share guide | Scope creep and behavior change | Decisions D3, D4, D6, D7. Separate gated milestones |
| R8 | `UIPasteControl` styling limits (font and label) | Paste button can't exactly match Figma | Accept the system label and font, and match only color and corner radius |
| R9 | The `AppFlowCoordinator` is large (871 lines) | Accidental logic edits | UI work must not edit the coordinator except to add approved, read-only computed properties |
