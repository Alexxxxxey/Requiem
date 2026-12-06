-- Victim adapter for the PLAYER/NPC contact owner's Hit-time receipt. The same
-- Combat pipeline resolves accuracy, Avoidance, Guard, normalization and magic.
local core = require('openmw.core')
local I = require('openmw.interfaces')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local rules = require('scripts.Requiem.bow_enchantments')
local log = require('scripts.Requiem.debug_log')
local Actor, Player, Weapon = types.Actor, types.Player, types.Weapon
local cfg = (balance.combat or {}).meleeContact or {}
local modes = (balance.combat or {}).attackModes or {}
local receipts, receiptOrder = {}, {}
local M = {}
local function number(value, fallback) return tonumber(value) or fallback or 0 end
local function valid(object)
    if not object then return false end
    local ok, result = pcall(object.isValid, object)
    return ok and result == true
end
local function integer(value) return type(value) == 'number' and value >= 1 and value % 1 == 0 end
local function keep(id)
    receipts[id] = true; receiptOrder[#receiptOrder + 1] = id
    local limit = math.max(1, math.floor(number(cfg.recentHitLimit, 256)))
    while #receiptOrder > limit do receipts[table.remove(receiptOrder, 1)] = nil end
end
local function contactId(data)
    if type(data.contactId) ~= 'string' then return nil end
    local prefix = 'owned-melee:' .. tostring(data.attacker.id) .. ':'
    if data.contactId:sub(1, #prefix) ~= prefix then return nil end
    local suffix = data.contactId:sub(#prefix + 1)
    local value = tonumber(suffix)
    if not integer(value) or tostring(value) ~= suffix then return nil end
    return data.contactId
end
local function attackType(value)
    if value == 'Chop' then return I.Combat.ATTACK_TYPES.Chop, 'chop' end
    if value == 'Slash' then return I.Combat.ATTACK_TYPES.Slash, 'slash' end
    if value == 'Thrust' then return I.Combat.ATTACK_TYPES.Thrust, 'thrust' end
end
local function nativeStrengthMultiplier(attacker)
    local getter = Actor.stats.attributes.strength
    local ok, stat = pcall(getter, attacker)
    local strength = ok and stat and number(stat.modified, 30) or 30
    return math.max(.0001, number(core.getGMST('fDamageStrengthBase'), .5)
        + strength * number(core.getGMST('fDamageStrengthMult'), 1) * .1)
end
local function finiteNumber(value)
    return type(value) == 'number' and value == value and math.abs(value) < math.huge and value or nil
end
local function diagnosticHealth(actor)
    local ok, value = pcall(function() return Actor.stats.dynamic.health(actor).current end)
    return ok and finiteNumber(value) or nil
end
local function diagnosticContact(attack)
    if not (cfg.diagnostics and cfg.diagnostics.enabled == true)
        or type(attack) ~= 'table' or attack.requiemOwnedMelee ~= true
        or not valid(attack.attacker) or attack.attacker.type ~= Player
        or not Actor.objectIsInstance(attack.attacker) then return nil end
    return contactId({attacker = attack.attacker, contactId = attack.requiemContactId})
end
local function diagnosticResult(localSelf, attack, id, before, ok, err)
    local damage = type(attack.damage) == 'table' and attack.damage or {}
    local pending = attack.requiemMeleePending == true
    local stage = not ok and 'combat-error' or pending and 'pending-enchantment'
        or attack.successful == true and 'resolved' or 'cancelled'
    attack.attacker:sendEvent('RequiemMeleeContactDiagnostic', {
        contactId = id, target = tostring(localSelf.object or localSelf), stage = stage,
        successful = attack.successful == true,
        damageHealth = finiteNumber(damage.health), damageFatigue = finiteNumber(damage.fatigue),
        damageMagicka = finiteNumber(damage.magicka),
        -- Immediate read-only samples, not proof that queued native damage has
        -- already appeared in actor stats or that it came from this hit alone.
        healthBefore = before, healthAfter = diagnosticHealth(localSelf),
        pendingEnchantment = pending, committed = attack.requiemMeleeCommitted == true,
        avoidanceResolved = attack.requiemAvoidanceResolved == true,
        weaponSkillNotified = attack.requiemWeaponSkillNotified == true,
        error = not ok and tostring(err) or nil,
    })
end
local function pack(...) return {n = select('#', ...), ...} end
function M.observeCombat(localSelf, attack)
    local okId, id = pcall(diagnosticContact, attack)
    if not okId or not id then return I.Combat.onHit(attack) end
    local before = diagnosticHealth(localSelf)
    local result = pack(pcall(I.Combat.onHit, attack))
    -- Reporting can never change acceptance, damage, payment or error behavior.
    pcall(diagnosticResult, localSelf, attack, id, before, result[1], result[2])
    if not result[1] then error(result[2], 0) end
    return unpack(result, 2, result.n)
end
function M.suppressNative(attack)
    return cfg.enabled == true and type(attack) == 'table' and attack.requiemOwnedMelee ~= true
        and attack.attacker and (attack.attacker.type == Player
            or rules.ownsNpcContact(attack.attacker, attack.weapon))
        and attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Melee
        and rules.ownsPhysicalContact(attack.weapon) == true or false
end
function M.onFallback(localSelf, data)
    if cfg.enabled ~= true or type(data) ~= 'table' or not integer(data.serial)
        or not valid(data.attacker) or (data.attacker.type ~= Player
            and not rules.ownsNpcContact(data.attacker, data.weapon))
        or not Actor.objectIsInstance(data.attacker) or Actor.isDead(data.attacker) or Actor.isDead(localSelf)
        or not valid(data.weapon) or not rules.ownsPhysicalContact(data.weapon)
        or not data.hitPos or not localSelf.cell or not data.attacker.cell then return false end
    local okSpace, same = pcall(localSelf.cell.isInSameSpace, localSelf.cell, data.attacker)
    if not okSpace or not same then return false end
    local id = contactId(data)
    if not id or receipts[id] then return false end
    local kind, prefix = attackType(data.attackType)
    if not kind then return false end
    local power = data.mode == 'POWER'
    if not power and data.mode ~= 'NORMAL' then return false end
    local strength = number(power and modes.powerSyntheticStrength or modes.normalSyntheticStrength)
    if data.rawCharge ~= strength or strength < 0 or strength > 1 then return false end
    local okRecord, record = pcall(Weapon.record, data.weapon)
    if not okRecord or not record or tostring(record.id or data.weapon.recordId or '') ~= data.weaponId then return false end
    local minimum = number(record[prefix .. 'MinDamage'])
    local maximum = number(record[prefix .. 'MaxDamage'])
    local engineRaw = (minimum + (maximum - minimum) * strength) * nativeStrengthMultiplier(data.attacker)
    if engineRaw <= 0 then return false end
    keep(id) -- Consume before Combat, including an Avoidance result or handler error.
    local attack = {
        attacker = data.attacker, sourceType = I.Combat.ATTACK_SOURCE_TYPES.Melee,
        weapon = data.weapon, type = kind, strength = strength,
        damage = { health = engineRaw }, successful = true, hitPos = data.hitPos,
        requiemOwnedMelee = true, requiemMeleeMode = data.mode, requiemContactId = id,
    }
    local ok, err
    if data.attacker.type == Player and localSelf.type == types.Creature and data.weaponMetadata then
        ok, err = require('scripts.Requiem.equipment_stats').tryMeleeContact(
            record, data.weaponMetadata, M.observeCombat, localSelf, attack)
    else
        ok, err = pcall(M.observeCombat, localSelf, attack)
    end
    if not ok and log.enabled() then
        log.print('[Requiem:MeleeContact] COMBAT ERROR | contact=' .. id .. ' | ' .. tostring(err))
    end
    return ok
end
-- Kept for the existing Combat call site; owned physical contacts never enter
-- the former native-first Charge acknowledgement path.
function M.notifyNative() end
-- Inventory-thrown SFP collision receipts enter the same victim Combat chain.
-- No current equipment lookup: the paid shot's immutable ammo ID is its source.
local offhandThrown = { receipts = {}, order = {} }
function offhandThrown.receive(localSelf,data,rawDamage)
    local self=localSelf
    if type(data)~='table' or type(data.shotId)~='string' or data.shotId=='' then return end
    local target=self.object or self
    local result=offhandThrown.receipts[data.shotId]
    if result then
        if result.attacker==data.attacker and result.target==target and result.recordId==data.recordId then
            core.sendGlobalEvent('RequiemOffhandThrownResolved',result)
        end
        return
    end
    result={shotId=data.shotId,attacker=data.attacker,target=target,recordId=data.recordId,landed=false,damage=0}
    -- Consume even invalid/failed contacts. An interrupted/current-load retry
    -- can only resend this result; it never repeats a physical transaction.
    offhandThrown.receipts[data.shotId]=result
    offhandThrown.order[#offhandThrown.order+1]=data.shotId
    while #offhandThrown.order>balance.combat.meleeContact.recentHitLimit do
        offhandThrown.receipts[table.remove(offhandThrown.order,1)]=nil
    end
    local ok,err=pcall(function()
        local attacker=data.attacker
        if not attacker or not attacker:isValid() or not types.Player.objectIsInstance(attacker)
            or Actor.isDead(attacker) or Actor.isDead(self) or not self.cell or not attacker.cell
            or not self.cell:isInSameSpace(attacker) or data.strength~=1 then return end
        local record=type(data.recordId)=='string' and Weapon.record(data.recordId)
        if not record or record.type~=Weapon.TYPE.MarksmanThrown or not data.hitPos then return end
        for _,key in ipairs({'x','y','z'}) do
            local value=data.hitPos[key]
            if type(value)~='number' or value~=value or math.abs(value)==math.huge then return end
        end
        -- Native projectileHit adds launcher+ammo; a thrown item is both.
        -- normalizeRangedDamage cancels that engine shape into its one profile.
        local raw=rawDamage(record,attacker)
        if raw<=0 then return end
        -- These projectileHit modifiers normally run in C++ before Lua. SFP
        -- carries no physical attack, so restore them for this route only.
        local enchanted=record.enchant~=nil and record.enchant~=''
        local magicalEnchant=balance.offhandThrowTest.enchantedWeaponsAreMagical==true and enchanted
        if not record.isSilver and not record.isMagical and not magicalEnchant then
            local effects=Actor.activeEffects(self)
            local resistance=effects:getEffect('resistnormalweapons')
            local weakness=effects:getEffect('weaknesstonormalweapons')
            raw=raw*(1-math.min(1,((resistance and resistance.magnitude or 0)
                -(weakness and weakness.magnitude or 0))/100))
        end
        if record.isSilver and types.NPC.objectIsInstance(self) and types.NPC.isWerewolf(self) then
            raw=raw*(tonumber(core.getGMST('fWereWolfSilverWeaponDamageMult')) or 1)
        end
        local attack={attacker=attacker,weapon=nil,ammo=data.recordId,
            sourceType=I.Combat.ATTACK_SOURCE_TYPES.Ranged,strength=1,
            successful=true,damage={health=raw},hitPos=data.hitPos,
            requiemOffhandThrown=true,requiemContactId=data.shotId}
        I.Combat.onHit(attack)
        result.landed=attack.successful==true
        result.damage=math.max(0,tonumber(attack.damage and attack.damage.health) or 0)
    end)
    if not ok and log.enabled() then
        log.print('[Requiem:OffhandThrow] COMBAT ERROR | shot='..data.shotId..' | '..tostring(err))
    end
    core.sendGlobalEvent('RequiemOffhandThrownResolved',result)
end
function offhandThrown.load(data)
    offhandThrown.receipts,offhandThrown.order={},{}
    for _,row in ipairs(type(data)=='table' and data or {}) do
        if type(row)=='table' and type(row.shotId)=='string' and not offhandThrown.receipts[row.shotId] then
            offhandThrown.receipts[row.shotId]=row
            offhandThrown.order[#offhandThrown.order+1]=row.shotId
        end
    end
    while #offhandThrown.order>balance.combat.meleeContact.recentHitLimit do
        offhandThrown.receipts[table.remove(offhandThrown.order,1)]=nil
    end
end
function offhandThrown.save()
    local result={}
    for _,id in ipairs(offhandThrown.order) do result[#result+1]=offhandThrown.receipts[id] end
    return result
end

M.offhandThrown=offhandThrown.receive
function M.save()
    local ids = {}; for index, id in ipairs(receiptOrder) do ids[index] = id end
    return { ids = ids, offhandThrown = offhandThrown.save() }
end
function M.load(data)
    offhandThrown.load(type(data)=='table' and data.offhandThrown)
    receipts, receiptOrder = {}, {}
    for _, id in ipairs(type(data) == 'table' and type(data.ids) == 'table' and data.ids or {}) do
        if type(id) == 'string' and not receipts[id] then keep(id) end
    end
end
return M
