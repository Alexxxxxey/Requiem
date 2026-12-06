-- Exercise the actual observer update and pulse contract with controlled engine
-- perception inputs. AI response hooks are isolated; confidence/state code is real.
local rawPrint=print
local messages,pulses,profileRequests={},{},0
package.loaded['scripts.Requiem.debug_log']={enabled=function() return true end,
    print=function(message) messages[#messages+1]=message end}
local rawWeightReads=0
package.loaded['scripts.Requiem.armor_weight']={getEquippedRawWeight=function()
    rawWeightReads=rawWeightReads+1
    return 25
end}
local cfg=require('scripts.Requiem.balance_config').stealthPrototype
local fixture={distance=500,front=true,los=true,light=.30,fight=30,move=0,dead=false,sameSpace=true}
local self={id='observer',recordId='bolyn elval',enabled=true,type='NPC',position={x=0,y=0,z=0},
    rotation={getYaw=function() return 0 end}}
local cell={id='ald-ruhn, arobar guard quarters',isExterior=false}
self.cell=cell;self.object=self
function self:isValid() return true end
local player={id='p',recordId='player',cell=cell,type='Player',enabled=true,position={x=123,y=-456,z=7}}
player.object=player
function player:isValid() return true end
function player:sendEvent(event,data) assert(event=='Requiem_ThreatPulse');pulses[#pulses+1]=data end
local hello={base=30,modifier=0}
function cell:isInSameSpace(a) return fixture.sameSpace and a.cell==self end
local types={Actor={isDead=function() return fixture.dead end,isInActorsProcessingRange=function() return true end,
    stats={ai={hello=function() return hello end,fight=function() return {base=fixture.fight,modified=fixture.fight} end}}},
    NPC={objectIsInstance=function(a) return a.type=='NPC' end,record=function() return {name='Bolyn Elval'} end},
    Creature={objectIsInstance=function() return false end},
    Player={objectIsInstance=function(a) return a==player end}}
player.type=types.Player
package.loaded['openmw.core']={sendGlobalEvent=function(event)
    if event=='RequiemPlayerStealthProfileRequest' then profileRequests=profileRequests+1 end
end,getSimulationTime=function() return 0 end,
getGMST=function(id) assert(id=='iGreetDistanceMultiplier');return 10 end}
package.loaded['openmw.self']=self
package.loaded['openmw.types']=types
local nearby={players={player}}
setmetatable(nearby,{__index=function(_,key)
    if key=='actors' then error('observer looked up the player by scanning the actor list') end
end})
package.loaded['openmw.nearby']=nearby
package.loaded['openmw.util']={}
package.loaded['openmw.interfaces']={RequiemPropertyWatch={getAttentionSnapshot=function()
    if fixture.attentionFault then error('injected unavailable attention getter') end
    return {version=1,mode=fixture.attentionMode,player=fixture.attentionMismatch and self or player}
end}}
local observer=dofile('scripts/Requiem/stealth_observer.lua')
local function upvalue(fn,wanted)
    for i=1,100 do
        local name,value=debug.getupvalue(fn,i)
        if not name then break end
        if name==wanted then return value end
    end
    error('missing upvalue '..wanted)
end
local update=upvalue(observer.engineHandlers.onUpdate,'updateObserver')
local deps=upvalue(update,'UPDATE')
local equipmentNoise=deps.playerNoiseProfile(player)
assert(rawWeightReads==1 and equipmentNoise.armorWeight==25 and equipmentNoise.baseMultiplier>1)
for poll=1,28 do
    local withoutSnapshot=deps.playerNoiseProfile(player)
    assert(withoutSnapshot.baseMultiplier==equipmentNoise.baseMultiplier)
end
assert(rawWeightReads==29)
observer.eventHandlers.RequiemPlayerStealthProfileSnapshot({version=1,wornArmorWeight=25})
for poll=1,28 do
    local withSnapshot=deps.playerNoiseProfile(player)
    assert(withSnapshot.armorWeight==25 and withSnapshot.baseMultiplier==equipmentNoise.baseMultiplier)
end
assert(rawWeightReads==29,'28 observer samples used the player snapshot without visiting equipment')
observer.eventHandlers.RequiemPlayerStealthProfileSnapshot({version=1,wornArmorWeight=0})
assert(deps.playerNoiseProfile(player).armorWeight==0 and rawWeightReads==29)
observer.engineHandlers.onInactive()
assert(deps.playerNoiseProfile(player).armorWeight==25 and rawWeightReads==30,'stale inactive snapshot')
observer.eventHandlers.RequiemPlayerStealthProfileSnapshot({version=1})
assert(deps.playerNoiseProfile(player).armorWeight==25 and rawWeightReads==31,'snapshot without a weight')
assert(deps.findPlayer()==player)
nearby.players={}
assert(deps.findPlayer()==nil)
nearby.players={player}
deps.sameSpace=function() return fixture.sameSpace end
deps.distanceTo=function() return fixture.distance end
deps.playerFovFactor=function() return fixture.front,fixture.front and 1.7 or 0 end
deps.hasLineOfSight=function() return fixture.los end
deps.playerLightingVisibilityFactor=function() return fixture.light end
deps.movementNoiseProfile=function() return {visualMove=fixture.move,mode=fixture.noisy and 'walk' or 'still',modeMultiplier=fixture.noisy and 1 or 0,speed=0} end
deps.playerNoiseProfile=function() return {baseMultiplier=fixture.muffled and 0 or 1} end
deps.soundOcclusionFactor=function() return fixture.blocked and cfg.noiseBlockedMultiplier or 1,fixture.blocked==true end
deps.combatTargetsPlayer=function() return false end
deps.fightValue=function() return fixture.fight end
local combatRequests=0
deps.startRequiemCombat=function() combatRequests=combatRequests+1;return true end
deps.resolveResponseProfile=function() return fixture.response or 'attack_on_confirm' end
deps.suspiciousInvestigationIsActive=function() return false end
deps.updateWarning=function() return 'warning',0,false end
for _,name in ipairs({'syncThreatStance','maybeBroadcastGroupAlert','syncDebugFixtureLock',
    'snapshotPlayerPosition','applyPendingGroupAlert','logState'}) do deps[name]=function() end end
local function profile(sneak,invisible)
    observer.eventHandlers.RequiemPlayerStealthProfileSnapshot({version=1,sneaking=sneak==true,
        invisibilityActive=invisible==true,sneakMastery=fixture.mastery~=false,visualDetectionMultiplier=sneak and .2 or 1})
end
local function sample(sneak,invisible)
    observer.engineHandlers.onLoad()
    profile(sneak,invisible)
    pulses={};combatRequests=0
    observer.engineHandlers.onUpdate(cfg.pollSeconds)
    observer.engineHandlers.onUpdate(cfg.pollSeconds) -- existing .35s pulse cadence
    assert(#pulses==1)
    return pulses[1]
end
local pulse=sample(false,false)
assert(pulse.awarenessDetected and pulse.awarenessScore>=cfg.warningThreshold and pulse.awarenessVisualContact)
assert(pulse.state=='UNAWARE' and pulse.score==0 and combatRequests==0,
    'recognizing an exposed player must not make a civilian hostile')
assert(observer.interface.getAwarenessSnapshot().visualContact==false,
    'the existing victim-local neutral contact contract remains unchanged')
local exposedPulse=pulse
for _,move in ipairs({0,.5,1}) do
    fixture.move=move;pulse=sample(false,false);assert(pulse.awarenessDetected)
end
fixture.move=0
fixture.distance=cfg.exposedAutoConfirmDistance
assert(sample(false,false).awarenessDetected,'inclusive exposed distance boundary')
fixture.distance=cfg.exposedAutoConfirmDistance+1
assert(not sample(false,false).awarenessDetected,'beyond exposed range retains accumulation')
fixture.distance=500
pulse=sample(true,false)
assert(pulse.awarenessScore>0 and pulse.awarenessScore<cfg.warningThreshold,
    'ordinary Sneak retains skill/light/time-dependent acquisition')
fixture.distance=cfg.proximityAutoConfirmDistance
assert(sample(true,false).awarenessDetected,'civilians also recognize clean point-blank Sneak')
fixture.distance=cfg.proximityAutoConfirmDistance+1
assert(not sample(true,false).awarenessDetected,'beyond point-blank Sneak keeps accumulation')
fixture.distance=500
for _,gate in ipairs({'front','los','light','invisible'}) do
    if gate=='light' then fixture.light=0 elseif gate~='invisible' then fixture[gate]=false end
    pulse=sample(false,gate=='invisible')
    assert(not pulse.awarenessVisualContact and not pulse.awarenessDetected and pulse.awarenessScore==0,gate)
    fixture.front=true;fixture.los=true;fixture.light=.30
end
-- Raw Sneak without mastery is exposed even while crouching. The same gates
-- and distance boundary hold for civilian awareness and hostile detection.
fixture.mastery=false;fixture.distance=500
assert(sample(true,false).awarenessDetected,'untrained Sneak must not evade clean sight at table distance')
fixture.distance=cfg.exposedAutoConfirmDistance
assert(sample(true,false).awarenessDetected)
fixture.distance=cfg.exposedAutoConfirmDistance+1
assert(not sample(true,false).awarenessDetected)
fixture.distance=500
for _,gate in ipairs({'front','los','light','invisible'}) do
    if gate=='light' then fixture.light=0 elseif gate~='invisible' then fixture[gate]=false end
    local p=sample(true,gate=='invisible')
    assert(not p.awarenessDetected and not p.awarenessVisualContact,'untrained '..gate)
    fixture.front=true;fixture.los=true;fixture.light=.30
end
cfg.untrainedVisualAutoConfirmEnabled=false
assert(not sample(true,false).awarenessDetected)
cfg.untrainedVisualAutoConfirmEnabled=true
fixture.fight=80
assert(sample(true,false).state=='COMBAT','same untrained policy applies to hostile actors')
fixture.fight=30;fixture.mastery=true
observer.engineHandlers.onLoad()
observer.eventHandlers.RequiemPlayerStealthProfileSnapshot({version=1,sneaking=true,visualDetectionMultiplier=1.05})
pulses={};observer.engineHandlers.onUpdate(cfg.pollSeconds);observer.engineHandlers.onUpdate(cfg.pollSeconds)
assert(not pulses[1].awarenessDetected,'incomplete mastery profile cannot be treated as untrained')
-- Civilian hearing uses the existing attenuation/noise/Muffle authority,
-- emits a sampled cue, and never promotes sound to visual or hostile evidence.
fixture.front=false;fixture.los=false;fixture.noisy=true;fixture.blocked=true
local heardPulse=sample(false,false)
assert(heardPulse.noiseRate>=cfg.noiseMinimumEffectiveRate and heardPulse.heardX==123
    and heardPulse.heardY==-456 and heardPulse.heardZ==7)
assert(heardPulse.state=='UNAWARE' and heardPulse.score==0 and heardPulse.awarenessScore==0
    and not heardPulse.awarenessVisualContact and not heardPulse.awarenessDetected and combatRequests==0)
player.position.x=999;assert(heardPulse.heardX==123,'audible source must be copied into the pulse');player.position.x=123
for _,gate in ipairs({'quiet','Muffle','range'}) do
    fixture.noisy=gate~='quiet';fixture.muffled=gate=='Muffle'
    fixture.distance=gate=='range' and cfg.maxNoiseDistance or 500
    pulse=sample(false,false)
    assert(pulse.noiseRate==0 and not pulse.heardX,gate..' suppresses audible coordinates')
end
fixture.noisy=true;fixture.muffled=false;fixture.distance=500
observer.engineHandlers.onLoad();pulses={}
observer.engineHandlers.onUpdate(cfg.pollSeconds);observer.engineHandlers.onUpdate(cfg.pollSeconds)
assert(pulses[1].noiseRate==0 and not pulses[1].heardX,'neutral hearing awaits current stance/noise profile')
fixture.front=true;fixture.los=true;fixture.noisy=false;fixture.blocked=false
-- The real observer carries the read-only watch reaction in its existing
-- pulse, including quiet/invisible search, without changing perception/state.
fixture.front=false;fixture.attentionMode='searching'
pulse=sample(false,true)
assert(pulse.propertyAttention=='searching' and pulse.noiseRate==0
    and pulse.awarenessScore==0 and not pulse.awarenessVisualContact and pulse.state=='UNAWARE')
fixture.attentionMode='heard';pulse=sample(false,true)
assert(pulse.propertyAttention=='heard' and combatRequests==0)
fixture.attentionMismatch=true;assert(not sample(false,true).propertyAttention)
fixture.attentionMismatch=false;fixture.attentionFault=true;assert(not sample(false,true).propertyAttention)
fixture.attentionFault=false;fixture.attentionMode=nil;fixture.front=true
local exposedDistance=cfg.exposedAutoConfirmDistance
cfg.exposedAutoConfirmDistance=0
assert(not sample(false,false).awarenessDetected,'developer switch disables exposed auto-confirmation')
cfg.exposedAutoConfirmDistance=exposedDistance
-- Existing hostile response policy still decides attack versus stand-off.
fixture.fight=80
pulse=sample(false,false)
assert(pulse.awarenessDetected and pulse.state=='COMBAT' and combatRequests>0)
fixture.response='territorial'
pulse=sample(false,false)
assert(pulse.state=='WARNING' and combatRequests==0,'territorial response must retain its warning')
fixture.response=nil;fixture.fight=30
pulse=sample(false,false)
observer.engineHandlers.onInactive()
assert(observer.interface.getAwarenessSnapshot().awarenessScore==0,'inactive clears neutral confidence')
local priorRequests=profileRequests
observer.engineHandlers.onUpdate(cfg.pollSeconds)
assert(profileRequests==priorRequests+1,'reactivation requests a profile even when the player has not moved')
assert(observer.interface.getAwarenessSnapshot().awarenessScore<cfg.warningThreshold,
    'reactivation must not infer an exposed player from an expired stance/invisibility snapshot')
profile(false,false)
observer.engineHandlers.onUpdate(cfg.pollSeconds)
assert(observer.interface.getAwarenessSnapshot().awarenessScore>=cfg.warningThreshold)
observer.engineHandlers.onLoad()
assert(observer.interface.getAwarenessSnapshot().awarenessScore==0,'load requires fresh recognition')
observer.engineHandlers.onUpdate(cfg.pollSeconds)
assert(observer.interface.getAwarenessSnapshot().awarenessScore<cfg.warningThreshold,
    'load waits for a fresh profile before immediate recognition')
fixture.dead=true;observer.engineHandlers.onUpdate(cfg.pollSeconds)
assert(observer.interface.getAwarenessSnapshot().awarenessScore==0);fixture.dead=false
-- The real observer calls the Hello adapter before its perception poll/profile,
-- persists only its modifier, and releases it through the existing lifecycle.
local originalPosition=player.position
player.position={x=0,y=-100,z=0}
observer.engineHandlers.onUpdate(.001)
assert(hello.modifier==-30 and hello.base==30, 'rear Hello gate must not wait for perception')
local greetingSave=observer.engineHandlers.onSave()
assert(greetingSave.greeting==-30)
observer=dofile('scripts/Requiem/stealth_observer.lua')
observer.engineHandlers.onLoad(greetingSave)
observer.engineHandlers.onUpdate(.001)
assert(hello.modifier==-30, 'actual observer load must not stack the offset')
player.position.y=100;observer.engineHandlers.onUpdate(.001);assert(hello.modifier==0)
player.position.y=-100;observer.engineHandlers.onUpdate(.001);assert(hello.modifier==-30)
observer.engineHandlers.onInactive();assert(hello.modifier==0)
observer.engineHandlers.onUpdate(.001);assert(hello.modifier==-30)
cfg.enabled=false;observer.engineHandlers.onUpdate(.001);assert(hello.modifier==0)
cfg.enabled=true;player.position=originalPosition
-- The unchanged PLAYER relay must carry the actual neutral pulse to the exact
-- resident, without consuming it before the existing eye HUD receives it.
local delivered
nearby.actors={self,player}
function self:sendEvent(event,data) assert(event=='RequiemPropertyWatchPerception');delivered=data end
package.loaded['openmw.self']=player
local relay=dofile('scripts/Requiem/property_watch_player.lua')
assert(relay.eventHandlers.Requiem_ThreatPulse(exposedPulse)==nil)
assert(delivered and delivered.visualContact and delivered.awarenessScore>=cfg.warningThreshold)
assert(delivered.sourceId=='observer' and delivered.player==player)
relay.eventHandlers.Requiem_ThreatPulse(heardPulse)
assert(delivered.noiseRate==heardPulse.noiseRate and delivered.heardX==123 and delivered.heardY==-456
    and not delivered.visualContact,'exact resident relay carries sound without visual promotion')
print=rawPrint
print('visual confirmation: actual rear Hello frame/save/load/inactive/config lifecycle, neutral hearing and visual/hostile perception, territorial response and shared relay pass')
