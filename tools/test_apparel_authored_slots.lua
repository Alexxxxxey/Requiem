-- Audit existing reviewed content against the actual shared recipient gate.
-- Authored exceptions preserve previous item decisions; they never grant
-- another recipe, recipient slot, transferable power or source classification.
-- Engine enums are modeled; native inventory/equipment gameplay is UNTESTED.
local types={
    Armor={TYPE={Helmet=0,Cuirass=1,LPauldron=2,RPauldron=3,Greaves=4,
        Boots=5,LGauntlet=6,RGauntlet=7,Shield=8,LBracer=9,RBracer=10}},
    Clothing={TYPE={Shirt=0,Shoes=1,Pants=2,Belt=3,Robe=4,
        RGlove=5,LGlove=6,Skirt=7,Ring=8,Amulet=9}},
    Weapon={TYPE={MarksmanThrown=11,Arrow=12,Bolt=13}},
    Miscellaneous={},Creature={},Item={},
}
package.loaded['openmw.types']=types
package.loaded['openmw.core']={magic={RANGE={Self=0,Touch=1,Target=2}}}
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.enchantment_catalog')
local rules=require('scripts.Requiem.enchanting_rules')
local overrides=require('scripts.Requiem.enchanting_item_overrides')
local active=require('scripts.Requiem.active_item_enchanting')
local pure=balance.pureBonuses.effects
local cfg=assert(balance.enchantingMvp.apparelSlots)
local exceptions=assert(cfg.authoredExceptions)
local sanguineTypes=dofile('tools/fixtures/sanguine_apparel_subtypes_20261025.lua')
local function count(t)local n=0;for _ in pairs(t)do n=n+1 end;return n end
local function same(a,b)
    if type(a)~=type(b)then return false end
    if type(a)~='table'then return a==b end
    for k,v in pairs(a)do if not same(v,b[k])then return false end end
    for k in pairs(b)do if a[k]==nil then return false end end
    return true
