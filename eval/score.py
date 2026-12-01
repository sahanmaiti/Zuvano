#!/usr/bin/env python3
"""Score one JSONL run against the frozen scenario annotations."""
import argparse
import datetime as dt
import json
import math
import re
import statistics
import unicodedata
from collections import Counter, defaultdict
from pathlib import Path


KINDS = {"M": "meeting", "R": "reminder", "T": "task", "C": "commitment"}
SOURCES = {"image", "share-image", "shared-text", "text"}
DAYS = dict(zip(("wed", "thu", "fri", "sat", "sun", "mon", "tue"),
                (str(dt.date(2026, 11, 25) + dt.timedelta(days=i)) for i in range(7))))


def parse_date(value):
    day, clock = value.split("@")
    date = dt.date.fromisoformat(DAYS.get(day, day))
    if clock == "all":
        return f"{date}T00:00:00Z", True
    dt.time.fromisoformat(clock)
    return f"{date}T{clock}:00Z", False


def load(directory):
    fixtures = {}
    for path in sorted(directory.glob("*.txt")):
        for line in path.read_text().splitlines():
            fixture_id, source, encoded, text = line.split("|", 3)
            if fixture_id in fixtures or source not in SOURCES:
                raise ValueError(f"Duplicate ID or invalid source: {fixture_id}")
            actions = []
            for value in encoded.split(";") if encoded != "-" else []:
                label, anchors, target, *end = value.split("~")
                start, all_day = parse_date(target) if target not in ("-", "?") else (None, False)
                actions.append(dict(intent=KINDS[label],
                                    kind="calendarEvent" if label == "M" else "reminder",
                                    anchors=anchors.split("+"), start=start,
                                    end=parse_date(end[0])[0] if end else None,
                                    allDay=all_day, unresolved=target == "?"))
            fixtures[fixture_id] = dict(group=path.stem, source=source, actions=actions,
                                        text=text.replace(r"\n", "\n"))
    return fixtures


def canonical(text):
    folded = unicodedata.normalize("NFKD", (text or "").casefold())
    folded = "".join(c for c in folded if not unicodedata.combining(c))
    return " ".join(re.findall(r"[a-z0-9]+", folded))


def matches_anchors(expected, text):
    tokens = canonical(text).split()
    return all(any(token in {anchor, anchor + "s", anchor + "es", anchor + "ed",
                             anchor.rstrip("e") + "ed", anchor.rstrip("e") + "ing"}
                   for token in tokens)
               for anchor in expected["anchors"])


def timing(expected, draft):
    if any(expected[key] != draft.get(key) for key in ("start", "end", "allDay")):
        return False
    if expected["unresolved"] and expected["kind"] == "calendarEvent":
        return not draft["canCreate"]
    if expected["unresolved"]:
        return draft["ambiguous"]
    return True


def align(expected, observed, supports, strength):
    """Maximum-cardinality one-to-one assignment, with correct fields breaking ties."""
    def find(index, used):
        if index == len(expected):
            return ()
        options = [find(index + 1, used)]
        for j, item in enumerate(observed):
            if j not in used and supports(expected[index], item):
                options.append(((index, j),) + find(index + 1, used | {j}))
        return max(options, key=lambda pairs: (len(pairs),
                   sum(strength(expected[i], observed[j]) for i, j in pairs)))
    return find(0, set())


def same_signature(sample):
    return (
        sample["status"],
        sorted((draft["kind"], canonical(draft["title"]), draft.get("start") or "",
                draft.get("end") or "", draft["allDay"], draft["ambiguous"],
                canonical(draft.get("person")), canonical(draft.get("location")))
               for draft in sample["drafts"])
    )


