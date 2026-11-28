-- Actual shared rules -> PLAYER menu -> GLOBAL records/transactions for all56
-- approved ordinary apparel kinds. Engine APIs are mocked; native play UNTESTED.
local ui=dofile('tools/test_staff_enchanting_ui.lua')
local f=ui.f
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.enchantment_catalog')
local rules=f.rules
local excluded=dofile('tools/fixtures/enchantment_transfer_exclusions.lua').excluded
local expected={all_melee_damage=true,attack_speed=true,axe_damage=true,block=true,blunt_damage=true,bow_draw_speed=true,
    carry_weight=true,daedra_summon_duration=true,fall_damage_reduction=true,fatigue_regeneration=true,
    fire_spell_damage=true,hand_to_hand_damage=true,health_regeneration=true,heavy_armor_per_piece=true,
    impact_resistance=true,jump_height=true,light_armor_per_piece=true,lockpicking_precision=true,
    long_blade_damage=true,magicka_regeneration=true,fortify_stamina=true,fortify_health=true,
    fortify_magicka=true,medium_armor_per_piece=true,melee_damage=true,movement_speed=true,muffle=true,
    one_handed_armor_penetration=true,pickpocket_expertise=true,ranged_damage=true,
    resistblightdisease=true,resistcommondisease=true,resistfire=true,resistfrost=true,resistmagicka=true,
    resistpoison=true,resistshock=true,shield=true,short_blade_attack_speed=true,short_blade_damage=true,
    spear_damage=true,spell_absorption=true,spell_cost_reduction=true,spell_cost_reduction_alteration=true,
    spell_cost_reduction_conjuration=true,spell_cost_reduction_destruction=true,
    spell_cost_reduction_illusion=true,spell_cost_reduction_mysticism=true,
    spell_cost_reduction_restoration=true,stamina_cost_reduction=true,summon_duration=true,
    two_handed_armor_penetration=true,unarmored_armor=true,undead_summon_duration=true,
    visual_detection_reduction=true,weapon_charge_cost_reduction=true}
local function blank(id,kind,t)
    f.records[id]={id=id,name=id,kind=kind,type=t,enchantCapacity=500,value=10}
    return f.object(id)
end
blank('ordinary-apparel-ring','clothing',f.types.Clothing.TYPE.Ring).count=0
blank('ordinary-apparel-shoes','clothing',f.types.Clothing.TYPE.Shoes).count=0
blank('ordinary-apparel-boots','armor',f.types.Armor.TYPE.Boots).count=0
for key in pairs(expected)do
    local def=assert(catalog.get(key),key)
    assert((def.policy=='learnable')==(not excluded[key]) and def.ordinaryPassive and def.nameKey)
    for _,alias in ipairs(def.aliases)do
        f.effects[alias]={id=alias,hasMagnitude=true,hasDuration=true,allowsEnchanting=false}
    end
end
local passiveCount=0
for key,def in pairs(catalog.entries)do
    if def.ordinaryPassive then
        passiveCount=passiveCount+1;assert(expected[key],'unexpected ordinary kind: '..key)
    end
end
assert(passiveCount==56)
local pure=balance.pureBonuses.effects
for effect,key in pairs({allMeleeDamage='all_melee_damage',meleeDamage='melee_damage',
    shortBladeDamage='short_blade_damage',lightArmorPerPiece='light_armor_per_piece',
    mediumArmorPerPiece='medium_armor_per_piece',heavyArmorPerPiece='heavy_armor_per_piece',
    visualDetectionReduction='visual_detection_reduction',spellAbsorption='spell_absorption'})do
    local _,actual=catalog.resolveEffect(pure[effect].id)
    assert(actual==key,'distinct runtime effect collapsed: '..effect)
end
for _,id in ipairs({'chameleon','fortifyattribute','fortifyskill','reflect','nighteye','paralyze'})do
    local def=catalog.resolveEffect(id)
    assert(not def or def.policy~='learnable','legacy payload became transferable: '..id)
