from math import isfinite


def bmi_reference_weight(height_cm):
    if height_cm is None:
        return None, "missing_input"
    if not isfinite(height_cm) or height_cm <= 0:
        return None, "invalid_height"

    height_m = height_cm / 100
    kilograms = 22 * (height_m * height_m)
    if not isfinite(kilograms):
        return None, "non_finite_result"
    return kilograms, None
