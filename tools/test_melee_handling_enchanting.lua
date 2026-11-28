-- Exercise actual authoritative creation, native template copies, current save
-- and actor handling projection. Prices/damage/material remain separate owners.
local report=print
local f=dofile('tools/test_staff_enchanting.lua')
local base='iron dagger'
f.records[base]={id=base,name='Iron Dagger',kind='weapon',type=0,
    speed=2.5,reach=0.5,value=137,weight=3,enchantCapacity=100}
local function create(id,fail)
    local item,soul=f.object(id),f.gem(100)
    item.failRemove=fail;item.data.condition=42
    f.global.eventHandlers.RequiemEnchantingCreate({actor=f.actor,item=item,soulGem=soul,
        effectKeys={'fire_damage'},hasFundamentals=true,maxSoulPower=600,
        -- Clients cannot assign their own handling provenance.
        baseId='daedric claymore',origin='daedric claymore',name='Different Display Name'})
    return f.last('RequiemEnchantingCreateResult'),item,soul
end
local made,item,soul=create(base)
assert(made.ok and item.count==0 and soul.count==0)
local id=made.resultRecordId
local generated=assert(f.records[id])
assert(generated.speed==2.5 and generated.reach==0.5,'template physical fields changed')
local enchant=assert(f.enchants[generated.enchant])
assert(enchant.type==f.core.magic.ENCHANTMENT_TYPE.CastOnUse and enchant.charge==100 and enchant.cost==8,
    'Iron80 Lua capacity must limit the unchanged budget conversion despite native fixture capacity100')
assert(#enchant.effects==1 and require('scripts.Requiem.equipment_display_effects').isDisplayEffect(enchant.effects[1]),
    'held created selector must contain only the inert fire-contact summary')
local projection=f.storageSections.RequiemEnchantingOrigins
assert(projection.origins[id:lower()]==base,'authority trusted a client origin')
assert(projection.kinds[id:lower()]=='weapon','owned source kind was not derived from the committed plan')
assert(f.global.interface.getCraftedItemOrigin(id)==base)
assert(not f.global.interface.getCraftedStaffProfile(id),'melee became a crafted staff')
local entry=f.global.engineHandlers.onSave().crafted[id]
assert(entry.kind=='weapon' and entry.baseId==base and entry.recordId==id)
assert(entry.enchantmentId==generated.enchant and entry.payloadEnchantmentId~=entry.enchantmentId)
assert(projection.payloads[id:lower()]==entry.payloadEnchantmentId
    and projection.enchantments[id:lower()]==entry.enchantmentId)
local payload=assert(f.enchants[entry.payloadEnchantmentId])
assert(payload.cost==enchant.cost and payload.charge==enchant.charge and not payload.isAutocalc)
assert(#payload.effects==1 and payload.effects[1].id=='firedamage'
    and payload.effects[1].range==f.core.magic.RANGE.Touch and payload.effects[1].duration==1
    and payload.effects[1].magnitudeMin==7 and payload.effects[1].magnitudeMax==7,
    'owned storage changed the actual learnable payload')
local strikeRules=require('scripts.Requiem.bow_enchantments')
-- NPC scripts have no PLAYER enchanting profile interface, and PLAYER profile
-- sync can arrive after the first source lookup. The shared projection must
-- still distinguish a crafted casting staff from ordinary enchanted melee.
local staffId
for recordId,row in pairs(f.global.engineHandlers.onSave().crafted)do
    if row.effectKey then staffId=recordId;break end
end
assert(staffId and projection.kinds[staffId:lower()]=='staff')
local craftedStaff=f.object(staffId)
local playerInterface=f.I.RequiemEnchanting
f.I.RequiemEnchanting=nil
assert(not f.profiles.forItem(craftedStaff))
assert(not strikeRules.meleeSource(craftedStaff),'NPC/uninitialized PLAYER casting staff gained a melee source')
f.I.RequiemEnchanting=playerInterface
local owned=f.object(id)
local _,actual,descriptor=strikeRules.meleeSource(owned)
assert(actual.id==generated.enchant and actual.effects==payload.effects
    and descriptor.payloadEnchantmentId==entry.payloadEnchantmentId
    and descriptor.generic and descriptor.sourceKind=='created' and not descriptor.free)
