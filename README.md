<div align="center">

# Zuvano

**Turn messages and screenshots into Calendar events and Reminders, privately on your iPhone.**

[Website](https://zuvano.pages.dev/) · [Privacy](https://zuvano.pages.dev/privacy-policy/) · [Support](https://zuvano.pages.dev/support/)

![iOS 26+](https://img.shields.io/badge/iOS-26%2B-141E35?style=flat-square&logo=apple)
![Swift 6](https://img.shields.io/badge/Swift-6-F15A3C?style=flat-square&logo=swift&logoColor=white)
![On-device AI](https://img.shields.io/badge/AI-on--device-204ADC?style=flat-square)
![Dependencies: none](https://img.shields.io/badge/dependencies-none-177653?style=flat-square)

<br>

<img src="docs/images/home.webp" width="24%" alt="Home screen with buttons to paste text, choose a photo or type text">
<img src="docs/images/processing.webp" width="24%" alt="Processing screen showing the steps while Zuvano finds plans">
<img src="docs/images/review.webp" width="24%" alt="Review screen with one event and one reminder found in a message">
<img src="docs/images/saved.webp" width="24%" alt="Confirmation that the event and the reminder were saved">

</div>

## What it does

Plans get made in chats: *"Dinner with Maya on Sunday at 7 PM. Remind me to call Nia tomorrow."* Getting them into your calendar still means switching apps and typing everything again.

With Zuvano you paste the message, pick a screenshot or use the share sheet. It finds the plans, works out the dates and shows you what it found. You edit, skip or save each one, and it appears in Apple Calendar or Reminders.

**The AI only proposes. Nothing is saved until you confirm it.**

- **Three ways in:** paste or type text, choose a screenshot, or share from another app.
- **Reads real conversations:** it separates your plans from other people's promises, questions and "maybe" talk.
- **Honest about uncertainty:** "around 7" is marked as approximate, and a missing start time has to be filled in before saving.
- **Private by design:** no account, no server, no analytics and no API keys. Conversation text is deleted once you finish. A place name goes to Apple Maps only if you tap **Show map**.
- **Made for everyone:** VoiceOver, Dynamic Type, Reduce Motion, and light and dark appearance.

<div align="center">
<br>
<img src="docs/images/home-dark.webp" width="24%" alt="Home screen in dark appearance with recently saved items">
<img src="docs/images/review-dark.webp" width="24%" alt="Review screen in dark appearance">
<img src="docs/images/detail-dark.webp" width="24%" alt="Event details in dark appearance">
<img src="docs/images/saved-dark.webp" width="24%" alt="Saved confirmation in dark appearance">
</div>

## How it works

```mermaid
flowchart LR
    A[Text, screenshot<br/>or share] --> B[Read<br/>Vision OCR]
    B --> C[Understand<br/>Foundation Models<br/>or offline parser]
    C --> D[Check<br/>evidence, ownership,<br/>dates]
    D --> E[Review<br/>edit, skip, confirm]
    E -->|only if confirmed| F[Save<br/>EventKit]
```

One coordinator owns the app's state. SwiftUI views only draw snapshots and send actions back. The AI, OCR, storage and EventKit each sit behind their own service, so the pipeline can be tested without a live model or a real calendar.

| Layer | Built with | Main types |
|---|---|---|
| Interface | SwiftUI, Observation, own design system | `AppFlowCoordinator`, `Features/`, `DesignSystem/` |
| Pipeline | Swift 6 strict concurrency | `IntakePipeline`, `DraftMapper`, `DraftValidator` |
| Understanding | Foundation Models, NaturalLanguage | `CompositeUnderstandingEngine`, `IntentNormalizer` |
| Reading images | Vision | `VisionTextExtractor` |
| Saving | EventKit | `DraftExecutionService`, `EventKitSaveWorker` |
| Storage | SwiftData | `ActionStore` (an actor) |
| Sharing | UIKit extension, App Group | `ShareHandoffWriter`, `ShareHandoffStore` |

## Engineering highlights

**The model has to show its evidence.** A small on-device model will happily turn a cancelled plan or an advert into an event. So every suggestion must match text in the message, and a second, separate model session checks whether it is really the reader's task and still current. Simple requests skip the model and use a fast offline parser, which is also the fallback when Apple Intelligence isn't available.

**A crash can't create duplicates.** If the app dies between saving an event and recording its ID, nobody knows whether the save worked. Zuvano never retries that on its own. It asks you to check Calendar first. A test simulates a crash at that exact point after a real EventKit save in the simulator, retries twice and confirms there is still only one item.

**Extraction quality is measured.** [`eval/`](eval) runs the app's real pipeline against synthetic conversations, emails, damaged screenshots and prompt-injection attempts. Test sets are locked with checksums before each comparison.

| Benchmark, before → after the evidence checks | Before | After |
|---|---:|---:|
| Unseen final set, exact results | 11 / 20 | **19 / 20** |
| Unseen final set, precision | 68% | **94%** |
| Unseen final set, recall | 88% | **94%** |
| 200-case set, model only: wrong suggestions on messages with no plan | 45 / 54 | **11 / 54** |
| 200-case set, model only: recall | **94%** | 84% |

The last row is the cost: a stricter model also misses more on the larger set. These numbers come from a Mac and synthetic data, not from field use. The [full report](eval/SEMANTIC_REPORT.md) covers the method and the remaining failures.

**Motion with a purpose.** Animations and haptics follow real events, never a timer pretending to be progress, and each has a Reduce Motion version. See [Motion and haptics](docs/design/MOTION.md).

## Run it

You need Xcode 27 or later and an iOS 26+ simulator or iPhone. There are no packages to install.

```sh
git clone https://github.com/sahanmaiti/Zuvano.git
cd Zuvano/Zuvano
open Zuvano.xcodeproj
```

Choose the **Zuvano** scheme and press ⌘R. To run on an iPhone, set your own signing team and App Group. Without Apple Intelligence, the app uses its offline parser.

```sh
# Unit and UI tests
xcodebuild test -project Zuvano.xcodeproj -scheme Zuvano \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

The suite has 201 unit tests and 15 UI tests, including accessibility audits. See [Testing](docs/TESTING.md).

## Project layout

```text
Zuvano/
├── Zuvano/          App: Features, DesignSystem, Intelligence, Execution, …
├── ZuvanoShare/     Share extension
├── ZuvanoTests/     Unit tests (Swift Testing)
└── ZuvanoUITests/   UI tests (XCTest)
docs/                Product spec, architecture, data model, decisions, design
eval/                Extraction benchmark, test sets and reports
```

Good places to start reading: [System architecture](docs/02_SYSTEM_ARCHITECTURE.md), [Technical decisions](docs/05_TECHNICAL_DECISIONS.md) and [Data model](docs/03_DATA_MODEL.md).

## Status

Version 1.0 is being prepared for the App Store. It has been tested on simulators; testing on physical iPhones is the main step left.

## Credits

Designed and built by [Sahan Maiti](https://github.com/sahanmaiti). Typefaces: Newsreader and DM Sans, under the SIL Open Font License.
