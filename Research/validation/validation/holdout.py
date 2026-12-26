from validation.pairing import parse_timestamp


def temporal_split(sessions, development_fraction):
    ordered = sorted(sessions, key=lambda session: parse_timestamp(session["timestamp"]))
    boundary = int(len(ordered) * development_fraction)
    return ordered[:boundary], ordered[boundary:]
