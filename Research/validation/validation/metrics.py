import math

from validation.statistics import mean, sample_standard_deviation, t_critical_95

MINIMUM_REPEATABILITY_READINGS = 2


def repeatability(readings_by_condition):
    conditions = {}
    pooled_squares = 0.0
    pooled_degrees = 0
    for condition in sorted(readings_by_condition):
        readings = readings_by_condition[condition]
        if len(readings) < MINIMUM_REPEATABILITY_READINGS:
            conditions[condition] = {"n": len(readings), "status": "insufficient_readings"}
            continue
        deviation = sample_standard_deviation(readings)
        center = mean(readings)
        conditions[condition] = {
            "n": len(readings),
            "mean": center,
            "sd": deviation,
            "cv": deviation / center if center else None,
        }
        pooled_squares += deviation ** 2 * (len(readings) - 1)
        pooled_degrees += len(readings) - 1
    pooled_sd = math.sqrt(pooled_squares / pooled_degrees) if pooled_degrees else None
    return {"within_condition_sd": pooled_sd, "conditions": conditions}


def paired_metrics(device_values, reference_values):
    differences = [device - reference for device, reference in zip(device_values, reference_values)]
    count = len(differences)
    bias = mean(differences)
    result = {
        "n": count,
        "bias": bias,
        "mae": mean([abs(difference) for difference in differences]),
        "bias_ci95": None,
    }
    if count >= 2:
        margin = t_critical_95(count - 1) * sample_standard_deviation(differences) / math.sqrt(count)
        result["bias_ci95"] = [bias - margin, bias + margin]
    return result


def coverage(eligible_count, total_count, excluded_by_reason):
    return {
        "eligible": eligible_count,
        "total": total_count,
        "fraction": eligible_count / total_count if total_count else None,
        "excluded_by_reason": dict(sorted(excluded_by_reason.items())),
    }
