-- Shared channel owner: acquire one living Touch target, pay and stop on loss.
local balance=require('scripts.Requiem.balance_config')
local id=balance.restorationHealing.healingTouch1.spellId
local vector={}
vector.__index={length=function(v)return math.abs(v.x)end,normalize=function(v)return v end}
vector.__add=function(a,b)return setmetatable({x=a.x+b.x},vector)end
vector.__sub=function(a,b)return setmetatable({x=a.x-b.x},vector)end
vector.__mul=function(a,n)return setmetatable({x=a.x*n},vector)end
local function point(x)return setmetatable({x=x},vector)end
local cell={}
local player={kind='player',category='living',position=point(0),cell=cell,magic={current=50},selected=id}
player.object=player
local target={kind='npc',position=point(100),cell=cell,category='living',events={},valid=true}
function target:sendEvent(name,data)self.events[#self.events+1]={name=name,data=data}end
function target:isValid()return self.valid end
local aimed=target
package.loaded['openmw.self']=player
package.loaded['openmw.camera']={getPosition=function()return point(0)end,
    viewportToWorldVector=function()return point(1)end}
package.loaded['openmw.util']={vector2=function()return {}end}
package.loaded['openmw.nearby']={castRay=function()return {hitObject=aimed}end}
package.loaded['openmw.core']={isWorldPaused=function()return false end,
    l10n=function()return function(key)return key end end}
local messages={}
package.loaded['openmw.ui']={showMessage=function(message)messages[#messages+1]=message end}
local values={}
local activeEffects={getEffect=function(_,effectId)
    return {magnitude=values[effectId] or 0}
end,modify=function(_,delta,effectId)
    values[effectId]=(values[effectId] or 0)+delta
end}
local Actor={STANCE={Spell=1},objectIsInstance=function(a)
    return a.kind=='player' or a.kind=='npc'
end,activeEffects=function()return activeEffects end,
    canMove=function()return true end,getStance=function()return 1 end,
    isDead=function(a)return a.dead==true end,
    getSelectedSpell=function(a)return a.selected and {id=a.selected} end,
    stats={dynamic={magicka=function(a)return a.magic end}}}
package.loaded['openmw.types']={Actor=Actor,NPC={stats={skills={}}}}
local xp,noise,stopped=0,0,0
local empoweredOwned=false
package.loaded['openmw.interfaces']={
    RequiemChannelAnimation={start=function()return true end,stop=function()end,
        isActive=function()return true end},
    RequiemSpellNoise={emitCast=function()noise=noise+1 end},
    RequiemCastingController={channelStopped=function()stopped=stopped+1 end},
    RequiemMovement={refresh=function()end},
    RequiemPerks={isActive=function(perkId)
        return empoweredOwned and perkId=='requiem.restoration.empowered_casting'
    end},
    SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},
        skillUsed=function(school)assert(school=='restoration');xp=xp+1 end},
}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
package.loaded['scripts.Requiem.casting_vfx']={release=function()end,start=function()end,
    maintainHands=function()end,stop=function()end}
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function(spellId,base)
    assert(spellId==id);return base*.5
end}
package.loaded['scripts.Requiem.stream_channel']={stop=function()end,
    reset=function()end,save=function()end,update=function()end}
package.loaded['scripts.Requiem.restoration_healing']={
    canReceiveHealing=function(a)return a.category=='living' and a.valid~=false end,
    restore=function()error('Touch must heal victim-local, never player-side')end,
}
local script=dofile('scripts/Requiem/detect_channel_player.lua')
local api=script.interface
target.position=point(balance.magicCasting.touchRange) -- inclusive acquisition/retention edge
assert(api.canStart(id,true))
assert(api.setExternalActive(true,'channel-prepared',id,{}))
assert(api.getProvider()==id and noise==1)
script.engineHandlers.onUpdate(1)
assert(player.magic.current==49 and #target.events==1)
assert(target.events[1].name=='RequiemRestorationTouchTick' and
    target.events[1].data.amount==5 and target.events[1].data.caster==player)
local token=target.events[1].data.token
script.eventHandlers.RequiemRestorationTouchApplied({token=token,target=target})
script.eventHandlers.RequiemRestorationTouchApplied({token=token,target=target})
assert(xp==1)
target.position=point(balance.magicCasting.touchRange+1)
script.engineHandlers.onUpdate(.1)
assert(not api.isActive() and stopped==1 and
    target.events[#target.events].name=='RequiemRestorationTouchStop' and
    player.magic.current==49)
target.position=point(100);target.category='undead'
assert(not api.canStart(id,true))
target.category='living';target.valid=false
assert(not api.canStart(id,true))
target.valid=true;aimed=player
assert(not api.canStart(id,true)) -- never heal caster as fallback
aimed=target
assert(api.canStart(id,true))
assert(api.setExternalActive(true,'channel-prepared',id,{}))
player.magic.current=0
script.engineHandlers.onUpdate(.1)
assert(not api.isActive() and stopped==2 and player.magic.current==0)
assert(noise==2 and xp==1)
empoweredOwned=true
player.magic.current=50
assert(api.canStart(id,true))
assert(api.setExternalActive(true,'channel-prepared',id,{empowered=true}))
local preview=api.getPreview(id)
assert(preview.empoweredHealingDps==10 and preview.empoweredHealingUpkeep==1.5)
script.engineHandlers.onUpdate(1)
assert(player.magic.current==48.5 and noise==3)
assert(target.events[#target.events].name=='RequiemRestorationTouchTick'
    and target.events[#target.events].data.amount==10)
assert(api.setExternalActive(false,'release',id))
print('PASS Healing Touch channel acquisition, distance/category/self gate, shared upkeep, one XP, release and Magicka stop')
