from datetime import timedelta

from validation.pairing import TIMESTAMP_FORMAT, parse_timestamp

EPOCH = "2000-01-01T00:00:00Z"
KEPT_FIELDS = ("condition", "device", "reference")


def deidentify(fixture):
    sessions = sorted(fixture["sessions"], key=lambda session: parse_timestamp(session["timestamp"]))
    first_day = parse_timestamp(sessions[0]["timestamp"]).date()
    epoch = parse_timestamp(EPOCH)
    pseudonyms = {}
    rows = []
    for session in sessions:
        pseudonym = pseudonyms.setdefault(session["id"], f"S{len(pseudonyms) + 1:03d}")
        moment = parse_timestamp(session["timestamp"])
        day = epoch + timedelta(days=(moment.date() - first_day).days)
        row = {"id": pseudonym, "timestamp": day.strftime(TIMESTAMP_FORMAT)}
        row.update({key: session[key] for key in KEPT_FIELDS if key in session})
        if session.get("reference_timestamp") is not None:
            gap = parse_timestamp(session["reference_timestamp"]) - moment
            row["reference_timestamp"] = (day + gap).strftime(TIMESTAMP_FORMAT)
        rows.append(row)
    result = {"synthetic": True, "name": "deidentified", "sessions": rows}
    if "pairing_window_seconds" in fixture:
        result["pairing_window_seconds"] = fixture["pairing_window_seconds"]
    return result
