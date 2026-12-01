import unittest
from collections import Counter
from pathlib import Path

from score import expected_samples, increment, load


class ScorerTests(unittest.TestCase):
    def setUp(self):
        self.expected = dict(intent="meeting", kind="calendarEvent", anchors=["design", "review"],
                             start=None, end=None, allDay=False, unresolved=True)
        self.fixture = dict(text="Design review is Friday or Saturday.", actions=[self.expected])
        self.draft = dict(intent="meeting", kind="calendarEvent", title="Design review",
                          phrase=self.fixture["text"], allDay=False, ambiguous=True,
                          pending=True, canCreate=False)
        self.sample = dict(id="sample", engine="foundationModels", actualEngine="foundationModels",
                           status="readyForReview", text=self.fixture["text"], drafts=[self.draft],
                           observations=[dict(attribution="userAction", kind="meeting", phrase=self.fixture["text"])])

    def test_frozen_and_development_ids_are_disjoint(self):
        directory = Path(__file__).parent
        held = load(directory / "held-out")
        dev = load(directory / "development")
        self.assertEqual(200, len(held))
        self.assertEqual(24, len(dev))
        self.assertFalse(held.keys() & dev.keys())
        self.assertEqual(200, len({case["text"] for case in held.values()}))

    def test_blind_inputs_and_ids_are_distinct_from_all_diagnostics(self):
        root = Path(__file__).parent
        blind = load(root / "semantic-blind")
        for name in ("development", "held-out", "semantic-holdout"):
            other = load(root / name)
            self.assertFalse(blind.keys() & other.keys())
            self.assertFalse({f["text"] for f in blind.values()} & {f["text"] for f in other.values()})
        self.assertEqual(len(blind), len({f["text"] for f in blind.values()}))
        splits = ("development", "held-out", "semantic-holdout", "semantic-blind", "semantic-release", "semantic-final")
        ids = set()
        texts = set()
        for name in splits:
            cases = load(root / name)
            self.assertFalse(ids & cases.keys())
            unique = {f["text"] for f in cases.values()}
            self.assertEqual(len(unique), len(cases))
            self.assertFalse(texts & unique)
            ids.update(cases)
            texts.update(unique)

    def test_all_mode_requires_pairs_and_repeats_on_the_correct_ids(self):
        fixtures = {"x": dict(group="one", source="image", text="abc"),
                    "y": dict(group="one", source="text", text="def"),
                    "z": dict(group="one", source="image", text=" ")}
        keys = expected_samples(fixtures)
        self.assertEqual(len(keys), 8)
        self.assertIn(("x", "paste", 1), keys)
        self.assertIn(("y", "original", 3), keys)
        self.assertNotIn(("z", "paste", 1), keys)

    def test_unresolved_event_is_correct(self):
        counts = Counter()
        exact, _ = increment(counts, self.fixture, self.sample)
        self.assertTrue(exact)
        self.assertEqual(1, counts["temporalMatches"])

    def test_unfounded_clock_and_person_are_high_severity(self):
        self.draft.update(start="2026-11-27T16:00:00Z", canCreate=True, person="Someone")
        counts = Counter()
        exact, row = increment(counts, self.fixture, self.sample)
        self.assertFalse(exact)
        self.assertEqual(1, counts["unsupportedTiming"])
        self.assertEqual(1, counts["ungroundedDrafts"])
        self.assertEqual("high", row["severity"])

    def test_duplicates_cannot_share_one_gold_match(self):
        self.sample["drafts"].append(self.draft.copy())
        counts = Counter()
        exact, _ = increment(counts, self.fixture, self.sample)
        self.assertFalse(exact)
        self.assertEqual(1, counts["typedMatches"])
        self.assertEqual(1, counts["falsePositives"])
        self.assertEqual(1, counts["duplicateDrafts"])

    def test_an_unconfirmed_draft_cannot_be_replaced_by_an_executed_result(self):
        self.draft["pending"] = False
        counts = Counter()
        exact, row = increment(counts, self.fixture, self.sample)
        self.assertFalse(exact)
        self.assertEqual(1, counts["invalidReviewState"])
        self.assertEqual("critical", row["severity"])

    def test_an_unexpected_pipeline_error_is_not_a_clean_negative(self):
        self.fixture["actions"] = []
        self.sample.update(drafts=[], observations=[], status="aiExtractionFailed")
        counts = Counter()
        exact, _ = increment(counts, self.fixture, self.sample)
        self.assertFalse(exact)
        self.assertEqual(1, counts["unexpectedErrors"])
        self.assertEqual(0, counts["intentGateCorrect"])


if __name__ == "__main__":
    unittest.main()
