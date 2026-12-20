# Zuvano

An on-device iOS app that turns conversation content (pasted text, screenshots, shares) into Calendar events and Reminders. **AI proposes; the user confirms; EventKit executes.**

## Layout
- The Xcode project is at `Zuvano/Zuvano.xcodeproj`. Targets: `Zuvano` (app, iOS 26, iPhone), `ZuvanoShare` (UIKit share extension), `ZuvanoTests`, `ZuvanoUITests`.
- App code is in `Zuvano/Zuvano/`:
  - `Features/*`: SwiftUI screens.
  - `DesignSystem/*`: tokens and shared components.
  - `Features/App/AppFlowCoordinator.swift`: the single `@Observable` owner of flow, intake and drafts.
  - `Orchestration`, `Intelligence` (Foundation Models), `Extraction` (Vision), `Validation`, `Execution` (EventKit), `Persistence` (SwiftData), `Domain`.
- Contracts: `docs/00`–`05_*.md`. Architecture: `docs/02_SYSTEM_ARCHITECTURE.md`.
- UI migration work: `docs/UI-Migration/` (audit, Figma inventory, plan, verification).

## Boundaries
- Views render snapshots and call coordinator closures. They never touch EventKit, Vision, Foundation Models or SwiftData directly.
- Nothing is written to Calendar or Reminders without an explicit user confirmation.
- Never auto-retry a write with an unknown outcome (`.failed` + `.interrupted` with no native ID).
- Do not change the domain, persistence schema, pipeline, permission flow or share handoff during UI work without explicit approval.
- Do not change signing, entitlements, bundle IDs, deployment targets or `Info.plist` keys without approval.

## Build and test (run from `Zuvano/`; verified 2026-12-20, Xcode 27.2)
```sh
xcodebuild test -project Zuvano.xcodeproj -scheme Zuvano -destination 'platform=iOS Simulator,name=iPhone 17'
```
- Add `-only-testing:ZuvanoTests` (unit tests) or `-only-testing:ZuvanoUITests` (UI tests). Both are verified.
- Since M3 (2026-12-21) the full suite passes. The old `testTextReviewAndDiscard` failure, an ambiguous `Continue` query, went away when the button was renamed "Find plans".
- Unit tests write recents into the app's standard defaults, and a crashed UI run can leave a review session behind. Run `xcrun simctl uninstall <udid> com.zuvano.app` before UI runs that need a clean state.

## Conventions
- Swift 6, default `MainActor` isolation, strict concurrency `complete`. No third-party dependencies.
- SwiftUI with Observation, `NavigationStack(path:)` and `ZuvanoRoute` for pushes.
- Use `DesignSystem` tokens (`ZuvanoColors`, `ZuvanoTypography`, `ZuvanoSpacing`/`ZuvanoRadius`, `ZuvanoMotion`, `ZuvanoHaptics`). No hard-coded colors, fonts or sizes in feature views.
- Support Dynamic Type (custom fonts use `relativeTo:`), VoiceOver labels, 44 pt hit targets, Reduce Motion and light/dark.

## Figma implementation rules
- File `ZrgNcd72II3t9Rlzolz6J3`. Frame IDs are listed in `docs/UI-Migration/FIGMA_INVENTORY.md`, and Night frames mirror the Morning ones.
- Figma is the visual target. Repository behavior wins on any conflict: record the conflict and ask.
- Discard status-bar and home-indicator layers. Use native alerts, keyboard, `DatePicker` and `UIPasteControl`.
- Export assets from Figma into `Assets.xcassets`, and never reference temporary Figma URLs.
- Do not implement "Implementation checks" (§26) QA shortcuts.

## Before finishing a change
1. Build, then run the relevant tests (see `docs/UI-Migration/VERIFICATION_PLAN.md` §3). The suite must stay at or above baseline.
2. For UI changes, check light and dark, AX5 and Reduce Motion, and compare against the Figma frame on an iPhone 17 simulator.
3. Report what was and wasn't verified.

## Docs and commits
- Commit messages are short imperative sentences (for example, "Refine animations."). One milestone per commit.
- Do not commit, push or open PRs without approval.
- Record factual progress in `docs/build-log/`.
- Note: `.cursor/rules/zuvano-build-workflow.mdc` references `docs/UI_UX_INSTRUCTIONS.md`, which does not exist.
