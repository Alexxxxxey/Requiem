---@omw-context global
-- Morrowind Requiem v0.96z81m — enchanting/recharge/disenchant test fixture.
-- Generates isolated test enchantments/items at runtime, so no vanilla artifact
-- or quest item has to be repurposed for testing.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local cfg = ((balance.enchantingMvp or {}).testBootstrap or {})
local L = core.l10n('Requiem')
local TAG = '[Requiem:EnchantingTest]'
local Actor, Item = types.Actor, types.Item
local Weapon, Clothing, Miscellaneous, Creature = types.Weapon, types.Clothing, types.Miscellaneous, types.Creature

local function firstRecord(list, predicate)
    for _, rec in ipairs(list) do
        if not predicate or predicate(rec) then return rec end
    end
    return nil
end

local function weaponTemplate()
    local ok, rec = pcall(Weapon.record, 'steel longsword')
    if ok and rec then return rec end
    return firstRecord(Weapon.records, function(r)
        local t = r.type
        return t ~= Weapon.TYPE.Arrow and t ~= Weapon.TYPE.Bolt
            and t ~= Weapon.TYPE.MarksmanBow and t ~= Weapon.TYPE.MarksmanCrossbow
            and t ~= Weapon.TYPE.MarksmanThrown
    end)
end

local function ringTemplate()
    local preferred = { 'exquisite_ring_01', 'expensive_ring_01', 'common_ring_01' }
    for _, id in ipairs(preferred) do
        local ok, rec = pcall(Clothing.record, id)
        if ok and rec then return rec end
    end
    return firstRecord(Clothing.records, function(r) return r.type == Clothing.TYPE.Ring end)
end

local function effectExists(id)
    if not id or tostring(id) == '' then return false end
    local ok, rec = pcall(function() return core.magic.effects.records[tostring(id)] end)
    return ok and rec ~= nil
end

local function createEnchant(effectId, mode, magnitude)
    if not effectExists(effectId) then
        if requiemDebugEnabled() then print(string.format('%s SKIP EFFECT | id=%s unavailable', TAG, tostring(effectId))) end
        return nil
    end
    local range = mode == 'strike' and core.magic.RANGE.Touch or core.magic.RANGE.Self
    local enchType = mode == 'strike' and core.magic.ENCHANTMENT_TYPE.CastOnStrike or core.magic.ENCHANTMENT_TYPE.ConstantEffect
    local draft = core.magic.enchantments.createRecordDraft({
        type=enchType,
        charge=mode == 'strike' and 100 or 0,
        cost=mode == 'strike' and 10 or 0,
        isAutocalc=false,
        effects={{
            id=effectId, range=range, area=0,
            duration=mode == 'strike' and 1 or 0,
            magnitudeMin=magnitude, magnitudeMax=magnitude,
        }},
    })
    local ok, rec = pcall(world.createRecord, draft)
    if not ok then
        if requiemDebugEnabled() then print(string.format('%s ENCHANT CREATE FAILED | effect=%s | %s', TAG, tostring(effectId), tostring(rec))) end
        return nil
    end
    return rec
end

local function createItem(template, kind, name, enchantId)
    if not template or not enchantId then return nil end
    local draft
    if kind == 'weapon' then
        draft = Weapon.createRecordDraft({
            template=template, name=name, enchant=enchantId, enchantCapacity=100, isMagical=true,
        })
    else
        draft = Clothing.createRecordDraft({
            template=template, name=name, enchant=enchantId, enchantCapacity=100,
        })
    end
    local ok, rec = pcall(world.createRecord, draft)
    if not ok then
        if requiemDebugEnabled() then print(string.format('%s ITEM RECORD FAILED | %s | %s', TAG, tostring(name), tostring(rec))) end
        return nil
    end
    return rec
end

local function grant(inv, record)
    if not record then return nil end
    local ok, obj = pcall(world.createObject, record.id, 1)
    if not ok or not obj then return nil end
    local moved = pcall(obj.moveInto, obj, inv)
    if not moved then pcall(obj.remove, obj); return nil end
    return obj
end

local function bestSoulInRange(minExclusive, maxInclusive)
    local best=nil
    local bestPower=-1
    for _, rec in ipairs(Creature.records) do
        local power=tonumber(rec.soulValue) or 0
        if power>minExclusive and power<=maxInclusive and power>bestPower then
            best=rec
            bestPower=power
        end
    end
    return best
end

local function grantSoul(inv, gemId, soulId)
    local okGem, gemRec = pcall(Miscellaneous.record, gemId)
    local okSoul, soulRec = pcall(Creature.record, soulId)
    if not okGem or not gemRec or not okSoul or not soulRec then
        if requiemDebugEnabled() then print(string.format('%s SOUL FIXTURE SKIP | gem=%s soul=%s', TAG, tostring(gemId), tostring(soulId))) end
        return nil
    end
    local obj = grant(inv, gemRec)
    if not obj then return nil end
    local okSet = pcall(function() Item.itemData(obj).soul = soulRec.id end)
    if not okSet then pcall(obj.remove,obj,1); return nil end
    return obj