assert(math.abs(strikeRules.shotCost(actual,.4,descriptor)-4.8)<0.000000001 and enchant.cost==8)
assert(strikeRules.ownsPhysicalContact(owned))
local learn=f.rules.disenchantPlan(owned)
assert(learn.allowed and #learn.teaches==1 and learn.teaches[1]=='fire_damage',
    'owned trigger storage stopped teaching the exact ordinary archetype')
f.global.eventHandlers.RequiemEnchantingDisenchant({actor=f.actor,item=owned,hasFundamentals=true,
    teaches={'soul_trap'},recordId=id,enchantId=generated.enchant})
assert(f.last('RequiemEnchantingDisenchantResult').ok and owned.count==0
    and f.last('RequiemEnchantingDisenchantResult').teaches[1]=='fire_damage')
local recharging=f.object(id);recharging.data.enchantmentCharge=40
f.global.eventHandlers.RequiemEnchantingRecharge({actor=f.actor,item=recharging,
    soulGem=f.gem(1),hasFundamentals=true})
assert(f.last('RequiemEnchantingRechargeResult').ok and recharging.data.enchantmentCharge==41,
    'owned storage broke the existing recharge transaction')
f.records['Generated:foreign-copy']=f.copy(generated);f.records['Generated:foreign-copy'].id='Generated:foreign-copy'
assert(not strikeRules.meleeSource(f.object('Generated:foreign-copy')),
    'same generated-looking name/payload admitted an unregistered source')
f.global.eventHandlers.RequiemEnchantingStaffRequest({actor=f.actor})
assert(not f.last('RequiemEnchantingStaffProfiles').entries[id],'staff profile event contains ordinary weapons')
for _,row in pairs(f.last('RequiemEnchantingStaffProfiles').entries)do
    assert(f.staffs.profile(row),'staff profile publication accepts non-staff entries')
end

-- Load the actual resolver after the transaction fixture's pricing stub. Only
-- handling follows this new origin; no new material/damage/value inheritance.
package.loaded['scripts.Requiem.equipment_stats']=nil
f.types.Armor.TYPE={}
for index,name in ipairs({'Helmet','Cuirass','LPauldron','RPauldron','LGauntlet','RGauntlet',
    'LBracer','RBracer','Greaves','Boots','Shield'})do f.types.Armor.TYPE[name]=index end
-- Real equipment metadata initializes exact armor prices as well. Provide the
-- native subtype inventory with this fixture's deliberately renumbered API;
-- missing armor records must not prevent the weapon resolver from loading.
local priceBalance=require('scripts.Requiem.balance_config')
local armorNames={'Helmet','Cuirass','LPauldron','RPauldron','Greaves','Boots',
    'LGauntlet','RGauntlet','Shield','LBracer','RBracer'}
local pricePhysical=require('scripts.Requiem.equipment_physical_material').items
local function supplyPriceRecord(id,subtype,seen)
    seen=seen or {};assert(not seen[id],'cyclic physical base fixture');seen[id]=true
    if not f.records[id]then
        f.records[id]={id=id,name=id,kind='armor',type=subtype,weight=10,value=100,baseArmor=15}
    end
    local parent=pricePhysical[id]and pricePhysical[id].modelMatchBase
    if parent then supplyPriceRecord(parent,subtype,seen)end
end
for _,group in pairs(priceBalance.enchantingMvp)do
    if type(group)=='table'then for _,profile in ipairs(group.profiles or{})do
        if priceBalance.economy.armorValues[profile.recordId]and profile.sourceArmorType then
            supplyPriceRecord(profile.recordId,f.types.Armor.TYPE[armorNames[profile.sourceArmorType+1]])
        end
    end end
end
for _,profile in ipairs(priceBalance.channelItems.profiles)do
    if profile.sourceKind=='armor'then
        supplyPriceRecord(profile.recordId,f.types.Armor.TYPE[armorNames[profile.sourceArmorType+1]])
    end
