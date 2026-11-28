-- Actual maintained concealment owner/PLAYER hooks and controller dispatch.
-- Engine marker queues and persisted additive effects are modeled, not native-tested.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(type(a)=='number' and math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local scrollRules=require('scripts.Requiem.channel_scroll_rules')
local id='requiem_illusion_invisibility'
local eye='requiem_illusion_night_eye'
local def=assert(scrollRules.byRecord('sc_brevasavertedeyes'))
assert(def.originalRecordId==def.recordId)
assert(def.illusionKind=='invisibility' and def.illusionTarget=='self' and def.castType=='release')
near(def.durationSeconds,60)
local spell=assert(balance.illusion.spells[id])
local profile=assert(profiles.get(id))
assert(profile.managedSelfBuff and profile.releaseInterface=='RequiemMaintainedSelfBuff')
assert(not profiles.empoweredDefinition(profile))
local actor={id='player',recordId='player',isValid=function()return true end}
actor.object=actor
local source={kind='scroll',recordId=def.recordId,token='1'}
local skill={base=0,modified=9000}
local magicka,aggregate,active,pending,serial
local paused,dead,queued,failAdd,failCleanup,forbidMagicka
local sourceActive,spent,potionActive
local xp,adds,removes,modifies,magickaReads,skillReads,learnedReads,refreshes,noise,consumes
local inputState,handlers,uiMode,controlSwitches
local core={magic={RANGE={Self=0},SPELL_TYPE={Spell=0},spells={records={}}},
    isWorldPaused=function()return paused end}
local function marker(spellId,effectId,duration)
    return {id=spellId,type=core.magic.SPELL_TYPE.Spell,cost=0,
        effects={{id=effectId,range=core.magic.RANGE.Self,area=0,
            magnitudeMin=1,magnitudeMax=1,duration=duration}}}
end
core.magic.spells.records[id]=marker(id,id..'_selector',balance.illusion.markerDurationSeconds)
core.magic.spells.records[eye]=marker(eye,eye..'_selector',balance.illusion.markerDurationSeconds)
core.magic.spells.records[def.lifetimeSpellId]=marker(def.lifetimeSpellId,def.lifetimeEffectId,def.durationSeconds)
local expectedRecord=core.magic.spells.records[def.lifetimeSpellId]
local effects={modify=function(_,delta,effectId)
    assert(delta==math.floor(delta),'public effect modifier requires integer')
    if failCleanup and effectId=='chameleon' and delta<0 then error('cleanup unavailable')end
    modifies=modifies+1;aggregate[effectId]=(aggregate[effectId]or 0)+delta
end,getEffect=function(_,effectId)return {magnitude=aggregate[effectId]or 0}end}
local function add(t,data)
    assert(data.id==id or data.id==eye or data.id==def.lifetimeSpellId,'unknown marker '..tostring(data.id))
    assert(#data.effects==1 and data.effects[1]==0 and data.caster==actor and data.stackable==false)
    assert(data.ignoreReflect and data.ignoreResistances and data.ignoreSpellAbsorption)
    local record=assert(core.magic.spells.records[data.id])
    adds=adds+1;serial=serial+1
    local entry={id=data.id,activeSpellId=serial,caster=data.caster,
        effects={{durationLeft=record.effects[1].duration}}}
    if queued then pending[#pending+1]=entry else t[serial]=entry end
    if failAdd then error('native add failed after queue')end
end
local Actor={STANCE={Nothing=0,Weapon=1,Spell=2},getStance=function()return actor.stance end,
    activeSpells=function()return active end,activeEffects=function()return effects end,
    isDead=function()return dead end,
    spells=function()learnedReads=learnedReads+1;error('scroll queried learned spell')end,
    stats={dynamic={magicka=function()
        magickaReads=magickaReads+1
        assert(not forbidMagicka,'timed scroll queried Magicka')
        return magicka
    end}}}
local types={Actor=Actor,NPC={stats={skills={illusion=function()
    skillReads=skillReads+1;return skill
end}}},Player={objectIsInstance=function(a)return a==actor end,
    CONTROL_SWITCH={Controls='controls',Fighting='fighting'},
    getControlSwitch=function(_,key)return controlSwitches[key]~=false end}}
local I={RequiemActorPerks={isActive=function()return false end},
    RequiemLeveling={addSkillUseXp=function(school,amount,reason)
        assert(school=='illusion' and reason=='maintained-illusion');xp=xp+amount
    end},RequiemStealth={refresh=function()refreshes=refreshes+1 end},
    RequiemPotionPriority={isEffectActive=function(effectId)
        assert(effectId=='invisibility');return potionActive
    end,removeEffect=function(effectId)assert(effectId=='invisibility');potionActive=false;return true end},
    RequiemChannelScrolls={isActiveSource=function(s)return sourceActive and s==source end,
        consumeRelease=function(s,spellId)
            assert(s==source and spellId==id)
            if not sourceActive or spent then return false end
            spent=true;consumes=consumes+1;return true
        end},RequiemSpellNoise={emitCast=function(spellId,empowered)
            assert(spellId==id and empowered~=true);noise=noise+1
        end},UI={getMode=function()return uiMode end}}
package.loaded['openmw.self']=actor;package.loaded['openmw.core']=core
package.loaded['openmw.types']=types;package.loaded['openmw.interfaces']=I
package.loaded['openmw.input']={ACTION={Use='use',Activate='activate'},
    getBooleanActionValue=function(key)return inputState[key:lower()]==true end,
    registerTriggerHandler=function(key,callback)handlers[key]=callback end}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function(_,rate)return rate end}
local function fresh()
    source.token='1'
    magicka={current=0};aggregate={chameleon=0,nighteye=37,sanctuary=55,invisibility=0}
    active=setmetatable({[-1]={id='foreign-native-invisibility',activeSpellId=-1,caster={}}},
        {__index={add=add,remove=function(t,key)removes=removes+1;t[key]=nil end}})
    pending={};serial=0
    paused,dead,queued,failAdd,failCleanup=false,false,false,false,false
    forbidMagicka,sourceActive,spent,potionActive=true,true,false,false
    xp,adds,removes,modifies,magickaReads,skillReads,learnedReads,refreshes,noise,consumes=0,0,0,0,0,0,0,0,0,0
    inputState,handlers,uiMode,controlSwitches={},{},nil,{}
    actor.stance=Actor.STANCE.Nothing
    core.magic.spells.records[def.lifetimeSpellId]=expectedRecord
    local provider=dofile('scripts/Requiem/maintained_self_buff_actor.lua')
    I.RequiemMaintainedSelfBuff=provider.interface
    return provider
end
local function flush()for _,entry in ipairs(pending)do active[entry.activeSpellId]=entry end;pending={}end
local function count(spellId)local n=0;for _,entry in pairs(active)do if entry.id==spellId then n=n+1 end end;return n end
local function removeMarker(spellId)for key,entry in pairs(active)do if entry.id==spellId then active[key]=nil end end end
local function foreign()
    assert(active[-1] and active[-1].id=='foreign-native-invisibility')
    near(aggregate.nighteye,37);near(aggregate.sanctuary,55);near(aggregate.invisibility,0)
end
local function noCharge()
    assert(xp==0 and magickaReads==0 and skillReads==0 and learnedReads==0,
        'scroll used skill/Magicka/learning/XP')
    near(magicka.current,0)
end
local provider
for _,base in ipairs({0,25,100,175})do
    for _,fps in ipairs({30,60,144})do
        provider=fresh();skill.base=base
        assert(provider.interface.canRelease(id,source))
        assert(provider.interface.applied(id,false,source));provider.engineHandlers.onUpdate(0)
        near(aggregate.chameleon,spell.normalMagnitude)
        assert(provider.interface.isConcealed() and count(def.lifetimeSpellId)==1 and count(id)==0)
        for _=1,fps*59 do provider.engineHandlers.onUpdate(1/fps)end
        assert(provider.interface.isConcealed());near(provider.engineHandlers.onSave().states[id].remaining,1)
        provider.engineHandlers.onUpdate(1.001)
        assert(not provider.interface.isConcealed() and not provider.interface.isActive(id))
        assert(adds==1 and count(def.lifetimeSpellId)==0,'timed scroll renewed its lifetime marker')
        near(aggregate.chameleon,0);noCharge();foreign()
    end
end
report('PASS: actual timed owner fixed60s at30/60/144FPS and skills0/25/100/175, no Magicka/skill/learning/XP/renewal, exact private marker cleanup')

provider=fresh()
assert(not provider.interface.canRelease(id,{kind='scroll',recordId=def.recordId,token='forged'}))
assert(not provider.interface.applied(id,false,{kind='scroll',recordId='requiem_scroll_illusion_blind',token='1'}))
assert(not provider.interface.applied(id,true,source),'scroll allowed empowerment')
sourceActive=false;assert(not provider.interface.applied(id,false,source));sourceActive=true
local bad=marker(def.lifetimeSpellId,'invisibility',60)
core.magic.spells.records[def.lifetimeSpellId]=bad
assert(not provider.interface.canRelease(id,source),'native Invisibility payload accepted')
core.magic.spells.records[def.lifetimeSpellId]=expectedRecord
assert(adds==0 and modifies==0);noCharge()

provider=fresh();assert(provider.interface.applied(id,false,source));provider.engineHandlers.onUpdate(10)
near(provider.engineHandlers.onSave().states[id].remaining,50)
local beforeAdds,beforeMods=adds,modifies
local saved=provider.engineHandlers.onSave()
paused=true;provider.engineHandlers.onUpdate(100);paused=false
near(provider.engineHandlers.onSave().states[id].remaining,50)
provider.engineHandlers.onLoad(saved);provider.engineHandlers.onUpdate(0)
assert(adds==beforeAdds and modifies==beforeMods,'current load replayed marker or native delta')
near(provider.engineHandlers.onSave().states[id].remaining,50)
assert(provider.interface.isConcealed())
provider.engineHandlers.onUpdate(20);near(provider.engineHandlers.onSave().states[id].remaining,30)
provider.interface.stop(id,'test');near(aggregate.chameleon,0);noCharge();foreign()
report('PASS: source/receipt identity and inert payload preflight; paused/current save partial lifetime resumes without add, native delta, payment or XP replay')

for _,foreignMagnitude in ipairs({0,20,74,100})do
    provider=fresh();aggregate.chameleon=foreignMagnitude
    active[-2]={id=def.lifetimeSpellId,activeSpellId=-2,caster={}}
    assert(provider.interface.applied(id,false,source));provider.engineHandlers.onUpdate(0)
    near(aggregate.chameleon,math.max(spell.normalMagnitude,foreignMagnitude))
    assert(provider.interface.isConcealed())
    provider.interface.stop(id,'test');near(aggregate.chameleon,foreignMagnitude)
    assert(active[-2] and active[-2].caster~=actor,'foreign same-ID lifetime marker removed')
    assert(not provider.interface.isConcealed());noCharge();foreign()
end
provider=fresh();potionActive=true
provider.engineHandlers.onUpdate(0);near(aggregate.chameleon,spell.normalMagnitude)
assert(provider.interface.applied(id,false,source));provider.engineHandlers.onUpdate(0)
near(aggregate.chameleon,spell.normalMagnitude)
provider.interface.stop(id,'test')
assert(provider.interface.isConcealed() and potionActive,'ending scroll ended independent potion concealment')
near(aggregate.chameleon,spell.normalMagnitude)
provider.interface.interrupt('interaction')
assert(not provider.interface.isConcealed() and not potionActive);near(aggregate.chameleon,0);noCharge();foreign()
provider=fresh();potionActive=true
assert(provider.interface.applied(id,false,source));provider.engineHandlers.onUpdate(0)
potionActive=false;provider.engineHandlers.onUpdate(1)
assert(provider.interface.isConcealed());near(aggregate.chameleon,spell.normalMagnitude)
provider.interface.interrupt('attack');near(aggregate.chameleon,0);noCharge()
report('PASS: scroll/potion concealment union and foreign Chameleon/same-ID/native source preservation, reveal removes own concealment without leaking deltas')

provider=fresh();assert(provider.interface.applied(id,false,source));provider.engineHandlers.onUpdate(15)
source.token='2' -- A second paid bottle has a distinct receipt.
assert(provider.interface.applied(id,false,source),'second scroll should refresh rather than toggle off')
provider.engineHandlers.onUpdate(0);near(provider.engineHandlers.onSave().states[id].remaining,60)
assert(provider.interface.isConcealed() and count(def.lifetimeSpellId)==1 and adds==2);noCharge()
-- Ordinary casting retains its original own-toggle policy, even at zero Magicka.
forbidMagicka=false;assert(provider.interface.applied(id,false))
assert(not provider.interface.isConcealed() and count(def.lifetimeSpellId)==0);near(aggregate.chameleon,0)
provider=fresh();forbidMagicka=false;magicka.current=100
assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(1)
near(magicka.current,97);near(xp,.1);assert(count(id)==1)
forbidMagicka=true;magicka.current=0;xp=0;magickaReads,skillReads=0,0
assert(provider.interface.applied(id,false,source));provider.engineHandlers.onUpdate(0)
assert(count(id)==0 and count(def.lifetimeSpellId)==1 and provider.interface.isConcealed());noCharge()
provider.interface.stop(id,'test');near(aggregate.chameleon,0)
-- An unrelated paid buff can exhaust the last Magicka while timed concealment survives.
provider=fresh();forbidMagicka=false;magicka.current=.5
assert(provider.interface.applied(eye,false));assert(provider.interface.applied(id,false,source))
provider.engineHandlers.onUpdate(1)
assert(not provider.interface.isActive(eye) and provider.interface.isConcealed())
near(magicka.current,0);near(aggregate.nighteye,37)
local paidXp=xp;forbidMagicka=true;magickaReads,skillReads=0,0
provider.engineHandlers.onUpdate(5);assert(provider.interface.isConcealed())
assert(xp==paidXp and magickaReads==0 and skillReads==0)
provider.interface.stop(id,'test');near(aggregate.chameleon,0)
report('PASS: second scroll refreshes60s, ordinary own-toggle/payment regression, ordinary→scroll replacement, paid buff exhaustion leaves timed concealment free')

provider=fresh();queued=true
assert(provider.interface.applied(id,false,source));provider.engineHandlers.onUpdate(.1)
assert(not provider.interface.isConcealed());noCharge()
flush();queued=false;provider.engineHandlers.onUpdate(.1)
assert(provider.interface.isConcealed())
removeMarker(def.lifetimeSpellId);provider.engineHandlers.onUpdate(.1)
assert(not provider.interface.isConcealed() and not provider.interface.isActive(id))
near(aggregate.chameleon,0);noCharge()
provider=fresh();queued,failAdd=true,true
assert(not provider.interface.applied(id,false,source));near(aggregate.chameleon,0)
flush();failAdd=false;provider.engineHandlers.onUpdate(.1)
assert(count(def.lifetimeSpellId)==0 and not provider.interface.isConcealed());noCharge()
provider=fresh();assert(provider.interface.applied(id,false,source));provider.engineHandlers.onUpdate(0)
failCleanup=true;assert(not provider.interface.stop(id,'test') and not provider.interface.isConcealed())
local cleanupSave=provider.engineHandlers.onSave();provider.engineHandlers.onLoad(cleanupSave)
provider.engineHandlers.onUpdate(1);assert(not provider.interface.isConcealed());noCharge()
failCleanup=false;provider.engineHandlers.onUpdate(.1);near(aggregate.chameleon,0)
assert(count(def.lifetimeSpellId)==0 and not provider.interface.isActive(id));noCharge()
for _,reason in ipairs({'disabled','dead','inactive'})do
    provider=fresh();assert(provider.interface.applied(id,false,source));provider.engineHandlers.onUpdate(0)
    if reason=='disabled' then balance.illusion.enabled=false;provider.engineHandlers.onUpdate(1);balance.illusion.enabled=true
    elseif reason=='dead' then dead=true;provider.engineHandlers.onUpdate(1)
    else provider.engineHandlers.onInactive()end
    assert(not provider.interface.isConcealed() and not provider.interface.isActive(id))
    near(aggregate.chameleon,0);assert(count(def.lifetimeSpellId)==0);noCharge();foreign()
end
for _,gate in ipairs({'illusion','scroll','original'})do
    provider=fresh();aggregate.chameleon=20
    assert(provider.interface.applied(id,false,source));provider.engineHandlers.onUpdate(0)
    local ownership=provider.engineHandlers.onSave();local addCount,modifyCount=adds,modifies
    if gate=='illusion' then balance.illusion.enabled=false
    elseif gate=='scroll' then balance.channelScrolls.enabled=false
    else balance.channelScrolls.originalReplacements.enabled=false end
    provider.engineHandlers.onLoad(ownership)
    assert(adds==addCount and modifies==modifyCount,'disabled saved source was reinjected')
    provider.engineHandlers.onUpdate(.1)
    if gate=='illusion' then balance.illusion.enabled=true
    elseif gate=='scroll' then balance.channelScrolls.enabled=true
    else balance.channelScrolls.originalReplacements.enabled=true end
    assert(not provider.interface.isConcealed() and not provider.interface.isActive(id))
    near(aggregate.chameleon,20);assert(count(def.lifetimeSpellId)==0);noCharge();foreign()
end
report('PASS: original-ID queued exact confirmation, Dispel, failed queued add/orphan cleanup, cleanup debt current save, Illusion/scroll/original feature-off removal without XP/Magicka')

-- A different original-ID lifetime left by a queued failed application is
-- cleaned without a per-frame full catalog walk or touching foreign sources.
provider=fresh()
local orphan=assert(scrollRules.declaredByRecord('sc_golnaraseyemaze'))
active[-3]={id=orphan.lifetimeSpellId,activeSpellId=-3,caster=actor}
local declared=scrollRules.declaredDefinitions
scrollRules.declaredDefinitions=function()error('full scroll catalog scanned on an actor frame')end
for _=1,20 do provider.engineHandlers.onUpdate(.1)end
scrollRules.declaredDefinitions=declared
assert(count(orphan.lifetimeSpellId)==0);noCharge();foreign()
report('PASS: original lifetime orphan cleanup uses cached narrow identities per actor, with no per-frame full catalog scan')

for _,attempt in ipairs({'weapon','interaction','hostile-cast'})do
    provider=fresh();assert(provider.interface.applied(id,false,source));provider.engineHandlers.onUpdate(0)
    if attempt=='weapon' then actor.stance=Actor.STANCE.Weapon;inputState.use=true;provider.engineHandlers.onFrame()
    elseif attempt=='interaction' then assert(handlers.Activate)()
    else provider.interface.onCast('requiem_illusion_fear_target')end
    assert(not provider.interface.isConcealed() and not provider.interface.isActive(id))
    near(aggregate.chameleon,0);noCharge();foreign()
end
provider=fresh();assert(provider.interface.applied(id,false,source));provider.engineHandlers.onUpdate(0)
provider.interface.onCast('requiem_illusion_courage_touch')
assert(not provider.interface.isConcealed());noCharge()
report('PASS: actual PLAYER weapon/Activate handlers and successful hostile and friendly casts reveal timed scroll concealment')

local controllerSource=read('scripts/Requiem/casting_controller_player.lua')
local body=assert(controllerSource:match('(local function executeProfiledRelease%b().-)\nlocal function requestScrollRelease'))
local reserves,commits,refunds=0,0,0
local controllerEnv=setmetatable({profiles=profiles,I=I,self=actor,Actor=Actor,core=core,
    balance=balance,cfg=balance.magicCasting,number=function(value,fallback)return tonumber(value)or fallback end,
    ui={showMessage=function()end},L=function(key)return key end,requiemDebugEnabled=function()return false end,
    hasPerk=function()return false end,
    reserveDirectMagicCost=function()reserves=reserves+1;return true,'ordinary' end,
    commitReservedMagicCost=function(token)assert(token=='ordinary');commits=commits+1;return true end,
    refundReservedMagicCost=function(token)assert(token=='ordinary');refunds=refunds+1;return true end,
    commitDirectMagicCost=function()error('maintained cast used unreserved payment')end,
    playPreparedReleaseSound=function()end,setCastMode=function()end},{__index=_G})
local chunk=assert(loadstring(body..'\nreturn executeProfiledRelease'));setfenv(chunk,controllerEnv)
local execute=chunk()
for _,mode in ipairs({'quick','ready'})do
    provider=fresh()
    assert(execute(id,profile,mode,true,{magickaMultiplier=999},nil,source))
    assert(consumes==1 and adds==1 and noise==1 and reserves==0 and commits==0 and refunds==0)
    assert(not execute(id,profile,mode,false,nil,nil,source),'duplicate scroll receipt dispatched twice')
    assert(consumes==1 and adds==1);provider.engineHandlers.onUpdate(0);assert(provider.interface.isConcealed())
    noCharge();provider.interface.stop(id,'test')
end
provider=fresh();sourceActive=false
assert(not execute(id,profile,'quick',false,nil,nil,source));assert(consumes==0 and adds==0)
provider=fresh();core.magic.spells.records[def.lifetimeSpellId]=nil
assert(not execute(id,profile,'quick',false,nil,nil,source));assert(consumes==0 and adds==0)
core.magic.spells.records[def.lifetimeSpellId]=expectedRecord;noCharge()
provider=fresh();failAdd=true
assert(not execute(id,profile,'quick',false,nil,nil,source))
assert(consumes==1 and adds==1,'post-dispatch failure must keep the attempted copy spent')
failAdd=false;provider.engineHandlers.onUpdate(.1);near(aggregate.chameleon,0);noCharge()
provider=fresh();forbidMagicka=false;magicka.current=100
assert(execute(id,profile,'ready',false,nil,nil,nil));assert(reserves==1 and commits==1 and refunds==0)
provider.engineHandlers.onUpdate(1);near(magicka.current,97);near(xp,.1)
assert(execute(id,profile,'ready',false,nil,nil,nil));assert(reserves==2 and commits==2)
assert(not provider.interface.isConcealed() and consumes==0);near(aggregate.chameleon,0)
report('PASS: actual controller Normal/Quick dispatch consumes once before timed application, no spell payment/empowerment, preflight preserves versus post-dispatch spent failure, ordinary reserve/toggle regression')
