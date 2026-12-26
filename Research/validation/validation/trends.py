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
