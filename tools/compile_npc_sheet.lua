-- Offline only. Ties follow native attribute order, then Health/Magicka/Fatigue.
local balance = require('scripts.Requiem.balance_config')
local progression = require('scripts.Requiem.balance_config_npc_progression')
local attributes = {'strength', 'intelligence', 'willpower', 'agility', 'speed', 'endurance', 'personality', 'luck'}
local resources = {'health', 'magicka', 'fatigue'}

local function validateWeights(weights, order, maximum)
    local total = 0
    for _, id in ipairs(order) do
        local weight = weights[id] or 0
        assert(weight >= 0 and weight <= maximum, 'invalid NPC growth weight: ' .. id)
        total = total + weight
    end
    assert(total == 100, 'NPC growth weights must sum to 100')
end

for _, profile in pairs(progression.profiles) do
    validateWeights(profile.attributes, attributes, 100 / balance.leveling.attributePointsPerLevel)
    validateWeights(profile.resources, resources, 100)
end

local function allocate(order, weights, counts, total, excluded)
    local best, largest
    for _, id in ipairs(order) do
        local weight = weights[id] or 0
        if weight > 0 and not excluded[id] then
            local deficit = total * weight - 100 * (counts[id] or 0)
            if largest == nil or deficit > largest then
                best, largest = id, deficit
            end
        end
    end
    assert(best, 'too few weighted choices in NPC class')
    counts[best] = (counts[best] or 0) + 1
    excluded[best] = true
end

return function(out, recordId, class, race, level, favored, base)
    local profile = assert(progression.profiles[progression.classes[class]], class)
    local raceBonus = assert(balance.resources.racialModifiers[race], race)
    local seenFavorites = {}
    for index = 1, math.min(#favored, balance.chargen.class.favoredAttributeCount) do
        local id = favored[index]
        if not seenFavorites[id] then
            base[id] = base[id] + balance.chargen.favoredAttributeBonus
            seenFavorites[id] = true
        end
    end

    local cfg = balance.resources
    local physical = base.strength + base.endurance + base.agility + base.willpower
    base.health = math.max(cfg.health.minimum, cfg.health.base
        + base.endurance * cfg.health.enduranceMultiplier + raceBonus.health)
    base.magicka = math.max(cfg.magicka.minimum, cfg.magicka.base
        + base.intelligence * cfg.magicka.intelligenceMultiplier + raceBonus.magicka)
    base.fatigue = math.max(cfg.fatigue.minimum, cfg.fatigue.base
        + physical * cfg.fatigue.attributeSumMultiplier + raceBonus.fatigue)

    local gains, investments = {}, {}
    local points = balance.leveling.attributePointsPerLevel
    local choices = balance.leveling.resourceChoicesPerLevel
    for step = 1, level - 1 do
        local chosen = {}
        for _ = 1, points do
            allocate(attributes, profile.attributes, gains, step * points, chosen)
        end
        for point = 1, choices do
            allocate(resources, profile.resources, investments, (step - 1) * choices + point, {})
        end
    end
    local values = {}
    for _, id in ipairs(attributes) do
        values[#values + 1] = id .. '=' .. (base[id] + (gains[id] or 0))
    end
    for _, id in ipairs(resources) do
        values[#values + 1] = id .. '=' .. (base[id]
            + (investments[id] or 0) * balance.leveling.resourcePointsPerInvestment)
    end
    out:write('    [', string.format('%q', recordId), '] = {', table.concat(values, ', '), '},\n')
end
