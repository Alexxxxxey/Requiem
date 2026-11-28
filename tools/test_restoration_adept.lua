package.loaded['openmw.types']={Actor={activeEffects=function()return {getEffect=function()return nil end}end}}
package.loaded['openmw.interfaces']={}
-- Adept healing records and the real shared self-buff release/family branch.
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local heal=balance.restorationHealing.healSelf2
local aura1=balance.restorationHealing.healingAura1
local aura2=balance.restorationHealing.healingAura2
local poison=balance.restorationPoisonProtection.protection1
local poisonCure=balance.restorationPoisonCure
for _,def in ipairs({heal,aura2}) do
    local entry=assert(catalog.get(def.spellId))
    local profile=assert(profiles.get(def.spellId))
    assert(entry.school=='restoration' and entry.rank=='adept')
    assert(profile.type=='release' and profile.releaseExecutor=='self-buff-direct')
    assert(profile.releaseInterface=='RequiemRestorationHealing')
    assert(profile.quickCast.enabled and profile.prepareTime==.45)
    assert(profiles.empoweredDefinition(profile))
end
assert(balance.restorationHealing.healSelf2.restoreHealth==40 and heal.baseCost==40)
assert(aura1.family==aura2.family and aura1.familyStrength==1 and aura2.familyStrength==2)
assert(aura2.healthPerSecond==2 and aura2.durationSeconds==1200 and aura2.baseCost==100)

local source=assert(io.open('scripts/Requiem/content.lua')):read('*a')
local definition=assert(source:match(
    '(local function registerCuratedRestorationSpell%b().-)\nlocal function registerCuratedAlterationSpell'))
local content={magicEffects={records={restorehealth={}}},
    spells={records={},TYPE={Spell=1}},RANGE={Self=0,Touch=1}}
local chunk=assert(loadstring(definition..'\nreturn registerCuratedRestorationSpell'))
setfenv(chunk,setmetatable({content=content,balance=balance,
    LPreferred=function(key)return key end},{__index=_G}))
local register=chunk()
for _,def in ipairs({heal,aura1,aura2}) do assert(register(catalog.get(def.spellId))) end
local healRecord=assert(content.spells.records[heal.spellId])
assert(healRecord.cost==40 and #healRecord.effects==1 and
    healRecord.effects[1].duration==0)
assert(content.magicEffects.records[healRecord.effects[1].id].hasMagnitude==false)
for _,def in ipairs({aura1,aura2}) do
    local record=assert(content.spells.records[def.spellId])
    assert(record.cost==def.baseCost and #record.effects==1 and
        record.effects[1].duration==1200 and
        record.effects[1].id==def.markerEffectId)
    assert(content.magicEffects.records[def.markerEffectId].hasMagnitude==false)
end

source=assert(io.open('scripts/Requiem/casting_controller_player.lua')):read('*a')
local releaseSource=assert(source:match(
    "(local function executeProfiledRelease.-)\n    if executor == 'bound%-weapon%-direct' then"))
