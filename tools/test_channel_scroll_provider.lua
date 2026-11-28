-- Actual maintained provider with mocked OpenMW APIs; no in-game claim.
local report=print
local balance=require('scripts.Requiem.balance_config')
local id='requiem_alt_levitation'
local scrollId='requiem_scroll_levitation'
local def=balance.magicCasting.spells[id].channel
local function near(actual,expected)
    assert(math.abs(actual-expected)<1e-7,tostring(actual)..' ~= '..tostring(expected))
end
local magicka={current=0}
local magnitude={levitate=5,waterwalking=3,waterbreathing=7}
local skill={base=0}
local selected=nil
local moving,dead,paused,combat=true,false,false,false
local stance=1
local animation=false
local statReads,costCalls,selectionReads,noise,stops,xp=0,0,0,0,0,0
local skillReads=0
local cell={hasWater=false}
local effects={getEffect=function(_,key)return {magnitude=magnitude[key] or 0}end,
    modify=function(_,delta,key)magnitude[key]=(magnitude[key] or 0)+delta end}
local Actor={STANCE={Spell=1,Nothing=0,Weapon=2},activeEffects=function()return effects end,
    canMove=function()return moving end,isDead=function()return dead end,getStance=function()return stance end,
    getSelectedSpell=function()selectionReads=selectionReads+1;return selected and {id=selected} end,
    stats={dynamic={magicka=function()statReads=statReads+1;return magicka end}}}
package.loaded['openmw.types']={Actor=Actor,NPC={stats={skills={alteration=function()
    skillReads=skillReads+1;return skill
end}}}}
package.loaded['openmw.self']={cell=cell,position={z=0}}
package.loaded['openmw.camera']={}
package.loaded['openmw.nearby']={}
package.loaded['openmw.util']={}
package.loaded['openmw.ui']={showMessage=function()end}
package.loaded['openmw.core']={isWorldPaused=function()return paused end,l10n=function()return function(k)return k end end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return true end,print=function()end}
package.loaded['scripts.Requiem.casting_vfx']={release=function()end,start=function()end,stop=function()end,maintainHands=function()end}
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function(_,rate)costCalls=costCalls+1;return rate end}
package.loaded['scripts.Requiem.stream_channel']={reset=function()end,start=function()return true end,
    update=function()end,stop=function()end,save=function()end,hit=function()end}
local validToken=1
local source={kind='scroll',token=validToken,recordId=scrollId}
local I={RequiemThreat={isInCombat=function()return combat end,isEngineCombat=function()return false end},
    RequiemChannelScrolls={isActiveSource=function(candidate)
        return candidate.kind=='scroll' and candidate.token==validToken and candidate.recordId==scrollId
    end},
    RequiemChannelAnimation={start=function()animation=true;return true end,
        stop=function()animation=false end,isActive=function()return animation end},
    RequiemCastingController={channelStopped=function()stops=stops+1 end},
    RequiemSpellNoise={emitCast=function()noise=noise+1 end},RequiemMovement={refresh=function()end},
    SkillProgression={skillUsed=function()xp=xp+1 end}}
package.loaded['openmw.interfaces']=I
local provider=dofile('scripts/Requiem/detect_channel_player.lua')
local api=provider.interface
local function scrollStart(candidate,providerId)
    return api.setExternalActive(true,'channel-prepared',providerId or id,{castSource=candidate or source})
end
local function stopped()
    assert(not api.isActive() and not animation)
    near(magnitude.levitate,5)
    near(magnitude.waterwalking,3)
    near(magnitude.waterbreathing,7)
end
local function zeroCost()
    assert(statReads==0 and costCalls==0 and selectionReads==0,
        'a scroll must not query Magicka, spell cost or the learned/selected spell')
    assert(skillReads==0,'scroll power must not read the caster\'s Alteration')
    near(magicka.current,0)
end