end
local expectedExceptions={
    ['belt of iron will']={resistmagicka=true},
    ['belt of wisdom']={fortify_magicka=true},
    sanguinebeltsureflight={ranged_damage=true},
    aryongloveleft={spell_cost_reduction_conjuration=true},
    aryongloveright={summon_duration=true},
    bitter_hand={resistmagicka=true},
    black_blindfold_glove={spell_cost_reduction_illusion=true},
    hortatorbelt={fortify_magicka=true},
    artifact_belt_of_heartfire={resistfire=true},
    ['belt of heartfire']={resistfire=true},
    extravagant_belt_hf={resistfire=true},
    peakstar_belt_unique={resistmagicka=true},
    ['belt of the armor of god']={resistmagicka=true},
    wraithguard={resistmagicka=true,resistblightdisease=true,resistfire=true,
        resistfrost=true,resistshock=true,resistpoison=true},
    wraithguard_jury_rig={resistmagicka=true,resistblightdisease=true,resistfire=true,
        resistfrost=true,resistshock=true,resistpoison=true},
    icecap_unique={resistfrost=true},
    imperial_helm_frald_uniq={resistmagicka=true},
    helm_bearclaw_unique={fortify_health=true,fortify_stamina=true},
    helm_bearclaw_unique_x={fortify_health=true,fortify_stamina=true},
    silver_helm_uvenim={fortify_health=true},
    ['bm bear helmet_ber']={hand_to_hand_damage=true,all_melee_damage=true},
    ['bm wolf helmet_heartfang']={visual_detection_reduction=true},
    daedric_cuirass_htab={carry_weight=true},
}
assert(same(exceptions,expectedExceptions),'authored exception scope changed')
assert(count(exceptions)==23 and count(sanguineTypes)==27)
local policies={
    ['belt of iron will']={true,'reviewed-ordinary-passive'},
    ['belt of wisdom']={true,'reviewed-ordinary-passive'},
    sanguinebeltsureflight={false,'sanguine-artifact'},
    aryongloveleft={false,'glove-passive'},aryongloveright={false,'glove-passive'},
    bitter_hand={false,'glove-passive'},black_blindfold_glove={false,'glove-passive'},
    hortatorbelt={false,'special-unique'},
    artifact_belt_of_heartfire={false,'belt-passive'},
    ['belt of heartfire']={false,'belt-passive'},extravagant_belt_hf={false,'belt-passive'},
    peakstar_belt_unique={false,'belt-passive'},
    ['belt of the armor of god']={false,'special-unique'},
    wraithguard={false,'special-unique'},wraithguard_jury_rig={false,'special-unique'},
    icecap_unique={false,'quest-item'},imperial_helm_frald_uniq={false,'quest-item'},
    helm_bearclaw_unique={false,'unique-or-quest-id'},
    helm_bearclaw_unique_x={false,'script-sensitive'},silver_helm_uvenim={false,'quest-item'},
    indoril_almalexia_helmet={false,'script-sensitive'},
    ['bm bear helmet eddard']={false,'special-unique'},
    ['bm bear helmet_ber']={false,'special-unique'},
    ['bm wolf helmet_heartfang']={false,'quest-item'},
    merisan_cuirass={true,'reviewed-ordinary-passive'},
    the_chiding_cuirass={true,'reviewed-ordinary-passive'},
    ['heart wall']={true,'reviewed-ordinary-passive'},
    ['chest of fire']={true,'reviewed-ordinary-passive'},
    daedric_cuirass_htab={false,'special-unique'},
    dreugh_cuirass_ttrm={false,'special-unique'},
    erur_dan_cuirass_unique={false,'unique-or-quest-id'},
    ['mountain spirit']={false,'special-unique'},
    ebony_cuirass_soscean={false,'quest-item'},
    indoril_almalexia_cuirass={false,'script-sensitive'},
    lords_cuirass_unique={false,'script-sensitive'},lords_cuirass_unique_x={false,'script-sensitive'},
    ebon_plate_cuirass_unique={false,'unique-or-quest-id'},ebon_plate_cuirass_unique_x={false,'script-sensitive'},
    cuirass_savior_unique={false,'unique-or-quest-id'},cuirass_savior_unique_x={false,'script-sensitive'},
    dragonbone_cuirass_unique={false,'unique-or-quest-id'},dragonbone_cuirass_unique_x={false,'script-sensitive'},
    spell_breaker_unique_x={false,'script-sensitive'},
    towershield_eleidon_unique_x={false,'script-sensitive'},
}
local families={
    {'sanguineArtifacts',27},{'glovePassives',14},{'shoePassives',3},
    {'beltPassives',41},{'robePassives',29},{'amuletPassives',71},
    {'ringPassives',113},{'shieldPassives',25},{'bootPassives',5},
    {'greavesPassives',2},{'gauntletPassives',22},{'helmetPassives',18},
    {'cuirassPassives',18},
}
local official={['Morrowind.esm']=true,['Tribunal.esm']=true,['Bloodmoon.esm']=true}
local seen,usedExceptions,usedSanguine={},{},{}
local excluded=dofile('tools/fixtures/enchantment_transfer_exclusions.lua').excluded
local profileCount,positiveCount,exceptionCount=0,0,0
local function record(profile,family)
    local kind,subtype
    if family=='sanguineArtifacts'then
        kind,subtype='clothing',assert(sanguineTypes[profile.recordId],profile.recordId)
        usedSanguine[profile.recordId]=true
    elseif profile.sourceArmorType~=nil then
        kind,subtype='armor',profile.sourceArmorType
    else
        kind,subtype='clothing',assert(profile.sourceClothingType,profile.recordId)
    end
    assert(official[profile.sourceFile or'Morrowind.esm'],'external source enrolled')
    return kind,{id=profile.recordId,type=subtype,enchant=profile.enchantmentId}