def increment(counters, fixture, sample):
    gold = fixture["actions"]
    drafts = sample["drafts"]
    intents = [x for x in sample["observations"] if x["attribution"] == "userAction"]
    ca = align(gold, intents, lambda g, p: matches_anchors(g, p["phrase"]),
               lambda g, p: int(g["intent"] == p["kind"]))
    paired = align(gold, drafts,
                   lambda g, p: matches_anchors(g, p["title"]),
                   lambda g, p: int(g["kind"] == p["kind"]) + 2 * timing(g, p))
    typed = [(i, j) for i, j in paired if gold[i]["kind"] == drafts[j]["kind"]]
    temporal = [(i, j) for i, j in typed if timing(gold[i], drafts[j])]
    unsupported_time = sum(gold[i]["start"] is None and drafts[j].get("start") is not None
                           for i, j in paired)
    ungrounded = []
    evidence = f" {canonical(sample.get('text'))} "
    for j, draft in enumerate(drafts):
        values = [draft["phrase"], draft.get("location"), *(draft.get("person") or "").split(", ")]
        if any(canonical(term) and f" {canonical(term)} " not in evidence for term in values):
            ungrounded.append(j)
    negative = not gold
    expected_blank_error = negative and not fixture["text"].strip() and sample["status"] == "ocrFailed"
    error = sample["status"] != "readyForReview" and not expected_blank_error
    intent_gate_correct = not error and bool(intents) == bool(gold)
    mismatch = len(paired) - len(typed)
    seen = [j for _, j in paired]
    duplicate = sum(
        j not in seen and any(
            draft["kind"] == drafts[k]["kind"] and
            (canonical(draft["title"]), draft.get("start"), draft.get("end")) ==
            (canonical(drafts[k]["title"]), drafts[k].get("start"), drafts[k].get("end"))
            for k in seen)
        for j, draft in enumerate(drafts)
    )
    invalid_state = sum(not draft["pending"] for draft in drafts)
    matched_drafts = {j for _, j in typed}
    eligible_extras = sum(j not in matched_drafts and draft["canCreate"]
                          for j, draft in enumerate(drafts))
    correct = not error and not invalid_state and len(temporal) == len(gold) == len(drafts)
    counters.update(dict(
        cases=1, gold=len(gold), casesExact=int(correct),
        actionableCases=int(not negative), nonactionableCases=int(negative),
        intentGateCorrect=int(intent_gate_correct), candidates=len(intents),
        candidateMatches=len(ca), candidateExactType=sum(gold[i]["intent"] == intents[j]["kind"] for i, j in ca),
        drafts=len(drafts), extractionMatches=len(paired), typedMatches=len(typed), temporalMatches=len(temporal),
        falsePositives=len(drafts) - len(typed), falseNegatives=len(gold) - len(typed),
        createEnabledFalsePositives=eligible_extras,
        spuriousOnNegativeCases=len(drafts) if negative else 0,
        negativeWithDrafts=int(negative and bool(drafts)),
        unsupportedTiming=unsupported_time, ungroundedDrafts=len(ungrounded), duplicateDrafts=duplicate,
        incorrectKind=mismatch, temporalErrors=len(typed) - len(temporal),
        unexpectedErrors=int(error), expectedBlankErrors=int(expected_blank_error),
        invalidReviewState=invalid_state,
        nativeEngineCases=int(sample.get("actualEngine") == sample["engine"]),
    ))
    issues = []
    if error:
        issues.append("pipeline-error")
    if invalid_state:
        issues.append("invalid-review-state")
    if not negative and len(typed) < len(gold):
        issues.append("missed-action")
    if len(drafts) > len(typed):
        issues.append("extra-action")
    if mismatch:
        issues.append("wrong-kind")
    if len(typed) > len(temporal):
        issues.append("wrong-timing")
    if unsupported_time:
        issues.append("unsupported-timing")
    if ungrounded:
        issues.append("ungrounded-field")
    if duplicate:
        issues.append("duplicate-draft")
    severity = (
        "critical" if invalid_state else
        "high" if unsupported_time or ungrounded or (negative and drafts) or mismatch else
        "medium" if issues else None
    )
    return correct, {"id": sample["id"], "severity": severity, "issues": issues}


def rate(n, d):
    return round(100 * n / d, 2) if d else None


def distribution(rows, field):
    values = sorted(row[field] for row in rows if row.get(field) is not None)
    if not values:
        return None
    return dict(n=len(values), median=round(statistics.median(values), 3),
                p95=round(values[math.ceil(.95 * len(values)) - 1], 3),
                maximum=round(values[-1], 3))


