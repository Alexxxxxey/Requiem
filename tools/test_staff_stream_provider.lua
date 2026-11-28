-- Actual maintained provider + stream scheduler; engine and collision adapter
-- are mocked. This checks payment/source ownership, not OpenMW gameplay.
local report=print
local balance=require('scripts.Requiem.balance_config')
local spellId='requiem_firesparks'
local effectId=balance.magicCasting.spells[spellId].channel.effectId
local held,dead,moving,paused,silenced=true,false,true,false,true
local clock,credit=0,0
local magicka={current=0}
local magickaReads,costCalls,selectionReads=0,0,0
local fightingReads,fightingWrites,animationCalls,handVfxCalls=0,0,0,0
local noise,xp,controllerStops=0,0,0
local flightTime,fullResets,streamResets,soundStarts,soundStops=0,0,0,0,0
local emissions,stopEvents={},{}
local source={kind='staff',token='channel-1',recordId='generated-firesparks-staff'}
local activeToken=source.token
local selected,stance=nil,2
local magnitudes={}
local player={controls={},cell={},object={id='player'}}
local Actor={STANCE={Spell=1,Weapon=2},
    activeEffects=function()return {
        getEffect=function(_,id)
            return {magnitude=id=='silence' and (silenced and 1 or 0) or magnitudes[id] or 0}
        end,
        modify=function(_,delta,id)magnitudes[id]=(magnitudes[id] or 0)+delta end,
    }end,
    canMove=function()return moving end,isDead=function()return dead end,
    getStance=function()return stance end,
    getSelectedSpell=function()selectionReads=selectionReads+1;return selected and {id=selected}end,
    stats={dynamic={magicka=function()magickaReads=magickaReads+1;return magicka end}},
}
package.loaded['openmw.self']=player
package.loaded['openmw.types']={Actor=Actor,Player={CONTROL_SWITCH={Fighting=1},
    getControlSwitch=function()fightingReads=fightingReads+1;return true end,
    setControlSwitch=function()fightingWrites=fightingWrites+1 end}}
package.loaded['openmw.core']={isWorldPaused=function()return paused end,
    getSimulationTime=function()return clock end,l10n=function()return function(key)return key end end,
    sound={playSoundFile3d=function()soundStarts=soundStarts+1 end,
        stopSoundFile3d=function()soundStops=soundStops+1 end}}
package.loaded['openmw.camera']={}
package.loaded['openmw.nearby']={}
package.loaded['openmw.util']={}
package.loaded['openmw.ui']={showMessage=function()end}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return true end}
package.loaded['scripts.Requiem.casting_vfx']={update=function()end,release=function()end,start=function()handVfxCalls=handVfxCalls+1 end,
    stop=function()handVfxCalls=handVfxCalls+1 end,maintainHands=function()handVfxCalls=handVfxCalls+1 end}
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function(_,rate)
    costCalls=costCalls+1;return rate
