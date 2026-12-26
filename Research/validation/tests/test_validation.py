import json
import unittest
from pathlib import Path

from validation.bmi import body_mass_index
from validation.deidentify import deidentify
from validation.derived_composition import watson_body_water_percentage, wu_fat_outputs, wu_index_outputs
from validation.holdout import temporal_split
from validation.mifflin import mifflin_st_jeor_resting_energy
from validation.bmi_reference_weight import bmi_reference_weight
from validation.watson import watson_total_body_water
from validation.janssen import janssen_skeletal_muscle
from validation.matias import matias_fat_free_mass
from validation.mi_fit_stock import INPUT_OUTSIDE_RANGE, MISSING_INPUT, mi_fit_stock
from validation.metrics import paired_metrics, repeatability
from validation.trends import paired_differences, summarize
from validation.wu import wu_fat_free_mass
from validation.pairing import REFERENCE_OUTSIDE_WINDOW, load_fixture
from validation.report import INCONCLUSIVE_INSUFFICIENT_REFERENCE, build_report, evaluate_partition

FIXTURES = Path(__file__).resolve().parent.parent / "fixtures"


def session(timestamp, device, reference=None, reference_timestamp=None, condition="a"):
    entry = {"timestamp": timestamp, "device": device, "condition": condition}
    if reference is not None:
        entry["reference"] = reference
        entry["reference_timestamp"] = reference_timestamp or timestamp
    return entry


class MetricsTests(unittest.TestCase):
    def test_hand_checked_pairs_and_repeatability(self):
        result = paired_metrics([10.0, 12.0, 14.0, 12.0], [9.0, 12.0, 15.0, 10.0])
        self.assertEqual(result["n"], 4)
        self.assertAlmostEqual(result["bias"], 0.5)
        self.assertAlmostEqual(result["mae"], 1.0)
        self.assertAlmostEqual(result["bias_ci95"][0], -1.5540, places=3)
        self.assertAlmostEqual(result["bias_ci95"][1], 2.5540, places=3)
        repeated = repeatability({"a": [10.0, 12.0], "b": [5.0]})
        self.assertAlmostEqual(repeated["conditions"]["a"]["sd"], 1.4142135623730951)
        self.assertAlmostEqual(repeated["conditions"]["a"]["cv"], 1.4142135623730951 / 11.0)
        self.assertEqual(repeated["conditions"]["b"]["status"], "insufficient_readings")


class HoldoutTests(unittest.TestCase):
    def test_split_is_temporal_without_shuffling(self):
        shuffled = [session(f"2026-01-0{day}T07:00:00Z", 1.0) for day in (5, 1, 4, 2, 3)]
        development, holdout = temporal_split(shuffled, 0.6)
        self.assertEqual([s["timestamp"][8:10] for s in development], ["01", "02", "03"])
        self.assertEqual([s["timestamp"][8:10] for s in holdout], ["04", "05"])

    def test_insufficient_reference_is_inconclusive_without_metrics(self):
        fixture = load_fixture(FIXTURES / "sparse_reference.json")
        holdout = build_report(fixture)["holdout"]
        self.assertEqual(holdout["status"], INCONCLUSIVE_INSUFFICIENT_REFERENCE)
        self.assertNotIn("paired", holdout)
        self.assertEqual(holdout["coverage"]["excluded_by_reason"], {"missing_reference": 8})


class PairingTests(unittest.TestCase):
    def test_reference_outside_window_is_excluded_with_reason(self):
        sessions = [
            session("2026-01-01T07:00:00Z", 70.0, 70.0, "2026-01-01T07:01:00Z"),
            session("2026-01-02T07:00:00Z", 70.0, 70.0, "2026-01-02T08:00:00Z"),
        ]
        eligible, coverage = evaluate_partition(sessions, 300)
        self.assertEqual(len(eligible), 1)
        self.assertEqual(coverage["excluded_by_reason"], {REFERENCE_OUTSIDE_WINDOW: 1})


class BodyMassIndexParityTests(unittest.TestCase):
    def test_reference_matches_shared_fixture(self):
        with open(FIXTURES / "bmi_cases.json", encoding="utf-8") as handle:
            cases = json.load(handle)["cases"]
        for case in cases:
            computed = body_mass_index(case["weight_kg"], case["height_cm"])
            if case["expected_bmi"] is None:
                self.assertIsNone(computed, case["id"])
                self.assertIsNotNone(case["unavailable_reason"], case["id"])
            else:
                self.assertAlmostEqual(computed, case["expected_bmi"], delta=1e-9, msg=case["id"])


