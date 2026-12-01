# Zuvano reliability benchmark

The benchmark runs the app's Vision extractor, SwiftData intake store, understanding engine, normalizer, mapper and review validator. The runner stops at the draft review boundary. An opt-in simulator test covers confirmed native writes and crash recovery separately.

## Semantic evaluation

The [semantic evaluation report](SEMANTIC_REPORT.md) covers the follow-up work on ownership, status, field grounding and engine selection. Run `eval/run-semantics.sh /tmp/zuvano-semantic-comparison` with a fresh output path. It builds both revisions and exercises each engine directly and through the production selector. The pre-change executable is also available with `eval/build-baseline.sh /tmp/zuvano-before-semantics pre-semantic`.

The original 200 cases now serve as historical regressions. The 20 text-only scenarios in `semantic-holdout` were opened during development and used for iteration. The 32 scenarios in `semantic-blind` were held back for the two individual engines. A further 24 in `semantic-release` evaluated the first production selector. The last 20 in `semantic-final` were sealed ahead of the independent-proposal verifier and evaluated through the final default selector. All scenarios are synthetic and use the same reference clock. The scorer accepts `--require-all` to check every expected primary, alternate and repeat ID before publishing results. Composite traces record both the requested selector and the engine that returned each result.

The four reported scheduling conversations live in [conversation-regressions](conversation-regressions/dialogues.txt). This is a development regression set. To replay text, OCR and share handoff with the production selector, run the following from the repository root.

~~~sh
eval/build.sh Zuvano/Zuvano /tmp/zuvano-conversation-check
TZ=UTC /tmp/zuvano-conversation-check eval/conversation-regressions composite all > /tmp/zuvano-conversations.jsonl
python3 -B eval/score.py eval/conversation-regressions /tmp/zuvano-conversations.jsonl --require-all
~~~

## Corpus

- [Held-out](held-out) contains 200 individually written scenarios and 167 expected actions. The ten groups cover conversation, email, screenshots, multiple actions, ambiguity, scheduling, corrections, OCR errors, non-actionable text and embedded instructions. [held-out.sha256](held-out.sha256) freezes both inputs and expected outcomes.
- [Development](development) contains 24 separate cases. The dated-command and written-duration fixes came from this split. The interrupted-write fix came from an independent execution test.
- All records are synthetic. Screenshot cases render text into JPEGs and call Vision. They include wrapped lines, chat and status metadata, a blank image, a rotated image, a sloped image and compressed text. Shared cases round-trip through the app's handoff file reader and writer. A signed host-to-extension launch is outside these checks.

Each row holds an ID, a source, expected actions and source text. Fields use pipes. A literal backslash followed by n represents a line break. Multiple expected actions use semicolons. Each action gives an intent class, title anchors, and a start and optional end. M is meeting, R is an explicit reminder, T is task, and C is commitment. The dash marks an undated action or an empty action list, depending on its field. A question mark marks timing that should remain unresolved. The fixed reference is Wednesday, November 25, 2026 at 12:00 UTC.

## Run

Use Xcode 27.2 or newer on an Apple Silicon Mac. Foundation Models runs require an enabled, available Apple Intelligence model. The executable exits with status 69 when the model is unavailable. The fallback path requires Vision and SwiftData.

Run the complete comparison serially from the repository root with eval/run.sh and a new output directory. For individual engines and shards, use these commands.

~~~sh
shasum -a 256 -c eval/held-out.sha256
python3 -B -m unittest discover -s eval -p 'test_*.py'
eval/build-baseline.sh /tmp/zuvano-before
eval/build.sh Zuvano/Zuvano /tmp/zuvano-after

TZ=UTC /tmp/zuvano-before eval/held-out fallback all > /tmp/before-fallback.jsonl
TZ=UTC /tmp/zuvano-before eval/held-out foundationModels all > /tmp/before-foundation.jsonl
TZ=UTC /tmp/zuvano-after eval/held-out fallback all > /tmp/after-fallback.jsonl
TZ=UTC /tmp/zuvano-after eval/held-out foundationModels all > /tmp/after-foundation.jsonl

python3 eval/score.py eval/held-out /tmp/after-foundation.jsonl --require-complete
~~~

Use the development directory in place of the held-out directory for iteration. The baseline builder reverses the two interpretation changes in a temporary app source tree. Both revisions use the same injectable clock. The benchmark calls each engine directly through the real pipeline, so the app's production engine selection cannot silently substitute the other engine. The trace records the engine reported by the result and all errors.

The modes are primary, consistency, stability and all. The last two optional arguments select a half-open case index range in file order. For example, run all 20 OCR-error cases with the all mode and index arguments 140 160. This also supports resuming a failed run from a fresh shard, with one JSONL record per unique case, variant and attempt. The full benchmark runs 264 rows per engine and revision. Run revisions serially for controlled latency comparisons.

The executable logs only the scenario and outputs needed for scoring. Use the supplied synthetic cases for shareable traces. The test suite stores working data in memory and writes only transient image and handoff files.

## Scoring

- Intent gate accuracy compares the presence of a user-action candidate with the gold action list. Exact intent class counts matching candidate phrases and checks their annotated class.
- The scorer pairs expected actions to drafts one-to-one using case- and accent-insensitive title words. It reports extra and missed actions and checks the Calendar versus Reminders kind. Lexical scoring has limited synonym coverage.
- Temporal accuracy checks the start and end to the second, the all-day flag, and validation for unresolved schedules. It reports accuracy among matched actions and coverage across all expected actions. The blank image is expected to report an OCR failure and create zero drafts.
- Unsupported timing, unsupported source or entity wording, and drafts on non-actionable cases are reported separately as hallucination indicators. A phrase can be present in the source and still be incorrectly attributed.
- Consistency compares the first 24 nonblank shared or image cases with paste, including cases where both outputs are wrong. Stability compares three fresh runs for the first two scenarios in each group. Both compare status, normalized title, action kind, dates, all-day and ambiguity flags, location and person.
- Inference and pipeline latency report median and nearest-rank p95 for successful engine invocations. Pipeline latency includes source materialization and SwiftData work through review. Failed invocations remain visible in the trace. Simulator and Mac timings do not estimate iPhone latency.

## Simulator EventKit verification

~~~sh
eval/native-eventkit.sh /tmp/zuvano-native-eventkit.xcresult
~~~

The script creates a disposable booted simulator, builds the test host, grants Calendar and Reminders access on that simulator and enables the opt-in suite. Tests use uniquely named local records and verify that two retry requests after recovery leave exactly one native record. Cleanup removes the fixture item and disposable simulator. A simulator authorization grant checks the write path, while the permission prompt and physical-device behavior require separate verification.
