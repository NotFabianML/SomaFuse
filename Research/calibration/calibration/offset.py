from validation.metrics import paired_metrics
from validation.pairing import classify_session

MODEL_ID = "personal-offset"
MODEL_VERSION = 1


def comparable_pairs(sessions, protocol):
    window = protocol["pairing_window_seconds"]
    return [
        session
        for session in sessions
        if session["condition"] in protocol["comparable_conditions"]
        and classify_session(session, window) is None
    ]


def fit_offset(development_sessions, protocol):
    pairs = comparable_pairs(development_sessions, protocol)
    if len(pairs) < protocol["minimum_fit_pairs"]:
        return None
    metrics = paired_metrics(
        [session["device"] for session in pairs],
        [session["reference"] for session in pairs],
    )
    low, high = metrics["bias_ci95"]
    return {
        "model_id": MODEL_ID,
        "version": MODEL_VERSION,
        "protocol_version": protocol["version"],
        "fitted_on": {"from": pairs[0]["timestamp"], "to": pairs[-1]["timestamp"]},
        "n": metrics["n"],
        "offset": -metrics["bias"],
        "ci95": [-high, -low],
    }


def new_state():
    return {"model": None, "history": []}


def fitted_state(development_sessions, protocol):
    return {"model": fit_offset(development_sessions, protocol), "history": []}


def reset(state, timestamp, reason):
    history = state["history"] + [
        {"event": "reset", "timestamp": timestamp, "reason": reason, "discarded": state["model"]}
    ]
    return {"model": None, "history": history}


def corrected_value(state, session):
    if state["model"] is None:
        return session["device"]
    return session["device"] + state["model"]["offset"]
