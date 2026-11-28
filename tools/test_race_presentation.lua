-- Read-only selected-race presentation using the actual19-skill and trait models.
local function read(path)
    local f=assert(io.open(path));local text=f:read('*a');f:close();return text
end
local function clone(value)
    if type(value)~='table' then return value end
    local out={};for k,v in pairs(value)do out[k]=clone(v)end;return out
end
local function equal(a,b)
    if type(a)~='table' or type(b)~='table' then assert(a==b);return end
    for k,v in pairs(a)do equal(v,b[k])end
    for k in pairs(b)do assert(a[k]~=nil)end
end
local function strings(language)
    local out={}
    for key,value in read('l10n/Requiem/'..language..'.yaml'):gmatch('\n([%w_]+): ("[^\n]+")')do
        local fn=loadstring('return '..value)
        if fn then out[key]=fn()end
    end
    return out
end
local groups={combat={'block','armorer','mediumarmor','heavyarmor','bluntweapon','longblade','axe','spear','athletics'},
    magic={'enchant','destruction','alteration','illusion','conjuration','mysticism','restoration','alchemy','unarmored'},
    stealth={'security','sneak','acrobatics','lightarmor','shortblade','marksman','mercantile','speechcraft','handtohand'}}
local skillRecords={}
for spec,ids in pairs(groups)do for _,id in ipairs(ids)do
    local record={id=id,name='Native '..id,specialization=spec}
    skillRecords[#skillRecords+1]=record;skillRecords[id]=record
end end
local weapons={}
for i,name in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand','BluntOneHand','BluntTwoClose',
    'BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand','MarksmanBow','MarksmanCrossbow','MarksmanThrown','Arrow','Bolt'})do weapons[name]=i end
