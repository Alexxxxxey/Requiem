-- Actual shared creation plans and real supported base identities. Only the
-- public engine record/object API is modeled; no strength formula is duplicated.
-- Focused model TESTED separately from native inventory/gameplay acceptance.
local records,effects,enchants,creatures={},{},{},{}
local function api(kind)
    return {objectIsInstance=function(o)return o and records[o.recordId]and records[o.recordId].kind==kind end,
        record=function(o)return records[type(o)=='string'and o or o.recordId]end}
end
local types={Weapon=api('weapon'),Armor=api('armor'),Clothing=api('clothing'),
    Book=api('book'),Miscellaneous=api('misc'),Item={itemData=function(o)return o.data end},
    Creature={record=function(id)return creatures[id]end},Actor={EQUIPMENT_SLOT={}}}
types.Weapon.TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,
    BluntOneHand=3,BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
    MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13}
types.Armor.TYPE={Helmet=0,Cuirass=1,LPauldron=2,RPauldron=3,Greaves=4,Boots=5,
    LGauntlet=6,RGauntlet=7,Shield=8,LBracer=9,RBracer=10}
types.Clothing.TYPE={Pants=0,Shoes=1,Shirt=2,Belt=3,Robe=4,RGlove=5,LGlove=6,
    Skirt=7,Ring=8,Amulet=9}
for _,name in ipairs({'Helmet','Cuirass','LeftPauldron','RightPauldron','Greaves','Boots',
    'LeftGauntlet','RightGauntlet','CarriedLeft','Belt','LeftRing','RightRing','Amulet','Robe'})do
    types.Actor.EQUIPMENT_SLOT[name]=name
end
package.loaded['openmw.types']=types
package.loaded['openmw.core']={magic={effects={records=effects},enchantments={records=enchants},
    RANGE={Self=0,Touch=1,Target=2},ENCHANTMENT_TYPE={CastOnUse=1,CastOnStrike=2,ConstantEffect=3}}}
package.loaded['openmw.interfaces']={}
package.loaded['openmw.storage']={globalSection=function()return{get=function()end,getCopy=function()end}end}
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.enchantingMvp.creation
assert(cfg.maximumPowerValue==nil,'residual global raw-power ceiling')
assert(cfg.ordinarySoulReference.id=='golden saint'and cfg.ordinarySoulReference.power==400,
    'ordinary tuning reference must remain the actual400-point Golden Saint soul')
local catalog=require('scripts.Requiem.enchantment_catalog')
local active=require('scripts.Requiem.active_item_enchanting')
local staffs=require('scripts.Requiem.staff_enchanting')
local rules=require('scripts.Requiem.enchanting_rules')
local equipmentRules=require('scripts.Requiem.equipment_compatibility_rules')
local function object(id,data)
    return {recordId=id,id='strength-test:'..id,data=data or{},isValid=function()return true end}
end
local function seed(id,kind,subtype,nativeCapacity)
    records[id]={id=id,name=id,kind=kind,type=subtype,enchant='',mwscript='',
        enchantCapacity=nativeCapacity,value=100}
    return object(id)
end
-- Immutable native subtype/capacity facts for ordinary world/craftable bases.
-- Logical material capacities are obtained from rules.capacity, never seeded.
local weaponIds={'iron dagger','steel dagger','dwarven shortsword','glass dagger',
    'ebony shortsword','daedric dagger','bm ice dagger'}
