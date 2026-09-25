---@omw-context player
-- Morrowind Requiem v0.96z43 Marksman actor-parity / ammo audit test starter.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local I = require('openmw.interfaces')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local equipmentSet = require('scripts.Requiem.equipment_set_manifest')
local equipmentDb = require('scripts.Requiem.equipment_database')
local equipmentStats = require('scripts.Requiem.equipment_stats')

local Weapon = types.Weapon

local elapsed = 0.0
local done = false
local TAG = '[Requiem:MarksmanTestStarter]'

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end


local function auditCanonicalAmmo()
    local ammoCfg = ((balance.combat or {}).rangedAmmo or {})
    local rows = ammoCfg.materials or {}
    local fallbackKey = string.lower(tostring(ammoCfg.fallbackMaterial or 'basic'))
    local ids = {}
    for id, meta in pairs(equipmentSet.items or {}) do
        if type(meta) == 'table' and meta.supported == true
            and meta.note == 'ammunition-not-temperable'
        then
            ids[#ids + 1] = string.lower(tostring(id))
        end
    end
    table.sort(ids)

    local arrows, bolts, missing = 0, 0, 0
    for _, id in ipairs(ids) do
        local ok, rec = pcall(Weapon.record, id)
        if not ok or not rec then
            missing = missing + 1
            if requiemDebugEnabled() then print(string.format('%s AMMO MISSING | id=%s', TAG, id)) end
        else
            local material = select(1, equipmentStats.materialKey(rec)) or fallbackKey
            material = string.lower(tostring(material))
            local cfg = rows[material] or rows[fallbackKey] or {}
            local kind = rec.type == Weapon.TYPE.Bolt and 'bolt' or 'arrow'
            if kind == 'bolt' then bolts = bolts + 1 else arrows = arrows + 1 end
            local targetDamage = kind == 'bolt'
                and number(cfg.boltMaxDamage, 12.5)
                or number(cfg.arrowMaxDamage, 10.5)
            local ap = kind == 'bolt'
                and number(cfg.boltArmorPenetration, 0.16)
                or number(cfg.arrowArmorPenetration, 0.10)
            if requiemDebugEnabled() then print(string.format(
                '%s AMMO | id=%s | type=%s | material=%s | native=%g..%g | targetMax=%.1f | AP=%.1f%% | weight=%.3f | value=%d | craftable=%s',
                TAG, id, kind, material, number(rec.chopMinDamage, 0), number(rec.chopMaxDamage, 0),
                targetDamage, ap * 100.0, number(rec.weight, 0), math.floor(number(rec.value, 0) + 0.5),
                tostring(((equipmentSet.items or {})[id] or {}).craftable == true)
            )) end
        end
    end
    if requiemDebugEnabled() then print(string.format('%s AMMO AUDIT READY | canonical=%d arrows=%d bolts=%d missing=%d | runtime weight/value captured above',
        TAG, #ids, arrows, bolts, missing)) end
end

local function tryApply()
    local cfg = (((balance.perks or {}).marksman or {}).testBootstrap or {})
    if cfg.enabled ~= true then done = true; return end
    local leveling = I.RequiemLeveling
    local perks = I.RequiemPerks
    if not leveling or type(leveling.debugSetSkillBase) ~= 'function'
        or not perks or type(perks.getPerkPoints) ~= 'function'
        or type(perks.grantPerkPoints) ~= 'function'
    then return end

    local skill = math.max(0, math.floor(number(cfg.setMarksmanSkill, 100)))
    if leveling.debugSetSkillBase('marksman', skill) ~= true then return end
    local targetPoints = math.max(0, math.floor(number(cfg.grantPerkPoints, 16)))
    local current = math.max(0, math.floor(number(perks.getPerkPoints(), 0)))
    if current < targetPoints then
        perks.grantPerkPoints(targetPoints - current, 'v0.96z43 Marksman test starter')
    end
    local rangedIds, light, heavy = {}, 0, 0
    for id, item in pairs(equipmentSet.items or {}) do
        if item.supported == true and (item.rangedClass == 'light' or item.rangedClass == 'heavy') then
            rangedIds[string.lower(tostring(id))] = item.rangedClass
        end
    end
    for id, item in pairs(equipmentDb.items or {}) do
        if item.artifact == true and (item.rangedClass == 'light' or item.rangedClass == 'heavy') then
            rangedIds[string.lower(tostring(id))] = item.rangedClass
        end
    end
    for _, class in pairs(rangedIds) do
        if class == 'light' then light = light + 1 else heavy = heavy + 1 end
    end
    local ballistic = ((balance.combat or {}).rangedBallistics or {})
    auditCanonicalAmmo()
    if requiemDebugEnabled() then print(string.format('%s READY | Marksman=%d | perkPoints=%d>= %d | canonicalRanged=%d (Light=%d Heavy=%d) | RCT root; Ranger; Eagle Eye -> Focus -> Quick Shot OR Rapid Reload + Power Shot(75); Precise -> Piercing -> Penetrating; Stunning Precision(100) requires Power + Penetrating | carry +%.0f | EagleEye Block-button zoom x2; Focus time x0.50 | projectileSpeed %.0f..%.0f | ammo ladder audited | NPC parity: actor-state bridge ON, NPC perks NONE, no-Ranger WALK gate ON',
        TAG, skill, math.max(current, targetPoints), targetPoints, light + heavy, light, heavy, number(cfg.debugCarryWeightBonus, 0.0),
        number(ballistic.projectileMinSpeed, 400.0), number(ballistic.projectileMaxSpeed, 3000.0))) end
    done = true
end

return {
    engineHandlers = {
        onLoad = function() elapsed = 0.0; done = false end,
        onUpdate = function(dt)
            if done then return end
            elapsed = elapsed + math.max(0.0, number(dt, 0.0))
            if elapsed >= 0.65 then tryApply() end
        end,
    },
}
