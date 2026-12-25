from math import isfinite

MIN_AGE_YEARS = 18.0
WATER_DENSITY_KG_PER_LITER = 1.0


def watson_total_body_water(weight_kg, height_cm, age_years, sex):
    if sex not in ("F", "M") or None in (weight_kg, height_cm, age_years):
        return None, "missing_input"
    if not isfinite(weight_kg) or weight_kg <= 0:
        return None, "invalid_weight"
    if not isfinite(height_cm) or height_cm <= 0:
        return None, "invalid_height"
    if not age_years >= MIN_AGE_YEARS:
        return None, "age_out_of_range"
    if sex == "M":
        liters = 2.447 - 0.09516 * age_years + 0.1074 * height_cm + 0.3362 * weight_kg
    else:
        liters = -2.097 + 0.1069 * height_cm + 0.2466 * weight_kg
    kilograms = liters * WATER_DENSITY_KG_PER_LITER
    if not isfinite(kilograms):
        return None, "non_finite_result"
    return kilograms, None