end
for _,id in ipairs({'tenpaceboots','tenpaceboots_x'})do supplyPriceRecord(id,f.types.Armor.TYPE.Boots)end
for _,id in ipairs({'ebony_shield_auriel','ebony_shield_auriel_x'})do supplyPriceRecord(id,f.types.Armor.TYPE.Shield)end
local stats=require('scripts.Requiem.equipment_stats')
local object=f.object(id)
local origin=projection.origins[id:lower()]
projection.origins[id:lower()]=nil
assert(not strikeRules.meleeSource(object),'created ownership survived without authoritative provenance')
local before=stats.getWeaponStats(object)
local oldPrice=stats.getRequiemValue(object)
projection.origins[id:lower()]=origin
local after=stats.getWeaponStats(object)
assert(after.handlingProfile=='dagger1H' and after.handlingSpeedRating==1.3
    and after.handlingNativeSpeed==2.5 and after.reach==0.5)
assert(after.recordId==id:lower(),'handling origin changed canonical metadata identity')
local handling={handlingProfile=true,handlingSpeedRating=true,handlingNativeSpeed=true,handlingTempoProfile=true,reach=true}
for key,value in pairs(before)do
    if not handling[key]then assert(after[key]==value,'new origin changed '..key)end
end
assert(stats.getRequiemValue(object)==oldPrice and oldPrice==generated.value,
    'crafted price replaced with unenchanted base price')

-- Poison/temper records retain their own engine copies and resolve this same
-- saved origin lazily through the existing transformation caches.
local temper,poison='Generated:handling-temper','Generated:handling-poison'
f.storageSections.RequiemSmithingUpgradeCache.variants={
    [temper:lower()]={originalRecordId=id,multiplier=1.25}}
f.storageSections.RequiemWeaponPoisonCache.origins={[poison:lower()]=temper}
for _,derived in ipairs({temper,poison})do
    f.records[derived]=f.copy(generated);f.records[derived].id=derived
    assert(stats.getWeaponStats(f.object(derived)).handlingProfile=='dagger1H')
    assert(select(3,strikeRules.meleeSource(f.object(derived))).sourceKind=='created')
end
local prior=f.copy(f.global.engineHandlers.onSave().crafted)
local failed=create(base,true)
assert(not failed.ok)
local function size(t)local n=0;for _ in pairs(t)do n=n+1 end;return n end
assert(size(f.global.engineHandlers.onSave().crafted)==size(prior),
    'failed source removal registered a generated origin')
for key,row in pairs(prior)do
    assert(f.global.engineHandlers.onSave().crafted[key].baseId==row.baseId)
end
local saved=f.copy(f.global.engineHandlers.onSave())
local charge=generated.charge
f.global.engineHandlers.onNewGame()
assert(next(projection.origins)==nil and next(projection.kinds)==nil
    and next(projection.payloads)==nil and next(projection.enchantments)==nil
    and not f.global.interface.getCraftedItemOrigin(id))
f.global.engineHandlers.onLoad(saved)
assert(projection.origins[id:lower()]==base and stats.getWeaponStats(object).handlingProfile=='dagger1H')
assert(projection.kinds[id:lower()]=='weapon' and projection.kinds[staffId:lower()]=='staff')
assert(projection.payloads[id:lower()]==entry.payloadEnchantmentId
    and projection.enchantments[id:lower()]==entry.enchantmentId
    and f.global.engineHandlers.onSave().crafted[id].payloadEnchantmentId==entry.payloadEnchantmentId)
assert(stats.getWeaponStats(f.object(poison)).handlingProfile=='dagger1H')
assert(generated.charge==charge and stats.getRequiemValue(object)==oldPrice)
assert(select(3,strikeRules.meleeSource(object)).sourceKind=='created'
    and recharging.data.enchantmentCharge==41,'current load lost created ownership or refilled its charge')

