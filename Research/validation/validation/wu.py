AGE_RANGE_YEARS = (16.0, 75.0)
BMI_RANGE = (15.8, 43.1)

AGE_OUT_OF_RANGE = "age_out_of_range"
BMI_OUT_OF_RANGE = "bmi_out_of_range"
MISSING_INPUT = "missing_input"

SEX_CODES = {"F": 0.0, "M": 1.0}


def wu_fat_free_mass(weight_kg, height_cm, age_years, sex, impedance_ohm):
    values = (weight_kg, height_cm, age_years, impedance_ohm)
    if sex not in SEX_CODES or any(value is None or value <= 0 for value in values):
        return None, MISSING_INPUT
    if not AGE_RANGE_YEARS[0] <= age_years <= AGE_RANGE_YEARS[1]:
        return None, AGE_OUT_OF_RANGE
    meters = height_cm / 100
    if not BMI_RANGE[0] <= weight_kg / (meters * meters) <= BMI_RANGE[1]:
        return None, BMI_OUT_OF_RANGE
    kilograms = (
        13.055
        + 0.204 * weight_kg
        + 0.394 * height_cm * height_cm / impedance_ohm
        - 0.136 * age_years
        + 8.125 * SEX_CODES[sex]
    )
    return kilograms, None
