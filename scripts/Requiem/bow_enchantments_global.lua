-- Authoritative bow/melee enchantment charge and delivery, hosted by enchanting_global.
local core=require('openmw.core')
local types=require('openmw.types')
local world=require('openmw.world')
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.enchantingMvp.bowOnStrike
local rules=require('scripts.Requiem.bow_enchantments')
local M={}
local testRecord
local impactSerial=0
local meleeSerial=0
local meleeSeen,meleeOrder={},{}
local meleeResults={}
local meleeCarriers={}
local function actor(value)
    return value and value:isValid() and types.Actor.objectIsInstance(value)
end
local function sameSpace(a,b)
    return a.cell and b.cell and (a.cell==b.cell or (a.cell.isExterior and b.cell.isExterior))
end
local function recipients(data,enchant)
    local rows={}
    local function add(target,index,primary)
        if not actor(target) or (not primary and types.Actor.isDead(target)) then return end
        local key=tostring(target.id)
        local row=rows[key]
        if not row then row={target=target,indices={},seen={}};rows[key]=row end
        if not row.seen[index] then
            row.seen[index]=true;row.indices[#row.indices+1]=index
        end
    end
    for n,effect in ipairs(enchant.effects) do
        if rules.allowed(effect) then
            local selfEffect=effect.range==core.magic.RANGE.Self
            local target=selfEffect and data.actor or data.target
            -- Native physical damage can kill the primary victim before the
            -- GLOBAL event arrives. That successful impact still spends charge.
            add(target,n-1,true)
            local radius=(effect.area or 0)*balance.detectLife.unitsPerFoot
            if radius>0 then
                local origin=selfEffect and data.actor.position or (data.hitPos or data.target.position)
                for _,other in ipairs(world.activeActors) do
                    if other~=target and other~=data.actor and sameSpace(target,other)
                        and (other.position-origin):length()<=radius then add(other,n-1) end
                end
            end
        end
    end
    return rows
end
local function deliver(data,record,enchant,row,melee,carrierId)
    local target,caster=row.target,data.actor
    if types.Actor.isDead(target) then return end
    local indices,visuals,turn,banish={},{},0,0
    for _,index in ipairs(row.indices) do
        local effect=enchant.effects[index+1]
        local power=math.max(effect.magnitudeMin or 0,effect.magnitudeMax or 0)
        if not melee and effect.id=='requiem_turn_undead_weapon' then turn=math.max(turn,power)
        elseif not melee and effect.id=='requiem_banish_daedra_weapon' then banish=math.max(banish,power)
        else indices[#indices+1]=index;visuals[#visuals+1]=effect.id end
    end
    if melee then
        local ordered={}
        for _,index in ipairs(indices)do if enchant.effects[index+1].id=='soultrap' then ordered[#ordered+1]=index end end
        for _,index in ipairs(indices)do if enchant.effects[index+1].id~='soultrap' then ordered[#ordered+1]=index end end
        indices=ordered
    end
    if #indices>0 then
        -- API requires the enchanted ITEM record ID, not the ENCH record ID.
        -- Preserve native magnitudes, duration, attribute/skill and absorption/
        -- resistance. On-hit enchantments have no incoming magic projectile:
        -- neither Ward/Mirror nor native Reflect intercepts this contact.
        types.Actor.activeSpells(target):add({id=carrierId or record.id,item=data.weapon,name=record.name,
            effects=indices,caster=caster,ignoreResistances=false,
            ignoreSpellAbsorption=false,ignoreReflect=true,stackable=false})
    end
    target:sendEvent('RequiemBowEnchantPayload',{actor=caster,turn=turn,banish=banish,visuals=visuals})
end
-- Called only by the shared native-ammunition owner after confirmed release
-- AND depletion of its exact carrier. A draw/cancel never pays.
function M.release(actorObject,weapon,reduction)
    if not actor(actorObject) then return end
    local record,enchant=rules.source(weapon)
    if not record then return end
    -- Auriel's authenticated Sunburst is profile-owned; its held selector has
    -- no native effect rows. Other bows still need an actual allowed payload.
    local sun=rules.sunProfile(weapon,record)~=nil
    local hasPayload=sun
    for _,effect in ipairs(enchant.effects) do
        if rules.allowed(effect) then hasPayload=true;break end
    end
    if not hasPayload then return end
    local data={actor=actorObject,weapon=weapon,reduction=reduction}
    local info=require('scripts.Requiem.enchanting_rules').rechargeInfo(data.weapon)
    if not info then return end
    local cost=rules.shotCost(enchant,data.reduction,nil,data.actor)
    if cost~=cost or cost==math.huge or info.currentCharge<cost then return end
    -- One debit per arrow, even if it never reaches a valid magic recipient.
    types.Item.itemData(data.weapon).enchantmentCharge=info.currentCharge-cost
    return {weapon=weapon,recordId=record.id,enchantId=record.enchant,sun=sun}
end
function M.hit(data,receipt)
    if type(data)~='table' or not receipt or not actor(data.actor) or not actor(data.target) then return end
    -- Exact paid shot snapshot; current equipment and current charge are irrelevant.
    data.weapon=receipt.weapon and receipt.weapon:isValid() and receipt.weapon or nil
    local record=types.Weapon.record(receipt.recordId)
    local enchant=core.magic.enchantments.records[receipt.enchantId]
    if not record or not enchant or record.enchant~=receipt.enchantId then return end
    local sun=receipt.sun
    if sun and (not balance.destructionStreams.ownedDelivery.enabled
        or not rules.sunEligible(data.target) or not sameSpace(data.actor,data.target)) then return end
    local rows=not sun and recipients(data,enchant)
    if sun then
        -- One paid impact reuses the local Sunburst AoE/visibility and victim
        -- resolver. Do not apply the inert item marker or resolve Ward twice.
        impactSerial=impactSerial+1
        data.actor:sendEvent('RequiemBowEnchantPayload',{actor=data.actor,sunBurst=true,
            hitId='requiem_auriel:'..tostring(data.actor.id)..':'..impactSerial,
            hitPos=data.hitPos or data.target.position})
        return
    end
    for _,row in pairs(rows) do deliver(data,record,enchant,row) end
end
-- Confirmed post-Avoidance melee contact. Guard may reduce physical damage to
-- zero: touching the shield still spends and delivers this separate magic hit.
local function prepared(data,result)
    data.target:sendEvent('RequiemMeleeEnchantPrepared',{
        actor=data.actor,weapon=data.weapon,contactId=data.contactId,
        recordId=result.recordId,enchantId=result.enchantId,paid=result.paid,
        custom=result.custom,
    })
end
local function meleeCarrier(record,profile)
    local payloadId=assert(profile.payloadEnchantmentId,'Missing owned melee payload')
    local id=meleeCarriers[payloadId]
    if id and types.Weapon.record(id) then return id end
    -- The public magic API reads effects from an enchanted ITEM record. Keep
    -- this payload carrier as a saved generated record only: never create an
    -- inventory/world object or offer its real CastOnUse effects to native AI.
    local carrier=world.createRecord(types.Weapon.createRecordDraft({
        template=record,enchant=payloadId,mwscript='',isMagical=true,
    }))
    meleeCarriers[payloadId]=carrier.id
    return carrier.id
end
function M.meleeHit(data)
    if type(data)~='table' or not actor(data.actor) or not actor(data.target)
        or type(data.contactId)~='string' then return end
    local key=tostring(data.actor.id)..':'..data.contactId
    if meleeSeen[key] then
        local result=meleeResults[key]
        if result and result.target==data.target and result.weapon==data.weapon then prepared(data,result) end
        return
    end
    local record,enchant,profile=rules.meleeSource(data.weapon)
    -- All outcomes are terminal, including empty charge and failed Razor procs.
    local result={recordId=record and record.id,enchantId=record and record.enchant,
        paid=false,target=data.target,weapon=data.weapon}
    meleeSeen[key]=true;meleeResults[key]=result;meleeOrder[#meleeOrder+1]=key
    if #meleeOrder>balance.destructionStreams.ownedDelivery.recentHitLimit then
        local expired=table.remove(meleeOrder,1);meleeSeen[expired]=nil;meleeResults[expired]=nil
    end
    if not record then prepared(data,result);return end
    if profile.daedraOnly and data.daedraEligible~=true then prepared(data,result);return end
    -- A scripted quest target may budget health changes through HitOnMe.
    -- Use its actual record ID and keep this an unpaid terminal receipt;
    -- the same ordinary physical contact continues through the local owner.
    local excluded=profile.contactExcludedTargets
    if excluded and excluded[string.lower(data.target.recordId)]==true then
        prepared(data,result);return
    end
    local carrierId
    local mental=profile.mentalSequence or profile.mentalControl
    if profile.generic and not mental then
        local ok,value=pcall(meleeCarrier,record,profile)
        if not ok then prepared(data,result);return end
        carrierId=value
    end
    local cost=rules.shotCost(enchant,data.reduction,profile,data.actor)
    local info=not profile.free and require('scripts.Requiem.enchanting_rules').rechargeInfo(data.weapon)
    if cost~=cost or cost==math.huge or not profile.free and (not info or info.currentCharge<cost) then
        prepared(data,result);return
    end
    if not profile.free then types.Item.itemData(data.weapon).enchantmentCharge=info.currentCharge-cost end
    result.paid=true
    if mental then
        -- No native mental ENCH or marker defense: the authenticated paid
        -- receipt enters the existing victim-local mental owner exactly once.
    elseif profile.generic then
        for _,row in pairs(recipients(data,enchant))do deliver(data,record,enchant,row,true,carrierId)end
    else
        if profile.procChancePercent==nil or math.random()<profile.procChancePercent/100 then
            meleeSerial=meleeSerial+1
            result.custom={hitId='requiem_weapon:'..meleeSerial,attacker=data.actor,
                spellId=profile.hitSpellId,damage=profile.damage,resourceDamage=0,
                hitPos=data.hitPos or data.target.position,
                absorptionMagicka=profile.cost*balance.spellAbsorptionReturn.magickaPerCost}
        end
    end
    prepared(data,result)
end

function M.grantTest(actorObject)
    local test=cfg.test
    if not cfg.enabled or not test.enabled or not actor(actorObject)
        or not types.Player.objectIsInstance(actorObject) then return end
    if not testRecord or not types.Weapon.record(testRecord) then
        local enchant=world.createRecord(core.magic.enchantments.createRecordDraft({
            type=core.magic.ENCHANTMENT_TYPE.CastOnStrike,isAutocalc=false,
            charge=test.charge,cost=test.cost,effects={{id='firedamage',
                range=core.magic.RANGE.Touch,area=0,duration=test.duration,
                magnitudeMin=test.damage,magnitudeMax=test.damage}},
        }))
        testRecord=world.createRecord(types.Weapon.createRecordDraft({
            template=assert(types.Weapon.record(test.templateId)),
            name=core.l10n('Requiem')('BowFireTestName'),isMagical=true,
            enchant=enchant.id,mwscript='',
        })).id
    end
    local inventory=types.Actor.inventory(actorObject)
    world.createObject(testRecord,test.count):moveInto(inventory)
    world.createObject(test.ammoId,test.ammoCount):moveInto(inventory)
    local sun=cfg.auriel
    if sun and sun.testGrantCount>0 then world.createObject(sun.recordId,sun.testGrantCount):moveInto(inventory) end
    local bone=cfg.bonebiter
    if bone and bone.testGrantCount>0 then world.createObject(bone.recordId,bone.testGrantCount):moveInto(inventory) end
    local sanguine=balance.combat.rangedHandling.sanguineBow
    if sanguine and sanguine.testGrantCount>0 then
        world.createObject(sanguine.recordId,sanguine.testGrantCount):moveInto(inventory)
    end
    for _,profile in pairs(balance.enchantingMvp.weaponOnStrike or {}) do
        if profile.testGrantCount>0 then
            world.createObject(profile.recordId,profile.testGrantCount):moveInto(inventory)
        end
    end
    for _,family in ipairs({'elementalMelee','reviewedUniqueMelee','projectileEnchantments'}) do
        local group=balance.enchantingMvp[family]
        if group.testGrantCount>0 then
            for _,profile in ipairs(group.profiles) do
                world.createObject(profile.recordId,group.testGrantCount):moveInto(inventory)
            end
        end
    end
    actorObject:sendEvent('RequiemBowEnchantTestGranted',{})
end
function M.save()
    return {testRecord=testRecord,impactSerial=impactSerial,meleeSerial=meleeSerial,meleeOrder=meleeOrder,meleeResults=meleeResults,meleeCarriers=meleeCarriers}
end
function M.load(data)
    testRecord=data and data.testRecord;impactSerial=data and data.impactSerial or 0
    meleeSerial=data and data.meleeSerial or 0
    meleeSeen,meleeOrder={},{}
    meleeResults=data and data.meleeResults or {}
    meleeCarriers=data and data.meleeCarriers or {}
    for _,key in ipairs(data and data.meleeOrder or {}) do
        meleeSeen[key]=true;meleeOrder[#meleeOrder+1]=key
    end
end
return M
