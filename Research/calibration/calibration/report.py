from calibration.fusion import RULE_ID, RULE_VERSION, flagged_by_workout
from calibration.offset import comparable_pairs, corrected_value, fitted_state, reset
from calibration.protocol import PROTOCOL
from validation.holdout import temporal_split
from validation.metrics import paired_metrics

IMPROVED = "improved"
NOT_IMPROVED = "not_improved"
INCONCLUSIVE = "inconclusive"


def compare(baseline_values, candidate_values, reference_values, protocol):
    baseline = paired_metrics(baseline_values, reference_values)
    candidate = paired_metrics(candidate_values, reference_values)
    gain = baseline["mae"] - candidate["mae"]
    result = IMPROVED if gain > protocol["improvement_margin_kg"] else NOT_IMPROVED
    return baseline, candidate, result, gain


def verdict(result, reasons):
    return {"result": result, "reasons": reasons}


def evaluate_offset(state, development, holdout, protocol):
    section = {"model": state["model"]}
    if state["model"] is None:
        section["fallback"] = "baseline"
        section["conclusion"] = verdict(INCONCLUSIVE, [
            f"fewer than {protocol['minimum_fit_pairs']} comparable development pairs; no offset fitted, baseline used"
        ])
        return section
    pairs = comparable_pairs(holdout, protocol)
    if len(pairs) < protocol["minimum_holdout_pairs"]:
        section["fallback"] = "baseline"
        section["conclusion"] = verdict(INCONCLUSIVE, [
            f"fewer than {protocol['minimum_holdout_pairs']} comparable holdout pairs"
        ])
        return section
    reference = [session["reference"] for session in pairs]
    development_pairs = comparable_pairs(development, protocol)
    development_bias = paired_metrics(
        [session["device"] for session in development_pairs],
        [session["reference"] for session in development_pairs],
    )["bias"]
    baseline, offset, result, gain = compare(
        [session["device"] for session in pairs],
        [corrected_value(state, session) for session in pairs],
        reference,
        protocol,
    )
    drift = abs(baseline["bias"] - development_bias)
    section.update({
        "baseline": baseline,
        "offset": offset,
        "development_bias": development_bias,
        "holdout_bias": baseline["bias"],
        "drift": drift,
        "drift_threshold": protocol["drift_threshold_kg"],
    })
    if drift > protocol["drift_threshold_kg"]:
        section["fallback"] = "baseline"
        section["conclusion"] = verdict(NOT_IMPROVED, [
            f"drift {drift:.3f} exceeds {protocol['drift_threshold_kg']}; offset withdrawn, baseline used"
        ])
    else:
        section["fallback"] = None
        section["conclusion"] = verdict(result, [
            f"holdout MAE gain {gain:.3f} against margin {protocol['improvement_margin_kg']}"
        ])
    return section


def evaluate_fusion(holdout, protocol):
    section = {"rule": RULE_ID, "version": RULE_VERSION}
    pairs = comparable_pairs(holdout, protocol)
    retained = [session for session in pairs if not flagged_by_workout(session, protocol)]
    section["comparable"] = len(pairs)
    section["retained"] = len(retained)
    if len(retained) < protocol["minimum_holdout_pairs"]:
        section["conclusion"] = verdict(INCONCLUSIVE, [
            f"fewer than {protocol['minimum_holdout_pairs']} retained holdout pairs"
        ])
        return section
    reference = [session["reference"] for session in retained]
    all_baseline = paired_metrics(
        [session["device"] for session in pairs], [session["reference"] for session in pairs]
    )
    fused = paired_metrics([session["device"] for session in retained], reference)
    gain = all_baseline["mae"] - fused["mae"]
    result = IMPROVED if gain > protocol["improvement_margin_kg"] else NOT_IMPROVED
    section.update({"baseline": all_baseline, "fusion": fused})
    section["conclusion"] = verdict(result, [
        f"MAE gain {gain:.3f} over baseline on all comparable pairs against margin {protocol['improvement_margin_kg']}; fusion covers {len(retained)} of {len(pairs)}"
    ])
    return section


def overall(sections):
    results = [name_and_verdict[1]["result"] for name_and_verdict in sections]
    if IMPROVED in results:
        result = IMPROVED
    elif INCONCLUSIVE in results:
        result = INCONCLUSIVE
    else:
        result = NOT_IMPROVED
    reasons = [f"{name}: {item['result']}: {'; '.join(item['reasons'])}" for name, item in sections]
    return verdict(result, reasons)


def build_report(fixture, protocol=PROTOCOL):
    development, holdout = temporal_split(fixture["sessions"], protocol["development_fraction"])
    state = fitted_state(development, protocol)
    offset = evaluate_offset(state, development, holdout, protocol)
    fusion = evaluate_fusion(holdout, protocol)
    after_reset = reset(state, "report", "explicit reset check")
    return {
        "synthetic": True,
        "fixture": fixture.get("name"),
        "protocol": protocol,
        "development_end": development[-1]["timestamp"] if development else None,
        "holdout_start": holdout[0]["timestamp"] if holdout else None,
        "offset": offset,
        "fusion": fusion,
        "reset_check": {
            "history": after_reset["history"],
            "model_after_reset": after_reset["model"],
            "holdout_matches_baseline": all(
                corrected_value(after_reset, session) == session["device"] for session in holdout
            ),
        },
        "conclusion": overall([("offset", offset["conclusion"]), ("fusion", fusion["conclusion"])]),
    }