assert(not scrollStart({kind='scroll',token=0,recordId=scrollId}))
assert(not scrollStart({kind='scroll',token=1,recordId='other'}))
assert(not scrollStart({kind='spell',token=1,recordId=scrollId}))
assert(not scrollStart({kind='scroll',token=1,recordId=scrollId},'requiem_alt_water_breathing'))
assert(not scrollStart('malformed'))
local scrollApi=I.RequiemChannelScrolls
I.RequiemChannelScrolls=nil;assert(not scrollStart());I.RequiemChannelScrolls=scrollApi
scrollApi.isActiveSource=function()error('unavailable')end
assert(not scrollStart())
scrollApi.isActiveSource=function(candidate)
    return candidate.kind=='scroll' and candidate.token==validToken and candidate.recordId==scrollId
end
stopped();zeroCost()
assert(scrollStart())
assert(api.isActive() and animation)
near(magnitude.levitate,6)
for _,casterSkill in ipairs({0,25,100,175})do
    skill.base=casterSkill
    near(api.getMovementProfile().multiplier,.6)
    provider.engineHandlers.onUpdate(.1)
    near(api.getMovementProfile().multiplier,.6)
end
-- Native scroll selection may disappear after consumption, and no spell is learned.
selected=nil
for _,fps in ipairs({30,60,144})do
    for _=1,fps do provider.engineHandlers.onUpdate(1/fps)end
end
combat=true;provider.engineHandlers.onUpdate(30);combat=false
assert(api.isActive() and noise==1 and xp==0);zeroCost()
-- Our saved contribution is removed, never restored as an active channel.
local saved=provider.engineHandlers.onSave()
assert(saved.nativeEffectId=='levitate' and saved.applied==1 and saved.castSource==nil)
provider.engineHandlers.onLoad(saved);stopped()
provider.engineHandlers.onUpdate(1);stopped();zeroCost()
assert(scrollStart());provider.engineHandlers.onInactive();stopped();zeroCost()
for _,casterSkill in ipairs({0,25,100,175})do
    skill.base=casterSkill
    assert(scrollStart());near(api.getMovementProfile().multiplier,.6)
    api.setExternalActive(false,'release');stopped();zeroCost()
end
assert(scrollStart());validToken=2;provider.engineHandlers.onUpdate(.1);stopped();zeroCost()
source={kind='scroll',token=validToken,recordId=scrollId}
assert(scrollStart());source.token=3;provider.engineHandlers.onUpdate(.1)
assert(api.isActive(),'external mutation must not alter the provider-owned source')
api.setExternalActive(false,'release');stopped();source.token=validToken
for _,interrupt in ipairs({'death','movement','animation','disabled','environment'})do
    assert(scrollStart())
    if interrupt=='death' then dead=true
    elseif interrupt=='movement' then moving=false
    elseif interrupt=='animation' then animation=false
    elseif interrupt=='disabled' then balance.magicCasting.enabled=false
    else def.maxWaterDepth=1;cell.hasWater=true;cell.waterLevel=2 end
    provider.engineHandlers.onUpdate(.1);stopped()
    dead=false;moving=true;balance.magicCasting.enabled=true;def.maxWaterDepth=nil;cell.hasWater=false
end
assert(scrollStart());paused=true;validToken=99
provider.engineHandlers.onUpdate(100);assert(api.isActive());paused=false
provider.engineHandlers.onUpdate(.1);stopped();zeroCost()
validToken=source.token
report('PASS: authenticated Levitation scroll uses fixed skill25 speed at Alteration0/25/100/175 and changes while held without actor-skill reads; zero Magicka/cost calls, no learned spell, FPS/combat, release/interruption/load cleanup, unrelated Levitate and no XP')

-- Ordinary spells keep their original payment and selection contract.
selected=id
assert(not api.setExternalActive(true,'channel-prepared',id));stopped()
assert(statReads==1 and costCalls==0)
magicka.current=100
assert(api.setExternalActive(true,'channel-prepared',id))
for _,values in ipairs({{0,.6},{25,.6},{50,.6+.4/3},{100,1},{175,1}})do
    skill.base=values[1]
    near(api.getMovementProfile().multiplier,values[2])
    near(api.getPreview(id).speed,values[2])
