-- Developer-facing configuration for this optional patch only.
return {
    enabled = true,
    apiVersion = 6, -- Exact reviewed player API.
    detectionRetrySeconds = 1.0,
    suppressPlayerEffects = true,
    runtimeOverrides = {
        DEATH_BY_STARVATION = false,
        DEATH_BY_DEHYDRATION = false,
        TEMP_EXTREMES = false,
        TEMP_ZELDA = false,
        TEMP_WETNESS_DEBUFFS = false,
        WATER_DURABILITY_DAMAGE = 0,
        -- API6 tests days >= threshold even when the UI claims zero disables it.
        CLEAN_DISEASE_DAYS = math.huge,
    },
    disableSunDuskCooking = true,
    redirectInnkeeperCookingToRequiem = true,
    useSunDuskCookingStations = true,
    -- Fallback mirror of Sun's Dusk 1.9.8 cooking-station classifier.
    -- Used only while the optional Sun's Dusk adapter is ACTIVE.
    cookingStationFallbackPatterns = {
        'fire', 'stove', 'cook', 'cauldron', 'ember', 'burn',
        'oven', 'light_logpile', 'furn_redoran_hearth_02', 'grill',
    },
    cookingStationFallbackBlacklist = { 'firewat', 'grille' },
    registerRequiemCookedFoods = true,
    disableSunDuskRawMeatDisease = true,
    disableSunDuskToxicity = true,
    disableSunDuskFoodRaceModifiers = true,
    disableSunDuskNourishment = true,
    disableSunDuskFoodHealing = true,
    tooltipHungerOnly = true,
    debugLogging = true,
}
