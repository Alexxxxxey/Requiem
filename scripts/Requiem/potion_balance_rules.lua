-- Shared ordinary-potion balance, mixture pricing and crafted tier recognition.
-- Pure Lua: LOAD, GLOBAL and PLAYER use the same authored values.
local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.potion_catalog')
local effects = require('scripts.Requiem.alchemy_mvp_effects')
local quality = require('scripts.Requiem.alchemy_quality')
local cfg = balance.alchemyMvp or {}
local M = {}

function M.profile(effectKey)
    local def = effects.get(effectKey)
    if not def then return nil end
    if effects.isPoison(effectKey) then
        return ((balance.alchemyPoison or {}).profiles or {})[effectKey]
    end
    return (cfg.effectProfiles or {})[effectKey] or (cfg.profiles or {})[def.profile]
end

function M.value(effectKey, tierKey)
    if not effects.isSupported(effectKey) then return nil end
    tierKey = catalog.effectiveTier(effectKey, tierKey)
    local authored = (cfg.potionValues or {})[effectKey]
    if type(authored) == 'table' then return tonumber(authored[quality.index(tierKey)]) end
    if authored ~= nil then return tonumber(authored) end
    return tonumber((cfg.tierValues or {})[tierKey])
end

function M.mixtureValue(effectKeys, tierKey)
    local seen, largest, total, count, poisonLargest = {}, 0, 0, 0, nil
    for _, key in ipairs(effectKeys or {}) do
        if not seen[key] then
            local value = M.value(key, tierKey)
            if value == nil then return nil end
            seen[key] = true
            if effects.isPoison(key) then
                poisonLargest = math.max(poisonLargest or 0, value)
            else
                count = count + 1
                largest, total = math.max(largest, value), total + value
            end
        end
    end
    -- Adverse effects do not increase a drinkable mixture's sale value. Pure
    -- weapon poisons retain their existing tier price.
    if count == 0 then return poisonLargest end
    if count == 1 then return largest end
    local pricing = cfg.mixturePricing or {}
    local price = largest + (total - largest) * pricing.additionalEffectValueMultiplier
    local step = pricing.roundingIncrement
    return math.floor(price / step + 0.5) * step
end

local function copyEffect(source)
    local result = {
        id=source.id, range=source.range, area=tonumber(source.area) or 0,
        duration=tonumber(source.duration) or 0,
        magnitudeMin=tonumber(source.magnitudeMin) or 0,
        magnitudeMax=tonumber(source.magnitudeMax) or 0,
    }
    if source.affectedSkill then result.affectedSkill=source.affectedSkill end
    if source.affectedAttribute then result.affectedAttribute=source.affectedAttribute end
    return result
end

