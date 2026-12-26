from validation.watson import watson_total_body_water
from validation.wu import wu_fat_free_mass


def wu_fat_outputs(weight_kg, height_cm, age_years, sex, impedance_ohm):
    fat_free_kg, reason = wu_fat_free_mass(weight_kg, height_cm, age_years, sex, impedance_ohm)
    if reason is not None:
        return None, None, reason
    fat_mass_kg = weight_kg - fat_free_kg
    if fat_mass_kg < 0:
        return None, None, "estimate-below-zero"
    return fat_mass_kg, fat_mass_kg / weight_kg * 100, None


def watson_body_water_percentage(weight_kg, height_cm, age_years, sex):
    water_kg, reason = watson_total_body_water(weight_kg, height_cm, age_years, sex)
    if reason is not None:
        return None, reason
    return water_kg / weight_kg * 100, None


def wu_index_outputs(weight_kg, height_cm, age_years, sex, impedance_ohm):
    fat_free_kg, reason = wu_fat_free_mass(weight_kg, height_cm, age_years, sex, impedance_ohm)
    if reason is not None:
        return None, None, None
    square_meters = (height_cm / 100) ** 2
    fat_mass_kg = weight_kg - fat_free_kg
    fat_mass_index = fat_mass_kg / square_meters if fat_mass_kg >= 0 else None
    return fat_free_kg / square_meters, fat_mass_index, 500 + 22 * fat_free_kg
