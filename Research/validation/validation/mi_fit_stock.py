MAXIMUM_HEIGHT_CM = 220
WEIGHT_RANGE_KG = (10, 200)
MAXIMUM_AGE_YEARS = 99

INPUT_OUTSIDE_RANGE = "input_outside_stock_range"
MISSING_INPUT = "missing_input"

FAT_SCALES = {
    "F": [
        (12, (12, 21, 30, 34)), (14, (15, 24, 33, 37)), (16, (18, 27, 36, 40)), (18, (20, 28, 37, 41)),
        (40, (21, 28, 35, 40)), (60, (22, 29, 36, 41)), (100, (23, 30, 37, 42)),
    ],
    "M": [(18, (7, 16, 25, 30)), (40, (11, 17, 22, 27)), (60, (12, 18, 23, 28)), (100, (14, 20, 25, 30))],
}
MUSCLE_SCALES = {
    "M": [(170, (49.4, 59.5)), (160, (44.0, 52.5)), (0, (38.5, 46.6))],
    "F": [(160, (36.5, 42.6)), (150, (32.9, 37.6)), (0, (29.1, 34.8))],
}
BONE_SCALES = {
    "M": [(75, 2.0), (60, 1.9), (0, 1.6)],
    "F": [(60, 1.8), (45, 1.5), (0, 1.3)],
}
BASAL_METABOLISM_COEFFICIENTS = {
    "M": [(30, 21.6), (50, 20.07), (100, 19.35)],
    "F": [(30, 21.24), (50, 19.53), (100, 18.63)],
}
WATER_LOW = {"M": 55.0, "F": 45.0}


def clamp(value, low, high):
    return min(max(value, low), high)


def malus(data, min_data, max_data, max_malus, min_malus):
    return max((data - max_data) / (min_data - max_data) * (max_malus - min_malus), 0.0)


def lean_body_mass(weight, height, age, impedance):
    lbm = (height * 9.058 / 100) * (height / 100)
    lbm += weight * 0.32 + 12.226
    lbm -= impedance * 0.0068
    lbm -= age * 0.0542
    return lbm


def basal_metabolism(weight, height, age, sex):
    if sex == "M":
        bmr = 877.8 + weight * 14.916 - height * 0.726 - age * 8.976
    else:
        bmr = 864.6 + weight * 10.2036 - height * 0.39336 - age * 6.204
    if bmr > (2322 if sex == "M" else 2996):
        bmr = 5000
    return clamp(bmr, 500, 10000)


def fat_percentage(weight, height, age, sex, impedance):
    constant = 0.8 if sex == "M" else (9.25 if age <= 49 else 7.25)
    coefficient = 1.0
    if sex == "M" and weight < 61:
        coefficient = 0.98
    elif sex == "F" and weight > 60:
        coefficient = 0.96 * 1.03 if height > 160 else 0.96
    elif sex == "F" and weight < 50:
        coefficient = 1.02 * 1.03 if height > 160 else 1.02
    fat = (1.0 - (lean_body_mass(weight, height, age, impedance) - constant) * coefficient / weight) * 100
    return clamp(75 if fat > 63 else fat, 5, 75)


def water_percentage(fat):
    water = (100 - fat) * 0.7
    coefficient = 1.02 if water <= 50 else 0.98
    if water * coefficient >= 65:
        water = 75
    return clamp(water * coefficient, 35, 75)


def bone_mass(weight, height, age, sex, impedance):
    base = 0.18016894 if sex == "M" else 0.245691014
    bone = (base - lean_body_mass(weight, height, age, impedance) * 0.05158) * -1
    bone += 0.1 if bone > 2.2 else -0.1
    if bone > (5.2 if sex == "M" else 5.1):
        bone = 8
    return clamp(bone, 0.5, 8)


def muscle_mass(weight, fat, bone, sex):
    muscle = weight - fat * 0.01 * weight - bone
    if muscle >= (93.5 if sex == "M" else 84):
        muscle = 120
    return clamp(muscle, 10, 120)


def visceral_fat(weight, height, age, sex):
    if sex == "M":
        if height < weight * 1.6:
            sub = (height * 0.4 - height * (height * 0.0826)) * -1
            level = weight * 305 / (sub + 48) - 2.9 + age * 0.15
        else:
            sub = 0.765 + height * -0.0015
            level = (height * 0.143 - weight * sub) * -1 + age * 0.15 - 5.0
    elif weight > (13 - height * 0.5) * -1:
        sub = height * 1.45 + height * 0.1158 * height - 120
        level = weight * 500 / sub - 6 + age * 0.07
    else:
        sub = 0.691 + height * -0.0024 + height * -0.0024
        level = (height * 0.027 - sub * weight) * -1 + age * 0.07 - age
    return clamp(level, 1, 50)


def ideal_weight(height, sex):
    return (height - 80) * 0.7 if sex == "M" else (height - 70) * 0.6


def metabolic_age(weight, height, age, sex, impedance):
    if sex == "M":
        years = height * -0.7471 + weight * 0.9161 + age * 0.4184 + impedance * 0.0517 + 54.2267
    else:
        years = height * -1.1165 + weight * 1.5784 + age * 0.4615 + impedance * 0.0415 + 83.2548
    return clamp(years, 15, 80)