end
for _,key in ipairs({'fortify_speech','fortify_barter','smithing_improvement','light'})do
    assert(catalog.get(key).policy=='nontransferable' and not catalog.isLearnable(key))
end
-- Best ordinary bases with Golden Saint400 calibrate each real unit. These
-- reference values never become effect caps on stronger permitted inputs.
local referenceStrength={hand_to_hand_damage=6,light_armor_per_piece=2,medium_armor_per_piece=2,
    heavy_armor_per_piece=2,spell_absorption=10,spell_cost_reduction=5,resistmagicka=20,
    resistfire=30,resistcommondisease=50,all_melee_damage=12,bow_draw_speed=15,
    carry_weight=50,unarmored_armor=15,health_regeneration=75,attack_speed=8}
assert(balance.enchantingMvp.creation.maximumPowerValue==nil
    and balance.enchantingMvp.creation.ordinarySoulReference.id=='golden saint'
    and balance.enchantingMvp.creation.ordinarySoulReference.power==400)
for key,value in pairs(referenceStrength)do
    local referenceRaw=key=='unarmored_armor'and 34 or 40
    assert(rules.passiveMagnitude(key,referenceRaw)==value,key)
    assert(balance.enchantingMvp.creation.passiveMagnitudeScales[key].maximum==nil
        and rules.passiveMagnitude(key,referenceRaw*2)>value,key..' retained an effect ceiling')
end
for key,values in pairs({shield={5,25},fortify_health={15,75},fortify_magicka={20,100},
    fortify_stamina={15,75},magicka_regeneration={13,63},movement_speed={3,13}})do
    assert(rules.passiveMagnitude(key,10)==values[1] and rules.passiveMagnitude(key,50)==values[2],
        'effect conversion mismatch: '..key)
end
local results={}
local send=f.actor.sendEvent
function f.actor:sendEvent(name,data)results[name]=data;send(self,name,data)end
local function commit(base,soul,keys,extra)
    local request={actor=f.actor,item=base,soulGem=soul,effectKeys=keys,
        token=771,hasFundamentals=true,maxSoulPower=600,allowDual=true}
    for k,v in pairs(extra or {})do request[k]=v end
    f.global.eventHandlers.RequiemEnchantingCreate(request);ui.flush()
    return assert(results.RequiemEnchantingCreateResult)
end
local function created(result)
    assert(result.ok,result.reason)
    for _,item in ipairs(f.objects)do
        if item.count>0 and item.recordId==result.resultRecordId then return item end
    end
    error('created item absent')
