-- Loaded by the existing Combat script on every actor.
local core=require('openmw.core')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local rules=require('scripts.Requiem.bow_enchantments')
local M={}
local contactSerial=0
local pending={}
local shieldSeen,shieldOrder={},{}
local shieldOutbox,shieldOutboxOrder={},{}
local contactCfg=require('scripts.Requiem.balance_config').combat.meleeContact
-- OpenMW combat.cpp::applyElementalShields coefficients, not balance tuning.
local NATIVE_SHIELD_WILLPOWER_WEIGHT,NATIVE_SHIELD_LUCK_WEIGHT=.2,.1
local NATIVE_SHIELD_FATIGUE_MULTIPLIER=1.25
local shieldElements={
    {key='fire',shield='fireshield',resist='resistfire',weakness='weaknesstofire'},
    {key='shock',shield='lightningshield',resist='resistshock',weakness='weaknesstoshock'},
    {key='frost',shield='frostshield',resist='resistfrost',weakness='weaknesstofrost'},
}
local function object(value)return value and (value.object or value)end
local function magnitude(effects,id)
    local effect=effects:getEffect(id)
    return effect and tonumber(effect.magnitude) or 0
end
local function shieldKey(data)return tostring(data.defender.id)..':'..data.contactId end
local function sendShield(data)
    data.attacker:sendEvent('RequiemElementalShieldRetaliation',data)
end
local function acknowledgeShield(data)
    data.defender:sendEvent('RequiemElementalShieldRetaliationAck',{
        attacker=data.attacker,defender=data.defender,contactId=data.contactId,
    })
