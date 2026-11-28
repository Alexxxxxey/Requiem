-- Lua policy for the script-owned Barilzar ring after native ENAM removal.
-- Native record/script byte preservation is covered by the native builder test;
-- this fixture executes the existing enchanting policy, not a teleport model.
local report=print
local function copy(value)
    if type(value)~='table' then return value end
    local out={};for key,v in pairs(value)do out[key]=copy(v)end;return out
end
local function same(a,b)
    if type(a)~=type(b)then return false end
    if type(a)~='table'then return a==b end
    for key,value in pairs(a)do if not same(value,b[key])then return false end end
    for key in pairs(b)do if a[key]==nil then return false end end;return true
end
local balance=require('scripts.Requiem.balance_config')
local removed=assert(balance.enchantingMvp.unenchantedApparel.profiles)
assert(#removed==11)
local match
for _,profile in ipairs(removed)do
    if profile.recordId=='mazed_band_end'then assert(not match);match=profile end
end
assert(match and match.sourceClothingType==8 and match.sourceEnchantmentId=='mazedband'
    and match.sourceFile=='Tribunal.esm')
for _,profile in ipairs(balance.enchantingMvp.ringPassives.profiles)do assert(profile.recordId~=match.recordId)end
for _,profile in ipairs(balance.channelItems.profiles)do assert(profile.recordId~=match.recordId)end

local original={id='mazedband',type=2,cost=10,charge=50,isAutocalc=false,
    effects={{id='summonfabricant',range=0,area=0,duration=120,magnitudeMin=1,magnitudeMax=1}}}
local originals={mazedband=copy(original)}
local records={
    mazed_band_end={id='mazed_band_end',kind='clothing',type=8,enchant='',
        enchantCapacity=1,mwscript='mazedbandEnd_Script'},
    ordinary_ring={id='ordinary_ring',kind='clothing',type=8,enchant='',enchantCapacity=10,mwscript=''},
}
local function object(id)return{recordId=id,isValid=function()return true end}end
local function api(kind)
    return {objectIsInstance=function(item)return records[item.recordId]and records[item.recordId].kind==kind end,
        record=function(item)return records[item.recordId]end,TYPE={}}
end
local types={Weapon=api('weapon'),Armor=api('armor'),Clothing=api('clothing'),Book=api('book'),
    Miscellaneous=api('misc'),Creature={},Item={},Actor={}}
types.Clothing.TYPE={Ring=8,Amulet=9,Robe=4,LGlove=6,RGlove=5}
types.Weapon.TYPE={MarksmanBow=9,MarksmanThrown=11,Arrow=12,Bolt=13,BluntTwoWide=5}
package.loaded['openmw.types']=types
package.loaded['openmw.core']={magic={enchantments={records=originals},effects={records={}},
    RANGE={Self=0,Touch=1,Target=2},ENCHANTMENT_TYPE={ConstantEffect=3}}}
package.loaded['openmw.storage']={globalSection=function()
    return{get=function()return nil end,getCopy=function()return nil end}
end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
local rules=require('scripts.Requiem.enchanting_rules')
local policy=require('scripts.Requiem.enchanting_item_overrides')
local catalog=require('scripts.Requiem.enchantment_catalog')
local knownBefore=table.concat(catalog.learnableKeys(),'|')
local ring=object(match.recordId)

-- An enchantment-free ring has no casting/recharge/disenchantment record, while
-- its unchanged script still owns the quest teleport and blocks new enchantment.
assert(rules.recordAndKind(ring)==records.mazed_band_end)
assert(rules.disenchantPlan(ring)==nil)
local allowed,reason,record,kind=rules.canEnchantItem(ring)
assert(not allowed and reason=='script-sensitive'and record==records.mazed_band_end and kind=='clothing')
local activePolicy=policy.resolvePolicy(ring,record)
assert(activePolicy.disenchantable==false and activePolicy.reason=='script-sensitive')
assert(record.type==8 and record.enchant=='' and record.mwscript=='mazedbandEnd_Script')
assert(rules.canEnchantItem(object('ordinary_ring'))==true,'ordinary blank rings must remain enchantable')

-- The original native payload was already denied. Its source stays shared and
-- untouched; removing only the CLOT reference introduces no lost teaching.
record.enchant='mazedband'
for _,migrated in ipairs({false,true})do
    if migrated then
        package.loaded['openmw.content']={enchantments={records=originals},magicEffects={records={}},
            spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
        dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
    end
    local plan=assert(rules.disenchantPlan(ring))
    assert(not plan.allowed and plan.reason=='script-sensitive')
    assert(policy.resolvePolicy(ring,record).reason=='script-sensitive')
    assert(same(originals.mazedband,original),'Barilzar source enchantment changed')
end
record.enchant=''
assert(rules.disenchantPlan(ring)==nil)
allowed,reason=rules.canEnchantItem(ring)
assert(not allowed and reason=='script-sensitive')
assert(table.concat(catalog.learnableKeys(),'|')==knownBefore)
report('PASS: Barilzar exact Tribunal Ring8 removal is outside passive/selected systems; native-shaped blank CLOT retains script-sensitive creation guard, no learning/recharge payload; raw/pure original already denied; ordinary blank rings unchanged')
