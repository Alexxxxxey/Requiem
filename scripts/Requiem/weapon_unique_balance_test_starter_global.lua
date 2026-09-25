---@omw-context global
-- Morrowind Requiem v0.96z81dr UNIQUE WEAPON BALANCE TEST STARTER

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local unique = require('scripts.Requiem.equipment_weapon_unique_balance')
local TAG = '[Requiem:UniqueWeaponTest]'
local done = false

local function sample(id)
    local r = (unique.items or {})[string.lower(id)]
    if not r then if requiemDebugEnabled() then print(string.format('%s SAMPLE_MISSING | id=%s', TAG, id)) end; return end
    if requiemDebugEnabled() then print(string.format('%s SAMPLE | id=%s | category=%s | profile=%s | material=%s | damage=%s | weight=%.2f | value=%d | damageMult=%s',
        TAG, id, tostring(r.uniqueWeaponCategory), tostring(r.uniqueWeaponProfile), tostring(r.uniqueWeaponMaterial),
        tostring(r.damage or 'ammo-owned'), tonumber(r.weight) or 0, tonumber(r.requiemValue) or 0, tostring(r.uniqueDamageMultiplier or 'n/a'))) end
end

local function runOnce()
    if done then return end
    done = true
    local c = unique.counts or {}
    if requiemDebugEnabled() then print(string.format('%s READY | version=v0.96z81dr | total=%d | artifacts=%d | namedUniques=%d | damageOverrides=%d | skippedTechnical=%d | missingRecord=%d | missingProfile=%d | externalUniqueScope=false',
        TAG, tonumber(c.total) or 0, tonumber(c.artifacts) or 0, tonumber(c.namedUniques) or 0,
        tonumber(c.damageOverrides) or 0, tonumber(c.skippedTechnical) or 0, tonumber(c.missingRecord) or 0, tonumber(c.missingProfile) or 0)) end
    sample('sunder')
    sample('keening')
    sample('nerevarblade_01')
    sample('katana_goldbrand_unique')
    sample('katana_bluebrand_unique')
    sample('claymore_chrysamere_unique')
    sample('longsword_umbra_unique')
    sample('warhammer_crusher_unique')
    sample('stendar_hammer_unique')
    sample('longbow_shadows_unique')
end

return { engineHandlers = { onInit = runOnce, onLoad = runOnce } }
