---@omw-context player npc creature
-- Morrowind Requiem v0.96z81gq ACTOR-SYMMETRIC PERK AUTHORITY
-- Player ownership is delegated to the existing RequiemPerks owner.
-- NPC ownership is an explicit flat set loaded from scripts/Requiem/npcs.lua,
-- with optional persistent per-instance runtime overrides.  NPC prerequisite
-- graph validation is deliberately absent by design.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local npcSheets -- Nonhumanoid Creature registrations must not load NPC sheets.
local wardActors = require('scripts.Requiem.ward_actor_rules')

local Player = types.Player
local NPC = types.NPC
local perkCfg = balance.perks or {}
local npcSet = {}
local runtimeOverride = nil
local initialized = false

local function lower(v) return string.lower(tostring(v or '')) end
local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0 end
    return v
end
local function int(v, fallback) return math.floor(number(v, fallback) + 0.00001) end

local function playerPerks()
    if self.type ~= Player then return nil end
    return I.RequiemPerks
end

local function sanitizeList(value)
    local out = {}
    if type(value) ~= 'table' then return out end
    for k, v in pairs(value) do
        local id = nil
        if type(k) == 'number' then
            id = v
        elseif v == true then
            id = k
        end
        id = tostring(id or '')
        if id ~= '' then out[id] = true end
    end
    return out
end

local function copySet(src)
    local out = {}
    for id, active in pairs(src or {}) do
        if active == true then out[id] = true end
    end
    return out
end

local function setFromSheet()
    if self.type == Player or not wardActors.isEligible(self) then
        npcSet = {}
        initialized = true
        return
    end
    npcSheets = npcSheets or require('scripts.Requiem.npcs')
    local recordId = lower(self.recordId)
    local sheet = ((npcSheets or {}).byRecordId or {})[recordId]
    npcSet = sanitizeList(sheet and sheet.perks or {})
    initialized = true
end

local function ensureInitialized()
    if not initialized then setFromSheet() end
end

local function isActive(id)
    id = tostring(id or '')
    if id == '' then return false end
    local p = playerPerks()
    if p and type(p.isActive) == 'function' then
        local ok, active = pcall(p.isActive, id)
        return ok and active == true
    end
    ensureInitialized()
    return npcSet[id] == true
end

