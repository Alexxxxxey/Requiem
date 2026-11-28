-- Real profiles and school power owners; no cast or effect application.
local caster={id='player'}
local skill=50
local active={}
local function skills()return{base=skill}end
package.preload['openmw.self']=function()return caster end
package.preload['openmw.core']=function()return{l10n=function()
    return function(key)return key end
end}end
package.preload['openmw.types']=function()return{NPC={stats={skills={
    destruction=skills,restoration=skills,illusion=skills}}}}end
local conjuration={getDurationPreview=function(id,source)
    assert(source==nil,'staff previews retain ordinary caster scaling')
    return{normalDuration=123}
end}
local interfaces={RequiemPerks={isActive=function(id)return active[id]==true end},
    RequiemConjuration=conjuration}
package.preload['openmw.interfaces']=function()return interfaces end
package.preload['scripts.Requiem.pure_bonuses']=function()return{
    effectMagnitude=function(_,key)return key=='fireSpellDamage'and 20 or 0 end}end
package.preload['scripts.Requiem.detection_actor']=function()return{classify=function()return'living'end}end
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.staff_profiles')
local adapter=require('scripts.Requiem.staff_inventory_description')
local dictionary={}
for _,locale in ipairs({'en','ru'})do
    local f=assert(io.open('l10n/Requiem/'..locale..'.yaml'))
    dictionary[locale]={}
    for line in f:lines()do
        local key,value=line:match('^([%w_]+): "(.*)"$')
        if key then dictionary[locale][key]=value end
    end
    f:close()
end
local function L(locale)
    return function(key,params)
        local value=assert(dictionary[locale][key],locale..' localization missing: '..tostring(key))
        return(value:gsub('{([%w_]+)}',function(name)
            return tostring(assert((params or{})[name],key..' unresolved '..name))
        end))
    end
end
local english=L('en')
local function description(key)return assert(adapter.description(assert(profiles.byKey(key)),english))end
local function contains(text,value)assert(text:find(value,1,true),value..' missing in '..text)end
local function clone(value)
    if type(value)~='table'then return value end
    local result={};for key,child in pairs(value)do result[key]=clone(child)end;return result
end
local function same(a,b)
    assert(type(a)==type(b),'type mutation')
    if type(a)~='table'then assert(a==b,'value mutation');return end
    for key,value in pairs(a)do same(value,b[key])end
    for key in pairs(b)do assert(a[key]~=nil,'added config field')end