end
local function snapshotShields(victim,attack,id)
    if attack.requiemShieldRetaliationQueued then return end
    attack.requiemShieldRetaliationQueued=true
    local effects=types.Actor.activeEffects(victim)
    local amounts={}
    for _,element in ipairs(shieldElements)do
        local value=magnitude(effects,element.shield)
        if value>0 then amounts[element.key]=value end
    end
    if next(amounts) then
        local data={
            attacker=attack.attacker,defender=victim,contactId=id,magnitudes=amounts,
        }
        local key=shieldKey(data)
        shieldOutbox[key]={data=data};shieldOutboxOrder[#shieldOutboxOrder+1]=key
        while #shieldOutboxOrder>contactCfg.recentHitLimit do
            shieldOutbox[table.remove(shieldOutboxOrder,1)]=nil
        end
        sendShield(data)
    end
end
local function sendContact(target,row)
    row.attack.attacker:sendEvent('RequiemMeleeEnchantContact',{
        actor=row.attack.attacker,target=object(target),weapon=row.attack.weapon,
        hitPos=row.attack.hitPos,contactId=row.contactId,daedraEligible=row.daedraEligible,
    })
end
local function actor(value)
    return value and value:isValid() and types.Actor.objectIsInstance(value)
end
function M.observeHit(target,attack)
    if attack and attack.sourceType==I.Combat.ATTACK_SOURCE_TYPES.Ranged
        and rules.source(attack.weapon) then
        -- Delivery/payment is owned by the exact native-ammunition lifecycle.
        -- Keep the old special-weapon hook from supplying a second free payload.
        attack.requiemBowEnchantment=true
    end
    if attack and (attack.requiemMeleePending or attack.requiemMeleeCommitted) then return false end
    if not attack or attack.successful~=true or attack.requiemMeleeEnchantment
        or attack.sourceType~=I.Combat.ATTACK_SOURCE_TYPES.Melee
        or not actor(attack.attacker) then return end
    local ownedWeapon=attack.requiemOwnedMelee==true
    local ownedCreature=attack.requiemOwnedCreature==true
    local record,_,profile=rules.meleeSource(attack.weapon)
    if not record and not ownedWeapon and not ownedCreature then return end
    local victim=object(target)
    if not actor(victim) then return end
    contactSerial=contactSerial+1
    local id=attack.requiemContactId or ('melee:'..tostring(victim.id)..':'..contactSerial)
    -- Native failed-roll suppression removes this pre-Lua engine side effect.
    -- Snapshot at confirmed contact, once, even if physical Guard later blocks.
    -- Other native NPC/creature/foreign strikes already ran it and must never
    -- run it twice. Owned creature bites suppress that native success as well.
    if ownedWeapon or ownedCreature then snapshotShields(victim,attack,id) end
    if not record then return end
    local daedraEligible=profile.daedraOnly and I.RequiemActorTags
        and I.RequiemActorTags.has('daedra')==true or false
    if profile.daedraOnly and not daedraEligible then return end
    attack.requiemMeleeEnchantment=true
    local row={attack=attack,contactId=id,daedraEligible=daedraEligible,
        stage='PAYMENT',remaining=contactCfg.preparationTimeoutSeconds}
    pending[id]=row
    attack.requiemMeleePending=true
    sendContact(target,row)
    -- Suspend the SAME physical attack until its paid effects have entered the
    -- victim's native magic update. Avoidance has already resolved once.
    return false
end

function M.shieldRetaliation(source,data)
    local wielder=object(source)
    if type(data)~='table' or data.attacker~=wielder or not actor(wielder)
        or not actor(data.defender) or type(data.contactId)~='string'
        or type(data.magnitudes)~='table' then return end
    local key=shieldKey(data)
    if shieldSeen[key] then acknowledgeShield(data);return end
    shieldSeen[key]=true;shieldOrder[#shieldOrder+1]=key
    while #shieldOrder>contactCfg.recentHitLimit do
        shieldSeen[table.remove(shieldOrder,1)]=nil
    end
    if types.Actor.isDead(wielder) then acknowledgeShield(data);return end
    local destruction
    if types.Creature and types.Creature.objectIsInstance(wielder) then
        destruction=types.Creature.record(wielder).magicSkill
    else
        destruction=types.NPC.stats.skills.destruction(wielder).modified
    end
    local attributes=types.Actor.stats.attributes
    local fatigue=types.Actor.stats.dynamic.fatigue(wielder)
    local maximum=(tonumber(fatigue.base) or 0)+(tonumber(fatigue.modifier) or 0)
    local normalised=math.floor(maximum)==0 and 1 or math.max(0,(tonumber(fatigue.current) or 0)/maximum)
    local save=(destruction
        +NATIVE_SHIELD_WILLPOWER_WEIGHT*attributes.willpower(wielder).modified
        +NATIVE_SHIELD_LUCK_WEIGHT*attributes.luck(wielder).modified)
        *NATIVE_SHIELD_FATIGUE_MULTIPLIER*normalised
    local effects=types.Actor.activeEffects(wielder)
    local damage=0
    for _,element in ipairs(shieldElements)do
        local amount=tonumber(data.magnitudes[element.key]) or 0
        if amount>0 and amount<math.huge then
            local saveResult=math.max(0,save-math.random(0,99))
            local resistance=magnitude(effects,element.resist)-magnitude(effects,element.weakness)
                +magnitude(effects,element.shield)
            local protection=math.min(100,saveResult+resistance)
            damage=damage+core.getGMST('fElementalShieldMult')*amount*(1-.01*protection)
        end
    end
    if damage<=0 then acknowledgeShield(data);return end
    -- Preserve native difficulty once before entering the existing resolved
    -- Magic tail. Shield retaliation has no Ward/Reflect/Absorption transport.
    local attack={attacker=data.defender,sourceType=I.Combat.ATTACK_SOURCE_TYPES.Magic,
        successful=true,damage={health=damage}}
    I.Combat.adjustDamageForDifficulty(attack,wielder)
    damage=math.max(0,tonumber(attack.damage.health) or 0)
    local health=types.Actor.stats.dynamic.health(wielder)
    require('scripts.Requiem.elemental_hit_delivery').apply(I.Combat,data.defender,
        damage,0,0,nil,damage>=(tonumber(health.current) or 0))
    acknowledgeShield(data)
end
function M.shieldRetaliationAck(source,data)
    local defender=object(source)
    if type(data)~='table' or data.defender~=defender or not data.attacker
        or type(data.contactId)~='string' then return end
    local key=shieldKey(data)
    local row=shieldOutbox[key]
    if not row or row.data.attacker~=data.attacker then return end
    shieldOutbox[key]=nil
    for n,id in ipairs(shieldOutboxOrder)do
        if id==key then table.remove(shieldOutboxOrder,n);break end
    end
end

function M.meleeContact(source,data)
    local wielder=source.object or source
    if type(data)~='table' or data.actor~=wielder or not actor(data.target)
        or type(data.contactId)~='string' or data.weapon==nil then return end
    local reduction=0
    if types.Player.objectIsInstance(wielder) then
        local perks=I.RequiemPerks
        local status=perks and perks.getEnchantingStatus and perks.getEnchantingStatus() or {}
        if status.fundamentals==true then reduction=status.weaponChargeCostReduction or 0 end
    end
    core.sendGlobalEvent('RequiemMeleeEnchantHit',{
        actor=wielder,target=data.target,weapon=data.weapon,hitPos=data.hitPos,
        contactId=data.contactId,reduction=reduction,daedraEligible=data.daedraEligible==true,
    })
end
local function resume(target,id,row)
    pending[id]=nil -- Consume before invoking the shared Combat chain again.
    row.attack.requiemMeleePending=nil
    row.attack.requiemMeleeEnchantment=true
    row.attack.requiemAvoidanceResolved=true
    require('scripts.Requiem.charge_contact_fallback').observeCombat(target, row.attack)
    row.attack.requiemMeleeCommitted=true
end
local function queueCustom(target,row)
    if row.custom then object(target):sendEvent('RequiemElementalStreamHit',row.custom) end
end
function M.prepared(target,data)
    local row=type(data)=='table' and pending[data.contactId]
    if not row or row.stage~='PAYMENT' or data.actor~=row.attack.attacker
        or data.weapon~=row.attack.weapon then return end
    row.stage='EFFECTS';row.waitUpdates=contactCfg.effectUpdateFrames
    if not data.paid then row.waitUpdates=0;return end
    local record,enchant,profile=rules.meleeSource(row.attack.weapon)
    if not record or record.id~=data.recordId or record.enchant~=data.enchantId then
        row.waitUpdates=0;return
    end
    -- Generic effects were queued once by GLOBAL for each Self/Touch/area
    -- recipient, Soultrap first in the same native application. The saved native
    -- active-spell queue survives load; never enqueue this paid payload twice.
    if profile.mentalSequence or profile.mentalControl then
        local control=I.RequiemIllusionControl
        if control and type(control.onWeaponContact)=='function' then
            control.onWeaponContact(row.attack,row.contactId)
        end
    elseif not profile.generic then row.custom=data.custom;queueCustom(target,row) end
end
function M.update(target,dt)
    if not next(pending) and not next(shieldOutbox) then return end
    if not dt or dt<=0 or core.isWorldPaused() then return end
    for _,row in pairs(shieldOutbox)do
        if row.restart then row.restart=nil;sendShield(row.data)end
    end
    local ready={}
    for id,row in pairs(pending)do
        if row.restart then
            row.restart=nil
            if row.stage=='PAYMENT' then sendContact(target,row)
            elseif row.custom then queueCustom(target,row) end
        end
        row.remaining=math.max(0,(row.remaining or contactCfg.preparationTimeoutSeconds)-dt)
        if row.stage=='EFFECTS' then
            row.waitUpdates=math.max(0,(row.waitUpdates or contactCfg.effectUpdateFrames)-1)
            if row.waitUpdates<=0 then ready[#ready+1]=id end
        elseif row.remaining<=0 then
            if actor(row.attack.attacker) then
                -- Event/save boundaries may delay the reply. Retry the same
                -- terminal receipt; never let physical death overtake a paid
                -- Soultrap payload by timing out into an unacknowledged hit.
                row.remaining=contactCfg.preparationTimeoutSeconds
                sendContact(target,row)
            else ready[#ready+1]=id end
        end
    end
    for _,id in ipairs(ready)do local row=pending[id];if row then resume(target,id,row)end end
end
function M.save() return {contactSerial=contactSerial,pending=pending,shieldOrder=shieldOrder,
    shieldOutbox=shieldOutbox,shieldOutboxOrder=shieldOutboxOrder} end
function M.load(data)
    contactSerial=type(data)=='table' and data.contactSerial or 0
    pending=type(data)=='table' and data.pending or {}
    shieldSeen,shieldOrder={},{}
    for _,key in ipairs(type(data)=='table' and data.shieldOrder or {})do
        if type(key)=='string' and not shieldSeen[key]then
            shieldSeen[key]=true;shieldOrder[#shieldOrder+1]=key
        end
    end
    while #shieldOrder>contactCfg.recentHitLimit do shieldSeen[table.remove(shieldOrder,1)]=nil end
    shieldOutbox,shieldOutboxOrder={},{}
    for _,key in ipairs(type(data)=='table' and data.shieldOutboxOrder or {})do
        local row=data.shieldOutbox and data.shieldOutbox[key]
        if row and not shieldOutbox[key]then
            row.restart=true;shieldOutbox[key]=row;shieldOutboxOrder[#shieldOutboxOrder+1]=key
        end
    end
    while #shieldOutboxOrder>contactCfg.recentHitLimit do shieldOutbox[table.remove(shieldOutboxOrder,1)]=nil end
    for _,row in pairs(pending)do
        row.restart=true
        if row.stage=='EFFECTS' then row.waitUpdates=contactCfg.effectUpdateFrames end
    end
end
function M.payload(target,data)
    if type(data)~='table' or not data.actor then return end
    if data.sunBurst then
        if data.actor~=(target.object or target) then return end
        local profile=require('scripts.Requiem.balance_config').enchantingMvp.bowOnStrike.auriel
        require('scripts.Requiem.elemental_stream_player').emitWeaponBurst(
            profile.spellId,data.hitPos,profile.damage,profile.radiusFeet,data.hitId,
            profile.cost*require('scripts.Requiem.balance_config').spellAbsorptionReturn.magickaPerCost)
        return
    end
    if (data.turn or 0)>0 or (data.banish or 0)>0 then
        require('scripts.Requiem.weapon_supernatural_effects')
            .applyEnchantmentPowers(target,data.actor,data.turn or 0,data.banish or 0)
    end
    -- activeSpells:add supplies native effects/resistance, but no hit visuals.
    local animation=require('openmw.animation')
    local played={}
    for _,id in ipairs(data.visuals or {}) do
        local effect=core.magic.effects.records[id]
        if effect then
            local static=effect.hitStatic
            if static and static~='' and not played[static] then
                played[static]=true
                local record=types.Static.record(static)
                if record and record.model then
                    pcall(animation.addVfx,target,record.model,{particleTextureOverride=effect.particle or ''})
                end
            end
            local sound=effect.hitSound
            if (not sound or sound=='') and effect.school and effect.school~='' then
                sound=effect.school..' hit'
            end
            if sound and sound~='' and not played[sound] then
                played[sound]=true
                pcall(core.sound.playSound3d,sound,target)
            end
        end
    end
end
return M
