-- Actual equipment owners behind the offline adapter. No source records,
-- assets, player state or current-save ledgers are written by this model.
local report=print
local prefix='scripts.Requiem.'
local balance=require(prefix..'balance_config')
local policy=require(prefix..'reqtificator_policy')
local handling=require(prefix..'melee_handling_rules')
local declarations=policy.loadOwnedEnchantments()
local registration=assert(io.open('Requiem.omwscripts'))
local registered=registration:read('*a');registration:close()
for id,declaration in pairs(declarations)do
    assert(registered:find('LOAD: '..declaration.owner,1,true),
        'Availability contract names an unregistered LOAD owner: '..id)
end
for _,profile in ipairs(require(prefix..'staff_profiles').all())do
    if profile.recordId then
        local d=assert(declarations[profile.enchantmentId:lower()])
        assert(d.owner=='scripts/Requiem/staff_test_content.lua' and d.creates==true)
    end
end
for _,profile in ipairs(balance.enchantingMvp.reviewedUniqueMelee.profiles)do
    assert(declarations[profile.enchantmentId],profile.recordId)
end
for _,profile in ipairs(balance.itemWorldSummary.intrinsicItems or{})do
    local declaration=assert(declarations[profile.enchantmentId])
    assert(declaration.owner=='scripts/Requiem/item_world_summaries_content.lua'
        and declaration.creates==true and declaration.requiresNativeSource==nil,
        'A display-only carrier must be created independently from native ENCHs')
    local assignment=assert(policy.enchantments()[profile.recordId])
    assert(assignment.kind==profile.kind and assignment.sourceType==profile.nativeType
        and assignment.enchantment.id==profile.enchantmentId
        and assignment.enchantmentPolicy=='display-only-property'
        and assignment.sourceEnchantmentId==nil,
        'Intrinsic summary transport must not invent a real effect payload')
end
assert(declarations.tenpaceboots_en.creates==false
    and declarations.moon_and_star_en.creates==false,
    'conditional existing-ENCH rewrites cannot promise to create a missing source')
assert(declarations.requiem_missing_private_enchantment==nil,
    'arbitrary private-looking IDs must not acquire LOAD ownership')
local staffEnabled=balance.staffTest.enabled
balance.staffTest.enabled=false
assert(policy.loadOwnedEnchantments()[balance.staffTest.magnus.enchantmentId]==nil,
    'a disabled real staff LOAD handler does not promise private ENCH availability')
balance.staffTest.enabled=staffEnabled
local authoredArmorValues=balance.economy.armorValues
-- Four real native subtypes model the exact-price owner here. Full native
-- cohort/source-type checks are performed by the Reqtificator transport tests.
balance.economy.armorValues={
    lords_cuirass_unique=authoredArmorValues.lords_cuirass_unique,
    lords_cuirass_unique_x=authoredArmorValues.lords_cuirass_unique_x,
    boots_apostle_unique=authoredArmorValues.boots_apostle_unique,
}
local records={}
local function add(id,kind,subtype,enchant)
    records[id]={id=id,kind=kind,nativeType=subtype,weight=99,value=9999,
        baseArmor=888,speed=7,reach=8,enchantCapacity=17,enchant=enchant or '',
        model='meshes/replacer/'..id..'.nif',icon='icons/replacer/'..id..'.dds',
        sourcePlugin='Replacer.esp',originPlugin='Morrowind.esm'}
    return records[id]
