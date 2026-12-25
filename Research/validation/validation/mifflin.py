from math import isfinite

MIN_AGE_YEARS = 19.0
MAX_AGE_YEARS = 78.0


def mifflin_st_jeor_resting_energy(weight_kg, height_cm, age_years, sex):
    if sex not in ("F", "M") or None in (weight_kg, height_cm, age_years):
        return None, "missing_input"
    if not isfinite(weight_kg) or weight_kg <= 0:
        return None, "invalid_weight"
    if not isfinite(height_cm) or height_cm <= 0:
        return None, "invalid_height"
    if not MIN_AGE_YEARS <= age_years <= MAX_AGE_YEARS:
        return None, "age_out_of_range"

    kilocalories_per_day = 10 * weight_kg + 6.25 * height_cm - 5 * age_years + (5 if sex == "M" else -161)
    if not isfinite(kilocalories_per_day):
        return None, "non_finite_result"
    return kilocalories_per_day, None