local nativeWeapons={2,2,4,1.2,8,6,6.5}
for n,id in ipairs(weaponIds)do seed(id,'weapon',0,nativeWeapons[n])end
seed('steel longbow','weapon',9,3.5)
seed('dwarven crossbow','weapon',10,5)
local armorFacts={
    {'ebony_cuirass',1,40},{'daedric_cuirass',1,60},
    {'bm_ice_helmet',0,17.5},{'bm_ice_cuirass',1,18},{'bm_ice_greaves',4,10},
    {'bm_ice_boots',5,10},{'bm_ice_gauntletl',6,10},{'bm_ice_gauntletr',7,10},
    {'bm_ice_shield',8,40},{'bm_ice_pauldronl',2,1.8},{'bm_ice_pauldronr',3,1.8},
}
for _,r in ipairs(armorFacts)do seed(r[1],'armor',r[2],r[3])end
local clothingFacts={
    {'exquisite_ring_01',8,120},{'exquisite_amulet_01',9,120},
    {'exquisite_robe_01',4,40},{'exquisite_shoes_01',1,40},
    {'exquisite_belt_01',3,40},{'extravagant_glove_left_01',6,20},
    {'extravagant_glove_right_01',5,20},
}
for _,r in ipairs(clothingFacts)do seed(r[1],'clothing',r[2],r[3])end
records.__strength_gem={id='__strength_gem',kind='misc'}
for id,power in pairs({mudcrab=5,netch_giant_unique=60,['golden saint']=400,vivec_god=1000})do
    creatures[id]={id=id,name=id,soulValue=power}