end
local baseline=clone(balance)
local elemental=require('scripts.Requiem.elemental_caster_profile')
local baseFire=elemental.payload('requiem_fireball',balance.destructionAdept.spells.requiem_fireball.healthElemental,0)
contains(description('fireball'),'Fire damage '..baseFire)
contains(description('fireball'),'Radius 15 ft.')
assert(not description('fireball'):find('Burning',1,true),'perk-gated secondary remains absent')
active['requiem.destruction.pyromancy']=true
local boosted=elemental.payload('requiem_fireball',balance.destructionAdept.spells.requiem_fireball.healthElemental,0)
assert(boosted>baseFire)
contains(description('fireball'),'Fire damage '..boosted)
assert(not description('fireball'):find('Burning',1,true),'Adept needs advanced branch')
active['requiem.destruction.cremation']=true
contains(description('fireball'),'Burning:')
contains(description('firesparks'),'Fire damage ')
contains(description('firesparks'),'/s.')
contains(description('firesparks'),'Burning:')
contains(description('wooden_war'),'Stamina damage 20/s.')
contains(description('felen'),'Stamina damage 40/s.')
contains(description('marion'),'Magicka damage 20/s.')
contains(description('marion'),'Pierces targets.')
contains(description('reckoning'),'Shock damage 65.')
contains(description('reckoning'),'Magicka damage 32.5.')
contains(description('llevule'),'Shock damage 1/s.')
contains(description('llevule'),'Magicka damage 2/s.')
contains(description('llevule'),'Duration 30 s.')
contains(description('trebonius'),'\nShock damage 40.')
contains(description('trebonius'),'Up to 4 targets.')
contains(description('wooden_divine'),'Sun damage 25 to undead and Daedra.')
contains(description('dawn'),'Sun damage 200 to undead and Daedra.')
active['requiem.restoration.exorcism']=true
local sun=require('scripts.Requiem.restoration_perks').sunMultiplier(caster,function(id)return active[id]end)
contains(description('dawn'),'Sun damage '..(200*sun))
contains(description('healing'),'Restores 40 health')
active['requiem.restoration.improved_healing']=true
active['requiem.restoration.respite']=true
local power=require('scripts.Requiem.restoration_perks').snapshot(caster,function(id)return active[id]end,'requiem_rest_heal_self_2')
local healing=40*power.healingMultiplier
contains(description('healing'),'Restores '..healing..' health')
contains(description('healing'),'Restores '..(healing*balance.restorationPerks.respite.staminaToHealingRatio)..' stamina.')
contains(description('llotis'),'health/s')
contains(description('llotis'),'Duration 1200 s.')
contains(description('peacemaker'),'Sleep: power 60, 30 s.')
contains(description('peacemaker'),'Out of combat only.')
contains(description('peacemaker'),'Hostile hits wake the target')
contains(description('peacemaker'),'Nightmare')
active['requiem.illusion.mind_manipulation']=true
contains(description('peacemaker'),'Sleep: power 90, 30 s.')
contains(description('herder'),'Animals only.')
contains(description('herder'),'Radius 20 ft.')
contains(description('hunger'),'Soultrap for 60 s.')
contains(description('wooden_chastening'),'Burden 40 for 20 s.')
contains(description('wooden_chastening'),'Jump height −25%.')
active['requiem.alteration.stability']=true
local duration=require('scripts.Requiem.alteration_perks').duration('requiem_alt_burden',20,function(id)return active[id]end)
contains(description('wooden_chastening'),'for '..duration..' s.')
contains(description('light'),'Light 30 for ')
local summoned,metadata=adapter.description(profiles.byKey('forefathers'),english)
contains(summoned,'246 s.')
assert(metadata.summonDuration==true,'prevent duplicate legacy duration row')
local scourge,scourgeMetadata=adapter.description(profiles.byKey('scourge'),english)
contains(scourge,'100 damage')
contains(scourge,'123 s')
assert(scourgeMetadata.summonDuration==true,'hybrid keeps contact power but has one actual summon duration')
for _,key in ipairs({'hasedoki','chrysamere','bitterMercy','shadow_bow','demon_longbow','magnus'})do
    assert(adapter.description(profiles.byKey(key),english)==nil,'preserve authored unique powers: '..key)
end
interfaces.RequiemConjuration=nil
assert(adapter.description(profiles.byKey('forefathers'),english)==nil,'unavailable owner retains authored text')
interfaces.RequiemConjuration={getDurationPreview=function()error('preview unavailable')end}
assert(adapter.description(profiles.byKey('forefathers'),english)==nil,'failed optional preview retains authored text')
interfaces.RequiemConjuration=conjuration
local counts={en=0,ru=0}
for _,locale in ipairs({'en','ru'})do
    local translate=L(locale)
    for _,profile in ipairs(profiles.all())do
        local text=adapter.description(profile,translate)
        if text then
            counts[locale]=counts[locale]+1
            assert(not text:find('{[%w_]+}'),'all params resolved')
            assert(not text:find('StaffEnchantFact',1,true),'all fact keys localized')
        end
    end
end
assert(counts.en>=30 and counts.en==counts.ru,'broad original staff roster coverage')
same(baseline,balance)
print('PASS: staff inventory facts; '..counts.en..' real profiles in RU/EN; actual shared elemental/Restoration/Illusion scaling, summon preview, multipliers, conditions, unavailable API, unique preservation and config immutability')