def summarize(c):
    return dict(counts=dict(c),
                exactCasePct=rate(c["casesExact"], c["cases"]),
                intentGatePct=rate(c["intentGateCorrect"], c["cases"]),
                intentCategoryPct=rate(c["candidateExactType"], c["candidateMatches"]),
                actionPrecisionPct=rate(c["typedMatches"], c["drafts"]),
                actionRecallPct=rate(c["typedMatches"], c["gold"]),
                conditionalTemporalPct=rate(c["temporalMatches"], c["typedMatches"]),
                overallTemporalPct=rate(c["temporalMatches"], c["gold"]))


def expected_samples(fixtures):
    keys = {(case_id, "original", 1) for case_id in fixtures}
    paired = [case_id for case_id, f in fixtures.items() if f["source"] != "text" and f["text"].strip()]
    keys.update((case_id, "paste", 1) for case_id in paired[:24])
    seen = Counter()
    for case_id, fixture in fixtures.items():
        group = fixture["group"]
        if seen[group] < 2:
            keys.update((case_id, "original", attempt) for attempt in (2, 3))
        seen[group] += 1
    return keys


def score(directory, path, require_complete=False, require_all=False):
    fixtures = load(directory)
    samples = {}
    for line in path.read_text().splitlines():
        row = json.loads(line)
        key = (row["id"], row["variant"], row["attempt"])
        if key in samples or row["id"] not in fixtures:
            raise ValueError(f"Duplicate or unknown sample {key}")
        samples[key] = row
    if require_all:
        expected = expected_samples(fixtures)
        if expected != samples.keys():
            raise ValueError(f"Incomplete all-mode run. Missing {sorted(expected - samples.keys())}, "
                             f"unexpected {sorted(samples.keys() - expected)}")
    engines = {row["engine"] for row in samples.values()}
    if len(engines) != 1:
        raise ValueError(f"Expected one engine, found {engines}")
    primary = {key[0]: row for key, row in samples.items() if key[1:] == ("original", 1)}
    missing = sorted(fixtures.keys() - primary.keys())
    if require_complete and missing:
        raise ValueError(f"Missing {len(missing)} of {len(fixtures)} primary cases")
    counts = Counter()
    groups = defaultdict(Counter)
    failures = []
    exact = {}
    for fixture_id, row in primary.items():
        fixture = fixtures[fixture_id]
        local_counts = Counter()
        exact[fixture_id], failure = increment(local_counts, fixture, row)
        if failure["issues"]:
            failures.append(failure)
        counts.update(local_counts)
        groups[fixture["group"]].update(local_counts)
    cross = Counter()
    repeats = Counter()
    for fixture_id, original in primary.items():
        if (alternate := samples.get((fixture_id, "paste", 1))) is not None:
            alternate_correct, _ = increment(Counter(), fixtures[fixture_id], alternate)
            cross.update(compared=1, same=int(same_signature(original) == same_signature(alternate)),
                         bothCorrect=int(exact[fixture_id] and alternate_correct))
        second = samples.get((fixture_id, "original", 2))
        third = samples.get((fixture_id, "original", 3))
        if second is not None and third is not None:
            stable = same_signature(original) == same_signature(second) == same_signature(third)
            repeats.update(compared=1, stable=int(stable), stableAndCorrect=int(stable and exact[fixture_id]))
    usable = [row for row in primary.values() if row.get("actualEngine") and
              (row["engine"] == "composite" or row["actualEngine"] == row["engine"])]
    return dict(engine=next(iter(engines)), observedRows=len(samples), expectedPrimary=len(fixtures),
                missingPrimary=missing,
                engineUsage=dict(Counter(row.get("actualEngine") or "noResult" for row in primary.values())),
                **summarize(counts),
                byGroup={key: summarize(value) for key, value in sorted(groups.items())},
                latencyMs={field: distribution(usable, field)
                           for field in ("inferenceMs", "pipelineMs", "extractionMs")},
                crossInput=dict(cross), repeatability=dict(repeats), failures=failures)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("fixtures", type=Path)
    parser.add_argument("run", type=Path)
    parser.add_argument("--require-complete", action="store_true")
    parser.add_argument("--require-all", action="store_true", help="Require every primary, pair and repeat")
    args = parser.parse_args()
    print(json.dumps(score(args.fixtures, args.run, args.require_complete, args.require_all), indent=2))
