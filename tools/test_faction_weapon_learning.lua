-- Reviewed faction/ordinary weapons use the existing ordinary learning loop:
-- real PLAYER menu -> authoritative GLOBAL -> learned keys -> ordinary creation.
local ui=dofile('tools/test_staff_enchanting_ui.lua')
local f=ui.f
local reviewed=require('scripts.Requiem.balance_config').enchantingMvp.reviewedUniqueMelee
local strike=require('scripts.Requiem.bow_enchantments')
local cases={
    {id='adamantium_shortsword_db',keys={'damage_stamina'},charge=1000,cost=10,
        effects={{id='damagefatigue',magnitude=40}}},
    {id='ebony scimitar_her',keys={'frost_damage','damage_stamina'},charge=1200,cost=12,
        effects={{id='frostdamage',magnitude=30},{id='damagefatigue',magnitude=30}}},
    {id='bm winterwound dagger',keys={'frost_damage'},charge=1200,cost=12,
        effects={{id='frostdamage',magnitude=30},{id='requiem_slow_movement',magnitude=20,duration=3}}},
    {id='bm nordic_longsword_tracker',keys={'frost_damage'},charge=1000,cost=10,
        effects={{id='frostdamage',magnitude=30}}},
}
local function sameKeys(actual,expected)
    assert(#actual==#expected,'unexpected learned key count')
    local seen={}
    for _,key in ipairs(actual)do assert(not seen[key],'duplicate learned archetype');seen[key]=true end
    for _,key in ipairs(expected)do assert(seen[key],'missing learned archetype '..key)end
end
local results={}
local send=f.actor.sendEvent
function f.actor:sendEvent(name,data)results[name]=data;send(self,name,data)end
local requests=0
local nativeSend=f.core.sendGlobalEvent
f.core.sendGlobalEvent=function(name,data)
    if name=='RequiemEnchantingDisenchant' then
        requests=requests+1
        -- Preserve the real UI token/item/record receipt while forging its
        -- suggested knowledge. Only GLOBAL's current source analysis may win.
        data.teaches={'absorb_health','paralysis','fire_damage'}
    end
    nativeSend(name,data)
end
f.effects.damagefatigue={id='damagefatigue',hasMagnitude=true,hasDuration=true}
local variants=f.storageSections.RequiemSmithingUpgradeCache
variants.variants=variants.variants or {}
local poisons=f.storageSections.RequiemWeaponPoisonCache
poisons.origins=poisons.origins or {}
for _,case in ipairs(cases)do
    for _,profile in ipairs(reviewed.profiles)do if profile.recordId==case.id then case.profile=profile;break end end
    local profile=assert(case.profile,'missing reviewed faction source '..case.id)
    assert(profile.disenchantable==true and profile.trigger=='on_strike'
        and profile.reason=='reviewed-standard-weapon'
        and profile.charge==case.charge and profile.cost==case.cost)
    local teaches=type(profile.teaches)=='table' and profile.teaches or {profile.teaches}
    sameKeys(teaches,case.keys)
    assert(#profile.effects==#case.effects)
    local payload={}
    for index,expected in ipairs(case.effects)do
        local effect=profile.effects[index]
        local duration=expected.duration or 1
        assert(effect.id==expected.id and effect.magnitude==expected.magnitude and effect.duration==duration)
        payload[index]={id=effect.id,range=f.core.magic.RANGE.Touch,area=0,duration=duration,
            magnitudeMin=effect.magnitude,magnitudeMax=effect.magnitude}
    end
    case.payloadId=profile.enchantmentId..'_payload'
    f.records[case.id]={id=case.id,name=case.id,kind='weapon',type=profile.sourceWeaponType,
        enchant=profile.enchantmentId,mwscript=''}
    f.enchants[profile.enchantmentId]={id=profile.enchantmentId,type=f.core.magic.ENCHANTMENT_TYPE.CastOnUse,
        charge=profile.charge,cost=profile.cost,isAutocalc=false,effects={}}
    f.enchants[case.payloadId]={id=case.payloadId,type=f.core.magic.ENCHANTMENT_TYPE.CastOnUse,
        charge=profile.charge,cost=profile.cost,isAutocalc=false,effects=payload}
    case.temper='Generated:faction-temper:'..case.id
    case.poison='Generated:faction-poison:'..case.id
    variants.variants[case.temper:lower()]={originalRecordId=case.id,multiplier=1.2}
    poisons.origins[case.poison:lower()]=case.temper
    for _,id in ipairs({case.temper,case.poison})do
        f.records[id]=f.copy(f.records[case.id]);f.records[id].id=id
    end
end
local function globalLearn(item)
    f.global.eventHandlers.RequiemEnchantingDisenchant({actor=f.actor,item=item,
        hasFundamentals=true,recordId=item.recordId,enchantId=f.records[item.recordId].enchant,
        teaches={'absorb_health','paralysis','fire_damage'},token=901})
    ui.flush()
    return assert(results.RequiemEnchantingDisenchantResult)
end
local function deny(item)
    for _,other in ipairs(f.objects)do if other~=item then other.count=0 end end
    local plan=assert(f.rules.disenchantPlan(item))
    assert(not plan.allowed,'invalid source offered a learning grant: '..tostring(plan.reason))
    assert(ui.client().interface.openDisenchant())
    if plan.reason=='unsupported-effect' then
        assert(not ui.find(function(node)return node.item==item end),
            'unsupported malformed source survived the menu filter')
    else
        local row=ui.itemRow(item)
        assert(not row.available,'PLAYER admitted an invalid source')
    end
    assert(not ui.find(function(node)return node.props and node.props.text=='EnchantingLearnButton' end))
    local reply=globalLearn(item)
    assert(not reply.ok and item.count==1,'GLOBAL destroyed or learned from an invalid source')
    for _,key in ipairs({'frost_damage','damage_stamina','fire_damage','absorb_health','paralysis'})do
        assert(not ui.client().interface.isKnown(key),'rejected source changed PLAYER knowledge')
    end
end
local function create(case)
    local client=ui.client()
    local base,soul=f.object('sword'),f.gem(100)
    assert(client.interface.openEnchant());ui.choose(base)
    ui.tab('soul');ui.choose(soul);ui.tab('effect')
    for _,key in ipairs(case.keys)do ui.chooseEffect(key)end
    ui.click('EnchantingCreateButton');ui.flush()
    local result=assert(results.RequiemEnchantingCreateResult);assert(result.ok,result.reason)
    assert(base.count==0 and soul.count==0)
    local weapon
    for _,item in ipairs(f.objects)do
        if item.count>0 and item.recordId==result.resultRecordId then weapon=item;break end
    end
    weapon=assert(weapon)
    local record=f.records[weapon.recordId]
    assert(#f.enchants[record.enchant].effects==0)
    local _,enchant,descriptor=strike.meleeSource(weapon)
    assert(enchant and descriptor.payloadEnchantmentId and #enchant.effects==#case.keys)
    local magnitude=#case.keys==1 and 10 or 6
    for index,effect in ipairs(enchant.effects)do
        assert(effect.id==case.effects[index].id and effect.duration==1
            and effect.range==f.core.magic.RANGE.Touch and effect.area==0)
        assert(effect.magnitudeMin==magnitude and effect.magnitudeMax==magnitude,
            'learned source power replaced ordinary creation balance')
    end
    assert(enchant.charge==100 and enchant.cost==(#case.keys==1 and 10 or 12))
    weapon.data.enchantmentCharge=40
    local gem=f.gem(5)
    f.global.eventHandlers.RequiemEnchantingRecharge({actor=f.actor,item=weapon,soulGem=gem,
        hasFundamentals=true,token=902})
    ui.flush()
    assert(results.RequiemEnchantingRechargeResult.ok and gem.count==0 and weapon.data.enchantmentCharge==45)
    local playerSave,globalSave=f.copy(client.engineHandlers.onSave()),f.copy(f.global.engineHandlers.onSave())
    client.engineHandlers.onLoad(playerSave);f.global.engineHandlers.onLoad(globalSave)
    for _,key in ipairs(case.keys)do assert(client.interface.isKnown(key),'current save lost an archetype')end
    assert(weapon.data.enchantmentCharge==45 and strike.meleeSource(weapon))
end
for _,case in ipairs(cases)do
    for _,id in ipairs({case.id,case.temper,case.poison})do
        ui.clearInventory();ui.clearState()
        local client=ui.client()
        if case.id=='ebony scimitar_her' and id==case.id then
            -- A composite source remains learnable when only one of its two
            -- keys is missing. Native/GLOBAL source analysis still returns both.
            ui.learn(cases[1].id,'damage_stamina')
            assert(client.interface.isKnown('damage_stamina') and not client.interface.isKnown('frost_damage'))
        end
        local item=f.object(id)
        local _,logical,descriptor=strike.meleeSource(item)
        assert(logical and descriptor.payloadEnchantmentId==case.payloadId
            and #f.enchants[f.records[id].enchant].effects==0)
        local known=client.engineHandlers.onSave().known
        local plan=assert(f.rules.disenchantPlan(item,known))
        assert(plan.allowed,case.id..': '..tostring(plan.reason))
        sameKeys(plan.teaches,case.keys)
        if case.id=='bm winterwound dagger' then
            assert(plan.unsupported==1 and #logical.effects==2,
                'Winterwound lost its unlearnable movement slow from source analysis')
            sameKeys(plan.recognized,{'frost_damage'})
        end
        assert(client.interface.openDisenchant())
        assert(ui.itemRow(item).available)
        local before=requests
        ui.choose(item);ui.click('EnchantingLearnButton');ui.click('EnchantingConfirmDestroy');ui.flush()
        assert(requests==before+1 and item.count==0)
        local learned=assert(results.RequiemEnchantingDisenchantResult);assert(learned.ok,learned.reason)
        sameKeys(learned.teaches,case.keys)
        for _,key in ipairs(case.keys)do assert(client.interface.isKnown(key))end
        local state=client.engineHandlers.onSave()
        assert(not state.known.absorb_health and not state.known.paralysis and not state.known.fire_damage,
            'GLOBAL trusted forged teaches from the PLAYER request')
        local knownKeys={}
        for key,known in pairs(state.known)do if known then knownKeys[#knownKeys+1]=key end end
        sameKeys(knownKeys,case.keys)
        local duplicate=f.object(id)
        local duplicatePlan=assert(f.rules.disenchantPlan(duplicate,state.known))
        assert(not duplicatePlan.allowed and duplicatePlan.reason=='already-known')
        sameKeys(duplicatePlan.teaches,case.keys)
        assert(client.interface.openDisenchant())
        local row=ui.itemRow(duplicate)
        assert(not row.available and row.detail=='EnchantingStatusKnown')
        row.onClick();ui.flush()
        assert(requests==before+1 and duplicate.count==1)
        assert(not ui.find(function(node)return node.props and node.props.text=='EnchantingLearnButton' end),
            'already-known source still offered a destruction action')
        if id==case.id then create(case)end
    end
end
-- Both shared preview and GLOBAL commit reject corrupt or missing owned
-- payloads; copying the private ENCH onto a foreign weapon never authorizes it.
for _,case in ipairs(cases)do
    ui.clearInventory();ui.clearState()
    local held=f.enchants[case.profile.enchantmentId]
    local payload=f.enchants[case.payloadId]
    local effects=held.effects
    held.effects=f.copy(payload.effects)
    deny(f.object(case.id));held.effects=effects
    f.enchants[case.payloadId]=nil
    deny(f.object(case.id));f.enchants[case.payloadId]=payload
    local payloadEffects=payload.effects
    payload.effects=f.copy(payloadEffects);payload.effects[1].id='shockdamage'
    deny(f.object(case.id));payload.effects=payloadEffects
    local foreign='Generated:foreign-faction:'..case.id
    f.records[foreign]=f.copy(f.records[case.id]);f.records[foreign].id=foreign
    deny(f.object(foreign))
end
print('PASS: four exact faction/ordinary sources plus registered poison/temper; real PLAYER→GLOBAL Frost-only Winterwound/Tracker learning, unlearnable slow authentication, forged-teaches rejection, partial/already-known dedup, ordinary archetype creation/recharge/current saves, malformed/missing/foreign payload denial')