end
add('iron dagger','weapon',0)
add('steel longsword','weapon',1)
add('warhammer_crusher_unique','weapon',4,'original_skullcrusher')
add('dwarven_hammer_volendrung','weapon',4)
add('shortbow of sanguine sureflight','weapon',9,'sanguine sureflight_en')
add('nerevarblade_01_flame','weapon',1,'trueflame_en')
add('iron_cuirass','armor',1)
add('lords_cuirass_unique','armor',1,'old_armor')
add('lords_cuirass_unique_x','armor',1,'old_armor')
add('boots_apostle_unique','armor',5,'levitate_en')
add('tenpaceboots','armor',5,'tenpaceboots_en')
add('bm_bear_left_pauldron_snow','armor',2,'snow shield')
add('caius_shirt','clothing',2,"caius' subtlety")
add('common_shirt_01','clothing',2)
add('sanguinebeltmartialcraft','clothing',3,'sanguine martial craft_en')
add('amulet of recall','clothing',9,'recall_en')
add('exquisite_ring_01','clothing',8)
add('bound_longsword','weapon',1)
add('werewolfrobe','clothing',4)
add('ab_w_glasskatana','weapon',1)
local external=add('a_mod:unknown_sword','weapon',1,'external_special_en')
external.originPlugin='NewGear.esp'
local armor=add('a_mod:unknown_armor','armor',1,'external_armor_en')
armor.originPlugin='NewGear.esp'
local clothes=add('a_mod:unknown_ring','clothing',8,'external_ring_en')
clothes.originPlugin='NewGear.esp'
local fakeAlias=add('iron dagger_x_invented','weapon',0)
fakeAlias.originPlugin='NewGear.esp'
local matched=add('a_mod:matched_sword','weapon',1,'external_special_en')
matched.originPlugin='NewGear.esp';matched.model=records['steel longsword'].model:upper():gsub('/','\\')
local mismatchedType=add('a_mod:wrong_type','weapon',2)
mismatchedType.originPlugin='NewGear.esp';mismatchedType.model=matched.model
local ambiguous=add('a_mod:ambiguous_dagger','weapon',0)
ambiguous.originPlugin='NewGear.esp';ambiguous.model=records['iron dagger'].model
local steelDagger=add('steel dagger','weapon',0)
steelDagger.model=ambiguous.model
local explicit=add('a_mod:reviewed_axe','weapon',7)
explicit.originPlugin='ReviewedGear.esp'
balance.reqtificator.itemOverrides['a_mod:reviewed_axe']={sourcePlugin='ReviewedGear.esp',
    kind='weapon',nativeType=7,material='daedric',handlingProfile='axe1H',combatProfile='axe1H'}
for _,definition in ipairs(require(prefix..'daedra_equipment_rules').definitions())do
    local base=definition.kind=='armor' and 8 or 1
    add(definition.cursedId,definition.kind,base)
end

local previousTypes={sentinel=true}
package.loaded['openmw.types']=previousTypes
local output=policy.build(records)
assert(package.loaded['openmw.types']==previousTypes and print==report,
    'offline adapter leaked into the caller environment')
assert(output.schemaVersion==1 and output.counts.known>20 and output.counts.unknown==8)
assert(output.counts.classified==2 and output.counts.unresolvedMaterials==6)
assert(not output.known.bound_longsword and not output.unknown.bound_longsword)
assert(not output.known.werewolfrobe and not output.unknown.werewolfrobe)
local dagger=assert(output.known['iron dagger'])
assert(dagger.material=='iron' and dagger.materialState=='known')
local h=handling.get('dagger1H')
assert(dagger.handlingProfile=='dagger1H' and dagger.nativeFields.speed==h.nativeSpeed
    and dagger.nativeFields.reach==h.reach)
assert(dagger.nativeFields.weight==nil and dagger.nativeFields.value==nil
    and dagger.nativeFields.damage==nil and dagger.nativeFields.enchantCapacity==nil,
    'logical stats or capacity were unnecessarily baked into the native record')
assert(output.known.lords_cuirass_unique.nativeFields.value==authoredArmorValues.lords_cuirass_unique)
assert(output.known.lords_cuirass_unique_x.nativeFields.value==authoredArmorValues.lords_cuirass_unique_x)
assert(output.known.lords_cuirass_unique.nativeFields.baseArmor==nil
    and output.known.lords_cuirass_unique.nativeFields.weight==nil)
assert(output.known.lords_cuirass_unique.logical.baseArmor>0)
assert(output.known['amulet of recall'].nativeFields.value==balance.economy.apparelValues['amulet of recall'])
assert(output.known['caius_shirt'].enchantment.clear)
assert(output.known['bm_bear_left_pauldron_snow'].enchantment.clear)
assert(output.known['sanguinebeltmartialcraft'].enchantment.id=='sanguine martial craft_en',
    'reviewed same-ID ENCH replacement was lost')
assert(output.known['shortbow of sanguine sureflight'].visualTemplateId
    ==balance.combat.rangedHandling.sanguineBow.templateId)
local reviewed=balance.enchantingMvp.reviewedUniqueMelee.byKey
assert(output.known.nerevarblade_01_flame.enchantment.id==reviewed.trueflame.enchantmentId,
    'reviewed unique must supersede its previous contact-only transport')
assert(output.known.warhammer_crusher_unique.nativeFields.weight==reviewed.skullcrusher.weight)
local intrinsic=assert(output.known.dwarven_hammer_volendrung)
assert(intrinsic.enchantment.id=='requiem_volendrung_summary_en'
    and intrinsic.enchantmentPolicy=='display-only-property'
    and intrinsic.expectedNativeType==4 and intrinsic.sourceEnchantmentId==nil)