-- One record composition for brewing and recognition. Harmful selectors stay
-- inert until the existing potion owner splits a drinkable mixture into its
-- independent beneficial and adverse payloads. Pure poison bottles keep coating.
function M.mixtureEffects(effectKeys, tierKey, potionRecords, preserveOrder)
    local keys, seen = {}, {}
    for _, key in ipairs(effectKeys or {}) do
        if not effects.isSupported(key) then return nil, 'potion_effect_unsupported:' .. tostring(key) end
        if not seen[key] then
            seen[key]=true; keys[#keys+1]=key
        end
    end
    if #keys == 0 then return nil, 'potion_effects_empty' end
    if not preserveOrder then table.sort(keys) end
    local result = {}
    for _, key in ipairs(keys) do
        local id=catalog.recordId(key,tierKey)
        local source=potionRecords and id and potionRecords[id]
        local effect=source and source.effects and source.effects[1]
        if not effect then return nil, 'potion_effect_missing:' .. tostring(id) end
        result[#result+1]=copyEffect(effect)
    end
    return result
end

local function lower(value) return string.lower(tostring(value or '')) end
local function near(a, b)
    a, b = tonumber(a), tonumber(b)
    return a ~= nil and b ~= nil and math.abs(a - b) < 0.0001
end
local function matchingEffect(actual, expected)
    if lower(actual.id) ~= lower(expected.id) or actual.range ~= expected.range then return false end
    for _, field in ipairs({'duration', 'area', 'magnitudeMin', 'magnitudeMax'}) do
        if not near(actual[field] or 0, expected[field] or 0) then return false end
    end
    return actual.affectedSkill == expected.affectedSkill
        and actual.affectedAttribute == expected.affectedAttribute
end

-- Static IDs/approved aliases already have authored tiers in the priority owner.
-- Unknown records qualify only as an exact canonical composition, including the
-- authored mixture value and inherited bottle appearance. Price alone is not a tier.
function M.tierForRecord(record, potionRecords, includePoisons)
    if not record or not potionRecords or record.isAutocalc == true
        or (record.mwscript and record.mwscript ~= '') then return nil end
    local byMagicId = {}
    for key, def in pairs(effects.effects or {}) do
        if def.supported == true then
            local id=lower(def.bottleEffectId or def.magicEffectId)
            byMagicId[id]=byMagicId[id] or {}
            byMagicId[id][#byMagicId[id]+1]=key
        end
    end
    for _, candidate in ipairs(quality.tiers or {}) do
        local keys, seen, valid, hasPositive = {}, {}, true, false
        for _, actual in ipairs(record.effects or {}) do
            local found
            for _, key in ipairs(byMagicId[lower(actual.id)] or {}) do
                local source=potionRecords[catalog.recordId(key,candidate)]
                local expected=source and source.effects and source.effects[1]
                if expected and matchingEffect(actual,expected) then
                    if found then valid=false; break end
                    found=key
                end
            end
            if not found or seen[found] then valid=false; break end
            seen[found]=true; keys[#keys+1]=found
            if not effects.isPoison(found) then hasPositive=true end
        end
        local groups={}
        for _, key in ipairs(keys) do groups[#groups+1]={key=key} end
        local tierKey=catalog.resultTier(groups,candidate)
        local templateKey=keys[1]
        for _, key in ipairs(keys) do
            if not catalog.isFixed(key) then templateKey=key; break end
        end
        local template=templateKey and potionRecords[catalog.recordId(templateKey,tierKey)]
        if valid and (hasPositive or includePoisons) and template and near(record.weight, template.weight)
            and near(record.value, M.mixtureValue(keys, tierKey))
            and lower(record.model) == lower(template.model)
            and lower(record.icon) == lower(template.icon) then
            local expected=M.mixtureEffects(keys,tierKey,potionRecords)
            local matches=expected and #expected==#record.effects
            local used={}
            for _, actual in ipairs(record.effects or {}) do
                local found
                for index, effect in ipairs(expected or {}) do
                    if not used[index] and matchingEffect(actual,effect) then found=index; break end
                end
                if not found then matches=false; break end
                used[found]=true
            end
            if matches then return tierKey,keys end
        end
    end
    return nil
end

-- Distinct shared effects are considered in ingredient selection / slot order.
function M.ingredientGroups(ids, skill, known)
    local data=require('scripts.Requiem.alchemy_mvp_data')
    local groups,order={},{}
    for _,id in ipairs(ids) do
        local ingredient=data.get(id)
        for _,effect in ipairs(ingredient and ingredient.effects or {}) do
            if effects.isCraftable(effect.key) and skill>=(cfg.slotSkillRequirements[effect.slot] or 0)
                and (not known or known(id,effect)) then
                local group=groups[effect.key]
                if not group then
                    group={key=effect.key,entries={}}
                    groups[effect.key]=group
                    order[#order+1]=group
                end
                group.entries[#group.entries+1]={recordId=id,effect=effect}
            end
        end
    end
    local kept={}
    for _,group in ipairs(order) do
        if #group.entries>=2 then
            table.sort(group.entries,function(a,b)return a.effect.potency>b.effect.potency end)
            group.ingredientTier=data.qualityForPotencies(group.entries[1].effect.potency,group.entries[2].effect.potency)
            kept[#kept+1]=group
            if #kept==cfg.maxPotionEffects then break end
        end
    end
    return kept
end

local singles={}
for key,line in pairs(catalog.lines) do
    for tier,id in pairs(line.records) do singles[id]={tier=tier,keys={key}} end
end

function M.bottle(id,records)
    local rec=records[id]
    if not rec or (rec.mwscript and rec.mwscript~='') then return nil end
    local single=singles[lower(id)]
    if single then return single end
    if lower(id):match('^generated:') then
        local tier,keys=M.tierForRecord(rec,records,true)
        if tier then return {tier=tier,keys=keys} end
    elseif (cfg.normalization or {}).enabled then
        local alias=require('scripts.Requiem.potion_replacements').targetId(id)
        local canonical=alias and records[alias]
        if canonical and rec.effects and #rec.effects==1 and matchingEffect(rec.effects[1],canonical.effects[1]) then
            return singles[alias]
        end
    end
end

function M.bottleRecipe(first,second)
    if not first or not second then return nil,'AlchemyMixChoose' end
    if first.tier~=second.tier then return nil,'AlchemyMixEqualQuality' end
    local tier=first.tier
    local groups,seen={},{}
    for _,bottle in ipairs({first,second}) do
        for _,key in ipairs(bottle.keys) do
            if not seen[key] and #groups<cfg.maxPotionEffects then
                groups[#groups+1]={key=key}
                seen[key]=true
            end
        end
    end
    if #groups==1 and #first.keys==1 and #second.keys==1 then
        local index=quality.index(tier)
        if catalog.isFixed(groups[1].key) or index==#quality.tiers then return nil,'AlchemyMixNoUpgrade' end
        tier=quality.key(index+1)
    end
    return groups,tier
end

return M
