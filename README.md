<div align="center">

# Zuvano

**Turn conversation content into Calendar events and Reminders, on-device, with you in control.**

A native iOS app that takes content you provide, understands it privately on-device, and turns useful parts of it into Calendar events and Reminders. You review every proposed action before anything is created.

<br>

![iOS](https://img.shields.io/badge/iOS-26%2B-black?style=flat-square&logo=apple)
![Swift](https://img.shields.io/badge/Swift-6-F05138?style=flat-square&logo=swift)
![Status](https://img.shields.io/badge/status-MVP%20complete-green?style=flat-square)
![Privacy](https://img.shields.io/badge/privacy-On--device-green?style=flat-square)

<br>

</div>

---

## What is Zuvano?

A lot of useful information gets buried in conversations.

Someone sends you a meeting time. A friend asks you to pick something up on Thursday. A message includes a follow-up task you do not want to forget. The information is already there, but getting it into Calendar or Reminders usually means doing the work yourself.

You read the message, figure out what matters, switch apps, and type everything in again. It is easy to miss something.

Zuvano is built around that small but annoying gap.

You give it the content you want it to look at, either by pasting text, choosing a screenshot, or using the Share Sheet. Zuvano processes that content on-device and proposes structured **Action Drafts**. You can open a draft, skip it, or add it.

Nothing is added to Calendar or Reminders just because the model suggested it. The final action is always yours.

Zuvano does not try to be another chatbot or conversation archive. It is a focused pipeline that takes content you choose and helps turn it into native iOS actions.

---

## ✨ Why Zuvano?

There are already plenty of apps that can work with text. The problem is that most of them are solving a different problem.

- **Chatbots and AI assistants** are built around conversation. Zuvano is built around extracting actionable items and getting them into the native apps you already use.
- **Notes and task apps** usually start after you have decided what needs to be saved. Zuvano starts with the conversation itself.
- **Cloud AI wrappers** require sending your content to a remote service. Zuvano's core processing is designed to stay on-device.

The interesting part of Zuvano is the pipeline between understanding something and actually doing something with it:

**conversation → extraction → understanding → intent → user-actionable filter → Action Draft → review → add → native execution**

There is an important boundary in that pipeline:

**AI proposes. You add.**

An extracted intent is not an execution command. An Action Draft is still just a proposal. Calendar or Reminders are only touched after you explicitly add the draft. The review button is Add, not a silent confirm.

The app stays on a small native stack: SwiftUI, Observation, Swift Concurrency, SwiftData, Vision, Foundation Models, EventKit, and MapKit for the detail map.

---

## 🚧 Project Status

Zuvano is a native iOS product. The capture, understanding, review, and EventKit loop is implemented, including Share Sheet handoff and launch recovery. EventKit failure handling covers typed failures and writable calendar and list resolution. The current UI is the card review, with Settings and Recents. A distribution archive still needs a development team, and Share Sheet plus Calendar/Reminders still need device QA.

| Area | Status | Notes |
|---|---|---|
| Product definition | ✅ Complete | `docs/00_PROJECT_CONTEXT.md`, `docs/01_PRODUCT_SPEC.md` |
| Feature specification | ✅ Complete | `docs/04_FEATURE_SPEC.md` |
| System architecture | ✅ Complete | `docs/02_SYSTEM_ARCHITECTURE.md` |
| Data model | ✅ Complete | `docs/03_DATA_MODEL.md` |
| Technical decisions | ✅ Complete | `docs/05_TECHNICAL_DECISIONS.md` |
| UI/UX specification | ✅ Written | `docs/UI_UX_INSTRUCTIONS.md`. Current screens go past that inventory |
| Implementation notes | ✅ | `docs/7_DAY_BUILD_ROADMAP.md` and `docs/build-log/` |
| iOS app / Xcode project | ✅ | `Zuvano/Zuvano.xcodeproj` |
| Home / Capture | ✅ | Paste, Scan Screenshot, Enter Text, Settings, Recents |
| Intake + OCR pipeline | ✅ | SwiftData, Vision OCR, stepped processing + failure UI |
| On-device understanding | ✅ | Foundation Models, source grounding, fallback, `ScheduleParser` |
| Action Drafts + Review | ✅ | Card review, detail, edit, source text, skip, add |
| EventKit execution | ✅ | Calendar events + Reminders after you add an item |
| Share Extension | ✅ | App Group handoff + `zuvano://` deep link |
| Recents + Settings | ✅ | Local created-item list; Calendar/Reminders access status |
| Automated tests | ✅ | Swift Testing suites + template UI tests |
| App Store / archive | 🟡 Blocked on signing | App Group entitlements need a dev team |

### What works today

**Capture & intake**

- **Paste** authorized text via system `UIPasteControl` (no direct clipboard reads)
- **Scan Screenshot** via `PhotosPicker` starts image intake
- **Enter Text** from Home
- **Settings** shows Calendar and Reminders authorization and opens the system Settings app
- **Share Sheet** (`ZuvanoShare`): text or image handoff into the main app via App Group + URL scheme

**Processing & understanding**

- **Processing** shows the current stage (reading, understanding, preparing) and a short ready state before review
- **Vision OCR** for screenshots (unit-tested with stubs; real-device quality is not formally benchmarked)
- **OCR failure** recovery: Try Again, Enter Text, Discard
- **On-device understanding** via Foundation Models. Model spans are checked against the source text before they become intents (`groundedIntents`)
- **Fallback** when Foundation Models is unavailable, including `ConversationPlan` for a small set of scheduling exchanges
- **`ScheduleParser`** resolves weekday, date, and clock expressions for both the model path and the fallback
- **User-actionable filter** drops other people's commitments, questions, hypotheticals, and MVP follow-ups

**Review & execution**

- **Action Draft generation** maps intents to calendar events and reminders and persists them in SwiftData
- **Action Review** is a card list (`FoundItemCard`). Skip and restore stay on the card. Add sends every includable draft
- **Action detail** is a push (`ActionDetailView`): edit, source text, create, retry. A location string can be geocoded with MapKit for a map on that screen
- **EventKit create** after you add an item: permission cover, then the system prompt, persist `executing`, write to Calendar or Reminders, persist `executed` or a typed `failed` with Retry
- **Close / Done** returns home only when every draft is terminal. Otherwise Zuvano asks before discarding the conversation
- **Launch recovery** for interrupted intakes, stuck execution (`executing` without a native id becomes failed/interrupted), and share handoff ingest
- **Recents** on Home stores up to 20 created items in `UserDefaults` (title, when, location, kind). Editing or deleting a recent row changes that local list only. It does not edit or delete the Calendar or Reminders item

**Quality & privacy**

- SwiftData store under Application Support with backup exclusion (best-effort)
- Haptics, Reduce Motion-aware transitions, adaptive backgrounds for transparency and contrast
- Review still exposes skip, restore, and add as real controls, not color-only state

### Still needs device validation

Physical iPhone runs for Share Sheet end-to-end, Calendar/Reminders permission edge cases, Light/Dark/Dynamic Type/VoiceOver matrix, and signed Release archive with App Group.

---

## 🧠 How It Works

For each piece of content, Zuvano follows the same basic pipeline:

```mermaid
flowchart TD
    A[User provides content<br/>text / image / share] --> B[Extraction<br/>OCR or passthrough]
    B --> C[On-device understanding<br/>Foundation Models or fallback]
    C --> D[Candidate intents]
    D --> E[User-actionable filter]
    E --> F[Action Drafts<br/>editable proposals]
    F --> G[Action Review<br/>edit · skip · add]
    G --> H{User adds?}
    H -->|No| I[Skip or discard]
    H -->|Yes| J[EventKit<br/>Calendar / Reminders]
    J --> K[Per-draft result<br/>created or retry]
```

The important part is what happens between the model and EventKit.

AI output is treated as input to the system, not as permission to perform an action. Zuvano checks model spans against the source text, filters the remaining intents, and turns the actionable ones into drafts. Only after you tap Add does `DraftExecutionService` talk to EventKit.

---

## 🏗️ Architecture

Zuvano uses a **modular pipeline coordinated by a single orchestrator**. Presentation stays in SwiftUI; EventKit is isolated behind execution services.

```mermaid
flowchart TB
    subgraph Presentation["Presentation"]
        UI[SwiftUI + Observation]
        COORD[AppFlowCoordinator]
        ROUTE[ZuvanoRoute]
    end

    subgraph Orchestration["Orchestration"]
        ORCH[IntakePipeline]
    end

    subgraph Pipeline["Pipeline services"]
        OCR[TextExtractor · Vision]
        UNDER[UnderstandingEngine · grounding]
        NORM[ScheduleParser · IntentNormalizer · DraftMapper]
        VAL[DraftValidator]
        EXEC[DraftExecutionService · EventKit]
    end

    subgraph Share["Share handoff"]
        EXT[ZuvanoShare extension]
        HAND[ShareHandoffStore]
    end

    subgraph Persistence["Persistence"]
        STORE[ActionStore · SwiftData]
        TEMP[TemporaryImageStore]
        RECENT[RecentActionStore · UserDefaults]
    end

    UI --> COORD
    UI --> ROUTE
    COORD --> ORCH
    COORD --> RECENT
    COORD --> EXEC
    COORD --> HAND
    EXT -.-> HAND
    ORCH --> OCR
    ORCH --> UNDER
    ORCH --> NORM
    ORCH --> VAL
    ORCH <--> STORE
    ORCH <--> TEMP
```

### Major components

| Component | Responsibility | Status |
|---|---|---|
| **Presentation** | SwiftUI views render state. `AppFlowCoordinator` owns flow. `ZuvanoRoute` pushes Settings, Recents, detail, edit, and source text | ✅ |
| **IntakePipeline** | Import, extract, understand, draft, review, retry, recovery | ✅ |
| **TextExtractor** | Passthrough text + Vision OCR for images | ✅ |
| **UnderstandingEngine** | On-device intent extraction. Foundation Models output is grounded to the source text, then falls back when needed | ✅ |
| **ScheduleParser** | Shared English date and time parsing for the model path and the fallback | ✅ |
| **UserActionableFilter** | Drops non-user intents before draft generation | ✅ |
| **IntentNormalizer** | Turns parsed expressions into draft dates and marks ambiguity | ✅ |
| **DraftMapper / DraftValidator** | Intent to draft mapping and field validation | ✅ |
| **ActionStore** | SwiftData `@ModelActor` for Intake and Action Draft state | ✅ |
| **TemporaryImageStore** | Temp image files until OCR succeeds | ✅ |
| **RecentActionStore** | Capped local list of items you already created | ✅ |
| **DraftExecutionService** | Permissions + EventKit create after you add an item | ✅ |
| **ShareHandoffStore** | App Group ingest + stale cleanup | ✅ |
| **ZuvanoShare** | Capture-only Share Extension | ✅ |

### Important design decisions

- **Intake processing is separate from draft execution.** Intake state covers ingestion through ready-for-review. Confirmation and EventKit state belong to Action Drafts.
- **Intent and Action Draft are different things.** Only user-actionable intents become drafts.
- **Retries start from the failed stage.** OCR, understanding, draft generation, and EventKit each have their own retry boundary.
- **EventKit only in the execution layer.** `IntakePipeline` recovery repairs persisted state. It does not auto-create calendar items on relaunch.
- **Paste uses system authorization.** iOS 16+ blocks direct `UIPasteboard` reads. Paste goes through a visible `UIPasteControl`.
- **Model text has to appear in the source.** Grounding drops invented spans before draft generation.
- **Recents are not the intake.** They keep the title, time, location, and kind of something you already created. The conversation itself is still purged.
- **Sensitive content stays in-flight.** Purged after terminal completion or discard. It is not stored as a conversation archive.

More detail: [`docs/02_SYSTEM_ARCHITECTURE.md`](docs/02_SYSTEM_ARCHITECTURE.md), [`docs/03_DATA_MODEL.md`](docs/03_DATA_MODEL.md), [`docs/05_TECHNICAL_DECISIONS.md`](docs/05_TECHNICAL_DECISIONS.md).

---

## 🛠️ Tech Stack

| Technology | Purpose | In use |
|---|---|---|
| **Swift 6** | Application language, strict concurrency | ✅ |
| **SwiftUI** | Native iPhone UI | ✅ |
| **Observation** (`@Observable`) | `AppFlowCoordinator` state | ✅ |
| **Swift Concurrency** | Async pipeline, `@ModelActor`, `@concurrent` EventKit offload | ✅ |
| **SwiftData** | In-flight Intake persistence | ✅ |
| **Vision** | On-device OCR (`VNRecognizeTextRequest`) | ✅ |
| **UIKit** | `UIPasteControl` for authorized paste | ✅ |
| **Foundation Models** (iOS 26+) | On-device understanding | ✅ |
| **EventKit** | Calendar / Reminders after confirmation | ✅ |
| **PhotosPicker** | Screenshot import | ✅ |
| **MapKit** | Map on an action detail when a location string geocodes | ✅ |
| **App Groups** | Share Extension handoff | ✅ |

**Out of scope for the MVP:** third-party dependencies, external LLM APIs, backend services.

Deployment target: **iOS 26.0** minimum. Development and testing target: **iOS 27**.

---

## 📁 Project Structure

```text
Zuvano/
├── README.md
├── Zuvano/
│   ├── Assets.xcassets/
│   ├── Zuvano.xcodeproj
│   ├── Zuvano/
│   │   ├── App/                    # ZuvanoApp entry point
│   │   ├── Domain/                 # Source, IntakeSnapshot, Intent, ActionDraft types
│   │   ├── Extraction/             # TextExtracting, VisionTextExtractor
│   │   ├── Intelligence/           # UnderstandingEngine, grounding, ScheduleParser, filter
│   │   ├── Execution/              # DraftExecutionService, EventKit store adapter
│   │   ├── Orchestration/          # IntakePipeline, DraftMapper
│   │   ├── Validation/             # DraftValidator
│   │   ├── Persistence/            # IntakeRecord, ActionDraftRecord, ActionStore, ModelContainer
│   │   ├── Shared/                 # App Group constants, ShareHandoffStore
│   │   ├── Features/
│   │   │   ├── App/                # AppFlowCoordinator, RootView, ZuvanoRoute
│   │   │   ├── Home/               # HomeView, ZuvanoPasteControl
│   │   │   ├── Processing/         # ProcessingView, step illustration
│   │   │   ├── ActionReview/       # Cards, detail, edit, source text
│   │   │   ├── Permission/         # PermissionAccessView
│   │   │   ├── Recent/             # RecentActionStore and Home history UI
│   │   │   ├── Settings/           # Calendar and Reminders access
│   │   │   ├── PipelineFailure/    # Failure + retry
│   │   │   └── ManualTextEntry/    # Typed text when OCR cannot be used
│   │   └── DesignSystem/           # Colors, chrome, cards, type, spacing, haptics
│   ├── ZuvanoShare/                # Share Extension target
│   ├── ZuvanoTests/                # Swift Testing (pipeline, grounding, execution, handoff, recents)
│   └── ZuvanoUITests/              # Template UI tests
├── docs/                           # Frozen spec set + roadmap + build logs
│   ├── 00_PROJECT_CONTEXT.md
│   ├── 01_PRODUCT_SPEC.md
│   ├── 02_SYSTEM_ARCHITECTURE.md
│   ├── 03_DATA_MODEL.md
│   ├── 04_FEATURE_SPEC.md
│   ├── 05_TECHNICAL_DECISIONS.md
│   ├── UI_UX_INSTRUCTIONS.md
│   ├── 7_DAY_BUILD_ROADMAP.md
│   └── build-log/
│       ├── DAY_00_2026-09-17.md
│       ├── DAY_01_2026-09-18.md
│       ├── DAY_02_2026-09-18.md
│       ├── DAY_03_2026-09-21.md
│       ├── DAY_04_2026-09-22.md
│       ├── DAY_05_2026-09-22.md
│       ├── DAY_06_2026-09-24.md
│       ├── DAY_07_2026-09-24.md
│       └── DAY_08_2026-09-26.md
├── .agents/skills/                 # Project-local agent skills
└── .cursor/rules/                  # Build workflow rules
```

---

## 📚 Documentation

If you are new to the project, start here:

1. [`docs/00_PROJECT_CONTEXT.md`](docs/00_PROJECT_CONTEXT.md): what Zuvano is and is not
2. [`docs/01_PRODUCT_SPEC.md`](docs/01_PRODUCT_SPEC.md): requirements and MVP scope
3. [`docs/04_FEATURE_SPEC.md`](docs/04_FEATURE_SPEC.md): feature behavior
4. [`docs/02_SYSTEM_ARCHITECTURE.md`](docs/02_SYSTEM_ARCHITECTURE.md): system design
5. [`docs/03_DATA_MODEL.md`](docs/03_DATA_MODEL.md): data model and state machines
6. [`docs/05_TECHNICAL_DECISIONS.md`](docs/05_TECHNICAL_DECISIONS.md): technology choices
7. [`docs/UI_UX_INSTRUCTIONS.md`](docs/UI_UX_INSTRUCTIONS.md): original UI/UX specification

Implementation notes: [`docs/7_DAY_BUILD_ROADMAP.md`](docs/7_DAY_BUILD_ROADMAP.md)

---

## 🗺️ Roadmap

| Day | Focus | Status |
|---|---|---|
| **0** | Product, architecture, data model, UI/UX | ✅ Complete |
| **1** | Xcode project, SwiftUI app shell, Home / Capture | ✅ Complete |
| **2** | Intake, OCR, extraction pipeline | ✅ Complete |
| **3** | On-device understanding, intent extraction, user-actionable filter | ✅ Complete |
| **4** | Action Drafts, Action Review | ✅ Complete |
| **5** | EventKit execution, permissions, recovery | ✅ Complete |
| **6** | Share Extension, polish, integration | ✅ Complete |
| **7** | Hardening, visual/a11y QA, release candidate | ✅ Complete (simulator) |
| **8** | EventKit reliability, execution state safety | ✅ In repo |
| **After 8** | Card review, Settings, Recents, schedule parsing, model grounding | ✅ In the app |

`docs/UI_UX_INSTRUCTIONS.md` is the written UI spec. The screens in the app go past that inventory.

---

## 🔒 Privacy

Privacy is part of the architecture, not a separate feature added later.

- Conversation content is processed **on-device**. Zuvano does not send it to a backend or an external LLM.
- The core flow does not use API keys or telemetry.
- Raw images are kept only until OCR succeeds.
- Extracted text is kept while it is needed for review and retry, then purged. It is not stored as a browsable conversation archive.
- **Recents** keep the title, when, location, and kind of items you created, capped at 20, in `UserDefaults`. They do not keep the source message. Changing a recent row does not change Calendar or Reminders.
- A location on the action detail screen can be sent to MapKit geocoding so the screen can show a map. That is separate from the understanding pipeline.
- SwiftData application data is stored under Application Support with **backup exclusion** on the Zuvano store directory (best-effort).
- Paste uses Apple's `UIPasteControl`. Clipboard content is only read after you tap Paste and iOS authorizes access.
- Calendar and Reminder items created through EventKit can sync through the user's Apple accounts in the normal way.

More detail: [`docs/00_PROJECT_CONTEXT.md`](docs/00_PROJECT_CONTEXT.md) §15, [`docs/01_PRODUCT_SPEC.md`](docs/01_PRODUCT_SPEC.md) §21.

---

## 🚫 What Zuvano Is Not

Zuvano is not trying to replace your messaging app, notes app, task manager, or calendar.

It is also not a chatbot, conversation archive, memory system, background monitor, or cloud AI wrapper.

Zuvano does not read private conversations from other apps. It does not scrape messages. It does not automatically execute an action because an AI model suggested one. The Recents list is a short record of items you already added, not a transcript of what you imported.

The user chooses the content, reviews the proposed actions, and decides what gets created.

---

## 🛠️ Getting Started

### Requirements

- Xcode with iOS 26+ SDK (iOS 27 recommended for development)
- iPhone Simulator or physical iPhone running iOS 26+
- For Share Extension + App Group on device: Apple Developer signing with the `group.com.zuvano.app` entitlement

### Build and run

```bash
cd Zuvano
open Zuvano.xcodeproj
```

Select an iPhone Simulator (or a connected device), then **Product → Run** (⌘R).

### Run tests

```bash
cd Zuvano
xcodebuild -scheme Zuvano \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  test
```

Or run **ZuvanoTests** from Xcode (⌘U).

### Source of truth

The `docs/` specification set governs implementation. If two documents disagree, use this resolution order:

**Product → Feature → Architecture → Technical decisions → UI/UX instructions**
