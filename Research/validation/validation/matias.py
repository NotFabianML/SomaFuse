from math import isfinite

AGE_RANGE_YEARS = (18.0, 40.0)
SEX_CODES = {"F": 0.0, "M": 1.0}


def matias_fat_free_mass(height_cm, age_years, sex, resistance_ohm, weight_kg):
    if sex not in SEX_CODES or None in (height_cm, age_years, resistance_ohm, weight_kg):
        return None, "missing_input"
    if not isfinite(height_cm) or height_cm <= 0:
        return None, "invalid_height"
    if not isfinite(resistance_ohm) or resistance_ohm <= 0:
        return None, "invalid_resistance"
    if not isfinite(weight_kg) or weight_kg <= 0:
        return None, "invalid_weight"
    if not AGE_RANGE_YEARS[0] <= age_years <= AGE_RANGE_YEARS[1]:
        return None, "age_out_of_range"
    kilograms = -2.261 + 0.327 * (height_cm * height_cm / resistance_ohm) + 0.525 * weight_kg + 5.462 * SEX_CODES[sex]
    if not isfinite(kilograms):
        return None, "non_finite_result"
    return kilograms, None
