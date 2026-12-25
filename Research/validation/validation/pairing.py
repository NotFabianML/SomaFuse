import json
from datetime import datetime, timezone

TIMESTAMP_FORMAT = "%Y-%m-%dT%H:%M:%SZ"

MISSING_DEVICE = "missing_device"
MISSING_REFERENCE = "missing_reference"
REFERENCE_OUTSIDE_WINDOW = "reference_outside_window"


def parse_timestamp(text):
    return datetime.strptime(text, TIMESTAMP_FORMAT).replace(tzinfo=timezone.utc)


def load_fixture(path):
    with open(path, encoding="utf-8") as handle:
        fixture = json.load(handle)
    if fixture.get("synthetic") is not True:
        raise ValueError("fixture must be labeled synthetic")
    return fixture


def classify_session(session, window_seconds):
    if session.get("device") is None:
        return MISSING_DEVICE
    if session.get("reference") is None:
        return MISSING_REFERENCE
    gap = abs(parse_timestamp(session["reference_timestamp"]) - parse_timestamp(session["timestamp"]))
    if gap.total_seconds() > window_seconds:
        return REFERENCE_OUTSIDE_WINDOW
    return None