def first_tier(tiers, value, below):
    for limit, scale in tiers:
        if (value < limit) if below else (value >= limit):
            return scale


def body_type(fat, muscle, fat_scale, muscle_scale):
    factor = 0 if fat > fat_scale[2] else (2 if fat < fat_scale[1] else 1)
    if muscle > muscle_scale[1]:
        return 2 + factor * 3
    if muscle < muscle_scale[0]:
        return factor * 3
    return 1 + factor * 3


def bmi_deduction(bmi, age, height, fat, fat_scale):
    if height < 90:
        return 0.0
    high_fat = fat >= fat_scale[2]
    adult = age >= 18
    if bmi >= 18.5 and adult and not high_fat:
        return 0.0
    if bmi >= 14 and not adult and not high_fat:
        return 0.0
    if bmi <= 14:
        return 30.0
    if bmi < 15:
        return malus(bmi, 14, 15, 30, 15) + 15.0
    if bmi < 18.5 and adult:
        return malus(bmi, 15, 18.5, 15, 5) + 5.0
    if bmi >= 32:
        return 10.0
    if bmi > 28:
        return malus(bmi, 28, 25, 5, 10) + 5.0
    return 0.0


def fat_deduction(fat, sex, scale):
    best = scale[2] - (3.0 if sex == "M" else 2.0)
    if scale[0] <= fat < best:
        return 0.0
    if fat >= scale[3]:
        return 20.0
    return malus(fat, scale[3], scale[2], 20, 10) + 10.0


def low_deduction(value, low, span, max_malus, min_malus):
    if value >= low:
        return 0.0
    if value <= low - span:
        return float(max_malus)
    return malus(value, low - span, low, max_malus, min_malus) + min_malus


def visceral_deduction(level):
    if level < 10:
        return 0.0
    if level >= 15:
        return 15.0
    return malus(level, 15, 10, 15, 10) + 10.0


def basal_metabolism_deduction(bmr, normal):
    if bmr >= normal:
        return 0.0
    if bmr <= normal - 300:
        return 6.0
    return malus(bmr, normal - 300, normal, 6, 3) + 5.0


def protein_deduction(protein):
    if protein > 17.0:
        return 0.0
    if protein < 10.0:
        return 10.0
    if protein <= 16.0:
        return malus(protein, 10.0, 16.0, 10, 5) + 5.0
    return malus(protein, 16.0, 17.0, 5, 3) + 3.0


def mi_fit_stock(weight_kg, height_cm, age_years, sex, impedance_ohm):
    if sex not in FAT_SCALES or any(value is None for value in (weight_kg, height_cm, age_years, impedance_ohm)):
        return None, MISSING_INPUT
    if (
        height_cm > MAXIMUM_HEIGHT_CM
        or not WEIGHT_RANGE_KG[0] <= weight_kg <= WEIGHT_RANGE_KG[1]
        or age_years > MAXIMUM_AGE_YEARS
    ):
        return None, INPUT_OUTSIDE_RANGE
    fat = fat_percentage(weight_kg, height_cm, age_years, sex, impedance_ohm)
    water = water_percentage(fat)
    bone = bone_mass(weight_kg, height_cm, age_years, sex, impedance_ohm)
    muscle = muscle_mass(weight_kg, fat, bone, sex)
    protein = clamp(muscle / weight_kg * 100 - water, 5, 32)
    visceral = visceral_fat(weight_kg, height_cm, age_years, sex)
    bmr = basal_metabolism(weight_kg, height_cm, age_years, sex)
    bmi = clamp(weight_kg / (height_cm / 100 * (height_cm / 100)), 10, 90)
    fat_scale = first_tier(FAT_SCALES[sex], age_years, below=True)
    muscle_scale = first_tier(MUSCLE_SCALES[sex], height_cm, below=False)
    bone_low = first_tier([(limit, [low]) for limit, low in BONE_SCALES[sex]], weight_kg, below=False)[0]
    normal_bmr = weight_kg * first_tier(BASAL_METABOLISM_COEFFICIENTS[sex], age_years, below=True)
    score = (
        100
        - bmi_deduction(bmi, age_years, height_cm, fat, fat_scale)
        - fat_deduction(fat, sex, fat_scale)
        - low_deduction(muscle, muscle_scale[0], 5.0, 10, 5)
        - low_deduction(water, WATER_LOW[sex], 5.0, 10, 5)
        - visceral_deduction(visceral)
        - low_deduction(bone, bone_low, 0.3, 10, 5)
        - basal_metabolism_deduction(bmr, normal_bmr)
        - protein_deduction(protein)
    )
    return {
        "fat_percentage": fat,
        "water_percentage": water,
        "bone_mass_kg": bone,
        "muscle_mass_kg": muscle,
        "protein_percentage": protein,
        "visceral_fat": visceral,
        "basal_metabolism_kcal": bmr,
        "metabolic_age_years": metabolic_age(weight_kg, height_cm, age_years, sex, impedance_ohm),
        "ideal_weight_kg": ideal_weight(height_cm, sex),
        "lean_body_mass_kg": lean_body_mass(weight_kg, height_cm, age_years, impedance_ohm),
        "body_type": body_type(fat, muscle, fat_scale, muscle_scale),
        "body_score": score,
    }, None
