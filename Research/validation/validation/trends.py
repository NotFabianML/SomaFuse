from itertools import groupby
from math import isfinite, sqrt
from statistics import mean, variance


def rolling_mean(samples, days, minimum_samples=3):
    ordered = sorted(
        (sample for sample in samples if isfinite(sample["value"])),
        key=lambda sample: sample["day"],
    )
    points = []
    for sample in ordered:
        day = sample["day"]
        values = [reading["value"] for reading in ordered if day - days < reading["day"] <= day]
        count = len(values)
        if count >= max(minimum_samples, 2):
            points.append({
                "day": day,
                "mean": mean(values),
                "sampleCount": count,
                "standardError": sqrt(variance(values) / count),
            })
    return points


def summarize(samples, days, minimum_samples=3):
    ordered = sorted(samples, key=lambda sample: sample["day"])
    segments = []
    for (identifier, version), group in groupby(
        ordered, key=lambda sample: (sample["modelIdentifier"], sample["modelVersion"])
    ):
        readings = list(group)
        segments.append({
            "startDay": readings[0]["day"],
            "modelIdentifier": identifier,
            "modelVersion": version,
            "points": rolling_mean(readings, days, minimum_samples),
        })
    return segments


def paired_differences(series, minimum_sessions=3):
    results = []
    for index, first in enumerate(series):
        for second in series[index + 1:]:
            other = {value["session"]: value["value"] for value in second["values"]}
            differences = [
                value["value"] - other[value["session"]]
                for value in first["values"]
                if value["session"] in other
            ]
            if len(differences) >= max(minimum_sessions, 2):
                results.append({
                    "first": first["name"],
                    "second": second["name"],
                    "sessionCount": len(differences),
                    "mean": mean(differences),
                    "standardDeviation": sqrt(variance(differences)),
                })
    return results