end}
local staffAimCalls,spellAimCalls=0,0
package.loaded['scripts.Requiem.elemental_projectile_aim']={
    resolve=function()spellAimCalls=spellAimCalls+1;return {},{}end,
    resolveStaff=function()staffAimCalls=staffAimCalls+1;return {},{}end,
}
package.loaded['scripts.Requiem.elemental_stream_player']={
    update=function(dt)flightTime=flightTime+dt end,
    emit=function(id,origin,direction,count,token,empowered)
        assert(id==spellId and origin and direction and not empowered)
        emissions[#emissions+1]={count=count,token=token}
    end,
    resetStreams=function()streamResets=streamResets+1 end,
    reset=function()fullResets=fullResets+1 end,
}
local api
local I={RequiemStaffCasting={
    isActiveSource=function(candidate,id)
        return held and candidate.kind=='staff' and candidate.token==activeToken
            and candidate.recordId==source.recordId and id==spellId
    end,
    consumePaidTime=function(candidate)
        assert(candidate.token==activeToken)
        local value=credit;credit=0;return value
    end,
    onChannelStopped=function(candidate,reason)
        stopEvents[#stopEvents+1]={source=candidate,reason=reason}
        assert(not api.setExternalActive(false,'nested-stop',spellId,{castSource=candidate}),
            'provider state must be cleared before the owner callback')
    end,
},RequiemChannelAnimation={
    start=function()animationCalls=animationCalls+1;return true end,
    stop=function()animationCalls=animationCalls+1 end,
    isActive=function()animationCalls=animationCalls+1;return true end,
},RequiemCastingController={channelStopped=function()controllerStops=controllerStops+1 end},
    RequiemSpellNoise={emitCast=function()noise=noise+1 end},
    SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function()xp=xp+1 end}}
package.loaded['openmw.interfaces']=I
package.loaded['scripts.Requiem.stream_channel']=nil
local provider=dofile('scripts/Requiem/detect_channel_player.lua')
api=provider.interface
local function start(candidate,id)
    return api.setExternalActive(true,'staff-channel',id or spellId,{castSource=candidate or source,empowered=true})
end
local function stop(candidate)
    return api.setExternalActive(false,'release',spellId,{castSource=candidate or source})
end
local function update(dt)clock=clock+dt;provider.engineHandlers.onUpdate(dt)end
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function total()
    local count=0;for _,entry in ipairs(emissions)do count=count+entry.count end;return count
end
local function isolated()
    assert(magickaReads==0 and costCalls==0 and selectionReads==0)
    assert(fightingReads==0 and fightingWrites==0 and animationCalls==0 and handVfxCalls==0)
    assert(controllerStops==0 and xp==0)
    near(magicka.current,0)
end
assert(not start({kind='staff',token='forged',recordId=source.recordId}))
assert(not start(source,'requiem_icewind'))
assert(not start(source,'requiem_alt_levitation'))
assert(not start('malformed'))
assert(not api.isActive() and noise==0 and soundStarts==0)
assert(start() and api.getProvider()==spellId)
assert(soundStarts==1 and noise==1)
update(.016);assert(total()==0,'no acknowledged charge means no free segments')
credit=.1;update(.016);assert(total()==1)
near(flightTime,.032)
update(.016);assert(total()==1,'each acknowledged interval is consumed once')
near(flightTime,.048)
provider.eventHandlers.RequiemStreamHit({token=emissions[1].token})
provider.eventHandlers.RequiemStreamHit({token=emissions[1].token})
isolated()
local stale={kind='staff',token='older-channel',recordId=source.recordId}
assert(not stop(stale) and api.isActive())
held=false;assert(stop() and not api.isActive(),'release identity remains valid after button-up')
near(magnitudes[effectId],0)
assert(streamResets==1 and fullResets==0 and soundStops==1)
assert(#stopEvents==1 and stopEvents[1].source.token==source.token)
isolated()

-- Real flight time is never replaced with a delayed payment interval, and
-- ordinary frame cadence does not manufacture additional paid emissions.
held=true
for _,fps in ipairs({30,60,144})do
    assert(start());emissions={};flightTime=0
    local acknowledged=0
    for frame=1,fps do
        local due=math.floor((frame/fps+1e-9)/.1)
        if due>acknowledged then credit=(due-acknowledged)*.1;acknowledged=due end
        update(1/fps)
    end
    assert(total()==10);near(flightTime,1)
    assert(stop());isolated()
end
for _,failure in ipairs({'source','dead','movement','payment','load','inactive'})do
    assert(start());emissions={};credit=0
    if failure=='source' then held=false;update(.1)
    elseif failure=='dead' then dead=true;update(.1)
    elseif failure=='movement' then moving=false;update(.1)
    elseif failure=='payment' then credit=0/0;update(.1)
    elseif failure=='load' then
        local saved=provider.engineHandlers.onSave()
        assert(saved.stream==nil,'staff never owns a saved Fighting switch')
        provider.engineHandlers.onLoad(saved)
    else provider.engineHandlers.onInactive() end
    assert(not api.isActive() and total()==0)
    near(magnitudes[effectId],0)
    held,dead,moving,credit=true,false,true,0
end
isolated()

-- A late release cannot stop an ordinary spell that replaced the staff.
assert(staffAimCalls>0 and spellAimCalls==0,'staff emissions must use their dedicated origin')
local completedStaffAimCalls=staffAimCalls
silenced=false;selected=spellId;stance=Actor.STANCE.Spell;magicka.current=100
assert(api.setExternalActive(true,'channel-prepared',spellId))
assert(not stop() and api.isActive())
update(.1)
assert(spellAimCalls==1 and staffAimCalls==completedStaffAimCalls,
    'ordinary spells must retain their own aim after a staff cast')
near(magicka.current,99)
assert(fightingWrites>0 and animationCalls>0 and handVfxCalls>0)
api.setExternalActive(false,'release')
assert(not api.isActive() and controllerStops==1)
report('PASS: actual staff stream provider authenticates source/spell, uses acknowledged paid time only, advances flight by real dt at30/60/144FPS, preserves staff pose/Fighting, ignores Silence like item casting, grants no Magicka/XP, routes stop to owner, cleans interruption/load and rejects stale stop against ordinary spells')

-- Both new profiles reuse this exact paid provider. Only the spell spends
-- Magicka and awards one Mysticism successful-use event after real transfer.
local streamOwner=package.loaded['scripts.Requiem.elemental_stream_player']
streamOwner.emitHitscan=streamOwner.emit
streamOwner.stopHitscan=function()end
package.loaded['scripts.Requiem.elemental_projectile_aim'].resolveHitscan=function()
    spellAimCalls=spellAimCalls+1;return {},{}
end
local xpSchool
I.SkillProgression.skillUsed=function(school)xp=xp+1;xpSchool=school end
spellId=balance.mysticismAbsorbMagicka.spellId
selected=spellId;magicka.current=100;emissions={}
assert(api.setExternalActive(true,'channel-prepared',spellId))
update(.1);near(magicka.current,99)
local castToken=emissions[#emissions].token
local beforeXp=xp
provider.eventHandlers.RequiemStreamHit({token=castToken})
assert(xp==beforeXp,'a collision alone must not award transfer XP')
provider.eventHandlers.RequiemStreamHit({token=castToken,spellId=spellId,transferred=true})
provider.eventHandlers.RequiemStreamHit({token=castToken,spellId=spellId,transferred=true})
assert(xp==beforeXp+1 and xpSchool=='mysticism')
api.setExternalActive(false,'release')
spellId=balance.mysticismAbsorbMagicka.staffSpellId
source.recordId=balance.staffTest.magnus.recordId
I.RequiemSpellNoise.emitCast=function(id)
    assert(id==balance.mysticismAbsorbMagicka.spellId,'artifact noise must resolve the public Mysticism record')
    noise=noise+1
end
stance=Actor.STANCE.Weapon;selected=nil;silenced=true;magicka.current=0
emissions={};credit=0
local readsBefore,costBefore,xpBefore=magickaReads,costCalls,xp
assert(start());update(.1);assert(total()==0)
credit=.1;update(.1);assert(total()==1)
provider.eventHandlers.RequiemStreamHit({token=emissions[1].token,spellId=spellId,transferred=true})
assert(magickaReads==readsBefore and costCalls==costBefore and xp==xpBefore)
assert(stop());assert(not api.isActive())
report('PASS: Mysticism upkeep, transfer-only once-per-channel school XP, Magnus paid-time-only source without Magicka or XP, held release cleanup')

-- Approved ordinary/expert staff streams retain the same owner and exact source.
I.RequiemSpellNoise.emitCast=function()noise=noise+1 end
for _,key in ipairs({'wooden_war','felen','marion','hellfire'}) do
    local staff=require('scripts.Requiem.staff_profiles').byKey(key)
    spellId=staff.spellId;source.recordId=staff.recordId;emissions={};credit=0
    assert(start());credit=.1;update(.1);assert(total()>0,key)
    assert(stop())
end
-- Paid levitation consumes a bounded time budget, never one charge per frame.
package.loaded['openmw.types'].NPC={stats={skills={alteration=function()return {base=100}end}}}
local wizard=require('scripts.Requiem.staff_profiles').byKey('wizard')
spellId=wizard.spellId;source.recordId=wizard.recordId
for _,fps in ipairs({30,60,144}) do
    credit=wizard.tickSeconds;assert(start() and magnitudes.levitate==1)
    local consumed=1
    local oldConsume=I.RequiemStaffCasting.consumePaidTime
    I.RequiemStaffCasting.consumePaidTime=function(candidate)
        consumed=consumed+1;return wizard.tickSeconds
    end
    for _=1,fps do update(1/fps);assert(api.isActive())end
    assert(consumed*wizard.tickSeconds>=1 and consumed*wizard.tickSeconds<=1+2*wizard.tickSeconds,
        'levitation overcharged at '..fps..' FPS: '..consumed)
    I.RequiemStaffCasting.consumePaidTime=oldConsume
    credit=0;update(3*wizard.tickSeconds);assert(not api.isActive() and magnitudes.levitate==0)
end
assert(magickaReads==readsBefore and costCalls==costBefore and xp==xpBefore)
report('PASS: Icewind/Ice Shock/Lightning Ray/Fire Shock staff providers; levitation paid time at30/60/144FPS and unpaid cleanup')

-- Couple the actual staff payment controller to the maintained provider.
-- Idealized instantaneous credits above cannot expose PLAYER -> GLOBAL ->
-- PLAYER latency or a long frame exhausting a short prepaid interval.
local file=assert(io.open('scripts/Requiem/staff_test_player.lua','r'))
local staffSrc=file:read('*a');file:close()
local cancelChunk=assert(staffSrc:match('(local function channelProvider.-)\nlocal function keyTime'))
local sourceChunk=assert(staffSrc:match('(local function sourceStillEquipped.-)\nlocal function allowed'))
local paidChunk=assert(staffSrc:match('(local function channelCurrent.-)\nlocal function beginRelease'))
local updateChunk=assert(staffSrc:match('(local function update%b().-)\nlocal function reset'))
local item={recordId=wizard.recordId}
player.cell={id='cell'};player.ATTACK_TYPE={NoAttack=0}
local queue,frameIndex,finalized,latency={},0,0,2
local inputOwner,lastStop
local senv=setmetatable({I=I,cfg=balance.staffTest,self=player,
    core=package.loaded['openmw.core'],
    animation={setSpeed=function()end,getCurrentTime=function()return .5 end,cancel=function()end},
    heldInput=function()return held end,allowed=function()return true end,equipped=function()return item end,
    promoteReady=function()end,registered=true,paymentSerial=0,
    ui={showMessage=function()end},L=function(key)return key end,
    paymentEvent=function(name,receipt)
        if name=='RequiemStaffTestPay' then queue[#queue+1]={due=frameIndex+latency,receipt=receipt}
        elseif name=='RequiemStaffTestFinalize' then finalized=finalized+1 end
    end},{__index=_G})
local fn=assert(loadstring(sourceChunk..'\n'..cancelChunk..'\n'..paidChunk..'\n'..updateChunk..
    '\nreturn {request=requestPayment,paid=paid,update=update,cancel=cancel,current=channelCurrent,consume=consumePaidTime}'))
setfenv(fn,senv);inputOwner=fn()
I.RequiemDetectChannel=api
I.RequiemStaffCasting={isActiveSource=inputOwner.current,consumePaidTime=inputOwner.consume,
    onChannelStopped=function(_,reason)lastStop=reason;inputOwner.cancel(reason)end}
local function advance(dt,inputFirst)
    frameIndex=frameIndex+1;clock=clock+dt
    local waiting=queue;queue={}
    for _,pending in ipairs(waiting) do
        if pending.due<=frameIndex then
            local r=pending.receipt
            inputOwner.paid({token=r.token,item=item,recordId=item.recordId,ok=true})
        else queue[#queue+1]=pending end
    end
    if inputFirst then inputOwner.update(dt) end
    provider.engineHandlers.onUpdate(dt)
    if not inputFirst then inputOwner.update(dt) end
end
for _,inputFirst in ipairs({false,true}) do
    for _,fps in ipairs({15,30,60,144}) do
        held=true;queue={};finalized=0;lastStop=nil;latency=2
        -- Preserve a separate Levitate source through stop/cleanup.
        magnitudes.levitate=4
        senv.state={phase='ready',weapon=item,profile=wizard,cell=player.cell,release=.5}
        inputOwner.request(clock)
        local elapsed=0
        for frame=1,20*fps do
            -- Short stalls with a two-frame event round trip. The old .1s
            -- configuration fails even though every charge payment succeeds.
            local dt=frame%(3*fps)==0 and .18 or 1/fps
            advance(dt,inputFirst)
            if frame>=latency then
                elapsed=elapsed+dt
                assert(api.isActive() and senv.state and magnitudes.levitate==5,
                    'held levitation stopped: '..tostring(lastStop)..' at '..fps..'FPS frame '..frame)
            end
        end
        local paidTime=finalized*wizard.tickSeconds
        assert(paidTime+1e-6>=elapsed and paidTime<=elapsed+2*wizard.tickSeconds+1e-6,
            'maintained payment rate drift: '..paidTime..' for '..elapsed..' seconds')
        near(finalized*wizard.chargeCost,paidTime*wizard.chargePerSecond)
        held=false;inputOwner.cancel('release')
        assert(not api.isActive() and not senv.state and magnitudes.levitate==4)
        -- Replies still in flight after button-up must not restore Levitate.
        for _=1,latency do advance(1/fps,inputFirst) end
        assert(not api.isActive() and magnitudes.levitate==4)
    end
end
-- A lost payment cannot maintain free levitation indefinitely.
held=true;queue={};latency=1;lastStop=nil
senv.state={phase='ready',weapon=item,profile=wizard,cell=player.cell,release=.5}
inputOwner.request(clock);advance(.01,false);assert(api.isActive())
queue={};latency=1000
for _=1,150 do advance(.01,false) end
assert(not api.isActive() and lastStop=='staff-unpaid' and magnitudes.levitate==4)
assert(magickaReads==readsBefore and costCalls==costBefore and xp==xpBefore)
report('PASS: Wizard real payment/provider coupling: 20s holds at15/30/60/144FPS, delayed replies, .18s stalls, both update orders, bounded charge rate, button-up/stale-reply/failed-payment cleanup; no Magicka/XP')