local function activeList()
    if self.type == Player then return {} end
    ensureInitialized()
    local out = {}
    for id, active in pairs(npcSet) do
        if active then out[#out + 1] = id end
    end
    table.sort(out)
    return out
end

local function hasMagicMastery(school, rank)
    local p = playerPerks()
    if p and type(p.hasMagicMastery) == 'function' then
        local ok, active = pcall(p.hasMagicMastery, school, rank)
        return ok and active == true
    end
    school, rank = lower(school), lower(rank)
    if school == '' or rank == '' then return false end
    return isActive('requiem.' .. school .. '.' .. rank)
end

local function armorCastingPenaltyMultipliers(spellRank)
    local p = playerPerks()
    if p and type(p.getArmorCastingPenaltyMultipliers) == 'function' then
        local ok, light, armored = pcall(p.getArmorCastingPenaltyMultipliers, spellRank)
        if ok then return light, armored end
    end

    local light, armored = 1.0, 1.0
    local ecfg = perkCfg.evasion or {}
    if isActive('requiem.evasion.agile_spellcasting') then
        light = math.max(0.0, number((ecfg.agileSpellcasting or {}).lightPenaltyMultiplier, 0.0))
    end

    local acfg = perkCfg.armor or {}
    local candidates = {
        { id='requiem.armor.combat_casting', key='combatCasting' },
        { id='requiem.armor.combat_trance', key='combatTrance' },
        { id='requiem.armor.combat_meditation', key='combatMeditation' },
        { id='requiem.armor.battle_mage', key='battleMage' },
    }
    spellRank = tostring(spellRank or '')
    for _, c in ipairs(candidates) do
        if isActive(c.id) then
            local pcfg = acfg[c.key] or {}
            if (pcfg.ranks or {})[spellRank] == true then
                armored = math.min(armored, math.max(0.0, number(pcfg.armoredPenaltyMultiplier, 0.0)))
            end
        end
    end
    return light, armored
end

local function battleMageSpellCostMultiplier(armoredBodyPieces)
    local p = playerPerks()
    if p and type(p.getBattleMageSpellCostMultiplier) == 'function' then
        local ok, a, b, c, d, e = pcall(p.getBattleMageSpellCostMultiplier, armoredBodyPieces)
        if ok then return a, b, c, d, e end
    end
    local pcfg = ((perkCfg.armor or {}).battleMage or {})
    local required = math.max(0, int(pcfg.requiredArmoredBodyPieces, 7))
    local totalSlots = math.max(required, int(pcfg.totalArmoredBodySlots, 8))
    local pieces = math.max(0, int(armoredBodyPieces, 0))
    local owned = isActive('requiem.armor.battle_mage')
    local qualified = owned and pieces >= required
    if not qualified then return 1.0, false, required, owned, totalSlots end
    return math.max(0.0, number(pcfg.globalSpellCostMultiplier, 0.85)), true, required, owned, totalSlots
end

local function conjurationSummonLimit()
    local p = playerPerks()
    if p and type(p.getConjurationSummonLimit) == 'function' then
        local ok, value = pcall(p.getConjurationSummonLimit)
        if ok and tonumber(value) then return math.max(1, int(value, 1)) end
    end
    local ccfg = perkCfg.conjuration or {}
    if isActive('requiem.conjuration.cognitive_flexibility_2') then
        return math.max(1, int((ccfg.cognitiveFlexibility2 or {}).summonLimit, 3))
    end
    if isActive('requiem.conjuration.cognitive_flexibility_1') then
        return math.max(1, int((ccfg.cognitiveFlexibility1 or {}).summonLimit, 2))
    end
    return math.max(1, int((((balance.magic or {}).conjuration or {}).baseSummonLimit), 1))
end

local function mutate(data)
    if self.type == Player or not wardActors.isEligible(self) or type(data) ~= 'table' then return end
    ensureInitialized()

    if data.clear == true then
        npcSet = {}
        runtimeOverride = copySet(npcSet)
    elseif data.replace ~= nil or data.perks ~= nil then
        npcSet = sanitizeList(data.replace or data.perks)
        runtimeOverride = copySet(npcSet)
    else
        for id in pairs(sanitizeList(data.add or {})) do npcSet[id] = true end
        for id in pairs(sanitizeList(data.remove or {})) do npcSet[id] = nil end
        runtimeOverride = copySet(npcSet)
    end

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:ActorPerks] NPC SET | actor=%s | record=%s | active=%d | prerequisiteValidation=false',
        tostring(self.id), tostring(self.recordId), #activeList()
    )) end
end

local function onInit()
    runtimeOverride = nil
    initialized = false
    setFromSheet()
end

local function onLoad(data)
    initialized = false
    runtimeOverride = nil
    setFromSheet()
    if self.type ~= Player and wardActors.isEligible(self)
        and type(data) == 'table' and type(data.requiemNpcPerks) == 'table' then
        npcSet = sanitizeList(data.requiemNpcPerks)
        runtimeOverride = copySet(npcSet)
    end
end

local function onSave()
    if self.type == Player or runtimeOverride == nil then return {} end
    return { requiemNpcPerks = activeList() }
end

return {
    interfaceName = 'RequiemActorPerks',
    interface = {
        version = 1,
        isActive = isActive,
        has = isActive,
        getActivePerks = activeList,
        hasMagicMastery = hasMagicMastery,
        getArmorCastingPenaltyMultipliers = armorCastingPenaltyMultipliers,
        getBattleMageSpellCostMultiplier = battleMageSpellCostMultiplier,
        getConjurationSummonLimit = conjurationSummonLimit,
    },
    engineHandlers = {
        onInit = onInit,
        onLoad = onLoad,
        onSave = onSave,
    },
    eventHandlers = {
        RequiemNpcPerksSet = mutate,
    },
}