end
for _,family in ipairs(families)do
    local group=assert(balance.enchantingMvp[family[1]]).profiles
    assert(#group==family[2],family[1]..' reviewed scope changed')
    for _,profile in ipairs(group)do
        local id=profile.recordId
        assert(not seen[id],'duplicate reviewed identity: '..id)
        seen[id]=true;profileCount=profileCount+1
        local kind,rec=record(profile,family[1])
        assert(overrides.get(id)==profile,'source policy no longer uses reviewed profile')
        if policies[id]then
            assert(profile.disenchantable==policies[id][1]and profile.reason==policies[id][2],
                'authored exception reclassified: '..id)
        end
        for _,effect in ipairs(profile.effects)do
            local effectId=effect.id or assert(pure[effect.key],effect.key).id
            local def,key=catalog.resolveEffect(effectId)
            if effect.key=='poisonAura'then
                assert(effectId==pure.poisonAura.id and effect.magnitude==balance.equipmentAuras.profiles.ebonyMail.healthDps)
                assert((id=='ebon_plate_cuirass_unique'or id=='ebon_plate_cuirass_unique_x')
                    and def and key=='poison_aura'and def.policy=='unique'and not def.ordinaryPassive
                    and not catalog.isLearnable(key)and not profile.disenchantable and not exceptions[id],
                    'unique poison aura widened ordinary crafting/source policy')
            end
            if id=='bm bear helmet eddard'then
                -- This exact unique worn provider reuses the passive detection
                -- owner. It is not the charged utility form or a new recipe.
                assert(effectId==balance.detectLife.effectId and effect.magnitude==50)
                assert(def and key=='detect_life'and def.policy=='unique'
                    and not def.ordinaryPassive and not catalog.isLearnable(key)and not profile.disenchantable
                    and profile.reason=='special-unique')
                assert(not exceptions[id], 'Unique detection silently opened a crafting exception')
            end
            -- Excluded social/craft/light components, unique powers and authored
            -- penalties do not belong to ordinary player recipient permissions.
            if def and(def.ordinaryPassive or key=='attack_speed')then
                assert((def.policy=='learnable')==(not excluded[key]))
                positiveCount=positiveCount+1
                local allowed=rules.effectCompatible(key,kind,rec)
                local exception=exceptions[id]and exceptions[id][key]
                if exception then
                    assert(not allowed,'authored exception widened crafting: '..id..'/'..key)
                    usedExceptions[id]=usedExceptions[id]or{}
                    assert(not usedExceptions[id][key],'duplicate exceptional component')
                    usedExceptions[id][key]=true;exceptionCount=exceptionCount+1
                    -- IDs, enchantment links and source labels cannot change the
                    -- same subtype's player-crafting eligibility, even on the
                    -- exact authored identity or a generated/counterfeit copy.
                    for _,foreignId in ipairs({'ordinary-slot-audit',
                        'Generated:slot-audit-'..id,'foreign-'..id})do
                        assert(not rules.effectCompatible(key,kind,
                            {id=foreignId,type=rec.type,enchant=profile.enchantmentId}),
                            'authored exception leaked to another recipient')
                    end
                    assert(not rules.effectCompatible(key,kind,{id=id,type=rec.type}),
                        'clearing source ENAM reopened an exceptional recipe')
                else
                    assert(allowed==(not excluded[key]),'unrecorded authored mismatch: '..id..'/'..key)
                end
            end
        end
    end
end
assert(profileCount==388 and count(seen)==388 and count(usedSanguine)==27)
assert(positiveCount==558,'reviewed ordinary positive component scope changed: '..positiveCount)
assert(same(usedExceptions,exceptions)and exceptionCount==36,
    'unused, missing or broadened authored exception')
-- Every existing active source and each creation form must obey the same gate.
-- Cure forms share Ashamanu's authenticated template; Open ranks remain distinct.
local activeNative={levitate='item_levitation',waterwalking='item_waterwalking',
    almsiviintervention='item_almsivi',divineintervention='item_divine',
    mark='item_mark',recall='item_recall',restorehealth='item_restore_health',
    detectenchantment='item_detect_enchantment',telekinesis='item_telekinesis',boundcuirass='item_bound_armor'}
local activeSources={}
for _,profile in ipairs(balance.channelItems.profiles)do
    local id=profile.recordId
    assert(not seen[id]and not activeSources[id],'duplicate active source: '..id)
    activeSources[id]=profile
    local key=activeNative[profile.nativeEffectId]
    if profile.nativeEffectId=='open'then
        assert(profile.knockMaxTier==1 or profile.knockMaxTier==2)
        key=profile.knockMaxTier==1 and'item_open_novice'or'item_open_apprentice'
    end
    assert(key,'unclassified active effect: '..id)
    local kind,rec=record(profile)
    assert(active.get(key)and rules.effectCompatible(key,kind,rec)==(not excluded[key]),
        'active authored mismatch: '..id..'/'..key)
end
assert(count(activeSources)==24)
local forms=0
for key,form in pairs(balance.channelItems.creation.forms)do
    local profile=assert(activeSources[form.templateId],key)
    local kind,rec=record(profile)
    assert(active.get(key)and rules.effectCompatible(key,kind,rec)==(not excluded[key]),
        'active template recipient mismatch: '..key)
    forms=forms+1
end
assert(forms==14 and count(active.entries)==14)
for _,key in ipairs({'fortify_speech','fortify_barter','smithing_improvement','light'})do
    assert(catalog.get(key).policy=='nontransferable'and not catalog.isLearnable(key))
end
print('PASS: 412 reviewed authored apparel profiles; '..positiveCount..
    ' ordinary positive components; 23 exact exceptions/36 components; 24 active sources/14 forms; unique passive Detect Life does not create a transferable form')
