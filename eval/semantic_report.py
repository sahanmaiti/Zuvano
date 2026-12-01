#!/usr/bin/env python3
"""Compare complete paired runs. Each row is independently scored from its JSONL."""
import argparse
import json
from collections import Counter
from pathlib import Path

from score import score


def comparison(data):
    counts = data["counts"]
    cross = data["crossInput"]
    repeats = data["repeatability"]
    latency = data["latencyMs"]["inferenceMs"]
    timed = f'{latency["median"]:,.2f} / {latency["p95"]:,.2f}' if latency else "—"
    return (
        f'{counts["casesExact"]}/{counts["cases"]}',
        f'{data["intentGatePct"]:.1f}%',
        f'{data["actionPrecisionPct"]:.1f}%',
        f'{data["actionRecallPct"]:.1f}%',
        f'{counts["falsePositives"]} / {counts["falseNegatives"]}',
        f'{counts["negativeWithDrafts"]}/{counts["nonactionableCases"]}',
        f'{counts["temporalMatches"]}/{counts["typedMatches"]}',
        f'{cross.get("same", 0)} / {cross.get("bothCorrect", 0)} / {cross.get("compared", 0)}',
        f'{repeats.get("stable", 0)}/{repeats.get("compared", 0)}',
        timed,
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    args = parser.parse_args()
    fixtures = Path(__file__).resolve().parent
    print("# Semantic benchmark measurements")
    matrix = {
        "held-out": ("foundationModels", "fallback"),
        "semantic-blind": ("foundationModels", "fallback", "composite"),
        "semantic-release": ("composite",),
        "semantic-final": ("composite",),
    }
    for corpus, expected_engines in matrix.items():
        print(f'\n## {corpus}\n')
        print("| Engine and revision | Exact | Intent gate | Precision | Recall | FP / FN | Negatives with drafts | "
              "Timing correct / matched | Pairs identical / both correct / total | Stable triples | Inference ms p50 / p95 |")
        print("|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|")
        summaries = []
        scored = {}
        for engine in expected_engines:
            pair = [args.directory / corpus / f"{r}-{engine}.jsonl" for r in ("before", "after")]
            for revision, path in zip(("before", "after"), pair):
                result = score(fixtures / corpus, path, require_all=True)
                if result["engine"] != engine:
                    raise ValueError(f"Unexpected engine in {path}")
                scored[engine, revision] = result, path
                label = f"{engine} {revision}"
                print("| " + " | ".join((label, *comparison(result))) + " |")
                counts = result["counts"]
                severity = Counter(f["severity"] for f in result["failures"])
                summaries.append(f'{label} had {result["observedRows"]} rows, {dict(severity)} failure counts, '
                                 f'{counts["createEnabledFalsePositives"]} create-enabled extras, '
                                 f'{counts["unsupportedTiming"]} unsupported dates, '
                                 f'{counts["ungroundedDrafts"]} lexically ungrounded drafts, '
                                 f'{counts["unexpectedErrors"]} unexpected errors. '
                                 f'Primary case engine usage was {result["engineUsage"]}.')
        for revision in ("before", "after"):
            engines = ("fallback", "foundationModels")
            if not all((e, revision) in scored for e in engines):
                continue
            failures = []
            review = []
            for engine in engines:
                result, path = scored[engine, revision]
                failures.append({row["id"] for row in result["failures"]})
                primary = (json.loads(line) for line in path.read_text().splitlines())
                review.append({row["id"]: bool(row["drafts"]) for row in primary
                               if row["variant"] == "original" and row["attempt"] == 1})
            size = len(review[0])
            agree = sum(review[0][k] == review[1][k] for k in review[0])
            summaries.append(f"In the {revision} revision the engines agreed on draft presence in "
                             f"{agree}/{size} cases. Both engines met the exact gold outcome in "
                             f"{size - len(failures[0] | failures[1])}/{size} cases.")
        for summary in summaries:
            print(f"\n- {summary}")
        print("\n### Remaining failure categories\n")
        print("| Route | Issue | Affected cases | Example IDs |")
        print("|---|---|---:|---|")
        for engine in expected_engines:
            result, _ = scored[engine, "after"]
            issues = {}
            for failure in result["failures"]:
                for issue in failure["issues"]:
                    issues.setdefault(issue, []).append(failure["id"])
            for issue, ids in sorted(issues.items(), key=lambda pair: -len(pair[1])):
                print(f"| {engine} | {issue} | {len(ids)} | {', '.join(ids[:4])} |")


if __name__ == "__main__":
    main()