end
local function gem(id)return object('__strength_gem',{soul=id})end
local minimum={maxSoulPower=balance.perks.enchanting.fundamentals.maxSoulPower}
local maximum={maxSoulPower=balance.perks.enchanting.master.maxSoulPower,allowDual=true}
local masterSoul=gem('golden saint')
local keys={}
for key,def in pairs(catalog.entries)do
    if def.policy=='learnable'and not active.get(key)and not staffs.get(key)then
        keys[#keys+1]=key
        for _,id in ipairs(def.aliases or{})do
            effects[id]={id=id,hasMagnitude=key~='soul_trap',hasDuration=true}
        end
    end
end
table.sort(keys)
local function plan(id,soul,forms,options)
    return rules.creationPlan(object(id),soul,forms,options or maximum)
end
local function strength(p)return p.effectKey=='soul_trap'and p.duration or p.magnitude end
local calls,duals=0,0
local bases={}
for id,r in pairs(records)do
    if r.kind~='misc'and rules.canEnchantItem(object(id))then bases[#bases+1]=id end
end
table.sort(bases)
local function findBase(key,kind)
    local best
    for _,id in ipairs(bases)do
        local r=records[id]
        if r.kind==kind and rules.effectCompatible(key,kind,r)then
            if not best or rules.capacity(object(id))>rules.capacity(object(best))then best=id end
        end
    end
    return best
end
-- All numerical catalogue routes use their configured linear units. The
-- ordinary400-soul reference is a balance scenario, never a runtime ceiling.
for _,key in ipairs(keys)do
    local def=catalog.get(key)
    for _,kind in ipairs({'weapon','armor','clothing'})do
        local base=findBase(key,kind)
        if base then
            calls=calls+1
            local high=assert(plan(base,masterSoul,{key}))
            local low=assert(plan(base,gem('netch_giant_unique'),{key},minimum))
            local tiny=assert(plan(base,gem('mudcrab'),{key},minimum))
            local helper=kind=='weapon'and rules.weaponMagnitude or rules.passiveMagnitude
            local scale=assert((kind=='weapon'and cfg.weaponMagnitudeScales or cfg.passiveMagnitudeScales)[key])
            assert(strength(high)==helper(key,high.normalPowerValue),key..' failed shared unit conversion')
            assert(strength(tiny)>=1 and strength(tiny)<=strength(low)and strength(low)<=strength(high),key..' soul ordering')
            assert(scale.maximum==nil,key..' retained a per-effect ceiling')
            assert(helper(key,80)>helper(key,40),key..' stronger power still hits a hidden plateau')
            if high.trigger=='strike'then
                assert(high.charge==400 and high.cost==high.powerValue,'changed raw strike charge/cost')
            else assert(high.charge==0 and high.cost==0,'passive acquired charge')end
            -- Every available compatible numeric dual must reduce the final
            -- calculated single result, while retaining its independent raw budget.
            local partner
            for _,other in ipairs(keys)do
                if other~=key and plan(base,masterSoul,{key,other})then partner=other;break end
            end
            if partner then
                local singleOther=assert(plan(base,masterSoul,{partner}))
                local both=assert(plan(base,masterSoul,{key,partner}))
                duals=duals+1
                for n,single in ipairs({high,singleOther})do
                    local e=both.effects[n]
                    local actual=single.effectKey=='soul_trap'and e.duration or e.magnitude
                    local expected=math.max(1,math.floor(strength(single)*cfg.dualEffectPowerMultiplier+0.5))
                    assert(actual==expected,key..' dual is applied before unit conversion')
                    assert(e.powerValue==math.max(1,math.floor(single.normalPowerValue*cfg.dualEffectPowerMultiplier+0.5)),
                        key..' dual changed raw service/charge budget')
                end
                if both.trigger=='strike'then
                    assert(both.charge==400 and both.cost==both.effects[1].powerValue+both.effects[2].powerValue)
                else assert(both.cost==0 and both.charge==0)end
            else assert(kind=='weapon'and def.weaponTrigger=='constant',key..' unexpectedly lost all dual partners')end
        end
    end
end
assert(calls==duals and calls==66,'numeric routes: '..calls..' / '..duals)
-- Independent material ordering may share rounded integer values, but higher
-- potential must never weaken an effect or evade the real soul gate.
for _,key in ipairs(keys)do
    if catalog.get(key).applyTo.weapon then
        local previousCapacity,previousStrength=0,0
        for _,id in ipairs(weaponIds)do
            local p=assert(plan(id,masterSoul,{key}))
            assert(p.capacity>=previousCapacity and strength(p)>=previousStrength,key..' material inversion')
            previousCapacity,previousStrength=p.capacity,strength(p)
        end
    end
end
-- An unmanaged base deliberately models a stronger future/modded recipient.
-- This synthetic boundary is not included in ordinary outfit/reference maxima.
-- Master's existing600-soul permission must not be silently replaced by400 or
-- the former raw50/per-effect caps, for either magnitude or Soultrap duration.
seed('ordinary_foreign_strength_boundary','weapon',0,800)
creatures.strength_boundary_600={id='strength_boundary_600',name='Synthetic gate boundary',soulValue=600}
creatures.strength_boundary_601={id='strength_boundary_601',name='Synthetic over-gate boundary',soulValue=601}
creatures.strength_boundary_800={id='strength_boundary_800',name='Synthetic future permission',soulValue=800}
-- The approved upper materials leave room for future souls. With the actual
-- ordinary400 soul, Ebony380 nearly fills it and Daedric600/Stalhrim800 are
-- naturally soul-limited. No bonus multiplies the whole400/600 budget.
for _,case in ipairs({{'ebony_cuirass',380,380,57},
    {'daedric_cuirass',600,400,60},{'bm_ice_cuirass',800,400,60}})do
    local hp=assert(plan(case[1],masterSoul,{'fortify_health'}))
    assert(hp.capacity==case[2]and hp.budget==case[3]and hp.magnitude==case[4],
        case[1]..' ordinary400 material/soul result changed')
    assert(hp.soulPower==400 and hp.normalPowerValue==math.floor(case[3]/10)
        and hp.trigger=='constant'and hp.charge==0 and hp.cost==0)
end
for _,id in ipairs({'daedric_cuirass','bm_ice_cuirass'})do
    local hp=assert(plan(id,gem('strength_boundary_600'),{'fortify_health'}))
    assert(hp.budget==600 and hp.normalPowerValue==60 and hp.magnitude==90,
        id..' admitted600 soul must give90HP without a second soul multiplier')
    local denied,reason=plan(id,gem('vivec_god'),{'fortify_health'})
    assert(not denied and reason=='soul-too-strong',id..' bypassed the real1000-soul gate')
end
-- Model-only permission, not a new perk allowance or native800 soul: current
-- master still rejects800. Passing explicit options800 demonstrates Stalhrim's
-- future headroom without changing config, the real gates, or ordinary maxima.
local futureDenied,futureReason=plan('bm_ice_cuirass',gem('strength_boundary_800'),{'fortify_health'})
assert(not futureDenied and futureReason=='soul-too-strong'and maximum.maxSoulPower==600)
local futureHP=assert(plan('bm_ice_cuirass',gem('strength_boundary_800'),{'fortify_health'},{maxSoulPower=800}))
assert(futureHP.capacity==800 and futureHP.budget==800 and futureHP.normalPowerValue==80
    and futureHP.magnitude==120 and futureHP.charge==0 and futureHP.cost==0,
    'model-only800 permission does not expose Stalhrim headroom')
local ordinaryReference=assert(plan('ordinary_foreign_strength_boundary',masterSoul,{'fire_damage'}))
assert(ordinaryReference.normalPowerValue==40 and ordinaryReference.soulPower==400,
    'ordinary Golden Saint scenario is not naturally soul-limited')
local aboveReference=assert(plan('ordinary_foreign_strength_boundary',gem('strength_boundary_600'),{'fire_damage'}))
assert(aboveReference.normalPowerValue==60 and aboveReference.budget==600
    and aboveReference.charge==600 and aboveReference.cost==60
    and aboveReference.magnitude>ordinaryReference.magnitude,'residual raw50 or ordinary400 ceiling')
assert(not plan('ordinary_foreign_strength_boundary',masterSoul,{'soul_trap'}))
local boundaryDual=assert(plan('ordinary_foreign_strength_boundary',gem('strength_boundary_600'),{'fire_damage','frost_damage'}))
assert(boundaryDual.normalPowerValue==60 and boundaryDual.charge==600 and boundaryDual.cost==72)
assert(boundaryDual.effects[1].magnitude==math.max(1,math.floor(aboveReference.magnitude*cfg.dualEffectPowerMultiplier+0.5)))
local denied,denial=plan('ordinary_foreign_strength_boundary',gem('strength_boundary_601'),{'fire_damage'})
assert(not denied and denial=='soul-too-strong','removing strength caps removed the existing master soul gate')
local blocked,reason=plan('bm ice dagger',masterSoul,{'fire_damage'},minimum)
assert(not blocked and reason=='soul-too-strong')
blocked,reason=plan('bm ice dagger',gem('vivec_god'),{'fire_damage'},maximum)
assert(not blocked and reason=='soul-too-strong','master accepted an actual1000 soul')
assert(not plan('bm ice dagger',masterSoul,{'absorb_health'}),'unique health absorption became generic')
assert(not plan('bm ice dagger',masterSoul,{'poison_aura'}),'unique aura became generic')
assert(not plan('exquisite_ring_01',masterSoul,{'guard_healing'}),'unique block healing became generic')
assert(not plan('bm ice dagger',masterSoul,{'attack_speed','fire_damage'}),'mixed weapon triggers became legal')
assert(not plan('bm_ice_pauldronl',masterSoul,{'shield'}),'pauldron ban changed')
for _,case in ipairs({{'iron arrow',12},{'iron bolt',13},{'iron throwing knife',11}})do
    seed(case[1],'weapon',case[2],5)
    assert(not plan(case[1],masterSoul,{'fire_damage'}),'projectile enchanting became legal')
end
seed('exquisite_shirt_01','clothing',2,60)
assert(not plan('exquisite_shirt_01',masterSoul,{'shield'}),'underwear ban changed')
seed('claymore_chrysamere_unique','weapon',2,50)
assert(not plan('claymore_chrysamere_unique',masterSoul,{'fire_damage'}),'artifact recipient protection changed')

-- Outfit bounds use actual public slots and the ordinary bases above. Armor
-- gloves and cloth gloves are alternatives; the two rings are two slots. A
-- one-handed dagger permits a shield. No robe+cuirass/greaves double counting.
local outfits={
    armored={Helmet='bm_ice_helmet',Cuirass='bm_ice_cuirass',Greaves='bm_ice_greaves',
        Boots='bm_ice_boots',LeftGauntlet='bm_ice_gauntletl',RightGauntlet='bm_ice_gauntletr',
        LeftPauldron='bm_ice_pauldronl',RightPauldron='bm_ice_pauldronr',CarriedLeft='bm_ice_shield',
        Belt='exquisite_belt_01',LeftRing='exquisite_ring_01',RightRing='exquisite_ring_01',Amulet='exquisite_amulet_01'},
    unarmored={Robe='exquisite_robe_01',Boots='exquisite_shoes_01',
        LeftGauntlet='extravagant_glove_left_01',RightGauntlet='extravagant_glove_right_01',
        Belt='exquisite_belt_01',LeftRing='exquisite_ring_01',RightRing='exquisite_ring_01',Amulet='exquisite_amulet_01'},
}
assert(equipmentRules.robeReplacesArmor()and equipmentRules.isRobe(object(outfits.unarmored.Robe)))
for _,slot in ipairs(equipmentRules.robeArmorSlots())do
    assert(outfits.unarmored[slot]==nil,'robe duplicates replaced armor')
end
local function kit(outfit,key)
    local total,count=0,0
    for _,id in pairs(outfit)do
        local p=plan(id,masterSoul,{key})
        if p then total,count=total+p.magnitude,count+1 end
    end
    return total,count
end
local function bestKit(key)
    local a,ac=kit(outfits.armored,key)
    local b,bc=kit(outfits.unarmored,key)
    return math.max(a,b),a>=b and ac or bc
end
local caps=balance.characterSheet.caps
local full={}
for _,key in ipairs({'fortify_health','fortify_magicka','attack_speed','spell_cost_reduction',
    'spell_cost_reduction_destruction','resistmagicka','resistfire','spell_absorption',
    'health_regeneration','medium_armor_per_piece','unarmored_armor','visual_detection_reduction'})do
    local total,count=bestKit(key)
    full[key]={total=total,count=count}
end
assert(full.medium_armor_per_piece.count==0,'source-less medium armor bonus entered a crafted kit')
assert(full.resistfire.count==6 and full.resistmagicka.count==5,'resistance source counting changed')
assert(full.unarmored_armor.count==0,'source-less unarmored bonus entered a crafted kit')
local dualSchoolCost=0
for _,outfit in pairs(outfits)do
    local combined=0
    for _,id in pairs(outfit)do
        local p=plan(id,masterSoul,{'spell_cost_reduction_conjuration','spell_cost_reduction_destruction'})
        if p then for _,effect in ipairs(p.effects)do combined=combined+effect.magnitude end end
    end
    dualSchoolCost=math.max(dualSchoolCost,combined)
end
assert(dualSchoolCost<=caps.spellCostReductionPercent,
    'actual compatible crafted dual kit alone overcaps school cost reduction')
assert(full.visual_detection_reduction.count==6 and full.visual_detection_reduction.total<100,
    'six ordinary crafted stealth sources eliminate visual detection completely')
local perPiece=full.medium_armor_per_piece.total*9
assert(not plan('bm ice dagger',masterSoul,{'attack_speed'}) and full.attack_speed.total==0 and full.spell_absorption.total==0)
print(string.format('FULL KIT: HP+%d MP+%d cost separate maxima general%d/school%d, actual dual%d; MR%d/%dcap elemental%d/%dcap absorption%d/%dcap; HealthRegen%d%%base=%.3f%%MaxHP/s; per-piece medium%d*9=%dAR; unarmored%dAR; visual reduction%d%% from%d sources',
    full.fortify_health.total,full.fortify_magicka.total,full.spell_cost_reduction.total,
    full.spell_cost_reduction_destruction.total,dualSchoolCost,full.resistmagicka.total,caps.magicResistancePercent,
    full.resistfire.total,caps.elementalResistancePercent,full.spell_absorption.total,caps.spellAbsorptionPercent,
    full.health_regeneration.total,balance.healthRegen.basePercentMaxHealthPerSecond*full.health_regeneration.total/100,
    full.medium_armor_per_piece.total,perPiece,full.unarmored_armor.total,
    full.visual_detection_reduction.total,full.visual_detection_reduction.count))
print(string.format('PASS: %d actual numeric form-kind plans, %d converted-single dual comparisons; Ebony380/Daedric600/Stalhrim800 HP57/60/60 at400, HP90 at admitted600, actual1000 rejected, model-only800 permission HP120; no raw/per-effect ceilings, real material/soul monotonicity, raw charge/payment, Soultrap duration, source/slot guards and mutually exclusive full-kit bounds',calls,duals))
