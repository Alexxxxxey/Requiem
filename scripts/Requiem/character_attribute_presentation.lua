-- Shared read-only attribute presentation. Gameplay owners supply current
-- values and attribute-only contributions; no balance formulas belong here.
local M = {}

M.order = {
    { id = 'strength', labelKey = 'AttributeStrength' },
    { id = 'intelligence', labelKey = 'AttributeIntelligence' },
    { id = 'willpower', labelKey = 'AttributeWillpower' },
    { id = 'agility', labelKey = 'AttributeAgility' },
    { id = 'speed', labelKey = 'AttributeSpeed' },
    { id = 'endurance', labelKey = 'AttributeEndurance' },
    { id = 'personality', labelKey = 'AttributePersonality' },
}

local unavailable = '—'
local function finite(value)
    value = tonumber(value)
    if value and value == value and value > -math.huge and value < math.huge then return value end
end

local function signed(value, percent)
    value = finite(value)
    if value == nil then return unavailable end
    if math.abs(value) < 0.05 then value = 0 end
    return string.format(percent and '%+.1f%%' or '%+.1f', value)
end

local function reduction(value)
    value = finite(value)
    if value == nil then return unavailable end
    value = math.max(0, value)
    return value < 0.05 and '0.0%' or string.format('-%.1f%%', value)
end

local function row(id, breakdown)
    local value = type(breakdown) == 'table' and breakdown[id]
    return type(value) == 'table' and value or nil
end

function M.value(id, breakdown, nativeStat)
    local current = row(id, breakdown)
    local value = current and finite(current.value)
    if value ~= nil then return value end
    return nativeStat and finite(nativeStat.modified) or nil
end

-- Attribute-only owner fields and the same pure getters used by gameplay.
-- The reward draft projects these contributions, never total equipment effects.
local bonuses = {
    strength = { key='StatsAttributeStrengthContribution', fields={
        {'melee','attributeMeleeDamagePercent','strengthMeleeBonusPercent','percent'},
        {'carry','attributeCarryBonus','strengthCarryBonus','points'},
        {'unarmed','attributeHandToHandFlatBonus','strengthHandToHandFlatBonus','points'},
    } },
    endurance = { key='StatsAttributeEnduranceContribution', fields={
        {'disease','attributeDiseaseResistancePercent','enduranceDiseaseResistancePercent','percent'},
        {'poison','attributePoisonResistancePercent','endurancePoisonResistancePercent','percent'},
        {'fatigue','attributeFatigueRegenPercent','enduranceFatigueRegenBonusPercent','percent'},
        {'alcohol','severeIntoxicationThreshold',nil,'threshold'},
    } },
    agility = { key='StatsAttributeAgilityContribution', fields={
        {'short','attributeShortBladeDamagePercent','agilityShortBladeBonusPercent','percent'},
        {'ranged','attributeRangedDamagePercent','agilityRangedBonusPercent','percent'},
    } },
    speed = { key='StatsAttributeSpeedContribution', fields={
        {'movement','attributeMovementPercent','speedMovementBonusPercent','percent'},
    } },
    willpower = { key='StatsAttributeWillpowerContribution', fields={
        {'regen','attributeMagickaRegenPercent','willpowerMagickaRegenBonusPercent','percent'},
        {'magic','attributeMagicResistancePercent','willpowerMagicResistancePercent','percent'},
    } },
    intelligence = { key='StatsAttributeIntelligenceContribution', fields={
        {'cost','spellCostReductionPercent','intelligenceSpellCostReductionPercent','reduction'},
    } },
    personality = { key='StatsAttributePersonalityContribution', fields={
        {'contribution','dispositionBonus','personalityDispositionPoints','disposition'},
    } },
}
local function format(value, kind)
    if kind=='threshold' then
        value=finite(value)
        return value and string.format('%g',value) or unavailable
    end
    if kind=='reduction' then return reduction(value) end
    if kind=='disposition' then
        value=finite(value)
        return value and string.format('%+.0f',value) or unavailable
    end
    return signed(value,kind=='percent')
end

function M.contribution(id, breakdown, L, projected)
    local spec,r=bonuses[id],row(id,breakdown)
    if not spec or not r then return unavailable end
    if id=='personality' and finite(r.dispositionBonus)==nil then return unavailable end
    local after,params=row(id,projected),{}
    for _,field in ipairs(spec.fields) do
        local text=format(r[field[2]],field[4])
        if after then text=text..' -> '..format(after[field[2]],field[4]) end
        params[field[1]]=text
    end
    return L(spec.key,params)
end

function M.previewContribution(id, value, increase, L, baseValue)
    local spec=bonuses[id]
    value,increase=finite(value),finite(increase)
    if not spec or value==nil or increase==nil or increase<0 then return unavailable end
    local derived=require('scripts.Requiem.derived_attributes')
    local function calculate(points)
        local result={}
        for _,field in ipairs(spec.fields) do
            if field[4]=='threshold' then
                if finite(baseValue) then
                    result[field[2]]=require('scripts.Requiem.alcohol_rules').severeThreshold(baseValue+points)
                end
            else
                result[field[2]]=derived[field[3]](value+points)
            end
        end
        return {[id]=result}
    end
    return M.contribution(id,calculate(0),L,increase>0 and calculate(increase) or nil)
end

return M
