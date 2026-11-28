-- Real ranged delivery, shared victim owner and cumulative effect-time XP.
-- Flight/cost edge cases live in test_illusion_calm_projectile_delivery.lua.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local source=read('tools/test_illusion_control_actor.lua')
local fixture=assert(loadstring(assert(source:match('^(.-)\nlocal f=fixture%(%)'))..'\nreturn fixture'))()
source=assert(read('tools/test_illusion_control_integration.lua'):match('^(.-)\nlocal f=integrated%(%)'))
-- Keep the established per-context fixture; replace only its forbidden-Touch
-- transport spy with the actual common projectile association module.
local old="package.loaded['scripts.Requiem.projectile_delivery']={launch=function()error('Touch launched projectile')end,\n        collision=function()end,expired=function()end,update=function()end,reset=function()end}"
local start,finish=assert(source:find(old,1,true))
source=source:sub(1,start-1).."f.projectiles=dofile('scripts/Requiem/projectile_delivery.lua')\n    package.loaded['scripts.Requiem.projectile_delivery']=f.projectiles"..source:sub(finish+1)
local integrated=assert(loadstring(source..'\nreturn integrated'))()
local balance=require('scripts.Requiem.balance_config')
local id,touch,fear,courage='requiem_illusion_calm_target','requiem_illusion_calm_touch',
    'requiem_illusion_fear_touch','requiem_illusion_courage_touch'
local def=assert(balance.illusion.controls[id])
assert(def.kind=='calm' and def.breakOnDamage and def.delivery=='projectile')
local function state(f)return f.owner.engineHandlers.onSave().state end
local function count(f,payload)
    local n=0;for _,entry in pairs(f.sources)do
        if type(entry)=='table' and entry.activeSpellId and (not payload or entry.id==payload)then n=n+1 end
    end;return n
