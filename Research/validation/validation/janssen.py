from math import isfinite

AGE_RANGE_YEARS = (18.0, 86.0)
SEX_CODES = {"F": 0.0, "M": 1.0}


def janssen_skeletal_muscle(height_cm, age_years, sex, resistance_ohm):
    if sex not in SEX_CODES or None in (height_cm, age_years, resistance_ohm):
        return None, "missing_input"
    if not isfinite(height_cm) or height_cm <= 0:
        return None, "invalid_height"
    if not isfinite(resistance_ohm) or resistance_ohm <= 0:
        return None, "invalid_resistance"
    if not AGE_RANGE_YEARS[0] <= age_years <= AGE_RANGE_YEARS[1]:
        return None, "age_out_of_range"
    kilograms = height_cm * height_cm / resistance_ohm * 0.401 + SEX_CODES[sex] * 3.825 - age_years * 0.071 + 5.102
    if not isfinite(kilograms):
        return None, "non_finite_result"
    return kilograms, None