end

local function onPlayerAdded(player)
    if cfg.enabled ~= true or cfg.grantItems == false or not player then return end
    local inv = Actor.inventory(player)
    if not inv then return end

    local pure = ((balance.pureBonuses or {}).effects or {})
    local detect = balance.detectLife or {}
    local wTemplate = weaponTemplate()
    local rTemplate = ringTemplate()
    if not wTemplate then
        if requiemDebugEnabled() then print(TAG .. ' NO WEAPON TEMPLATE; fixture aborted') end
        return
    end
    if not rTemplate then rTemplate = nil end

    local defs = {
        { 'EnchantingTestItemFire', 'firedamage', 'strike', 8, 'weapon' },
        { 'EnchantingTestItemFrost', 'frostdamage', 'strike', 8, 'weapon', 'shared_frost' },
        { 'EnchantingTestItemFrostTwin', 'frostdamage', 'strike', 8, 'weapon', 'shared_frost' },
        { 'EnchantingTestItemShock', 'shockdamage', 'strike', 8, 'weapon' },
        { 'EnchantingTestItemShield', 'shield', 'constant', 10, 'ring' },
        { 'EnchantingTestItemHealth', (pure.maxHealth or {}).id or 'requiem_fortify_max_health', 'constant', 15, 'ring' },
        { 'EnchantingTestItemMagicka', (pure.maxMagicka or {}).id or 'requiem_fortify_max_magicka', 'constant', 15, 'ring' },
        { 'EnchantingTestItemStamina', (pure.maxFatigue or {}).id or 'requiem_fortify_max_fatigue', 'constant', 15, 'ring' },
        { 'EnchantingTestItemMagickaRegen', (pure.magickaRegeneration or {}).id or 'requiem_fortify_magicka_regeneration', 'constant', 15, 'ring' },
        { 'EnchantingTestItemMovement', (pure.movementSpeed or {}).id or 'requiem_fortify_movement_speed', 'constant', 10, 'ring' },
        -- Control item: visible in the picker but must be rejected by catalogue policy.
        { 'EnchantingTestItemUniqueDetectLife', detect.effectId or 'requiem_detect_life', 'constant', 50, 'ring' },
    }

    local granted = 0
    local sharedEnchants = {}
    for _, def in ipairs(defs) do
        local sharedKey = def[6]
        local ench = sharedKey and sharedEnchants[sharedKey] or nil
        if not ench then
            ench = createEnchant(def[2], def[3], def[4])
            if sharedKey and ench then sharedEnchants[sharedKey] = ench end
        end
        local useRing = def[5] == 'ring' and rTemplate ~= nil
        local itemRec = createItem(useRing and rTemplate or wTemplate, useRing and 'ring' or 'weapon', L(def[1]), ench and ench.id)
        local obj = grant(inv, itemRec)
        if obj then
            granted = granted + 1
            -- Keep one charged weapon partially depleted so Recharge has an
            -- immediately testable target.
            if def[1] == 'EnchantingTestItemFire' then
                pcall(function() Item.itemData(obj).enchantmentCharge = 20 end)
            end
        end
    end

    local blank = 0
    if cfg.grantBlankItems ~= false then
        if grant(inv, wTemplate) then blank = blank + 1 end
        if rTemplate and grant(inv, rTemplate) then blank = blank + 1 end
    end

    local souls = 0
    if cfg.grantFilledSoulGems ~= false then
        if grantSoul(inv, 'misc_soulgem_petty', 'mudcrab') then souls = souls + 1 end

        local commonSoul=bestSoulInRange(60,120)
        if commonSoul and grantSoul(inv,'misc_soulgem_common',commonSoul.id) then
            souls=souls+1
            if requiemDebugEnabled() then print(string.format('%s SOUL GATE FIXTURE | tier=experienced | soul=%s | power=%.0f',TAG,tostring(commonSoul.id),tonumber(commonSoul.soulValue) or 0)) end
        end
        local greaterSoul=bestSoulInRange(120,180)
        if greaterSoul and grantSoul(inv,'misc_soulgem_greater',greaterSoul.id) then
            souls=souls+1
            if requiemDebugEnabled() then print(string.format('%s SOUL GATE FIXTURE | tier=expert | soul=%s | power=%.0f',TAG,tostring(greaterSoul.id),tonumber(greaterSoul.soulValue) or 0)) end
        end

        if grantSoul(inv, 'misc_soulgem_grand', 'golden saint') then souls = souls + 1 end
    end

    if requiemDebugEnabled() then print(string.format('%s READY | v0.96z81m | enchanted=%d | blank=%d | filledSouls=%d | perkGateSouls=true | learnableFixture=10 | duplicateFrostPair=2 | uniqueControl=1', TAG, granted, blank, souls)) end
end

return { engineHandlers = { onPlayerAdded = onPlayerAdded } }
