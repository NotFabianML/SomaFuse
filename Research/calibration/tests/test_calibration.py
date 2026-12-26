import copy
import unittest
from pathlib import Path

from calibration.fusion import flagged_by_workout, fuse
from calibration.offset import corrected_value, fit_offset, fitted_state, reset
from calibration.protocol import PROTOCOL
from calibration.report import build_report
from validation.holdout import temporal_split
from validation.pairing import load_fixture

FIXTURES = Path(__file__).resolve().parent.parent / "fixtures"


def fixture(name):
    return load_fixture(FIXTURES / f"calibration_{name}.json")


class CalibrationTests(unittest.TestCase):
    def test_offset_refused_below_minimum_pairs(self):
        sessions = fixture("improved")["sessions"]
        few = sessions[: PROTOCOL["minimum_fit_pairs"] - 1]
        self.assertIsNone(fit_offset(few, PROTOCOL))
        self.assertEqual(build_report(fixture("sparse"))["offset"]["conclusion"]["result"], "inconclusive")
        self.assertIsNotNone(fit_offset(sessions[:20], PROTOCOL))

    def test_holdout_is_strictly_later_than_development(self):
        data = fixture("improved")
        report = build_report(data)
        self.assertLess(report["development_end"], report["holdout_start"])
        development, holdout = temporal_split(data["sessions"], PROTOCOL["development_fraction"])
        model = fit_offset(development, PROTOCOL)
        self.assertLessEqual(model["fitted_on"]["to"], development[-1]["timestamp"])
        self.assertEqual(report["offset"]["model"]["fitted_on"], model["fitted_on"])
        self.assertEqual(report["conclusion"]["result"], "improved")

    def test_drift_triggers_fallback(self):
        report = build_report(fixture("drift"))
        self.assertGreater(report["offset"]["drift"], PROTOCOL["drift_threshold_kg"])
        self.assertEqual(report["offset"]["fallback"], "baseline")
        self.assertEqual(report["offset"]["conclusion"]["result"], "not_improved")

    def test_reset_returns_baseline(self):
        data = fixture("improved")
        development, holdout = temporal_split(data["sessions"], PROTOCOL["development_fraction"])
        state = fitted_state(development, PROTOCOL)
        self.assertNotEqual(corrected_value(state, holdout[0]), holdout[0]["device"])
        cleared = reset(state, "2026-03-01T00:00:00Z", "user request")
        self.assertEqual(corrected_value(cleared, holdout[0]), holdout[0]["device"])
        self.assertEqual(cleared["history"][0]["event"], "reset")
        self.assertEqual(cleared["history"][0]["discarded"], state["model"])

    def test_fusion_excludes_flagged_readings_deterministically(self):
        session = {"timestamp": "2026-01-01T09:00:00Z", "device": 70.0, "workout_end": "2026-01-01T07:00:00Z"}
        self.assertTrue(flagged_by_workout(session, PROTOCOL))
        self.assertIsNone(fuse(session, PROTOCOL))
        later = dict(session, timestamp="2026-01-01T14:00:00Z")
        self.assertEqual(fuse(later, PROTOCOL), 70.0)
        data = fixture("improved")
        self.assertEqual(build_report(copy.deepcopy(data)), build_report(data))
        self.assertEqual(build_report(data)["fusion"]["conclusion"]["result"], "improved")


if __name__ == "__main__":
    unittest.main()