assert(intrinsic.nativeFields.baseArmor==nil and intrinsic.nativeFields.damage==nil
    and intrinsic.nativeFields.enchantCapacity==nil,
    'A display-only link changed gameplay strength or native capacity')
assert(output.known.tenpaceboots.nativeFields.weight==balance.reqtificator.nativeWeightOverrides.tenpaceboots
    and output.known.tenpaceboots.enchantment.id=='tenpaceboots_en')
assert(output.known['bm_bear_left_pauldron_snow'].expectedNativeType==2)
for _,definition in ipairs(require(prefix..'daedra_equipment_rules').definitions())do
    local row=assert(output.known[definition.cursedId])
    assert(row.sourceId==definition.sourceId and row.material=='daedric')
end
for _,id in ipairs({'a_mod:unknown_sword','a_mod:unknown_armor','a_mod:unknown_ring',
    'iron dagger_x_invented'})do
    local row=assert(output.items[id])
    assert(row.material=='basic' and row.materialState=='unknown')
    assert(row.enchantCapacity==17 and row.nativeFields==nil)
    assert(row.supported==false and row.craftable==false and row.upgradeable==false
        and row.smithingPolicy=='excluded')
    assert(row.enchantment==nil,'external authored effects must not be silently discarded')
end
local fallback=output.unknown['a_mod:unknown_sword']
h=handling.get(balance.reqtificator.unknownWeaponHandlingByNativeType[1])
assert(fallback.nativeFields.speed==h.nativeSpeed and fallback.nativeFields.reach==h.reach)
assert(output.items['a_mod:unknown_sword'].combatProfile
    ==balance.reqtificator.unknownWeaponCombatByNativeType[1])
assert(next(output.unknown['a_mod:unknown_armor'].nativeFields)==nil)
assert(next(output.unknown['a_mod:unknown_ring'].nativeFields)==nil)
assert(output.items['a_mod:matched_sword'].material=='steel'
    and output.items['a_mod:matched_sword'].materialState=='known'
    and output.items['a_mod:matched_sword'].handlingProfile=='straightSword1H')
assert(output.items['a_mod:matched_sword'].enchantCapacity==balance.enchantingMvp.itemCapacity.materials.steel
    and output.items['a_mod:matched_sword'].classification.method=='exact-model')
assert(output.items['a_mod:wrong_type'].materialState=='unknown',
    'same resource with a different native subtype does not prove construction')
assert(output.items['a_mod:ambiguous_dagger'].materialState=='unknown'
    and output.items['a_mod:ambiguous_dagger'].classification.reason=='ambiguous-reference-metadata')
assert(output.items['a_mod:reviewed_axe'].material=='daedric'
    and output.items['a_mod:reviewed_axe'].classification.method=='explicit-rule')
for _,row in pairs(records)do
    assert(row.weight==99 and row.value==9999 and row.baseArmor==888
        and row.speed==7 and row.reach==8 and row.enchantCapacity==17)
    assert(row.icon:find('icons/replacer/',1,true)==1)
end
-- A second build must resolve its own records rather than a cached first-run
-- owner. Changes to winning visual/physical values never alter source tables.
records['iron dagger'].weight=33
local again=policy.build(records)
assert(again.known['iron dagger'].nativeFields.speed==dagger.nativeFields.speed)
assert(records['iron dagger'].weight==33 and package.loaded['openmw.types']==previousTypes)
balance.reqtificator.itemOverrides['a_mod:reviewed_axe'].sourcePlugin='DifferentGear.esp'
local rejected=policy.build(records).items['a_mod:reviewed_axe']
assert(rejected.materialState=='unknown' and rejected.classification.reason=='source-plugin-mismatch')
local ok=pcall(policy.build,{bad={kind='weapon',nativeType=99}})
assert(not ok and package.loaded['openmw.types']==previousTypes)
local wrongKind={};for id,row in pairs(records)do wrongKind[id]=row end
wrongKind['iron dagger']={kind='armor',nativeType=0}
ok=pcall(policy.build,wrongKind)
assert(not ok and package.loaded['openmw.types']==previousTypes and print==report,
    'a resolver failure must also restore all offline adapters')
balance.economy.armorValues=authoredArmorValues
balance.reqtificator.itemOverrides['a_mod:reviewed_axe']=nil
report('PASS: Reqtificator actual Lua owners, exact scope, shared handling/economy, owned links, curse identity, exact-model consensus/ambiguity, reviewed plugin rules, unknown defaults, native/visual preservation and isolated adapter')