local races={}
local function addRace(id,name,playable,spells)
    local record={id=id,name=name,isPlayable=playable,description='Race prose '..id,spells=spells or {}}
    races[#races+1]=record;races[id]=record;return record
end
for _,id in ipairs({'high elf','breton','dark elf','imperial','nord','orc','redguard','wood elf','argonian','khajiit'})do
    addRace(id,'Race '..id,true,{'resist magicka_50','custom_ability'})
end
addRace('unplayable','Unplayable',false)
local unknown=addRace('foreign race','Foreign race',true,{'custom_ability','foreign_power','custom_ability','resist magicka_50'})
local effectRecord={name='Native Resist Fire',hasMagnitude=true}
local nativeSpells={custom_ability={id='custom_ability',name='Custom ability',type='Ability',effects={
        {id='resistfire',effect=effectRecord,magnitudeMin=32,magnitudeMax=32,duration=99,range='Self'}}},
    foreign_power={id='foreign_power',name='Foreign power',type='Power',effects={
        {id='resistfire',effect=effectRecord,magnitudeMin=4,magnitudeMax=9,duration=12,range='Touch',area=6}}}}
local labels,currentLanguage={},'en'
local localize=function(key)return labels[key] or key end
local core={stats={Skill={records=skillRecords},Attribute={records={}}},l10n=function()return localize end,
    magic={spells={records=nativeSpells},effects={records={resistfire=effectRecord}},SPELL_TYPE={Ability='Ability'},
        RANGE={Self='Self',Touch='Touch',Target='Target'}}}
local types={Weapon={TYPE=weapons},NPC={races={records=races}}}
package.loaded['openmw.core']=core;package.loaded['openmw.types']=types
local interfaces={}
package.loaded['openmw.interfaces']=interfaces
local skillModel=require('scripts.Requiem.skill_model')
local racial=require('scripts.Requiem.racial_traits')
local balance=require('scripts.Requiem.balance_config')
local calls,previews=0,{}
local owner={previewRaceProfile=function(id,isMale)
    calls=calls+1;previews[#previews+1]={id=id,isMale=isMale}
    local out={attributes={strength=isMale==false and 35 or 40,luck=99},skills={},appliesStartingStats=true}
    for index,skillId in ipairs(skillModel.activeIds())do out.skills[skillId]=balance.chargen.skills.base+index end
    return out
end}
interfaces.RequiemLeveling=owner
local model=require('scripts.Requiem.race_presentation')
local snapshot=clone(races)
for _,language in ipairs({'ru','en'})do
    labels=strings(language);currentLanguage=language
    local listed=model.list()
    assert(#listed==11 and listed[1].id=='foreign race')
    for i=2,#listed do assert(listed[i-1].name<=listed[i].name)end
    for id,profile in pairs(racial.races())do
        local data=assert(model.get(id,false))
        assert(data.id==id and data.name==races[id].name and data.raceDescription==races[id].description)
        assert(data.isMale==false and previews[#previews].isMale==false and previews[#previews].id==id)
        assert(#data.skills==19)
        assert(#data.attributes==1 and data.attributes[1].id=='strength' and data.attributes[1].value==35)
        assert(data.attributes[1].name==labels.AttributeStrength)
        local seen={}
        for index,row in ipairs(data.skills)do
            assert(not seen[row.id] and skillModel.isActive(row.id) and not skillModel.isDisabledNative(row.id))
            assert(row.name==skillModel.displayName(row.id,localize))
            assert(row.value==balance.chargen.skills.base+index and row.racialBonus==index)
            assert(row.icon==nil);seen[row.id]=true
        end
        assert(not seen.handtohand and not seen.athletics and not seen.acrobatics and not seen.mercantile)
        assert(seen.onehanded and seen.twohanded and seen.evasion and seen.armor and seen.pickpocket and seen.armorer)
        local abilities={}
        for _,ability in ipairs(data.abilities)do
            abilities[ability.id]=ability
            assert(ability.icon==nil and ability.description~='')
        end
        for _,spell in ipairs(profile.spells)do
            local ability=assert(abilities[spell.id])
            assert(ability.name==labels[spell.nameKey] and ability.description==labels[spell.descriptionKey])
            assert(data.abilityText:find(ability.description,1,true))
        end
        assert(not abilities['resist magicka_50'],'Removed vanilla racial spells must not be presented as active traits')
        assert(abilities.custom_ability,'An extra foreign race spell survives existing runtime reconciliation')
        if id=='khajiit' then
            assert(abilities.req_race_khajiit_nighteye.description==labels.RacialKhajiitNightEyeDescription)
        end
    end
    local data=assert(model.get('FOREIGN RACE',true))
    assert(#data.abilities==2 and data.abilities[1].id=='custom_ability')
    local text=data.abilities[1].description
    assert(text:find('32',1,true) and not text:find('99',1,true),
        'A constant foreign ability keeps magnitude and does not invent a timed duration')
    local power=data.abilities[2].description
    for _,part in ipairs({'4–9','12','6',labels.ChargenEffectRangeTouch})do assert(power:find(part,1,true))end
    local formatted=assert(model.get('foreign race',true,{effectFormatter=function(effect,constant)
        return 'Public formatter '..effect.id..' '..tostring(constant)
    end}))
    assert(formatted.abilities[1].description=='Public formatter resistfire true')
    assert(formatted.abilities[2].description=='Public formatter resistfire false')
    local failed=assert(model.get('foreign race',true,{effectFormatter=function()error('optional formatter failure')end}))
    assert(failed.abilities[1].description==text)
    equal(races,snapshot)
end
local prior=interfaces.RequiemLeveling
interfaces.RequiemLeveling=nil
local unavailable=assert(model.get('breton',true))
assert(#unavailable.skills==19 and unavailable.skills[1].value==nil and unavailable.abilityText~='')
interfaces.RequiemLeveling={previewRaceProfile=function()error('owner unavailable')end}
assert(model.get('breton',true).skills[1].value==nil)
interfaces.RequiemLeveling=prior
local before=calls
assert(not model.get('unknown race') and not model.get(nil) and calls==before)
local previous=balance.racialTraits.enabled;balance.racialTraits.enabled=false
local native=assert(model.get('breton',true))
assert(#native.abilities==1 and native.abilities[1].id=='custom_ability')
balance.racialTraits.enabled=previous
equal(races,snapshot)
print('PASS read-only11race catalogue; actual19 Requiem skill names/values, full canonical RU/EN racial prose/NightEye, preserved foreign effects, optional formatter/failure and unavailable-owner handling')