class WuFatFreeMassParityTests(unittest.TestCase):
    def test_reference_matches_shared_fixture_and_refuses_outside_population(self):
        with open(FIXTURES / "wu_cases.json", encoding="utf-8") as handle:
            cases = json.load(handle)["cases"]
        for case in cases:
            computed, reason = wu_fat_free_mass(
                case["weight_kg"], case["height_cm"], case["age_years"], case["sex"], case["impedance_ohm"]
            )
            self.assertEqual(reason, case["unavailable_reason"], case["id"])
            if case["expected_kg"] is None:
                self.assertIsNone(computed, case["id"])
            else:
                self.assertLess(abs(computed - case["expected_kg"]), 1e-9, case["id"])


class DeidentifyTests(unittest.TestCase):
    def test_export_drops_identifiers_and_preserves_metrics(self):
        fixture = load_fixture(FIXTURES / "paired_sessions.json")
        exported = deidentify(fixture)
        text = json.dumps(exported)
        for original in fixture["sessions"]:
            self.assertNotIn(original["id"], text)
            self.assertNotIn(original["timestamp"], text)
            self.assertNotIn(original.get("reference_timestamp", "absent"), text)
        self.assertNotIn("2026", text)
        self.assertNotIn("T07:", text)
        self.assertEqual({row["timestamp"][11:] for row in exported["sessions"]}, {"00:00:00Z"})
        before, after = build_report(fixture), build_report(exported)
        for report in (before, after):
            del report["fixture"]
        self.assertEqual(before, after)


class WatsonTotalBodyWaterParityTests(unittest.TestCase):
    def test_reference_matches_shared_fixture_and_refuses_outside_population(self):
        with open(FIXTURES / "watson_cases.json", encoding="utf-8") as handle:
            cases = json.load(handle)["cases"]
        for case in cases:
            computed, reason = watson_total_body_water(
                case["weight_kg"], case["height_cm"], case["age_years"], case["sex"]
            )
            self.assertEqual(reason, case["unavailable_reason"], case["id"])
            if case["expected_kg"] is None:
                self.assertIsNone(computed, case["id"])
            else:
                self.assertLess(abs(computed - case["expected_kg"]), 1e-9, case["id"])


class JanssenSkeletalMuscleParityTests(unittest.TestCase):
    def test_reference_matches_shared_fixture_and_refuses_outside_population(self):
        with open(FIXTURES / "janssen_cases.json", encoding="utf-8") as handle:
            cases = json.load(handle)["cases"]
        for case in cases:
            computed, reason = janssen_skeletal_muscle(
                case["height_cm"], case["age_years"], case["sex"], case["resistance_ohm"]
            )
            self.assertEqual(reason, case["unavailable_reason"], case["id"])
            if case["expected_kg"] is None:
                self.assertIsNone(computed, case["id"])
            else:
                self.assertLess(abs(computed - case["expected_kg"]), 1e-9, case["id"])


class MifflinStJeorRestingEnergyParityTests(unittest.TestCase):
    def test_reference_matches_shared_fixture(self):
        with open(FIXTURES / "mifflin_cases.json", encoding="utf-8") as handle:
            cases = json.load(handle)["cases"]
        for case in cases:
            computed, reason = mifflin_st_jeor_resting_energy(
                case["weight_kg"], case["height_cm"], case["age_years"], case["sex"]
            )
            self.assertEqual(reason, case["unavailable_reason"], case["id"])
            if case["expected_kcal_per_day"] is None:
                self.assertIsNone(computed, case["id"])
            else:
                self.assertLess(abs(computed - case["expected_kcal_per_day"]), 1e-9, case["id"])


class BMIReferenceWeightParityTests(unittest.TestCase):
    def test_reference_matches_shared_fixture(self):
        with open(FIXTURES / "bmi_reference_weight_cases.json", encoding="utf-8") as handle:
            cases = json.load(handle)["cases"]
        for case in cases:
            computed, reason = bmi_reference_weight(
                case["height_cm"]
            )
            self.assertEqual(reason, case["unavailable_reason"], case["id"])
            if case["expected_kg"] is None:
                self.assertIsNone(computed, case["id"])
            else:
                self.assertLess(abs(computed - case["expected_kg"]), 1e-9, case["id"])


class MatiasFatFreeMassParityTests(unittest.TestCase):
    def test_reference_matches_shared_fixture_and_refuses_outside_population(self):
        with open(FIXTURES / "matias_cases.json", encoding="utf-8") as handle:
            cases = json.load(handle)["cases"]
        for case in cases:
            computed, reason = matias_fat_free_mass(
                case["height_cm"], case["age_years"], case["sex"], case["resistance_ohm"], case["weight_kg"]
            )
            self.assertEqual(reason, case["unavailable_reason"], case["id"])
            if case["expected_kg"] is None:
                self.assertIsNone(computed, case["id"])
            else:
                self.assertLess(abs(computed - case["expected_kg"]), 1e-9, case["id"])