local entries,charges,refunds,xp,noise,applied={},0,0,0,0,{}
local nextId=0
local active=setmetatable(entries,{__index={
    remove=function(_,activeId)
        for index,entry in ipairs(entries) do
            if entry.activeSpellId==activeId then table.remove(entries,index);return end
        end
        error('missing active source')
    end,
    add=function(_,options)
        assert(options.stackable==false and options.ignoreSpellAbsorption and
            options.ignoreReflect and options.ignoreResistances)
        nextId=nextId+1
        entries[#entries+1]={id=options.id,activeSpellId=nextId}
    end,
}})
local messages={}
local eligible=true
local I={RequiemRestorationHealing={
    canRelease=function()return eligible,'RestorationHealingLivingOnly' end,
    applied=function(id)applied[#applied+1]=id;return true end},
    RequiemSpellNoise={emitCast=function()noise=noise+1 end},
    SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},
        skillUsed=function(school)assert(school=='restoration');xp=xp+1 end}}
local env=setmetatable({profiles={releaseExecutor=function()return 'self-buff-direct'end},
    number=function(x,d)return tonumber(x) or d end,
    Actor={activeSpells=function()return active end},self={},I=I,
    mageArmorDurationPreview=function()return nil end,
    commitDirectMagicCost=function()charges=charges+1;return true end,
    commitReservedMagicCost=function()return true end,
    refundReservedMagicCost=function()refunds=refunds+1 end,
    playPreparedReleaseSound=function()end,setCastMode=function()end,
    cfg=balance.magicCasting,L=function(k)return k end,
    ui={showMessage=function(k)messages[#messages+1]=k end},
    requiemDebugEnabled=function()return false end,
},{__index=_G})
chunk=assert(loadstring(releaseSource..'\nreturn false\nend\nreturn executeProfiledRelease'))
setfenv(chunk,env)
local release=chunk()
local function count(id)
    local n=0
    for _,entry in ipairs(entries) do if entry.id==id then n=n+1 end end
    return n
end
local healProfile=assert(profiles.get(heal.spellId))
local aura1Profile=assert(profiles.get(aura1.spellId))
local aura2Profile=assert(profiles.get(aura2.spellId))
eligible=false
assert(not release(heal.spellId,healProfile,'quick',false,nil,'reserved'))
assert(refunds==1 and charges==0 and xp==0 and #entries==0)
eligible=true
assert(release(heal.spellId,healProfile,'quick',false,nil))
assert(release(heal.spellId,healProfile,'ready',false,nil))
assert(applied[1]==heal.spellId and applied[2]==heal.spellId)
assert(xp==2 and noise==2 and charges==2)
assert(release(aura1.spellId,aura1Profile,'quick',false,nil))
assert(count(aura1.spellId)==1)
assert(release(aura2.spellId,aura2Profile,'ready',false,nil))
assert(count(aura1.spellId)==0 and count(aura2.spellId)==1)
local chargeBefore,releasesBefore=charges,#applied
assert(not release(aura1.spellId,aura1Profile,'ready',false,nil,'reserved'))
assert(refunds==2 and charges==chargeBefore and #applied==releasesBefore)
assert(messages[#messages]=='RestorationHealingAuraStrongerActive')
assert(count(aura2.spellId)==1)
assert(release(aura2.spellId,aura2Profile,'quick',false,nil))
assert(count(aura2.spellId)==1 and #applied==releasesBefore+1)
assert(release(poison.spellId,assert(profiles.get(poison.spellId)),'ready',false,nil))
assert(count(aura2.spellId)==1 and count(poison.spellId)==1)
assert(xp==6 and noise==6) -- one per accepted release; no tick-driven awards
for index=#entries,1,-1 do table.remove(entries,index) end
entries[1]={id=aura1.touchSpellId,activeSpellId=900}
assert(release(aura2.spellId,aura2Profile,'ready',false,nil))
assert(count(aura1.touchSpellId)==0 and count(aura2.spellId)==1)
for index=#entries,1,-1 do table.remove(entries,index) end
entries[1]={id=aura2.touchSpellId,activeSpellId=901}
local before=charges
assert(not release(aura1.spellId,aura1Profile,'ready',false,nil,'reserved'))
assert(charges==before and count(aura2.touchSpellId)==1 and refunds==3)
for index=#entries,1,-1 do table.remove(entries,index) end
local poisonCureProfile=assert(profiles.get(poisonCure.selfId))
eligible=false
assert(not release(poisonCure.selfId,poisonCureProfile,'quick',false,nil,'reserved'))
assert(refunds==4 and #entries==0)
eligible=true
local priorCharges,priorXp,priorNoise=charges,xp,noise
assert(release(poisonCure.selfId,poisonCureProfile,'quick',false,nil))
assert(count(poisonCure.selfId)==1 and applied[#applied]==poisonCure.selfId)
assert(charges==priorCharges+1 and xp==priorXp+1 and noise==priorNoise+1)
print('PASS Adept healing records, Quick/Prepared route, Aura rank priority, refresh and Poison coexistence')
