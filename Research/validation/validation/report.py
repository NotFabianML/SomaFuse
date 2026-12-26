from validation.holdout import temporal_split
from validation.metrics import coverage, paired_metrics, repeatability
from validation.pairing import classify_session

DEVELOPMENT_FRACTION = 0.7
PAIRING_WINDOW_SECONDS = 300
MINIMUM_HOLDOUT_PAIRS = 10
INCONCLUSIVE_INSUFFICIENT_REFERENCE = "inconclusive: insufficient reference"


def evaluate_partition(sessions, window_seconds):
    eligible = []
    excluded_by_reason = {}
    for session in sessions:
        reason = classify_session(session, window_seconds)
        if reason is None:
            eligible.append(session)
        else:
            excluded_by_reason[reason] = excluded_by_reason.get(reason, 0) + 1
    return eligible, coverage(len(eligible), len(sessions), excluded_by_reason)


def summarize_partition(sessions, window_seconds, minimum_pairs):
    eligible, partition_coverage = evaluate_partition(sessions, window_seconds)
    summary = {"coverage": partition_coverage}
    if len(eligible) < minimum_pairs:
        summary["status"] = INCONCLUSIVE_INSUFFICIENT_REFERENCE
        summary["minimum_pairs"] = minimum_pairs
        return summary
    summary["status"] = "conclusive"
    summary["paired"] = paired_metrics(
        [session["device"] for session in eligible],
        [session["reference"] for session in eligible],
    )
    return summary


def readings_by_condition(sessions):
    readings = {}
    for session in sessions:
        if session.get("device") is not None:
            readings.setdefault(session["condition"], []).append(session["device"])
    return readings


def build_report(fixture, development_fraction=DEVELOPMENT_FRACTION, minimum_pairs=MINIMUM_HOLDOUT_PAIRS):
    window_seconds = fixture.get("pairing_window_seconds", PAIRING_WINDOW_SECONDS)
    development, holdout = temporal_split(fixture["sessions"], development_fraction)
    return {
        "synthetic": True,
        "fixture": fixture.get("name"),
        "development_fraction": development_fraction,
        "pairing_window_seconds": window_seconds,
        "repeatability": repeatability(readings_by_condition(fixture["sessions"])),
        "development": {
            "role": "exploratory only; no conclusions",
            **summarize_partition(development, window_seconds, 2),
        },
        "holdout": {
            "role": "conclusions",
            **summarize_partition(holdout, window_seconds, minimum_pairs),
        },
    }
