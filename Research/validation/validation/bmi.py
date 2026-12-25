def body_mass_index(weight_kg, height_cm):
    if weight_kg is None or weight_kg <= 0:
        return None
    if height_cm is None or height_cm <= 0:
        return None
    meters = height_cm / 100
    return weight_kg / (meters * meters)
