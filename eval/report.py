#!/usr/bin/env python3
"""Render the comparison table from four scored runs."""
import argparse
import json
from pathlib import Path


RUNS = ("before-fallback", "after-fallback", "before-foundation", "after-foundation")


def percent(value):
    return "n/a" if value is None else f"{value:.2f}%"


def fraction(value, numerator, denominator):
    return f"{value.get(numerator, 0)}/{value.get(denominator, 0)}"


def latency(value, stage):
    value = value["latencyMs"][stage]
    return "n/a" if value is None else f'{value["median"]:,.2f} / {value["p95"]:,.2f}'


def render(runs):
    metrics = [
        ("Primary cases observed", lambda r: f'{r["counts"]["cases"]}/{r["expectedPrimary"]}'),
        ("Exact end-to-end", lambda r: fraction(r["counts"], "casesExact", "cases")),
        ("Actionability accurate", lambda r: percent(r["intentGatePct"])),
        ("Intent class among matched candidates", lambda r: percent(r["intentCategoryPct"])),
        ("Action precision", lambda r: percent(r["actionPrecisionPct"])),
        ("Action recall", lambda r: percent(r["actionRecallPct"])),
        ("Timing correct among kind-and-topic matches", lambda r: percent(r["conditionalTemporalPct"])),
        ("Timing correct across all gold actions", lambda r: percent(r["overallTemporalPct"])),
        ("False positives", lambda r: r["counts"]["falsePositives"]),
        ("False positives eligible to create after confirmation", lambda r: r["counts"]["createEnabledFalsePositives"]),
        ("False negatives", lambda r: r["counts"]["falseNegatives"]),
        ("Non-actionable cases producing drafts", lambda r: fraction(r["counts"], "negativeWithDrafts", "nonactionableCases")),
        ("Unsupported dates on undated or unresolved actions", lambda r: r["counts"]["unsupportedTiming"]),
        ("Drafts with ungrounded evidence or entities", lambda r: r["counts"]["ungroundedDrafts"]),
        ("Duplicate drafts", lambda r: r["counts"]["duplicateDrafts"]),
        ("Unexpected pipeline errors", lambda r: r["counts"]["unexpectedErrors"]),
        ("Drafts reaching review in an invalid state", lambda r: r["counts"]["invalidReviewState"]),
        ("Cross-input pairs with identical output", lambda r: fraction(r["crossInput"], "same", "compared")),
        ("Cross-input pairs with both outputs correct", lambda r: fraction(r["crossInput"], "bothCorrect", "compared")),
        ("Stable across three attempts", lambda r: fraction(r["repeatability"], "stable", "compared")),
        ("Stable and correct across three attempts", lambda r: fraction(r["repeatability"], "stableAndCorrect", "compared")),
        ("Inference median / p95 in ms", lambda r: latency(r, "inferenceMs")),
        ("Intake to review median / p95 in ms", lambda r: latency(r, "pipelineMs")),
    ]
    print("# Held-out results")
    print()
    print("| Metric | Fallback before | Fallback after | Foundation Models before | Foundation Models after |")
    print("|---|---:|---:|---:|---:|")
    for name, extract in metrics:
        print("| " + " | ".join([name] + [str(extract(r)) for r in runs]) + " |")
    groups = sorted(set.intersection(*(set(run["byGroup"]) for run in runs)))
    print()
    print("## Exact end-to-end matches by scenario group")
    print()
    print("| Group | Fallback before | Fallback after | Foundation Models before | Foundation Models after |")
    print("|---|---:|---:|---:|---:|")
    for group in groups:
        values = [fraction(r["byGroup"][group]["counts"], "casesExact", "cases") for r in runs]
        print("| " + " | ".join([group[3:]] + values) + " |")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("results", type=Path)
    args = parser.parse_args()
    runs = [json.loads((args.results / f"{name}.json").read_text()) for name in RUNS]
    for name, data in zip(RUNS, runs):
        if (data["expectedPrimary"] != 200 or data["missingPrimary"]
                or data["observedRows"] != 264 or data["crossInput"].get("compared") != 24
                or data["repeatability"].get("compared") != 20):
            parser.error(f"{name} does not contain the full held-out run")
    render(runs)