end
local function reload(f)
    local saved=f.owner.engineHandlers.onSave();local beforeAdds,beforeReports=f.adds,#f.xp
    local previousSelf,previousInterfaces=package.loaded['openmw.self'],package.loaded['openmw.interfaces']
    package.loaded['openmw.self']=f.victim;package.loaded['openmw.interfaces']=f.interfaces
    f.owner=dofile('scripts/Requiem/illusion_control_actor.lua')
    f.interfaces.RequiemIllusionControl=f.owner.interface;f.owner.engineHandlers.onLoad(saved)
    package.loaded['openmw.self'],package.loaded['openmw.interfaces']=previousSelf,previousInterfaces
    assert(f.adds==beforeAdds and #f.xp==beforeReports,'load replayed native application or elapsed XP')
end
local function ranged(options)
    options=options or {};options.spellId=id
    local f=integrated(options);f.launches={}
    f.playerInterfaces.MagExp={launchSpell=function(data)
        f.launches[#f.launches+1]=data;return {id='calm-bolt-'..#f.launches}
    end}
    package.loaded['scripts.Requiem.elemental_projectile_aim'].resolveCentered=function()
        return f.player.position,{x=0,y=1,z=0}
    end
    package.loaded['scripts.Requiem.elemental_projectile_aim'].resolveBolt=
        package.loaded['scripts.Requiem.elemental_projectile_aim'].resolveCentered
    f.victim.position.y=850 -- same-space impact well beyond shared Touch320.
    f.launch=function(empowered,token)
        f.client.interface.release(id,empowered==true,token or 'ranged')
        f.drain();assert(#f.rays==0,'ranged Calm acquired an instantaneous Touch ray')
        return 'calm-bolt-'..#f.launches
    end
    f.impact=function(bolt)
        f.global.eventHandlers.MagExp_ProjectileCollision({projectileId=bolt,
            hitObject=f.victim,hitPos=f.victim.position});f.drain()
    end
    return f
end

local f=ranged()
package.loaded['openmw.animation']={}
local profile=assert(require('scripts.Requiem.spell_cast_profiles').get(id))
local animation=require('scripts.Requiem.cast_animation')
assert(animation.resolve(profile,'preparedNormal').group=='requiemcastaimedleft'
    and animation.resolve(profile,'quick').group=='requiemcastaimedleft')
local empoweredAnimation=animation.resolve(profile,'preparedEmpowered')
assert(empoweredAnimation.backend=='Requiem' and empoweredAnimation.group=='requiemcastaimedboth'
    and empoweredAnimation.startKey=='start' and empoweredAnimation.releaseKey=='release')
local rules=require('scripts.Requiem.illusion_control_rules')
for _,base in ipairs({0,25,50,100,200})do
    f.player.illusionBase=base
    local plain=rules.preview(f.player,id,false,false)
    near(plain.power,20);near(plain.durationSeconds,30);near(plain.wardPower,35)
    near(rules.preview(f.player,id,true,false).power,20)
    local normal=20*(1+math.min(base,100)/100)
    near(rules.preview(f.player,id,false,true).power,normal)
    local empowered=rules.preview(f.player,id,true,true)
    near(empowered.power,normal*2);near(empowered.durationSeconds,30);near(empowered.wardPower,52.5)
end
assert(rules.ownerSlot(def)=='control');f.close()
for _,kind in ipairs({'npc','creature'})do
    f=ranged({kind=kind});f.hasEmotion=true
    f.victim.effects.resistmagicka=50;f.victim.effects.spellabsorption=50;f.victim.effects.reflect=100
    local bolt=f.launch(true,'frozen')
    assert(f.adds==0 and f.rolls==0 and f.castXp==0 and f.rawXp==0 and not f.lastHit)
    f.hasEmotion=false;f.player.illusionBase=0
    f.impact(bolt)
    assert(f.adds==1 and f.rolls==1 and f.lastHit.wardChecked)
    near(f.lastHit.power,80);near(f.lastHit.wardPower,52.5);near(f.lastHit.durationSeconds,30)
    near(state(f).power,40)
    assert(f.lastAdd.id==(kind=='npc' and def.humanoidPayloadId or def.creaturePayloadId))
    assert(f.lastAdd.ignoreResistances and f.lastAdd.ignoreSpellAbsorption and f.lastAdd.ignoreReflect)
    assert(f.calmed and f.cancelled and #f.packages==3 and f.packages[3].type=='Pursue')
    local beforeAdds,beforeRolls=f.adds,f.rolls
    f.impact(bolt);f.owner.eventHandlers.RequiemIllusionControlHit(f.lastHit)
    assert(f.adds==beforeAdds and f.rolls==beforeRolls and f.rawXp==0 and f.castXp==0)
    f.step(1);near(f.rawXp,.1)
    local ownerSave,receiverSave=f.owner.engineHandlers.onSave(),f.xpReceiver.engineHandlers.onSave()
    local globalSave=f.global.engineHandlers.onSave();beforeAdds=f.adds
    f.owner.engineHandlers.onLoad(ownerSave);f.xpReceiver.engineHandlers.onLoad(receiverSave)
    f.global.engineHandlers.onLoad(globalSave)
    assert(f.adds==beforeAdds);near(f.rawXp,.1)
    f.paused=true;f.step(50);near(f.rawXp,.1);f.paused=false
    f.step(.25);near(f.rawXp,.125)
    f.player.sendEvent(f.player,'RequiemIllusionEffectTimeXp',{spellId=id,target=f.victim,
        sourceId=f.lastHit.sourceId,totalSeconds=1.25});near(f.rawXp,.125)
    f.close()
end
report('PASS: actual ranged client/carrier/global/Ward/victim/XP at distance750, frozen Emotion power, typed NPC/Creature payload, one defense and no cast/load/duplicate XP')

for _,case in ipairs({{resistance=100,reason='resisted'},{absorption=100,reason='absorbed'},
        {level=21,reason='resisted'}})do
    f=ranged();f.victim.effects.resistmagicka=case.resistance
    f.victim.effects.spellabsorption=case.absorption
    if case.level then f.victim.level.current=case.level end
    f.impact(f.launch(false))
    assert(f.result().result=='SPENT' and f.result().reason==case.reason and f.adds==0)
    assert(f.rawXp==0 and f.castXp==0 and f.rolls==(case.absorption and 1 or 0));f.close()
end
for _,options in ipairs({{kind='creature',nativeType='undead'},{kind='creature',nativeType='daedra'},
        {kind='creature',recordId='centurion_sphere'}})do
    f=ranged(options);f.impact(f.launch(false))
    assert(f.adds==0 and f.rolls==0 and f.rawXp==0 and f.result().result=='INVALID_CATEGORY',
        'category '..tostring(options.nativeType or options.recordId)..' result '..tostring(f.result().result));f.close()
end
report('PASS: actual ranged living eligibility, MR/level/absorption rejections, no victim application or XP and no repeated native defenses')

-- The same strongest control slot covers both Calm identities and Fear.
for _,first in ipairs({touch,id,fear})do for _,second in ipairs({touch,id,fear})do
    if first==id or second==id then
        f=fixture({spellId=first});f.cast(40,'requiem:illusion:1',true,first);f.step(.2)
        local old=state(f).activeSpellId
        f.cast(20,'requiem:illusion:2',true,second)
        assert(f.result().reason=='stronger-active' and f.adds==1 and f.sources[old])
        f.cast(40,'requiem:illusion:3',true,second);f.step(.1)
        assert(state(f).spellId==second and not f.sources[old] and count(f)==1)
        near(f.victim.fight.modifier,second==fear and 0 or -100)
        near(f.victim.flee.modifier,second==fear and 1000 or 0)
        reload(f);f.step(.1);assert(count(f)==1);f.close()
    end
end end
for _,first in ipairs({touch,id,fear})do for _,second in ipairs({touch,id,fear})do
    if first==id or second==id then
        f=fixture({spellId=first});f.cast(20,'requiem:illusion:1',true,first)
        f.cast(40,'requiem:illusion:2',true,second);f.step(.01);f.step(.01)
        assert(state(f).spellId==second and count(f)==1)
        near(f.victim.fight.modifier,second==fear and 0 or -100)
        reload(f);f.step(.01);assert(count(f)==1);f.close()
    end
end end
f=fixture();f.cast(20,'requiem:illusion:1',true,touch);f.cast(40,'requiem:illusion:2',true,id)
assert(state(f).deferredAdd);reload(f);f.step(.01)
assert(not state(f) and count(f)==0,'unsubmitted ranged replacement replayed after load');f.close()
report('PASS: Touch Calm/ranged Calm/Fear weaker/equal cross-ID matrix, exact queued replacement and current-load without native stacking/replay')

for _,resource in ipairs({'health','fatigue','magicka'})do
    f=fixture({spellId=id});f.cast(20);f.step(.25)
    assert(not f.owner.interface.onResolvedDamage({successful=false,damage={[resource]=100}}))
    assert(not f.owner.interface.onResolvedDamage({successful=true,damage={[resource]=0}}))
    assert(f.owner.interface.onResolvedDamage({successful=true,damage={[resource]=1}}));f.flush()
    assert(not f.owner.interface.isCalmed() and count(f)==0);near(f.xp[#f.xp],.25);f.close()
end
f=fixture({spellId=id});f.cast(20);f.step(.25);f.victim.health.current=99;f.step(.1)
assert(not state(f) and count(f)==0);near(f.xp[#f.xp],.25);f.close()
f=fixture({spellId=id});f.cast(20,'requiem:illusion:1');f.step(.2)
local owned=state(f).activeSpellId
f.sources.foreign={id=def.humanoidPayloadId,activeSpellId='foreign',caster=f.player,
    effects={{durationLeft=30}},calm=0}
f.cast(40,'requiem:illusion:2',true,touch);f.step(.1)
assert(not f.sources[owned] and f.sources.foreign and count(f)==2)
f.owner.engineHandlers.onInactive();f.flush();assert(f.sources.foreign and count(f)==1);f.close()
f=fixture({spellId=id});f.cast(20,'requiem:illusion:1');f.cast(1,'requiem:illusion:2',true,courage,30)
f.step(.1);assert(f.owner.interface.isCalmed() and f.owner.interface.isEncouraged() and count(f)==2)
local saved=f.owner.engineHandlers.onSave();reload(f)
assert(state(f).spellId==id and f.owner.engineHandlers.onSave().courage.sourceId==saved.courage.sourceId)
assert(f.owner.interface.onResolvedDamage({successful=true,damage={health=1}}));f.flush()
assert(not f.owner.interface.isCalmed() and f.owner.interface.isEncouraged() and count(f)==1);f.close()
report('PASS: ranged Calm actual damage/native Health break, exact foreign-source preservation and independent Courage current-save ownership')

-- A new public Calm ID does not create a second control XP stream.
f=ranged();f.impact(f.launch(false));f.step(1);near(f.rawXp,.1)
local earlier=f.lastHit.sourceId
f.cast(40,'requiem:illusion:2',true,touch);f.step(.5);near(f.rawXp,.15)
f.player.sendEvent(f.player,'RequiemIllusionEffectTimeXp',{spellId=id,target=f.victim,
    sourceId=earlier,totalSeconds=10});near(f.rawXp,.15)
local xpSave=f.xpReceiver.engineHandlers.onSave()
assert(xpSave.latest[f.victim.id..':control'].sequence==2 and not xpSave.latest[f.victim.id..':courage'])
f.xpReceiver.engineHandlers.onLoad(xpSave)
f.player.sendEvent(f.player,'RequiemIllusionEffectTimeXp',{spellId=touch,target=f.victim,
    sourceId='requiem:illusion:2',totalSeconds=.5});near(f.rawXp,.15)
f.close()
for _,fps in ipairs({30,60,144})do
    f=ranged();f.impact(f.launch(false))
    for _=1,30*fps do f.step(1/fps)end
    near(f.rawXp,3);assert(not state(f) and count(f)==0 and f.castXp==0);f.close()
end
for _,ending in ipairs({'source-loss','death','inactive','disabled-load','queued-fail'})do
    f=ranged()
    if ending=='queued-fail' then f.addFault=true end
    f.impact(f.launch(false))
    if ending=='source-loss' then f.step(.2);local owned=state(f).activeSpellId;f.sources[owned]=nil
        f.owner.engineHandlers.onUpdate(.1);near(f.rawXp,.02)
    elseif ending=='death' then f.victim.dead=true;f.step(.1)
    elseif ending=='inactive' then f.owner.engineHandlers.onInactive();f.flush();f.step(.1)
    elseif ending=='disabled-load' then reload(f);balance.illusion.enabled=false;f.step(.1);balance.illusion.enabled=true
    else f.step(.1)end
    assert(not state(f) and count(f)==0 and f.castXp==0,
        'cleanup '..ending..' retained state='..tostring(state(f))..' sources='..count(f))
    if ending~='source-loss' then near(f.rawXp,0)end
    f.close()
end
report('PASS: ranged/Touch same control XP ordering/current saves, exact30s expiry at30/60/144FPS, and source/death/inactive/disabled/native-failure cleanup without extra XP')