class DerivedCompositionParityTests(unittest.TestCase):
    def test_reference_matches_shared_fixture(self):
        with open(FIXTURES / "derived_composition_cases.json", encoding="utf-8") as handle:
            cases = json.load(handle)["cases"]
        self.assertTrue(cases)
        for case in cases:
            with self.subTest(case=case["id"]):
                inputs = (case["weight_kg"], case["height_cm"], case["age_years"], case["sex"])
                fat_mass, fat_percent, reason = wu_fat_outputs(*inputs, case["impedance_ohm"])
                self.assertEqual(reason, case["fat_unavailable_reason"])
                for actual, key in (
                    (fat_mass, "expected_fat_mass_kg"),
                    (fat_percent, "expected_fat_percent"),
                ):
                    expected = case[key]
                    if expected is None:
                        self.assertIsNone(actual, key)
                    else:
                        self.assertAlmostEqual(actual, expected, delta=1e-9, msg=key)
                water_percent, reason = watson_body_water_percentage(*inputs)
                self.assertIsNone(reason)
                self.assertAlmostEqual(water_percent, case["expected_water_percent"], delta=1e-9)
                indices = wu_index_outputs(*inputs, case["impedance_ohm"])
                for actual, key in zip(indices, ("expected_ffmi", "expected_fmi", "expected_cunningham_kcal")):
                    if case[key] is None:
                        self.assertIsNone(actual, key)
                    else:
                        self.assertAlmostEqual(actual, case[key], delta=1e-9, msg=key)


class MiFitStockParityTests(unittest.TestCase):
    def test_reference_matches_original_stock_code_fixture(self):
        fixture = json.loads((FIXTURES / "mi_fit_stock_cases.json").read_text(encoding="utf-8"))
        self.assertTrue(fixture["synthetic"])
        for case in fixture["cases"]:
            with self.subTest(case=case["id"]):
                outputs, reason = mi_fit_stock(
                    case["weight_kg"], case["height_cm"], case["age_years"], case["sex"], case["impedance_ohm"]
                )
                self.assertIsNone(reason)
                self.assertEqual(set(outputs), set(case["expected"]))
                for key, expected in case["expected"].items():
                    self.assertEqual(outputs[key], expected, msg=key)

    def test_refuses_inputs_beyond_stock_limits(self):
        for weight, height, age in ((70, 221, 30), (9, 175, 30), (201, 175, 30), (70, 175, 100)):
            self.assertEqual(mi_fit_stock(weight, height, age, "M", 500), (None, INPUT_OUTSIDE_RANGE))
        self.assertEqual(mi_fit_stock(70, 175, 30, "M", None), (None, MISSING_INPUT))


class TrendsParityTests(unittest.TestCase):
    def test_reference_matches_shared_fixture(self):
        fixture = json.loads((FIXTURES / "trends_cases.json").read_text(encoding="utf-8"))
        self.assertTrue(fixture["synthetic"])
        for case in fixture["cases"]:
            for days, expected in case["windows"].items():
                with self.subTest(case=case["id"], days=days):
                    actual = summarize(case["samples"], int(days))
                    self.assertEqual(len(actual), len(expected))
                    for segment, reference in zip(actual, expected):
                        self.assertEqual(segment["startDay"], reference["startDay"])
                        self.assertEqual(segment["modelVersion"], reference["modelVersion"])
                        self.assertEqual(segment["modelIdentifier"], reference["modelIdentifier"])
                        self.assertEqual(len(segment["points"]), len(reference["points"]))
                        for point, target in zip(segment["points"], reference["points"]):
                            self.assertEqual(point["day"], target["day"])
                            self.assertEqual(point["sampleCount"], target["sampleCount"])
                            for key in ("mean", "standardError"):
                                self.assertAlmostEqual(point[key], target[key], delta=1e-9)

    def test_paired_differences_match_shared_fixture(self):
        fixture = json.loads((FIXTURES / "trends_cases.json").read_text(encoding="utf-8"))
        for case in fixture["comparisons"]:
            actual = paired_differences(case["series"])
            self.assertEqual(len(actual), len(case["expected"]), msg=case["id"])
            for pair, target in zip(actual, case["expected"]):
                self.assertEqual((pair["first"], pair["second"], pair["sessionCount"]), (target["first"], target["second"], target["sessionCount"]))
                for key in ("mean", "standardDeviation"):
                    self.assertAlmostEqual(pair[key], target[key], delta=1e-9)


if __name__ == "__main__":
    unittest.main()
