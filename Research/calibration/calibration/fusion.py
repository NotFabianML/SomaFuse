from validation.pairing import parse_timestamp

RULE_ID = "exclude-after-workout"
RULE_VERSION = 1


def flagged_by_workout(session, protocol):
    workout_end = session.get("workout_end")
    if workout_end is None:
        return False
    elapsed = parse_timestamp(session["timestamp"]) - parse_timestamp(workout_end)
    return 0 <= elapsed.total_seconds() < protocol["fusion_exclusion_hours"] * 3600


def fuse(session, protocol):
    if flagged_by_workout(session, protocol):
        return None
    return session["device"]
