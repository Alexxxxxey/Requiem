-- Exercise the real enchanting authority, including commit and current save.
local report=print
local f=dofile('tools/test_staff_enchanting.lua')
local identities=require('scripts.Requiem.daedra_equipment_rules')
local function result()
    for n=#f.actor.events,1,-1 do local e=f.actor.events[n]
        if e.name=='RequiemEnchantingCreateResult' then return e.data end
    end
end
local function craft(id,key,fail)
    local item,soul=f.object(id),f.gem(100)
    item.failRemove=fail
    f.global.eventHandlers.RequiemEnchantingCreate({actor=f.actor,item=item,soulGem=soul,
        effectKeys={key},hasFundamentals=true,maxSoulPower=600})
    return result(),item,soul
end
local origins=f.storageSections.RequiemDaedraEquipmentOrigins
assert(next(f.global.engineHandlers.onSave().cursedOrigins)==nil,'ordinary staffs polluted curse state')
local sword='rq_cursed_daedric_longsword'
f.records[sword]={id=sword,name='Daedric Longsword',kind='weapon',type=1,enchantCapacity=100}
local made,item,soul=craft(sword,'fire_damage')
assert(made.ok and item.count==0 and soul.count==0,'cursed weapon enchanting failed')
local enchanted=made.resultRecordId
assert(identities.isCursed(enchanted) and identities.originalId(enchanted)=='daedric longsword')
assert(origins.origins[enchanted:lower()]==sword,'authority lost native source')
local normal=craft('sword','fire_damage')
assert(normal.ok and not identities.isCursed(normal.resultRecordId),'ordinary enchanting acquired curse')
assert(not origins.origins[normal.resultRecordId:lower()],'ordinary generated item entered curse ledger')

-- Temper and poison first, then enchant. Actual existing provenance caches
-- are read before the source is consumed, rather than trusting client flags.
local temper,poison='Generated:pre-temper','Generated:pre-poison'
f.storageSections.RequiemSmithingUpgradeCache.variants={
    [temper:lower()]={originalRecordId=sword,multiplier=1.25}}
f.storageSections.RequiemWeaponPoisonCache.origins={[poison:lower()]=temper}
for _,id in ipairs({temper,poison})do f.records[id]=f.copy(f.records[sword]);f.records[id].id=id end
made=craft(poison,'fire_damage');assert(made.ok)
assert(origins.origins[made.resultRecordId:lower()]==poison)
assert(identities.originalId(made.resultRecordId)=='daedric longsword','pre-craft chain laundered curse')
-- Enchant first, then temper and poison.
local post='Generated:post-temper'
f.storageSections.RequiemSmithingUpgradeCache.variants[post:lower()]={originalRecordId=enchanted,multiplier=1.25}
local postPoison='Generated:post-poison'
f.storageSections.RequiemWeaponPoisonCache.origins[postPoison:lower()]=post
assert(identities.originalId(postPoison)=='daedric longsword','post-craft chain laundered curse')

local shield='rq_cursed_daedric_shield'
f.records[shield]={id=shield,name='Daedric Shield',kind='armor',type=8,enchantCapacity=100}
made=craft(shield,'shield');assert(made.ok and identities.isCursed(made.resultRecordId))
assert(identities.originalId(made.resultRecordId)=='daedric_shield','shield curse lost')
local before=f.copy(origins.origins)
made=craft(sword,'fire_damage',true)
assert(not made.ok,'failed source consumption unexpectedly committed')
for k,v in pairs(origins.origins)do assert(before[k]==v,'failed transaction published an origin')end
for k,v in pairs(before)do assert(origins.origins[k]==v)end

local state=f.copy(f.global.engineHandlers.onSave())
f.global.engineHandlers.onNewGame()
assert(not identities.isCursed(enchanted) and next(origins.origins)==nil,'new game retained old curse origins')
f.global.engineHandlers.onLoad(state)
assert(identities.isCursed(enchanted) and identities.isCursed(postPoison),'current save did not restore origins')
assert(f.global.engineHandlers.onSave().cursedOrigins[enchanted:lower()]==sword)
report('PASS: real cursed sword/shield enchanting, ordinary isolation, poison/temper before and after enchant, failed-commit isolation, new-game clearing and current-save origin restoration')
