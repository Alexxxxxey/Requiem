-- GLOBAL and actor consumers use their container's static data owner.
-- LOAD, MENU and item contexts construct the canonical data below.
do
    local ok, interfaces = pcall(require, 'openmw.interfaces')
    local owner = ok and interfaces.RequiemStaticData
    if owner then return owner.getDamageNumbers() end
end

-- Requiem internal balance configuration: temporary observed Health numbers.
-- Canonical balance_config.damageNumbers exports this exact table. The actor
-- sampler reads this small section directly instead of retaining all config.
-- TEST / NOT FINAL; this HUD does not own damage or healing calculations.
return {
    enabled = true,
    debugLogging = true, -- TEST: first few sampler/relay/HUD events only
    aggregateSeconds = 1.0,
    minHealthLoss = 0.05,
    minHealthGain = 0.05,
    maxDistance = 2500,
    maxVisible = 12,
    lifetimeSeconds = 0.90,
    risePixelsPerSecond = 42,
    headClearanceWorld = 18,
    fallbackHeadHeight = 150,
    textSize = 22,
    color = 'ef3030',
    healingColor = '35d971',
    playerDamageFirstPersonX = 0.46,
    playerHealFirstPersonX = 0.54,
    playerFirstPersonY = 0.64,
}