end
assert(skillReads>0,'ordinary Levitation must still read current caster skill')
provider.engineHandlers.onUpdate(1);near(magicka.current,98)
assert(costCalls>0 and selectionReads>0)
-- Spell -> scroll -> spell replaces one owned effect and one presentation owner.
local costsBefore,readsBefore=costCalls,statReads
magicka.current=0;selected=nil
assert(scrollStart());near(magnitude.levitate,6)
provider.engineHandlers.onUpdate(1)
assert(costCalls==costsBefore and statReads==readsBefore);near(magicka.current,0)
magicka.current=100;selected=id
assert(api.setExternalActive(true,'channel-prepared',id));near(magnitude.levitate,6)
provider.engineHandlers.onUpdate(1);near(magicka.current,98)
selected='other';provider.engineHandlers.onUpdate(.1);stopped()
assert(xp==0 and stops>=14)
-- Replacing an active provider invokes the controller's stop callback. If it
-- cancels the incoming paid source, do not start effects/animation/noise.
selected=id;magicka.current=100
assert(api.setExternalActive(true,'channel-prepared',id))
local noiseBefore=noise
I.RequiemCastingController.channelStopped=function()
    stops=stops+1;validToken=validToken+1
end
assert(not scrollStart());stopped()
assert(noise==noiseBefore,'a source canceled during provider replacement must not start')
report('PASS: ordinary Levitation still dynamically scales with current Alteration, pays and tracks selection; spell/scroll replacement never stacks owned flight; no consumable XP')
report('PASS: source reauthentication after provider-switch prevents canceled activation, effect and start noise')

