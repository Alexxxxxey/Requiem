-- Reuse real shared rules, PLAYER menu and GLOBAL transactions. Removing the
-- enchanting archetype must not remove the native effect used by poisons.
local ui=dofile('tools/test_staff_enchanting_ui.lua')
local f=ui.f
local catalog=require('scripts.Requiem.enchantment_catalog')
local alchemy=require('scripts.Requiem.alchemy_mvp_effects')
local results={}
local nativeSend=f.actor.sendEvent
function f.actor:sendEvent(name,data)
    results[name]=data
    nativeSend(self,name,data)
end
ui.clearInventory();ui.clearState()

assert(not catalog.isLearnable('paralysis') and not f.rules.effectCompatible('paralysis','weapon'))
local def,key,status=catalog.resolveEffect({id='paralyze'})
assert(not def and not key and status=='removed','native paralysis entered the learning catalogue')
for _,learnable in ipairs(catalog.learnableKeys())do
    assert(learnable~='paralysis','paralysis appeared in the creation list')
end

local nativeParalyze={id='paralyze',hasMagnitude=false,hasDuration=true}
f.effects.paralyze=nativeParalyze
local function source(id,effects)
    local enchantId=id..'_en'
    f.records[id]={id=id,name=id,kind='weapon',type=f.types.Weapon.TYPE.LongBladeOneHand,enchant=enchantId}
    f.enchants[enchantId]={type=f.core.magic.ENCHANTMENT_TYPE.CastOnStrike,charge=100,cost=10,effects=effects}
    return f.object(id)
end
local function learn(item,teaches)
    f.global.eventHandlers.RequiemEnchantingDisenchant({actor=f.actor,item=item,hasFundamentals=true,
        recordId=item.recordId,enchantId=f.records[item.recordId].enchant,teaches=teaches,token=531})
    ui.flush()
    return assert(results.RequiemEnchantingDisenchantResult)
end
local native=source('paralysis-policy-native-source',{{id='paralyze',duration=10}})
local row=assert(f.rules.disenchantPlan(native))
assert(not row.allowed and row.reason=='removed-effect' and #row.teaches==0)
local denied=learn(native,{'paralysis','fire_damage'})
assert(not denied.ok and native.count==1,'forged teaches allowed destruction of a paralysis source')

-- Preserve the existing generic mixed-source policy: removed effects never
-- leak into learned keys when the one supported effect can be learned.
local mixed=source('paralysis-policy-mixed-source',{{id='firedamage'},{id='paralyze',duration=10}})
row=assert(f.rules.disenchantPlan(mixed))
assert(row.allowed and #row.teaches==1 and row.teaches[1]=='fire_damage')
local learned=learn(mixed,{'paralysis'})
assert(learned.ok and mixed.count==0 and #learned.teaches==1 and learned.teaches[1]=='fire_damage')

-- Current loading and effect menus filter every key through the catalogue;
-- arbitrary stale/forged knowledge cannot recreate the removed archetype.
local known={paralysis=true,fire_damage=true,frost_damage=true,shock_damage=true,soul_trap=true}
local client=ui.client()
client.engineHandlers.onLoad({known=known})
assert(not client.interface.isKnown('paralysis'))
assert(client.interface.openEnchant());ui.tab('effect')
assert(not ui.find(function(node)return node.tooltipKey=='enchant-effect|paralysis'end))
for _,safe in ipairs({'fire_damage','frost_damage','shock_damage','soul_trap'})do
    assert(client.interface.isKnown(safe) and catalog.isLearnable(safe))
end

for _,serviceMode in ipairs({false,true})do
    for _,keys in ipairs({{'paralysis'},{'fire_damage','paralysis'}})do
        local base,soul=f.object('sword'),f.gem(100)
        local plan,reason=f.rules.creationPlan(base,soul,keys,{maxSoulPower=600,allowDual=true})
        assert(not plan and reason=='incompatible-effect')
        local before=#f.objects
        f.global.eventHandlers.RequiemEnchantingCreate({actor=f.actor,item=base,soulGem=soul,
            effectKeys=keys,hasFundamentals=true,maxSoulPower=600,allowDual=true,serviceMode=serviceMode,token=532})
        ui.flush()
        local result=assert(results.RequiemEnchantingCreateResult)
        assert(not result.ok and result.reason=='incompatible-effect' and base.count==1 and soul.count==1)
        assert(#f.objects==before,'rejected paralysis request created a result object')
    end
end

-- Positive controls use the same ordinary-weapon creation path.
for effectKey,effectId in pairs({fire_damage='firedamage',frost_damage='frostdamage',
    shock_damage='shockdamage',soul_trap='soultrap'})do
    f.effects[effectId]={id=effectId,hasMagnitude=effectKey~='soul_trap',hasDuration=true}
    local plan=assert(f.rules.creationPlan(f.object('sword'),f.gem(100),{effectKey},{maxSoulPower=600}))
    assert(plan.trigger=='strike' and #plan.effects==1 and plan.effects[1].effectId==effectId)
end
local poison=assert(alchemy.get('paralysis'))
assert(poison.profile=='poison' and poison.supported and poison.magicEffectId=='requiem_poison_paralysis')
assert(f.effects.paralyze==nativeParalyze,'enchanting policy deleted the native poison actuator')
print('PASS: removed paralysis cannot be learned, listed or crafted by player/NPC/forged dual request; mixed sources teach only safe keys; three elements, soul trap and poison paralysis remain')
