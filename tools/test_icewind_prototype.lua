local cfg = require('scripts.Requiem.balance_config').destructionStreams
local testMode=cfg.ownedDelivery.enabled
local resolver = require('scripts.Requiem.elemental_hit_resolver')
local delivery = require('scripts.Requiem.elemental_hit_delivery')
local function near(a, b) assert(math.abs(a - b) < 1e-6, tostring(a) .. ' ~= ' .. tostring(b)) end
local function rolls(...)
    local values = {...}; local i = 0
    return function() i = i + 1; assert(values[i], 'unexpected defense roll'); return values[i] end
end
local reflected = resolver.resolve(2, 2, 0, 0, 100, 100, rolls(0.5), true)
assert(reflected.outcome == 'reflect')
local absorbed = resolver.resolve(2, 2, 0, 0, 0, 80, rolls(0.5), true)
assert(absorbed.outcome == 'absorb')
local resisted = resolver.resolve(2, 2, 75, 25, 0, 0, rolls(), true)
near(resisted.health, 1); near(resisted.resource, 1)
near(resolver.resolve(2, 2, 90, 0, 0, 0, rolls(), true).resource, 0.2)
near(resolver.resolve(2, 2, 0, 50, 0, 0, rolls(), true).health, 3)
print('PASS Icewind resolver: reflect before absorption; one defense outcome; shared Frost multiplier')

local mt = {}
local function vec(x, y, z) return setmetatable({x=x,y=y,z=z}, mt) end
mt.__add = function(a,b) return vec(a.x+b.x,a.y+b.y,a.z+b.z) end
mt.__sub = function(a,b) return vec(a.x-b.x,a.y-b.y,a.z-b.z) end
mt.__mul = function(a,n) return vec(a.x*n,a.y*n,a.z*n) end
mt.__index = {
    length = function(a) return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z) end,
    normalize = function(a) local n=a:length();return vec(a.x/n,a.y/n,a.z/n) end,
    cross = function(a,b)return vec(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x)end,
}

local player={id='player',recordId='player',kind='player',position=vec(0,0,0),effects={},spells={},health={base=100,current=100},fatigue={current=100},magicka={base=100,modifier=0,current=100},
    isValid=function()return true end}
local xp=0
local targetHudEvents=0
local currentActor
local firePerks=false
local nativeHits={}
local deferNativeHit=false
local queuedNativeHits={}
local combat={ATTACK_SOURCE_TYPES={Magic='Magic'}}
local function applyNativeHit(victim,attack)
    local oldHealth=victim.health.current
    victim.health.current=math.max(0,victim.health.current-attack.damage.health)
    victim.fatigue.current=math.max(0,victim.fatigue.current-attack.damage.fatigue)
    victim.magicka.current=math.max(0,victim.magicka.current-attack.damage.magicka)
    local damaged=attack.damage.health>0 or attack.damage.fatigue>0
    if damaged and attack.attacker then victim.hitRecovery=true end
    if oldHealth>0 and victim.health.current==0 then
        victim.dead=true
        victim.killCredit=attack.attacker
    end