-- The same provider accepts only an authenticated receipt mapped to its exact
-- approved spell. The source owns the exhausted-last-copy stance exception;
-- native Spell stance remains mandatory for ordinary water spells.
I.RequiemCastingController.channelStopped=function()stops=stops+1 end
local rules=require('scripts.Requiem.channel_scroll_rules')
local definitions={}
for _,scroll in ipairs(rules.definitions())do
    if scroll.castType=='channel' and not scroll.detectionKind then definitions[#definitions+1]=scroll end
end
assert(#definitions==3)
local currentRecord, sourceHeld
I.RequiemChannelScrolls.isActiveSource=function(candidate)
    return sourceHeld and candidate.kind=='scroll' and candidate.token==validToken
        and candidate.recordId==currentRecord and stance~=Actor.STANCE.Weapon
end
local baseline={levitate=5,waterwalking=3,waterbreathing=7}
for _,scroll in ipairs(definitions)do
    currentRecord=scroll.recordId;validToken=validToken+1;sourceHeld=true
    source={kind='scroll',token=validToken,recordId=currentRecord}
    local profile=balance.magicCasting.spells[scroll.spellId]
    local effect=profile.channel.effectId
    if scroll.spellId~=id then
        assert(profile.requireSpellStance==true and profile.quickCast.enabled==false)
    end
    for _,other in ipairs(definitions)do
        if other~=scroll then
            assert(not scrollStart(source,other.spellId),'cross-mapped paid source must never authorize another spell')
        end
    end
    assert(not scrollStart(source,'requiem_rest_heal_self_1'),'approved scroll cannot give free unrelated healing')
    magicka.current=0;selected=nil;stance=Actor.STANCE.Nothing
    local beforeReads,beforeCosts,beforeSelection=statReads,costCalls,selectionReads
    local beforeSkills=skillReads
    for _,casterSkill in ipairs({0,25,100,175})do
        skill.base=casterSkill
        assert(scrollStart(source,scroll.spellId))
        near(magnitude[effect],baseline[effect]+1)
        if scroll.spellId==id then near(api.getMovementProfile().multiplier,.6)
        else assert(api.getMovementProfile()==nil) end
        provider.engineHandlers.onUpdate(.1)
        api.setExternalActive(false,'release');stopped()
    end
    assert(skillReads==beforeSkills,'all three held scrolls must ignore current caster skill')
    local noiseStart=noise
    assert(scrollStart(source,scroll.spellId),'authenticated last copy must survive native Nothing stance')
    near(magnitude[effect],baseline[effect]+1)
    for _,fps in ipairs({30,60,144})do
        for _=1,fps do provider.engineHandlers.onUpdate(1/fps)end
    end
    combat=true;provider.engineHandlers.onUpdate(30);combat=false
    assert(api.isActive() and noise==noiseStart+1 and xp==0)
    assert(statReads==beforeReads and costCalls==beforeCosts and selectionReads==beforeSelection)
    assert(skillReads==beforeSkills)
    near(magicka.current,0)
    local snapshot=provider.engineHandlers.onSave()
    assert(snapshot.nativeEffectId==effect and snapshot.applied==1 and snapshot.castSource==nil)
    provider.engineHandlers.onLoad(snapshot);stopped()
    assert(scrollStart(source,scroll.spellId));provider.engineHandlers.onInactive();stopped()
    assert(scrollStart(source,scroll.spellId));sourceHeld=false
    provider.engineHandlers.onUpdate(.1);stopped();sourceHeld=true
    assert(scrollStart(source,scroll.spellId));stance=Actor.STANCE.Weapon
    provider.engineHandlers.onUpdate(.1);stopped();stance=Actor.STANCE.Nothing
end
report('PASS: all three held scrolls retain identical power at Alteration0/25/100/175 with no actor-skill reads; exact approved mappings, zero Magicka at FPS/combat, authenticated last-copy Nothing, real weapon/release interruption, current save/inactive cleanup and unrelated native contributions')

local walking=balance.channelScrolls.waterWalking
local breathing=balance.channelScrolls.waterBreathing
local walkingProfile=balance.magicCasting.spells[walking.spellId]
local depthLimit=walkingProfile.channel.maxWaterDepth
assert(depthLimit==256)
currentRecord=walking.recordId;sourceHeld=true;validToken=validToken+1
source={kind='scroll',token=validToken,recordId=currentRecord}
cell.hasWater=true;cell.waterLevel=depthLimit+1
local beforeReads,beforeCosts,beforeNoise=statReads,costCalls,noise
assert(not scrollStart(source,walking.spellId));stopped()
assert(noise==beforeNoise and statReads==beforeReads and costCalls==beforeCosts,
    'deep-water failure must precede effect, Magicka and start presentation')
for _,depth in ipairs({0,120,200,depthLimit})do
    cell.waterLevel=depth
    assert(scrollStart(source,walking.spellId));near(magnitude.waterwalking,4)
    provider.engineHandlers.onUpdate(1);assert(api.isActive())
    cell.waterLevel=depthLimit+1;provider.engineHandlers.onUpdate(.1);stopped()
end
cell.waterLevel=100000
currentRecord=breathing.recordId;validToken=validToken+1
source={kind='scroll',token=validToken,recordId=currentRecord}
assert(scrollStart(source,breathing.spellId),'Water Breathing remains available underwater')
near(magnitude.waterbreathing,8);provider.engineHandlers.onUpdate(100);assert(api.isActive())
api.setExternalActive(false,'release');stopped()
assert(statReads==beforeReads and costCalls==beforeCosts);near(magicka.current,0)
cell.hasWater=false;stance=Actor.STANCE.Nothing;selected=walking.spellId;magicka.current=100
assert(not api.setExternalActive(true,'channel-prepared',walking.spellId));stopped()
stance=Actor.STANCE.Spell
assert(api.setExternalActive(true,'channel-prepared',walking.spellId))
provider.engineHandlers.onUpdate(1);near(magicka.current,99)
stance=Actor.STANCE.Nothing;provider.engineHandlers.onUpdate(.1);stopped()
report('PASS: inherited shallow/deep Water Walking boundary and active deep exit, unrestricted underwater Water Breathing, no free native payload on rejection, ordinary water spell stance/upkeep preserved')