end
ui.clearInventory();ui.clearState()
for key in pairs(expected)do
    if excluded[key] then
        local base=f.object(key=='muffle' and 'ordinary-apparel-shoes' or 'ordinary-apparel-ring')
        local soul=f.gem(500)
        assert(not commit(base,soul,{key}).ok and base.count==1 and soul.count==1,key)
    else
        local base=f.object('ordinary-apparel-ring')
        local soul=f.gem(500)
        local plan=assert(rules.creationPlan(base,soul,{key},{maxSoulPower=600}))
        assert(plan.normalPowerValue==50 and plan.trigger=='constant'
            and plan.charge==0 and plan.cost==0 and plan.duration==0)
        assert(plan.magnitude>=1 and plan.magnitude==rules.passiveMagnitude(key,plan.normalPowerValue)
            and balance.enchantingMvp.creation.passiveMagnitudeScales[key].maximum==nil)
        local item=created(commit(base,soul,{key}))
        assert(base.count==0 and soul.count==0,'successful commit kept an ingredient: '..key)
        local ench=assert(f.enchants[f.records[item.recordId].enchant])
        local e=assert(ench.effects[1])
        assert(ench.type==f.core.magic.ENCHANTMENT_TYPE.ConstantEffect and not ench.isAutocalc
            and ench.charge==0 and ench.cost==0 and #ench.effects==1)
        assert(e.id==plan.effectId and e.range==f.core.magic.RANGE.Self and e.duration==0
            and e.area==0 and e.magnitudeMin==plan.magnitude and e.magnitudeMax==plan.magnitude,key)
        assert(not rules.rechargeInfo(item),'passive entered recharge service: '..key)
        assert(not f.profiles.forItem(item),'passive entered staff casting registry: '..key)
    end
end
-- Stronger allowed bases/souls retain linear growth beyond raw50; removing the
-- balance ceiling does not permit a soul above the existing perk threshold.
local ringCapacity=f.records['ordinary-apparel-ring'].enchantCapacity
f.records['ordinary-apparel-ring'].enchantCapacity=600
local beyond=assert(rules.creationPlan(f.object('ordinary-apparel-ring'),f.gem(600),
    {'fortify_health'},{maxSoulPower=600}))
assert(beyond.normalPowerValue==60 and beyond.magnitude==90)
local blocked,blockedReason=rules.creationPlan(f.object('ordinary-apparel-ring'),f.gem(600),
    {'fortify_health'},{maxSoulPower=60})
assert(not blocked and blockedReason=='soul-too-strong')
f.records['ordinary-apparel-ring'].enchantCapacity=ringCapacity
-- Master dual conversion follows the rounded linear single-effect units;
-- it never mistakes flat H2H or per-piece armor units for raw budget points.
local base,soul=f.object('ordinary-apparel-ring'),f.gem(500)
local keys={'hand_to_hand_damage','short_blade_damage'}
local plan=assert(rules.creationPlan(base,soul,keys,{maxSoulPower=600,allowDual=true}))
assert(plan.dualMultiplier==0.60 and plan.effects[1].powerValue==30
    and plan.effects[1].magnitude==5 and plan.effects[2].magnitude==math.floor(rules.passiveMagnitude('short_blade_damage',50)*0.6+0.5))
local item=created(commit(base,soul,keys))
local ench=f.enchants[f.records[item.recordId].enchant]
assert(#ench.effects==2 and ench.effects[1].magnitudeMin==5 and ench.effects[2].magnitudeMin==plan.effects[2].magnitude)
for _,extra in ipairs({{allowDual=false},{allowDual=true}})do
    local b,g=f.object('ordinary-apparel-ring'),f.gem(500)
    local ks=extra.allowDual and {'shield','fortify_health','resistfire'} or keys
    local result=commit(b,g,ks,extra)
    assert(not result.ok and b.count==1 and g.count==1,'perk/dual limit consumed inputs')
end
-- Muffle is found-only, even on footwear. Shoes and boots now share all ordinary feet
-- permissions, and belts receive their approved subset. Underwear stays banned.
for _,kind in ipairs({'armor','clothing'})do
    local right=f.object(kind=='armor' and 'ordinary-apparel-boots' or 'ordinary-apparel-shoes')
    assert(not rules.creationPlan(right,f.gem(100),{'muffle'},{maxSoulPower=600}))
end
for _,t in ipairs({f.types.Clothing.TYPE.Ring,f.types.Clothing.TYPE.Robe,
    f.types.Clothing.TYPE.Amulet,f.types.Clothing.TYPE.LGlove,f.types.Clothing.TYPE.RGlove})do
    local b=blank('ordinary-wrong-muffle-'..t,'clothing',t)
    local g=f.gem(100)
    assert(not rules.creationPlan(b,g,{'muffle'},{maxSoulPower=600}))
    assert(not commit(b,g,{'muffle'}).ok and b.count==1 and g.count==1)
end
local b=blank('ordinary-wrong-muffle-armor','armor',f.types.Armor.TYPE.Cuirass)
assert(not rules.creationPlan(b,f.gem(100),{'muffle'},{maxSoulPower=600}))
for _,ks in ipairs({{'shield'},{'muffle','shield'},{'shield','muffle'}})do
    local b,g=f.object('ordinary-apparel-shoes'),f.gem(100)
    assert(not commit(b,g,ks).ok and b.count==1 and g.count==1,
        'non-footwear armor bonus escaped the approved shoe matrix')
end
for _,kind in ipairs({'armor','clothing'})do
    for _,ks in ipairs({{'movement_speed'},{'jump_height','movement_speed'},{'movement_speed','jump_height'},
        {'jump_height','fall_damage_reduction'}})do
        local b=f.object(kind=='armor'and'ordinary-apparel-boots'or'ordinary-apparel-shoes')
        local g=f.gem(100)
        assert(rules.creationPlan(b,g,ks,{maxSoulPower=600,allowDual=true}))
        assert(commit(b,g,ks).ok and b.count==0 and g.count==0,
            'legal footwear bonus was rejected')
    end
end
for _,ks in ipairs({{'shield'},{'movement_speed'},{'block','fortify_health'}})do
    local b=blank('ordinary-allowed-belt-'..table.concat(ks,'-'),'clothing',f.types.Clothing.TYPE.Belt)
    local g=f.gem(100)
    assert(rules.canEnchantItem(b))
    assert(commit(b,g,ks).ok and b.count==0 and g.count==0,'approved belt recipe rejected')
end
local belt=blank('ordinary-belt-reject-muffle','clothing',f.types.Clothing.TYPE.Belt)
local beltSoul=f.gem(100)
local rejectedBelt=commit(belt,beltSoul,{'muffle'})
assert(not rejectedBelt.ok and rejectedBelt.reason=='incompatible-effect'
    and belt.count==1 and beltSoul.count==1,'belt admitted found-only Muffle')
for _,t in ipairs({f.types.Clothing.TYPE.Shirt,f.types.Clothing.TYPE.Pants,
    f.types.Clothing.TYPE.Skirt})do
    local b=blank('ordinary-excluded-clothing-'..t,'clothing',t)
    for _,key in ipairs({'shield','muffle'})do
        local result=commit(b,f.gem(100),{key})
        assert(not result.ok and result.reason=='unsupported-clothing-type')
    end
end
-- Both selection orders pass through the real PLAYER picker. Wrong subtype
-- clicks cannot replace a valid partial selection, and saved knowledge persists.
for _,effectFirst in ipairs({false,true})do
    ui.clearInventory();ui.clearState()
    local client=ui.client();client.engineHandlers.onLoad({known={muffle=true,jump_height=true,shield=true}})
    local boots=f.object('ordinary-apparel-shoes');local soul=f.gem(100)
    local belt=blank('belt-for-footwear-test','clothing',f.types.Clothing.TYPE.Belt)
    assert(client.interface.openEnchant())
    if effectFirst then
        ui.tab('effect');ui.chooseEffect('jump_height');ui.tab('item')
        local rejected=ui.itemRow(belt);assert(rejected.available==false)
        rejected.onClick();ui.choose(boots)
    else
        ui.choose(boots);ui.tab('effect');ui.chooseEffect('jump_height')
    end
    ui.tab('soul');ui.choose(soul)
    assert(ui.find(function(n)return n.opts and n.opts.available end))
    ui.click('EnchantingCreateButton');ui.flush()
    assert(boots.count==0 and soul.count==0)
    local saved=client.engineHandlers.onSave();client.engineHandlers.onLoad(saved)
    assert(not client.interface.isKnown('muffle') and client.interface.isKnown('jump_height') and client.interface.isKnown('shield'))
end
-- NPC commissioning receives the same linear units and pays the existing fee.
ui.clearInventory();f.object('gold_001',100000)
local gold=f.inv:countOf('gold_001')
local item=created(commit(f.object('ordinary-apparel-ring'),f.gem(500),
    {'hand_to_hand_damage'},{serviceMode=true,serviceActor=f.artisan('elbert nermarc')}))
assert(f.inv:countOf('gold_001')<gold and f.enchants[f.records[item.recordId].enchant].effects[1].magnitudeMin==8)
print('PASS ordinary apparel: all56 exact kinds/native carriers and GLOBAL constant records; ordinary reference units and linear growth without effect/raw50 ceilings; distinct aliases; rounded single then Master dual60%; real PLAYER shoe selection orders; Muffle found-only, shared footwear bonuses and allowed belts; underwear/slot/soul and transaction guards; NPC fee/current knowledge save; native gameplay UNTESTED')