end
combat.onHit=function(attack)
    assert(delivery.isResolvedElemental(attack, combat))
    delivery.markCommitted(attack)
    assert(attack.hitPos==nil)
    nativeHits[#nativeHits+1]={victim=currentActor,attacker=attack.attacker,damage=attack.damage}
    if deferNativeHit then
        queuedNativeHits[#queuedNativeHits+1]={victim=currentActor,attack=attack}
    else
        applyNativeHit(currentActor,attack)
    end
end
package.loaded['openmw.interfaces']={Combat=combat}
local wardBlocks=false
local wardChecks=0
local visualEvents={}
local absorbVfx={}
local burnVfxAdds,burnVfxRemoves=0,0
local frostControlStarts,frostControlStops,shockControlStarts=0,0,0
local impactSounds=0
local stoppedHealthSounds=0
local function wardCheck(data)
    wardChecks=wardChecks+1
    if not wardBlocks then
        data.wardChecked=true
        data.target:sendEvent('RequiemElementalStreamHit',data)
    end
end
player.object=player
player.sendEvent=function(_,name,data)
    if name=='RequiemStreamHit' then xp=xp+1 end
    if name=='RequiemTargetResourcesShow' then
        assert(data.target and (data.target.kind=='npc' or data.target.kind=='creature'))
        targetHudEvents=targetHudEvents+1
    end
    if name=='RequiemElementalStreamHit' then
        currentActor=player;player.api.eventHandlers[name](data)
    end
end
local function npc(id, y, effects)
    return {id=id,recordId=id,kind='npc',y=y,
        sendEvent=function(actor,name,data) currentActor=actor;actor.api.eventHandlers[name](data) end,effects=effects or {},health={base=100,current=100},fatigue={current=100},magicka={base=100,modifier=0,current=100},
        isValid=function()return true end}
end
local first=npc('first',100,{resistfrost=50})
local second=npc('second',200,{})
local wall={id='wall',y=300,isValid=function()return true end}
local actors={first,second,wall}
package.loaded['openmw.core']={isWorldPaused=function()return false end,
    magic={effects={records={firedamage={continuousVfx=true,
        hitStatic='fire_burn_static',particle='fire.tga'},
        frostdamage={hitStatic='frost_freeze_static',particle='frost.tga'}}}},
    sound={playSound3d=function()
        impactSounds=impactSounds+1
    end,isSoundPlaying=function()return true end,stopSound3d=function(sound,victim)
        assert(sound=='Health Damage' and victim==currentActor)
        stoppedHealthSounds=stoppedHealthSounds+1
    end},
    sendGlobalEvent=function(name,data)
        if name=='RequiemElementalStreamWardCheck' then wardCheck(data)
        else
            assert(name=='RequiemElementalStreamVisualMove' or name=='RequiemElementalStreamVisualStop'
                or name=='RequiemElementalStreamVisualImpact'
                or name=='RequiemElementalStreamVisualCollision')
            visualEvents[#visualEvents+1]={name=name,data=data}
        end
    end}
package.loaded['openmw.self']=player
package.loaded['openmw.animation']={addVfx=function(actor,model,options)
    assert(actor==currentActor)
    if model=='meshes/absorb.nif' then
        assert(options.loop==false and options.vfxId=='requiem_owned_spell_absorption_pulse')
        absorbVfx[#absorbVfx+1]=actor
    elseif model=='meshes/frost_freeze.nif' then
        assert(options.vfxId=='requiem_owned_frost_freeze')
    else
        assert(model=='meshes/fire_burn.nif' and options.loop
            and options.vfxId=='requiem_owned_fire_burning')
        burnVfxAdds=burnVfxAdds+1
    end
end,removeVfx=function(actor,id)
    if id=='requiem_owned_frost_freeze' then return end
    assert(id=='requiem_owned_fire_burning' and actor==currentActor)
    burnVfxRemoves=burnVfxRemoves+1
end,hasGroup=function(_,group)return group=='idle' or group=='hit1'end,
  clearAnimationQueue=function()end,
  playQueued=function(_,group)
      if group=='idle' then frostControlStarts=frostControlStarts+1
      else shockControlStarts=shockControlStarts+1 end
  end,
  cancel=function(_,group)
      if group=='idle' then frostControlStops=frostControlStops+1 end
  end}
package.loaded['openmw.types']={
    Weapon={TYPE={}},
    Actor={objectIsInstance=function(o)return o.kind=='npc' or o.kind=='player' or o.kind=='creature' end,
        isDead=function(o)return o.dead==true end,
        spells=function(o)return o.spells or {}end,
        activeEffects=function(o)return {getEffect=function(_,id)return {magnitude=o.effects[id] or 0}end}end,
        stats={dynamic={health=function(o)return o.health end,fatigue=function(o)return o.fatigue end,
            magicka=function(o)return o.magicka end}}},
    NPC={objectIsInstance=function(o)return o.kind=='npc' end},
    Creature={objectIsInstance=function(o)return o.kind=='creature' end},
    Player={objectIsInstance=function(o)return o.kind=='player' end},
    Static={record=function(id)
        if id=='VFX_Absorb' then return {model='meshes/absorb.nif'} end
        if id=='frost_freeze_static' then return {model='meshes/frost_freeze.nif'} end
        assert(id=='fire_burn_static')
        return {model='meshes/fire_burn.nif'}
    end},
}
package.loaded['openmw.nearby']={castRay=function(from,to,opts)
    local ignored={}
    for _,o in ipairs(opts.ignore)do ignored[o]=true end
    local best
    for _,o in ipairs(actors)do
        if not ignored[o] and o.y >= from.y and o.y <= to.y
            and math.abs(from.x-(o.x or 0))<.1 and math.abs(from.z-(o.z or 0))<.1
            and (not best or o.y < best.y) then best=o end
    end
    if not best then return {hit=false} end
    return {hit=true,hitObject=best,hitPos=vec(from.x,best.y,from.z)}
end}
package.loaded['openmw.util']={vector3=vec}
local logs={}
local rawPrint=print
print=function(...)
    local first=select(1,...)
    if type(first)=='string' and first:find('[Requiem:IcewindPrototype]',1,true) then
        logs[#logs+1]=first
    else
        rawPrint(...)
    end
end
package.loaded['scripts.Requiem.debug_log']={print=function(s)logs[#logs+1]=s end}
cfg.ownedDelivery.enabled=true
for _,o in ipairs({first,second})do
    o.object=o
    package.loaded['openmw.self']=o
    o.api=dofile('scripts/Requiem/elemental_stream_actor.lua')
    o.sendEvent=function(self,name,data)
        if firePerks and name=='RequiemElementalStreamHit'
            and data.spellId and data.spellId:find('requiem_fire',1,true)
            and not data.elementalProfile then
            data.elementalProfile={element='fire',base=true,advanced=true,mastery=false,baseSkill=0}
        end
        currentActor=self;self.api.eventHandlers[name](data)
    end
end
package.loaded['openmw.self']=player
player.api=dofile('scripts/Requiem/elemental_stream_actor.lua')
local probe=dofile('scripts/Requiem/elemental_stream_player.lua')
probe.emit('requiem_icewind',vec(0,0,0),vec(0,1,0),1,'cast',false)
probe.update(.1)
near(first.health.current,99);near(first.fatigue.current,99)
near(second.health.current,100)
probe.update(.1)
near(second.health.current,98);near(second.fatigue.current,98)
probe.update(.1)
near(first.health.current,99);near(second.health.current,98)
assert(xp==2)
assert(#nativeHits==4 and nativeHits[1].attacker==player
    and nativeHits[1].damage.health==0 and nativeHits[2].attacker==nil
    and nativeHits[3].attacker==player and nativeHits[4].attacker==nil)
assert(not first.hitRecovery and not second.hitRecovery,
    'nonlethal Icewind must not enter native HitRecovery')
assert(#absorbVfx==0,'ordinary damaging hits must not show absorption particles')
assert(impactSounds==0 and visualEvents[1].name=='RequiemElementalStreamVisualImpact')
assert(stoppedHealthSounds==2)
assert(visualEvents[#visualEvents].name=='RequiemElementalStreamVisualStop') -- solid wall ends this bolt
for _,actor in ipairs({first,second}) do
    actor.api.engineHandlers.onUpdate()
    actor.api.engineHandlers.onUpdate()
end
assert(table.concat(logs,'\n'):find('APPLIED',1,true)
    and table.concat(logs,'\n'):find('mismatch=false',1,true))
print('PASS Icewind ray transport: two NPCs once each, wall stop, same Health/Fatigue multiplier')

local killTarget=npc('kill-target',400,{})
killTarget.health.current=4
killTarget.object=killTarget
package.loaded['openmw.self']=killTarget
killTarget.api=dofile('scripts/Requiem/elemental_stream_actor.lua')
package.loaded['openmw.self']=player
deferNativeHit=true
for index=1,2 do
    currentActor=killTarget
    killTarget.api.eventHandlers.RequiemElementalStreamHit({
        hitId='kill-'..index,attacker=player,damage=2,
        spellId='requiem_icewind_segment',
    })
end
for _,queued in ipairs(queuedNativeHits)do applyNativeHit(queued.victim,queued.attack)end
queuedNativeHits={};deferNativeHit=false
assert(killTarget.dead and killTarget.killCredit==player,
    'the queued lethal segment must retain native kill attribution')
assert(nativeHits[#nativeHits].attacker==player and nativeHits[#nativeHits].damage.health==2)
print('PASS Icewind queued hits: nonlethal contact has no recovery and lethal segment keeps kill credit')

local soundTarget=npc('sound-target',400,{})
soundTarget.object=soundTarget
package.loaded['openmw.self']=soundTarget
soundTarget.api=dofile('scripts/Requiem/elemental_stream_actor.lua')
package.loaded['openmw.self']=player
for index=1,2 do
    currentActor=soundTarget
    soundTarget.api.eventHandlers.RequiemElementalStreamHit({
        hitId='sound-'..index,attacker=player,damage=2,hitPos=vec(0,400,0),
        spellId='requiem_icewind_segment',
    })
end
assert(impactSounds==0) -- no custom hit sound, matching the other streams
soundTarget.api.engineHandlers.onUpdate(cfg.ownedDelivery.impactVfxInterval)
currentActor=soundTarget
soundTarget.api.eventHandlers.RequiemElementalStreamHit({
    hitId='sound-3',attacker=player,damage=2,hitPos=vec(0,400,0),
    spellId='requiem_icewind_segment',
})
assert(impactSounds==0)
print('PASS Icewind impact VFX is throttled without a custom hit sound or dropped damage')

first.effects.spellabsorption=80
first.magicka.current=10
probe.emit('requiem_icewind',vec(0,0,0),vec(0,1,0),1,'absorbed',false)
probe.update(.1)
near(first.health.current,99);near(first.fatigue.current,99)
near(first.magicka.current,11) -- one paid 0.1s interval, not the full channel rate
first.magicka.current=100
assert(#absorbVfx==1 and absorbVfx[1]==first,
    'absorbed Icewind must attach the pulse to its actual NPC target')
first.effects.spellabsorption=100
currentActor=first
first.api.eventHandlers.RequiemElementalStreamHit({
    hitId='absorb-cooldown',attacker=player,damage=2,
    spellId='requiem_icewind_segment',
})
assert(#absorbVfx==1,'rapid absorbed segments must reuse one visible pulse')
first.api.engineHandlers.onUpdate(require('scripts.Requiem.balance_config')
    .ownedSpellAbsorptionVfx.minIntervalSeconds)
currentActor=first
first.api.eventHandlers.RequiemElementalStreamHit({
    hitId='absorb-after-cooldown',attacker=player,damage=2,
    spellId='requiem_icewind_segment',
})
assert(#absorbVfx==2 and absorbVfx[2]==first,
    'a later absorption must show another pulse')
first.effects.spellabsorption=0
first.effects.reflect=100
local beforeWardChecks=wardChecks
probe.emit('requiem_icewind',vec(0,0,0),vec(0,1,0),1,'native-reflect-ignored',false)
probe.update(.1)
near(first.health.current,98);near(first.fatigue.current,98)
near(player.health.current,100);near(player.fatigue.current,100)
assert(wardChecks==beforeWardChecks+2 and nativeHits[#nativeHits].victim==first)
print('PASS Icewind victim probe: absorption prevents damage; native Reflect does not cause a return')

wardBlocks=true
player.sendEvent(player,'RequiemElementalStreamHit',{
    hitId='ward-block',attacker=first,damage=2,spellId='requiem_icewind_segment',
})
near(player.health.current,100);near(player.fatigue.current,100)
assert(wardChecks==beforeWardChecks+3)
assert(#absorbVfx==2,'Ward block is not an absorption')
wardBlocks=false

player.effects.spellabsorption=100
currentActor=player
player.sendEvent(player,'RequiemElementalStreamHit',{
    hitId='player-absorb-vfx',attacker=first,damage=2,
    spellId='requiem_icewind_segment',wardChecked=true,
})
assert(#absorbVfx==3 and absorbVfx[3]==player,
    'player absorption must attach the pulse to the player')
player.effects.spellabsorption=0
print('PASS Icewind player route: Ward veto prevents all resource damage')

player.effects.reflect=100
player.sendEvent(player,'RequiemElementalStreamHit',{
    hitId='ward-broken-hit',attacker=first,damage=2,
    spellId='requiem_icewind_segment',wardChecked=true,wardBroke=true,
})
near(player.health.current,98);near(player.fatigue.current,98)
player.effects.reflect=0
print('PASS Icewind Ward break: native Reflect cannot reflect the passed-through hit')

first.effects.reflect=0
local creature=npc('creature',150,{resistfrost=25})
creature.kind='creature';creature.object=creature
package.loaded['openmw.self']=creature
creature.api=dofile('scripts/Requiem/elemental_stream_actor.lua')
creature.sendEvent=function(self,name,data)currentActor=self;self.api.eventHandlers[name](data)end
package.loaded['openmw.self']=player
actors={first,creature,second,wall}
probe.reset()
assert(visualEvents[#visualEvents].name=='RequiemElementalStreamVisualStop')
probe.emit('requiem_icewind',vec(0,0,0),vec(0,1,0),1,'creature-hit',false)
probe.update(.1)
near(creature.health.current,98.5);near(creature.fatigue.current,98.5)
creature.effects.spellabsorption=100
currentActor=creature
creature.api.eventHandlers.RequiemElementalStreamHit({
    hitId='creature-absorb-vfx',attacker=player,damage=2,
    spellId='requiem_icewind_segment',
})
assert(#absorbVfx==4 and absorbVfx[4]==creature,
    'creature absorption must attach the pulse to the creature')
creature.effects.spellabsorption=0
print('PASS Icewind creature target uses the same one-hit Frost/Combat route')

local side=npc('side',100,{})
side.x=cfg.ownedDelivery.collisionRadius;side.object=side
package.loaded['openmw.self']=side
side.api=dofile('scripts/Requiem/elemental_stream_actor.lua')
side.sendEvent=function(self,name,data)currentActor=self;self.api.eventHandlers[name](data)end
package.loaded['openmw.self']=player
actors={side}
probe.reset();probe.emit('requiem_icewind',vec(0,0,0),vec(0,1,0),1,'side',false);probe.update(.1)
near(side.health.current,98)
local center=npc('center',200,{})
center.object=center
package.loaded['openmw.self']=center
center.api=dofile('scripts/Requiem/elemental_stream_actor.lua')
center.sendEvent=function(self,name,data)currentActor=self;self.api.eventHandlers[name](data)end
package.loaded['openmw.self']=player
side.health.current=100
actors={side,center}
probe.reset();probe.emit('requiem_icewind',vec(0,0,0),vec(0,1,0),1,'center-priority',false);probe.update(.2)
near(side.health.current,100);near(center.health.current,98)
local leftWall={id='left-wall',x=-cfg.ownedDelivery.collisionRadius,y=100,isValid=function()return true end}
local rightWall={id='right-wall',x=cfg.ownedDelivery.collisionRadius,y=100,isValid=function()return true end}
actors={leftWall,rightWall}
probe.reset();probe.emit('requiem_icewind',vec(0,0,0),vec(0,1,0),1,'symmetric-gap',false);probe.update(.1)
actors={center};center.health.current=100
probe.update(.1)
near(center.health.current,98)
print('PASS Icewind volume: side actor, centre priority and symmetric doorway gap')

local far=npc('far',600,{})
actors={first,second,far}
for _,fps in ipairs({30,60,144})do
    probe.reset()
    first.health.current=100;first.fatigue.current=100
    second.health.current=100;second.fatigue.current=100
    far.health.current=100
    probe.emit('requiem_icewind',vec(0,0,0),vec(0,1,0),1,'fps-'..fps,false)
    for _=1,fps do probe.update(1/fps) end
    near(first.health.current,99);near(second.health.current,98);near(far.health.current,100)
end
print('PASS Icewind ray transport: 30/60/144 FPS same two hits and 25ft range')

probe.reset()
first.health.current=100;first.fatigue.current=100
probe.emit('requiem_icewind',vec(0,0,0),vec(0,1,0),1,'empowered',true)
probe.update(.1)
near(first.health.current,98);near(first.fatigue.current,98)
print('PASS Icewind empowered probe: 4 base damage with the same Frost multiplier')

first.api.engineHandlers.onLoad()
first.health.current=100;first.fatigue.current=100
first.effects.resistfrost=0
actors={first}
deferNativeHit=true
probe.reset();probe.emit('requiem_icewind',vec(0,0,0),vec(0,1,0),1,'deferred',false);probe.update(.1)
near(first.health.current,100);near(first.fatigue.current,100)
first.api.engineHandlers.onUpdate()
assert(not table.concat(logs,'\n'):find('APPLIED | hits=1 | target=first | base=2.00 | resist=0.0 | weakness=0.0 | multiplier=1.000 | health=2.00/2.00',1,true))
for _,queued in ipairs(queuedNativeHits)do applyNativeHit(queued.victim,queued.attack)end
queuedNativeHits={};deferNativeHit=false
first.api.engineHandlers.onUpdate()
near(first.health.current,98);near(first.fatigue.current,98)
assert(table.concat(logs,'\n'):find('APPLIED | hits=1 | target=first | base=2.00 | resist=0.0 | weakness=0.0 | multiplier=1.000 | health=2.00/2.00 | fatigue=2.00/2.00 | fatigueLimited=false | mismatch=false',1,true))
print('PASS Icewind deferred native HitAction: diagnostic samples only after queued damage')

first.api.engineHandlers.onLoad()
first.health.current=100;first.fatigue.current=1
probe.reset();probe.emit('requiem_icewind',vec(0,0,0),vec(0,1,0),1,'fatigue-depleted',false);probe.update(.1)
first.api.engineHandlers.onUpdate();first.api.engineHandlers.onUpdate()
near(first.health.current,98);near(first.fatigue.current,0)
assert(table.concat(logs,'\n'):find('health=2.00/2.00 | fatigue=2.00/1.00 | fatigueLimited=true | mismatch=false',1,true))
print('PASS Icewind diagnostic: depleted Fatigue is reported without a false mismatch')

probe.reset()
local noLateHit=first.health.current
probe.emit('requiem_icewind',vec(0,0,0),vec(0,1,0),1,'cancelled',false)
probe.reset()
probe.update(.2)
near(first.health.current,noLateHit)
cfg.ownedDelivery.enabled=false
local before=first.health.current
probe.emit('requiem_icewind',vec(0,0,0),vec(0,1,0),1,'disabled',false)
probe.update(.2)
near(first.health.current,before)
cfg.ownedDelivery.enabled=testMode
print('PASS Icewind probe cancellation, off-switch and restored config state')

-- The same owned transport and victim resolver now serve Fire and Shock.
package.loaded['openmw.interfaces'].RequiemActorPerks={isActive=function(id)
    return firePerks and (id=='requiem.destruction.pyromancy'
        or id=='requiem.destruction.cremation')
end}
actors={first}
first.api.engineHandlers.onLoad()
first.health.current=100;first.magicka.current=100
first.effects.resistfire=50;first.effects.spellabsorption=0
probe.reset()
probe.emit('requiem_firesparks',vec(0,0,0),vec(0,1,0),1,'fire-no-perk',false)
probe.update(.1)
assert(first.api.engineHandlers.onSave().burning==nil,'Fire without Pyromancy must not Burn')
first.health.current=100
firePerks=true
probe.reset()
probe.emit('requiem_firesparks',vec(0,0,0),vec(0,1,0),1,'fire-normal',false)
probe.update(.1)
near(first.health.current,99);near(first.magicka.current,100)
assert(burnVfxAdds==1,'successful Fire must start the native-style continuous target VFX')
for _=1,4 do first.api.engineHandlers.onUpdate(.25) end
near(first.health.current,96.5) -- direct 1 + one resisted Burning second at 2.5/s
local saved=first.api.engineHandlers.onSave()
first.api.engineHandlers.onLoad(saved)
for _=1,8 do first.api.engineHandlers.onUpdate(.25) end
near(first.health.current,91.5) -- total direct 1 + Burning 7.5 over 3s
assert(burnVfxRemoves>=2,'Burning VFX must clear on load and natural expiry')
first.api.engineHandlers.onLoad()
first.effects.resistfire=0;first.health.current=100
probe.reset()
local priorBurnVfx=burnVfxAdds
for index=1,10 do
    probe.emit('requiem_firesparks',vec(0,0,0),vec(0,1,0),1,'fire-held-'..index,false)
    probe.update(.1)
    first.api.engineHandlers.onUpdate(.1)
end
near(first.health.current,75) -- 20 direct + 5 burning during a maintained second
assert(burnVfxAdds==priorBurnVfx+1,'refreshes must reuse one continuous Fire VFX')
first.api.engineHandlers.onUpdate(3)
near(first.health.current,60.5) -- 2.9s remained after the final 0.1s update
first.api.engineHandlers.onLoad()
first.effects.spellabsorption=100
first.health.current=100
local priorVfx=#absorbVfx
local priorHits=#nativeHits
probe.reset();probe.emit('requiem_firesparks',vec(0,0,0),vec(0,1,0),1,'fire-absorbed',false)
probe.update(.1)
first.api.engineHandlers.onUpdate(1)
near(first.health.current,100)
assert(#absorbVfx==priorVfx+1 and absorbVfx[#absorbVfx]==first,
    'absorbed Fire must show target VFX and never start Burning')
assert(#nativeHits==priorHits,'absorbed Fire must not apply direct or Burning damage')
print('PASS Fire stream: resisted Health + one refreshable owned Burning state; save/load; absorption veto')

first.api.engineHandlers.onLoad()
first.effects.spellabsorption=0;first.effects.resistshock=50
first.health.current=100;first.magicka.current=100
local priorHud=targetHudEvents
probe.reset();probe.emit('requiem_lightning_sparks',vec(0,0,0),vec(0,1,0),1,'shock-normal',false)
probe.update(.01) -- fast Shock reaches this target in a small frame
near(first.health.current,99);near(first.magicka.current,99)
assert(targetHudEvents==priorHud,'combat must not emit HUD events')
actors={first,second,wall}
first.api.engineHandlers.onLoad();second.api.engineHandlers.onLoad()
first.health.current=100;first.magicka.current=100
second.health.current=100;second.magicka.current=100
probe.reset();probe.emit('requiem_lightning_sparks',vec(0,0,0),vec(0,1,0),1,'shock-pierce',false)
probe.update(.02)
near(first.health.current,99);near(first.magicka.current,99)
near(second.health.current,98);near(second.magicka.current,98)
assert(visualEvents[#visualEvents].name~='RequiemElementalStreamVisualStop',
    'Shock visual must continue after its fast physical hit')
local earlyShockVisual=visualEvents[#visualEvents].data.position.y
assert(earlyShockVisual>0 and earlyShockVisual<wall.y,
    'Shock must draw its bolt between the hand and hit, not only at the endpoint')
probe.update(require('scripts.Requiem.balance_config').destructionStreams.spells.requiem_lightning_sparks.visualFlightSeconds)
assert(visualEvents[#visualEvents].name=='RequiemElementalStreamVisualStop')
assert(visualEvents[#visualEvents-1].data.position.y>earlyShockVisual)
actors={first}
first.api.engineHandlers.onLoad()
first.health.current=100;first.magicka.current=100
probe.reset();probe.emit('requiem_lightning_sparks',vec(0,0,0),vec(0,1,0),1,'shock-empowered',true)
probe.update(.01)
near(first.health.current,98);near(first.magicka.current,98)
first.api.engineHandlers.onLoad()
first.health.current=100;first.magicka.current=100;first.effects.spellabsorption=100
priorVfx=#absorbVfx
priorHits=#nativeHits
priorHud=targetHudEvents
probe.reset();probe.emit('requiem_lightning_sparks',vec(0,0,0),vec(0,1,0),1,'shock-absorbed',false)
probe.update(.01)
near(first.health.current,100);near(first.magicka.current,100)
assert(targetHudEvents==priorHud,'an absorbed hit must not claim target damage')
assert(#absorbVfx==priorVfx+1 and absorbVfx[#absorbVfx]==first)
assert(#nativeHits==priorHits,'absorbed Shock must not deliver Health or Magicka damage')
print('PASS Shock stream: one resisted Health/Magicka result, empowerment and absorption on the target')

-- Apprentice bolts reuse the same collision and victim owner, but stop at the
-- first actor. The mock physical API applies 50% armor DR to the shard.
local boltCfg=require('scripts.Requiem.balance_config').destructionProjectiles
combat.resolvePhysicalSpellComponent=function(actor,raw)
    assert(actor==first and (raw==15 or raw==30 or raw==35 or raw==70))
    return raw*.5
end
actors={first,second,wall}
first.api.engineHandlers.onLoad();second.api.engineHandlers.onLoad()
first.health.current=100;second.health.current=100;first.fatigue.current=100
first.effects.spellabsorption=0;first.effects.resistfrost=50
probe.reset();assert(probe.emitBolt('requiem_icy_shard',vec(0,0,0),vec(0,1,0),'shard',false))
probe.update(.2)
near(first.health.current,85);near(first.fatigue.current,92.5)
near(second.health.current,100)
first.api.engineHandlers.onLoad();first.health.current=100;first.fatigue.current=100
first.effects.spellabsorption=100
probe.reset();probe.emitBolt('requiem_icy_shard',vec(0,0,0),vec(0,1,0),'shard-absorb',false)
probe.update(.2)
near(first.health.current,100);near(first.fatigue.current,100)
print('PASS Icy Shard: first-actor only, Frost/Fatigue shared multiplier, physical armor, one absorption veto')

actors={first};first.api.engineHandlers.onLoad()
first.health.current=100;first.effects.spellabsorption=0;first.effects.resistfire=0
probe.reset();probe.emitBolt('requiem_firebolt',vec(0,0,0),vec(0,1,0),'firebolt',false)
probe.update(.2)
near(first.health.current,75)
first.api.engineHandlers.onUpdate(1)
near(first.health.current,70)
-- A stream Fire hit refreshes the same state, never adds a parallel burn.
probe.reset();probe.emit('requiem_firesparks',vec(0,0,0),vec(0,1,0),1,'fire-family',false)
probe.update(.1)
first.api.engineHandlers.onUpdate(1)
near(first.health.current,63)
print('PASS Firebolt: 25 Fire plus one shared, refreshed 5/s Burning state')

first.api.engineHandlers.onLoad();first.health.current=100;first.magicka.current=100
first.effects.resistshock=50
probe.reset();probe.emitBolt('requiem_lightning_bolt',vec(0,0,0),vec(0,1,0),'light-bolt',false)
probe.update(.2)
near(first.health.current,87.5);near(first.magicka.current,93.75)
assert(boltCfg.spells.requiem_lightning_bolt.speed>boltCfg.spells.requiem_firebolt.speed)
print('PASS Lightning Bolt: faster Shock flight, one Health/Magicka multiplier')

first.api.engineHandlers.onLoad();first.health.current=100;first.magicka.current=100
first.effects.resistshock=50
probe.reset();probe.emitBolt('requiem_lightning_jolt',vec(0,0,0),vec(0,1,0),'jolt',false)
probe.update(.2)
local joltSaved=first.api.engineHandlers.onSave()
assert(joltSaved.jolts[tostring(player.id)] and joltSaved.jolts[tostring(player.id)].remaining==30)
first.api.engineHandlers.onLoad(joltSaved)
first.effects.spellabsorption=100 -- ticks must not make new defense rolls
first.api.engineHandlers.onUpdate(1)
near(first.health.current,99.5);near(first.magicka.current,99)
first.effects.spellabsorption=0
probe.reset();probe.emitBolt('requiem_lightning_jolt',vec(0,0,0),vec(0,1,0),'jolt-recast',true)
probe.update(.2)
local refreshed=first.api.engineHandlers.onSave().jolts[tostring(player.id)]
near(refreshed.remaining,30);near(refreshed.healthDps,1);near(refreshed.magickaDps,2)
assert(refreshed.accumulator==0)
first.api.engineHandlers.onUpdate(30)
near(first.health.current,69.5);near(first.magicka.current,39)
assert(next(first.api.engineHandlers.onSave().jolts)==nil)
print('PASS Lightning Jolt: snapshot, save/load, empowered same-caster refresh, no tick defense rerolls')

first.api.engineHandlers.onLoad();first.health.current=100;first.fatigue.current=100
first.effects.resistfrost=50;first.effects.spellabsorption=0
probe.reset();probe.emitBolt('requiem_icy_shard',vec(0,0,0),vec(0,1,0),'shard-empowered',true)
probe.update(.2)
near(first.health.current,70);near(first.fatigue.current,85)
first.api.engineHandlers.onLoad();first.health.current=100;first.magicka.current=100
first.effects.resistshock=50
probe.reset();probe.emitBolt('requiem_lightning_bolt',vec(0,0,0),vec(0,1,0),'light-empowered',true)
probe.update(.2)
near(first.health.current,75);near(first.magicka.current,87.5)
first.api.engineHandlers.onLoad();first.health.current=100;first.effects.resistfire=50
probe.reset();probe.emitBolt('requiem_firebolt',vec(0,0,0),vec(0,1,0),'fire-empowered',true)
probe.update(.2)
near(first.health.current,75)
first.api.engineHandlers.onUpdate(1)
near(first.health.current,70)
first.api.engineHandlers.onLoad();first.health.current=100;first.effects.spellabsorption=100
probe.reset();probe.emitBolt('requiem_firebolt',vec(0,0,0),vec(0,1,0),'firebolt-absorb',false)
probe.update(.2)
first.api.engineHandlers.onUpdate(1)
near(first.health.current,100)
assert(first.api.engineHandlers.onSave().burning==nil)
first.api.engineHandlers.onLoad();first.effects.spellabsorption=100
probe.reset();probe.emitBolt('requiem_lightning_jolt',vec(0,0,0),vec(0,1,0),'jolt-absorb',false)
probe.update(.2)
assert(next(first.api.engineHandlers.onSave().jolts)==nil)
print('PASS Apprentice empowerment doubles all magnitudes; absorbed Firebolt/Jolt leave no timed state')

-- Expert bolts must use that same first-hit resolver and one protection
-- outcome; only payload, preparation and presentation differ from Apprentice.
actors={first,second,wall}
first.api.engineHandlers.onLoad();second.api.engineHandlers.onLoad()
first.health.current=100;first.fatigue.current=100;second.health.current=100
first.effects.resistfrost=50;first.effects.spellabsorption=0
probe.reset();assert(probe.emitBolt('requiem_icy_lance',vec(0,0,0),vec(0,1,0),'lance',false))
probe.update(.2)
near(first.health.current,65);near(first.fatigue.current,82.5)
near(second.health.current,100) -- still stops at the first actor
first.api.engineHandlers.onLoad();first.health.current=100;first.fatigue.current=100
probe.reset();probe.emitBolt('requiem_icy_lance',vec(0,0,0),vec(0,1,0),'lance-empowered',true)
probe.update(.2)
near(first.health.current,30);near(first.fatigue.current,65)

actors={first}
first.api.engineHandlers.onLoad();first.health.current=100
first.effects.resistfire=50
probe.reset();probe.emitBolt('requiem_incinerate',vec(0,0,0),vec(0,1,0),'incinerate',false)
probe.update(.2)
near(first.health.current,67.5)
first.api.engineHandlers.onUpdate(1)
near(first.health.current,65) -- canonical resisted Burning, not another DoT
first.api.engineHandlers.onLoad();first.health.current=100
probe.reset();probe.emitBolt('requiem_incinerate',vec(0,0,0),vec(0,1,0),'incinerate-empowered',true)
probe.update(.2)
near(first.health.current,35)
first.api.engineHandlers.onUpdate(1)
near(first.health.current,30)

first.api.engineHandlers.onLoad();first.health.current=100;first.magicka.current=100
first.effects.resistshock=50
probe.reset();probe.emitBolt('requiem_lightning_strike',vec(0,0,0),vec(0,1,0),'strike',false)
probe.update(.2)
near(first.health.current,67.5);near(first.magicka.current,83.75)
first.api.engineHandlers.onLoad();first.health.current=100;first.magicka.current=100
probe.reset();probe.emitBolt('requiem_lightning_strike',vec(0,0,0),vec(0,1,0),'strike-empowered',true)
probe.update(.2)
near(first.health.current,35);near(first.magicka.current,67.5)

for _,spell in ipairs({'requiem_incinerate','requiem_icy_lance','requiem_lightning_strike'}) do
    first.api.engineHandlers.onLoad();first.health.current=100
    first.fatigue.current=100;first.magicka.current=100
    first.effects.spellabsorption=100
    probe.reset();probe.emitBolt(spell,vec(0,0,0),vec(0,1,0),spell..'-absorbed',false)
    probe.update(.2)
    near(first.health.current,100);near(first.fatigue.current,100);near(first.magicka.current,100)
    assert(first.api.engineHandlers.onSave().burning==nil)
end
first.effects.spellabsorption=0
print('PASS Expert Incinerate/Lance/Strike: first actor, shared resistance, physical armor, Burning, empowered magnitudes and absorption veto')

first.dead=false;first.killCredit=nil;first.api.engineHandlers.onLoad()
first.health.current=66;first.effects.resistfire=0
probe.reset();probe.emitBolt('requiem_incinerate',vec(0,0,0),vec(0,1,0),'incinerate-burn-kill',false)
probe.update(.2)
near(first.health.current,1)
first.api.engineHandlers.onUpdate(.25)
assert(first.dead and first.killCredit==player,'Incinerate Burning kill must credit caster')
first.dead=false;first.killCredit=nil;first.api.engineHandlers.onLoad()
first.health.current=60;first.effects.resistshock=0
probe.reset();probe.emitBolt('requiem_lightning_strike',vec(0,0,0),vec(0,1,0),'strike-kill',false)
probe.update(.2)
assert(first.dead and first.killCredit==player,'Lightning Strike direct kill must credit caster')
print('PASS Expert direct and Burning lethal hits retain caster kill attribution')

first.api.engineHandlers.onLoad();first.dead=false;first.killCredit=nil
first.health.current=1;first.effects.spellabsorption=0;first.effects.resistshock=0
probe.reset();probe.emitBolt('requiem_lightning_jolt',vec(0,0,0),vec(0,1,0),'jolt-kill',false)
probe.update(.2)
first.api.engineHandlers.onUpdate(1)
assert(first.dead and first.killCredit==player,'Jolt lethal tick must credit caster')
first.dead=false;first.killCredit=nil
first.api.engineHandlers.onLoad();first.health.current=26;first.effects.resistfire=0
probe.reset();probe.emitBolt('requiem_firebolt',vec(0,0,0),vec(0,1,0),'fire-burn-kill',false)
probe.update(.2)
near(first.health.current,1)
first.api.engineHandlers.onUpdate(.25)
assert(first.dead and first.killCredit==player,'Firebolt Burning lethal tick must credit caster')
print('PASS Jolt and Firebolt Burning lethal ticks retain caster kill attribution')
for _,fps in ipairs({30,60,144}) do
    first.dead=false;first.api.engineHandlers.onLoad()
    first.health.current=100;first.magicka.current=100
    first.effects.spellabsorption=0;first.effects.resistshock=0
    probe.reset();probe.emitBolt('requiem_lightning_jolt',vec(0,0,0),vec(0,1,0),'jolt-fps-'..fps,false)
    probe.update(.2)
    for _=1,fps do first.api.engineHandlers.onUpdate(1/fps) end
    near(first.health.current,99);near(first.magicka.current,98)
end
print('PASS Lightning Jolt: frame-independent 30/60/144 FPS one-second damage')
actors={wall}
local visualsBefore=#visualEvents
probe.reset();probe.emitBolt('requiem_firebolt',vec(0,0,0),vec(0,1,0),'bolt-wall',false)
probe.update(.3)
local wallImpact=false
for index=visualsBefore+1,#visualEvents do
    local entry=visualEvents[index]
    if entry.name=='RequiemElementalStreamVisualImpact' and entry.data.position.y==wall.y then
        wallImpact=true
    end
end
assert(wallImpact,'solid geometry must stop the owned bolt and show its impact')
print('PASS Apprentice projectile stops at solid geometry and presents one wall impact')

actors={}
probe.reset();probe.emitBolt('requiem_firebolt',vec(0,0,0),vec(0,1,0),'bolt-unlimited',false)
local beforeLongFlight=#visualEvents
local positions={}
for _=1,3 do probe.update(1/60) end
for index=beforeLongFlight+1,#visualEvents do
    local entry=visualEvents[index]
    if entry.name=='RequiemElementalStreamVisualMove' then
        positions[#positions+1]=entry.data.position.y
    end
end
assert(#positions==3 and positions[1]<positions[2] and positions[2]<positions[3],
    'slow bolt visual must follow one projectile every frame')
probe.update(2) -- well beyond the former 75ft cap
local stillFlying=false
for index=beforeLongFlight+1,#visualEvents do
    local entry=visualEvents[index]
    if entry.name=='RequiemElementalStreamVisualMove' and entry.data.position.y>2000 then
        stillFlying=true
    end
end
assert(stillFlying,'bolt must continue past 75ft without a gameplay range cap')
probe.update(60) -- native-style 72000-unit distant cleanup
assert(visualEvents[#visualEvents].name=='RequiemElementalStreamVisualStop')
print('PASS Apprentice bolt has no 75ft range cap and retires only very far from player')

-- Adept delivery reuses this same victim-local resolver and timed Burning.
first.dead=false;first.api.engineHandlers.onLoad()
first.health.current=100;first.fatigue.current=100;first.magicka.current=100
first.effects.resistfire=50;first.effects.resistfrost=50
first.effects.resistshock=50;first.effects.spellabsorption=0
first:sendEvent('RequiemElementalStreamHit',{
    hitId='adept-fire',attacker=player,damage=40,resourceDamage=0,
    spellId='requiem_fireball_bolt'})
near(first.health.current,80)
first.api.engineHandlers.onUpdate(1)
near(first.health.current,77.5)
first.api.engineHandlers.onLoad();first.health.current=100
first.effects.spellabsorption=100
first:sendEvent('RequiemElementalStreamHit',{
    hitId='adept-fire-absorbed',attacker=player,damage=40,
    spellId='requiem_fireball_bolt'})
assert(first.api.engineHandlers.onSave().burning==nil)
near(first.health.current,100)
first.effects.spellabsorption=0
first:sendEvent('RequiemElementalStreamHit',{
    hitId='adept-frost',attacker=player,damage=4,resourceDamage=4,
    spellId='requiem_icesphere_bolt'})
near(first.health.current,98);near(first.fatigue.current,98)
first:sendEvent('RequiemElementalStreamHit',{
    hitId='adept-shock',attacker=player,damage=40,resourceDamage=20,
    spellId='requiem_chain_lightning_bolt'})
near(first.health.current,78);near(first.magicka.current,90)
print('PASS Adept victim resolver: Fireball shared Burning and absorb veto, Frost Health/Fatigue and Shock Health/Magicka share resistance')

for _,case in ipairs({
    {'requiem_fireball_bolt',40,0,9},
    {'requiem_icesphere_bolt',4,4,1},
    {'requiem_chain_lightning_bolt',40,20,9},
}) do
    first.api.engineHandlers.onLoad();first.dead=false;first.killCredit=nil
    first.health.current=case[4];first.fatigue.current=100;first.magicka.current=100
    first.effects.spellabsorption=0
    first:sendEvent('RequiemElementalStreamHit',{
        hitId='adept-lethal-'..case[1],attacker=player,
        damage=case[2],resourceDamage=case[3],spellId=case[1]})
    assert(first.dead and first.killCredit==player,
        case[1]..' lethal hit must keep player kill credit')
end
first.api.engineHandlers.onLoad();first.dead=false;first.killCredit=nil
first.health.current=22;first.effects.resistfire=50
first:sendEvent('RequiemElementalStreamHit',{
    hitId='adept-burning-kill',attacker=player,damage=40,
    spellId='requiem_fireball_bolt'})
first.api.engineHandlers.onUpdate(1)
assert(first.dead and first.killCredit==player,'Fireball Burning kill credit')
print('PASS Adept direct and Fireball Burning lethal model keeps caster attribution')

-- Cloak ticks are ordinary owned elemental hits, one defense outcome per actor.
for _,case in ipairs({
    {'requiem_fire_cloak_cloak',2,0,'health',1},
    {'requiem_frost_cloak_cloak',2,2,'fatigue',1},
    {'requiem_lightning_cloak_cloak',2,1,'magicka',.5},
}) do
    first.api.engineHandlers.onLoad();first.dead=false
    first.health.current=100;first.fatigue.current=100;first.magicka.current=100
    first.effects.spellabsorption=0
    first:sendEvent('RequiemElementalStreamHit',{
        hitId='cloak-'..case[1],attacker=player,damage=case[2],
        resourceDamage=case[3],spellId=case[1]})
    near(first.health.current,99)
    if case[3]>0 then near(first[case[4]].current,100-case[5]) end
    if case[1]=='requiem_fire_cloak_cloak' then
        near(first.api.engineHandlers.onSave().burning.dps,2.5)
    end
end
first.api.engineHandlers.onLoad();first.health.current=100
first.effects.spellabsorption=100
first:sendEvent('RequiemElementalStreamHit',{
    hitId='cloak-absorb',attacker=player,damage=2,
    spellId='requiem_fire_cloak_cloak'})
near(first.health.current,100)
assert(first.api.engineHandlers.onSave().burning==nil)
first.effects.spellabsorption=0
first:sendEvent('RequiemElementalStreamHit',{
    hitId='cloak-empowered',attacker=player,damage=4,
    spellId='requiem_fire_cloak_empowered_cloak'})
near(first.health.current,98)
near(first.api.engineHandlers.onSave().burning.dps,5)
print('PASS Cloak victim resolver: Fire Burning/empowerment, Frost Fatigue, Shock Magicka, shared resistance and absorption veto')

-- The Expert hitscan/nova IDs must enter that same one-roll victim resolver.
for _,case in ipairs({
    {'requiem_firenova_nova','resistfire',40,0,nil,20},
    {'requiem_fireshock_segment','resistfire',4,0,nil,2},
    {'requiem_iceshock_segment','resistfrost',4,4,'fatigue',2},
    {'requiem_lightning_ray_segment','resistshock',4,2,'magicka',2},
}) do
    first.api.engineHandlers.onLoad();first.dead=false
    first.health.current=100;first.fatigue.current=100;first.magicka.current=100
    first.effects.resistfire=0;first.effects.resistfrost=0;first.effects.resistshock=0
    first.effects[case[2]]=50;first.effects.spellabsorption=0
    first.hitRecovery=false
    first:sendEvent('RequiemElementalStreamHit',{
        hitId='expert-'..case[1],attacker=player,damage=case[3],
        resourceDamage=case[4],spellId=case[1]})
    near(first.health.current,100-case[6])
    if case[5] then near(first[case[5]].current,100-case[4]*.5) end
    assert(not first.hitRecovery,'Expert tick triggered native hit recovery')
    if case[1]=='requiem_firenova_nova' or case[1]=='requiem_fireshock_segment' then
        near(first.api.engineHandlers.onSave().burning.dps,2.5)
    end
end
first.api.engineHandlers.onLoad();first.health.current=100
first.effects.resistfire=0;first.effects.spellabsorption=100
first:sendEvent('RequiemElementalStreamHit',{
    hitId='expert-fire-absorbed',attacker=player,damage=40,
    spellId='requiem_firenova_nova'})
near(first.health.current,100)
assert(first.api.engineHandlers.onSave().burning==nil)
first.effects.spellabsorption=0
first:sendEvent('RequiemElementalStreamHit',{
    hitId='expert-nova-empowered',attacker=player,damage=80,
    spellId='requiem_firenova_empowered_nova'})
near(first.api.engineHandlers.onSave().burning.dps,10)
print('PASS Expert victim resolver: Fire nova/channel Burning, Frost Fatigue, Shock Magicka, resistance/absorption, no hit recovery')

-- Elemental controls use a target-wide timer and raw/pre-cap ordinary
-- resistance, after the same successful outcome as Health/resource damage.
package.loaded['openmw.interfaces'].RequiemDerivedAttributes={
    getOrdinaryElementalResistance=function(element)
        return {rawNet=element=='frost' and first.effects.rawFrost or first.effects.rawShock}
    end,
}
first.api.engineHandlers.onLoad();first.dead=false
first.effects.spellabsorption=0;first.effects.resistfrost=24.9
first.effects.rawFrost=24.9;first.health.current=100;first.fatigue.current=100
local frostProfile={element='frost',base=true,advanced=true,mastery=false,baseSkill=0}
local function frostHit(id,spell)
    first:sendEvent('RequiemElementalStreamHit',{hitId=id,attacker=player,
        damage=2,resourceDamage=2,spellId=spell or 'requiem_icewind_segment',
        elementalProfile=frostProfile})
end
local function status(kind)
    for _,row in ipairs(first.api.interface.getActiveStatuses()) do if row.kind==kind then return row end end
end
frostHit('freeze-low')
assert(status('freeze').duration==2 and status('freeze').spellId=='requiem_icewind')
assert(frostControlStarts==1 and first.api.interface.isFrozen())
assert(first.api.engineHandlers.onSave().freezeCooldown==5)
first.api.engineHandlers.onUpdate(2)
assert(not first.api.interface.isFrozen() and frostControlStops==1 and not status('freeze'))
first.api.engineHandlers.onUpdate(2.99)
frostHit('freeze-cooldown')
assert(frostControlStarts==1)
first.api.engineHandlers.onUpdate(.01)
frostHit('freeze-reapply')
assert(frostControlStarts==2)
first.api.engineHandlers.onLoad(first.api.engineHandlers.onSave())
assert(not first.api.interface.isFrozen(),'load must clear transient lock')
first.effects.rawFrost=25;first.effects.resistfrost=25
frostHit('freeze-equal')
assert(frostControlStarts==2,'equal threshold protects')
first.effects.rawFrost=100;first.effects.resistfrost=90
local beforeMaster=first.health.current
frostHit('freeze-raw100','requiem_frost_storm_segment')
assert(first.health.current<beforeMaster,'90% damage cap still admits Frost damage')
assert(frostControlStarts==2,'raw 100% must protect against Master Freeze')
first.api.engineHandlers.onLoad();first.effects.resistshock=10
first.effects.rawShock=10;first.effects.impactResistance=100
local shockProfile={element='shock',base=true,advanced=true,mastery=false,baseSkill=0}
local function shockHit(id)
    first:sendEvent('RequiemElementalStreamHit',{hitId=id,attacker=player,
        damage=2,resourceDamage=2,spellId='requiem_lightning_bolt_bolt',
        elementalProfile=shockProfile})
end
shockHit('shock-low')
assert(shockControlStarts==1 and first.api.interface.isShocked() and status('shock').remaining==.45)
near(first.api.engineHandlers.onSave().shockCooldown,5.45)
first.api.engineHandlers.onUpdate(.45)
assert(not first.api.interface.isShocked() and not status('shock'))
near(first.api.engineHandlers.onSave().shockCooldown,5)
first.api.engineHandlers.onLoad(first.api.engineHandlers.onSave())
near(first.api.engineHandlers.onSave().shockCooldown,5)
shockHit('shock-cooldown')
assert(shockControlStarts==1)
first.api.engineHandlers.onUpdate(4.999)
shockHit('shock-post-reaction-cooldown')
assert(shockControlStarts==1,'Shock must retain five full seconds after its reaction ends')
first.api.engineHandlers.onUpdate(.002)
shockHit('shock-reapply')
assert(shockControlStarts==2,'Impact Resistance must not gate Shock')
first.api.engineHandlers.onLoad();first.effects.spellabsorption=100
shockHit('shock-absorbed')
assert(shockControlStarts==2,'absorption vetoes elemental control')
print('PASS elemental Freeze/Shock: raw thresholds and cap, Freeze2s/5s from application, Shock0.45s plus5s after reaction/current save, load cleanup, absorption and Impact Resistance independence')

first.api.engineHandlers.onLoad();first.dead=false
first.health.current=100;first.effects.spellabsorption=0;first.effects.resistfire=0
first:sendEvent('RequiemElementalStreamHit',{hitId='adept-fire-no-cremation',
    attacker=player,damage=10,spellId='requiem_fireball_bolt',
    elementalProfile={element='fire',base=true,advanced=false,baseSkill=0}})
assert(first.api.engineHandlers.onSave().burning==nil)
first:sendEvent('RequiemElementalStreamHit',{hitId='adept-fire-with-cremation',
    attacker=player,damage=10,spellId='requiem_fireball_bolt',
    elementalProfile={element='fire',base=true,advanced=true,baseSkill=0}})
assert(first.api.engineHandlers.onSave().burning~=nil)
print('PASS Fire rank gate: Pyromancy alone does not ignite Adept Fireball; Cremation does')

first.api.engineHandlers.onLoad();first.dead=false
first.health.current=100;first.magicka.current=100
first.effects.spellabsorption=0;first.effects.resistshock=10;first.effects.rawShock=10
local shocksBeforeJolt=shockControlStarts
first:sendEvent('RequiemElementalStreamHit',{hitId='jolt-initial-shock',
    attacker=player,damage=0,resourceDamage=0,
    spellId='requiem_lightning_jolt_bolt',elementalProfile=shockProfile})
assert(shockControlStarts==shocksBeforeJolt+1)
first.api.engineHandlers.onUpdate(6)
assert(shockControlStarts==shocksBeforeJolt+1,
    'Jolt passive ticks must not retrigger Shock after the cooldown expires')
print('PASS Lightning Jolt initial application can Shock; passive DoT ticks never retrigger control')

-- Actual victim receiver credits once, including queued duplicate after load.
first.api.engineHandlers.onLoad();first.dead=false;first.effects.spellabsorption=100
first.magicka.base=100;first.magicka.modifier=0;first.magicka.current=10
local absorbed={hitId='credit-once',attacker=player,damage=25,
    spellId='requiem_firebolt_bolt',absorptionMagicka=22}
first:sendEvent('RequiemElementalStreamHit',absorbed);near(first.magicka.current,32)
first:sendEvent('RequiemElementalStreamHit',absorbed);near(first.magicka.current,32)
first.api.engineHandlers.onLoad(first.api.engineHandlers.onSave())
first:sendEvent('RequiemElementalStreamHit',absorbed);near(first.magicka.current,32)
absorbed.hitId='credit-cap';first.magicka.current=99
first:sendEvent('RequiemElementalStreamHit',absorbed);near(first.magicka.current,100)
print('PASS owned absorption return: actual emitter interval, receiver once per hit/current save, resource cap')
