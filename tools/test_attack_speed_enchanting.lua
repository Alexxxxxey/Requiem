-- Actual ordinary PLAYER menu -> GLOBAL learning/creation and native records.
-- Equipment lifetime/animation playback still need a native gameplay check.
local ui=dofile('tools/test_staff_enchanting_ui.lua')
local f=ui.f
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.enchantment_catalog')
local cfg=assert(balance.enchantingMvp.constantMelee)
local effectId=assert(balance.pureBonuses.effects.attackSpeed.id)
local key='attack_speed'
local definition=assert(catalog.get(key))
assert(not catalog.isLearnable(key) and definition.weaponTrigger=='constant'
    and definition.aliases[1]==effectId and definition.nameKey=='EnchantingArchetypeAttackSpeed')
assert(f.rules.effectTrigger(key,'weapon')=='constant'
    and f.rules.effectTrigger('fire_damage','weapon')=='strike'
    and f.rules.effectTrigger('shield','armor')=='constant'
    and f.rules.effectTrigger('staff_requiem_fireball','staff')=='use')
f.effects[effectId]={id=effectId,hasMagnitude=true,hasDuration=true}
local weaponTypes={
    ['steel broadsword of hewing']=1,['steel claymore of hewing']=2,
    ['steel dagger of swiftblade']=0,['steel spear of impaling thrust']=6,
    ['steel war axe of deep biting']=7,['steel warhammer of smiting']=4,
}
local results={}
local send=f.actor.sendEvent
function f.actor:sendEvent(name,data)results[name]=data;send(self,name,data)end
local function source(profile,id)
    id=id or profile.recordId
    f.records[id]={id=id,name=id,kind='weapon',type=assert(weaponTypes[profile.recordId]),
        enchant=profile.enchantmentId}
    f.enchants[profile.enchantmentId]={type=f.core.magic.ENCHANTMENT_TYPE.ConstantEffect,
        charge=0,cost=0,isAutocalc=false,effects={{id=effectId,range=f.core.magic.RANGE.Self,
            duration=0,area=0,magnitudeMin=cfg.attackSpeedPercent,magnitudeMax=cfg.attackSpeedPercent}}}
    return f.object(id)
end
local function learn(item)
    f.global.eventHandlers.RequiemEnchantingDisenchant({actor=f.actor,item=item,
        recordId=item.recordId,enchantId=f.records[item.recordId].enchant,
        hasFundamentals=true,teaches={'fire_damage','absorb_health'},token=861})
    ui.flush();return assert(results.RequiemEnchantingDisenchantResult)
end
assert(#cfg.profiles==6 and cfg.attackSpeedPercent==10)
for _,profile in ipairs(cfg.profiles)do
    local item=source(profile)
    local plan=assert(f.rules.disenchantPlan(item))
    assert(not plan.allowed and plan.reason=='nontransferable-effect' and #plan.teaches==0)
    assert(not learn(item).ok and item.count==1)
    for _,kind in ipairs({'poison','temper'})do
        local id='Generated:'..kind..':'..profile.recordId
        if kind=='poison' then
            local section=f.storageSections.RequiemWeaponPoisonCache
            section.origins=section.origins or {};section.origins[string.lower(id)]=profile.recordId
        else
            local section=f.storageSections.RequiemSmithingUpgradeCache
            section.variants=section.variants or {};section.variants[string.lower(id)]={originalRecordId=profile.recordId}
        end
        local derived=source(profile,id)
        assert(not f.rules.disenchantPlan(derived).allowed)
        assert(not learn(derived).ok and derived.count==1)
    end
    local foreign=source(profile,'foreign:'..profile.recordId)
    assert(not f.rules.disenchantPlan(foreign).allowed and not learn(foreign).ok and foreign.count==1,
        'copied private ENCH approved another source')
end
-- A reviewed passive's private ENCH alone does not authenticate a changed
-- native trigger or payload. GLOBAL rechecks the same source analysis.
for _,change in ipairs({
    function(enchant)enchant.type=f.core.magic.ENCHANTMENT_TYPE.CastOnStrike end,
    function(enchant)enchant.effects[1].range=f.core.magic.RANGE.Touch end,
    function(enchant)enchant.effects[1].duration=1 end,
    function(enchant)enchant.effects[1].magnitudeMin=9 end,
    function(enchant)enchant.effects[1].magnitudeMax=11 end,
    function(enchant)enchant.effects[1].id='fortifyattack' end,
})do
    local profile=cfg.profiles[1]
    local changed=source(profile)
    change(f.enchants[profile.enchantmentId])
    assert(not f.rules.disenchantPlan(changed).allowed,'changed passive source remained approved')
    assert(not learn(changed).ok and changed.count==1,'GLOBAL accepted a changed passive source')
end

local client=ui.client()
client.engineHandlers.onLoad({known={attack_speed=true,short_blade_attack_speed=true,fire_damage=true}})
assert(not client.interface.isKnown(key) and not client.interface.isKnown('short_blade_attack_speed'))
assert(client.interface.isKnown('fire_damage'))
for _,keys in ipairs({{key},{key,'fire_damage'},{'fire_damage',key}})do
    for _,serviceMode in ipairs({false,true})do
        local blank,soul=f.object('sword'),f.gem(100)
        f.global.eventHandlers.RequiemEnchantingCreate({actor=f.actor,item=blank,soulGem=soul,
            effectKeys=keys,serviceActor=f.artisan('elbert nermarc'),serviceMode=serviceMode,
            hasFundamentals=true,maxSoulPower=600,allowDual=true})
        ui.flush()
        assert(not results.RequiemEnchantingCreateResult.ok and blank.count==1 and soul.count==1)
    end
end
print('PASS: six found speed weapons and their derivatives retain their passive and cannot teach it; personal and paid recipes rejected')