-- Ranged weapons retain native strike/release payment; equipped passive
-- enchantments retain their constant route even on an ordinary melee base.
for _,kind in ipairs({f.types.Weapon.TYPE.MarksmanBow,f.types.Weapon.TYPE.MarksmanCrossbow})do
    local name='unenchanted-ranged-'..kind
    f.records[name]={id=name,name=name,kind='weapon',type=kind,enchantCapacity=100,value=100}
    local result=create(name)
    assert(result.ok)
    local ranged=f.object(result.resultRecordId)
    local rec=f.records[ranged.recordId]
    assert(f.enchants[rec.enchant].type==f.core.magic.ENCHANTMENT_TYPE.CastOnStrike
        and not strikeRules.meleeSource(ranged))
    assert(projection.origins[ranged.recordId:lower()]==name
        and projection.kinds[ranged.recordId:lower()]=='weapon'
        and projection.enchantments[ranged.recordId:lower()]==rec.enchant,
        'native ranged creation lost its authenticated physical origin')
    assert(#f.enchants[rec.enchant].effects==1 and not projection.payloads[ranged.recordId:lower()],
        'native ranged creation moved its effects into a melee payload')
    if kind==f.types.Weapon.TYPE.MarksmanBow then assert(strikeRules.source(ranged))end
end
local speedId=require('scripts.Requiem.balance_config').pureBonuses.effects.attackSpeed.id
f.effects[speedId]={id=speedId,hasMagnitude=true,hasDuration=false}
local constantBase,constantSoul=f.object(base),f.gem(100)
f.global.eventHandlers.RequiemEnchantingCreate({actor=f.actor,item=constantBase,soulGem=constantSoul,
    effectKeys={'attack_speed'},hasFundamentals=true,maxSoulPower=600})
local constantResult=f.last('RequiemEnchantingCreateResult')
assert(not constantResult.ok and constantBase.count==1 and constantSoul.count==1)


-- LOAD freezes the private selector to native integer strike units while the
-- exact source quote retains its original fractional autocalc contact cost.
local auto
for _,profile in ipairs(require('scripts.Requiem.balance_config').enchantingMvp.remainingMeleeOnStrike.profiles)do
    if profile.recordId=='dagger_fang_unique_x'then auto=profile;break end
end
assert(auto and auto.isAutocalc and auto.cost==11 and auto.charge==110)
f.core.getGMST=function(key)
    return assert(({fEffectCostMult=1,iMagicItemChargeStrike=3,iMagicItemChargeUse=5})[key],key)
end
f.effects.shockdamage={id='shockdamage',baseCost=4.375,hasMagnitude=true,hasDuration=true,isAppliedOnce=false}
f.enchants[auto.enchantmentId]={id=auto.enchantmentId,type=f.core.magic.ENCHANTMENT_TYPE.CastOnUse,
    isAutocalc=false,cost=13,charge=39,
    effects=require('scripts.Requiem.equipment_display_effects').contactEffects(auto.effects)}
f.enchants[auto.enchantmentId..'_payload']={id=auto.enchantmentId..'_payload',
    type=f.core.magic.ENCHANTMENT_TYPE.CastOnUse,isAutocalc=false,cost=13,charge=39,
    effects=f.copy(auto.effects)}
f.records[auto.recordId]={id=auto.recordId,kind='weapon',type=auto.sourceWeaponType,enchant=auto.enchantmentId}
local autocalc=f.object(auto.recordId)
local _,autoEnchant,autoProfile=strikeRules.meleeSource(autocalc)
assert(autoProfile and math.abs(strikeRules.shotCost(autoEnchant,0,autoProfile)-13.125)<1e-8,
    'frozen integer ENDT cost replaced the original exact fractional contact quote')
local full=f.rules.rechargeInfo(autocalc)
assert(full.maxCharge==39 and full.currentCharge==39 and full.missingCharge==0,
    'owned autocalc fell back to raw charge or CastOnUse capacity units')
autocalc.data.enchantmentCharge=30
local autoRecharge=f.rules.rechargePlan(autocalc,f.gem(20))
assert(autoRecharge.maxCharge==39 and autoRecharge.rechargeAmount==9 and autoRecharge.resultCharge==39)
assert(autoEnchant.cost==13 and autoEnchant.charge==39 and autoEnchant.isAutocalc==false
    and auto.cost==11 and auto.charge==110 and auto.isAutocalc==true,
    'quote/recharge changed private selector calibration or immutable raw source metadata')
report('PASS: authoritative melee creation with empty held selector/real logical payload, exact source and derivatives, learning/recharge/current save, handling-only metadata, failed commits, native ranged/constant isolation and original autocalc strike capacity')
