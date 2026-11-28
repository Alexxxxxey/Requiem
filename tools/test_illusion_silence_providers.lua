-- Real native status getter and channel owners. Engine surfaces/payment receipts
-- are mocked; the provider eligibility, tick and cleanup bodies remain actual.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-7,debug.traceback(tostring(a)..' ~= '..tostring(b)))end
local balance=require('scripts.Requiem.balance_config')
local function reloadStatus()
    package.loaded['scripts.Requiem.casting_status_rules']=nil
    return require('scripts.Requiem.casting_status_rules')
end
local function detectFixture()
    package.loaded['scripts.Requiem.balance_config']=balance
    package.loaded['scripts.Requiem.casting_status_rules']=nil
    package.loaded['scripts.Requiem.channel_scroll_rules']=nil
    local prefix=assert(read('tools/test_channel_scroll_provider.lua'):match('^(.-)\nassert%(not scrollStart'))
    return assert(loadstring(prefix..[[
return {script=provider,api=api,source=source,magicka=magicka,effects=magnitude,I=I,
    selected=function(v)selected=v end,paused=function(v)paused=v end,
    snapshot=function()return {reads=statReads,costs=costCalls,selection=selectionReads,
        noise=noise,xp=xp,animation=animation,stops=stops}end}
]]))()
end
local id='requiem_alt_levitation'
local f=detectFixture();f.magicka.current=100;f.selected(id);f.effects.silence=1
local allowed,reason=f.api.canStart(id,true)
assert(not allowed and reason=='IllusionSilenceCastingBlocked')
assert(not f.api.setExternalActive(true,'channel-prepared',id))
assert(not f.api.isActive() and f.snapshot().reads==0 and f.snapshot().noise==0)
near(f.magicka.current,100);near(f.effects.levitate,5)
f.effects.silence=0;assert(f.api.setExternalActive(true,'channel-prepared',id))
f.script.engineHandlers.onUpdate(.25);near(f.magicka.current,99.5)
near(f.effects.levitate,6);local paid=f.magicka.current;local stopped=f.snapshot().stops
f.effects.silence=1;f.script.engineHandlers.onUpdate(1)
assert(not f.api.isActive() and not f.snapshot().animation and f.snapshot().stops==stopped+1)
near(f.magicka.current,paid);near(f.effects.levitate,5)
f.script.engineHandlers.onUpdate(1);near(f.magicka.current,paid)
f.effects.silence=0;f.script.engineHandlers.onUpdate(1)
assert(not f.api.isActive(),'Silence ending cannot automatically resume an interrupted channel')

-- Public preparation accepts the source argument; actual application still
-- requires the existing authenticated paid scroll receipt.
f=detectFixture();f.effects.silence=1;f.magicka.current=0;f.selected(nil)
assert(f.api.canStart(id,true,f.source))
assert(not f.api.setExternalActive(true,'channel-prepared',id,
    {castSource={kind='scroll',token=0,recordId=f.source.recordId}}))
assert(not f.api.setExternalActive(true,'channel-prepared',id,
    {castSource={kind='spell',token=f.source.token,recordId=f.source.recordId}}))
assert(f.api.setExternalActive(true,'channel-prepared',id,{castSource=f.source}))
for _,fps in ipairs({30,60,144})do
    for _=1,fps do f.script.engineHandlers.onUpdate(1/fps)end
    assert(f.api.isActive());near(f.effects.levitate,6)
end
local snapshot=f.snapshot()
assert(snapshot.reads==0 and snapshot.costs==0 and snapshot.selection==0 and snapshot.xp==0)
near(f.magicka.current,0)
f.api.setExternalActive(false,'release');near(f.effects.levitate,5)
assert(not f.api.isActive() and not f.snapshot().animation)

-- A source-switch callback may introduce Silence after the first eligibility
-- check. The second check must precede an incoming owned native modifier.
f=detectFixture();f.magicka.current=100;f.selected(id)
assert(f.api.setExternalActive(true,'channel-prepared',id))
local before=f.snapshot()
f.I.RequiemCastingController.channelStopped=function()f.effects.silence=1 end
assert(not f.api.setExternalActive(true,'channel-prepared',id))
assert(not f.api.isActive() and f.snapshot().noise==before.noise)
near(f.effects.levitate,5);near(f.magicka.current,100)
report('PASS: actual Detect/Levitation provider blocks foreign Silence before preparation and effects, stops before upkeep with exact foreign-effect preservation, no auto-resume; paid scrolls remain free/active at30/60/144FPS and forged sources fail; post-switch Silence race rechecked')

local function streamFixture()
    package.loaded['scripts.Requiem.balance_config']=balance
    local f={silence=0,emissions={},updates=0,resets=0,sounds=0,stops=0,xp=0,fighting=true}
    local actor={controls={},id='player'};actor.object=actor
    local Actor={activeEffects=function(o)assert(o==actor);return {getEffect=function(_,key)
        assert(key=='silence');return {magnitude=f.silence}end}end}
    package.loaded['openmw.types']={Actor=Actor,Player={CONTROL_SWITCH={Fighting=1},
        getControlSwitch=function()return f.fighting end,
        setControlSwitch=function(_,_,value)f.fighting=value end}}
    package.loaded['openmw.self']=actor
    package.loaded['openmw.core']={getSimulationTime=function()return 1 end,
        sound={playSoundFile3d=function()f.sounds=f.sounds+1 end,
            stopSoundFile3d=function()f.stops=f.stops+1 end}}
    package.loaded['openmw.interfaces']={SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},
        skillUsed=function()f.xp=f.xp+1 end}}
    package.loaded['scripts.Requiem.elemental_projectile_aim']={resolve=function()return {},{}end,
        resolveHitscan=function()return {},{}end}
    package.loaded['scripts.Requiem.elemental_stream_player']={
        emit=function(spell,origin,direction,count,token)f.emissions[#f.emissions+1]={token=token,count=count}end,
        emitHitscan=function(spell,origin,direction,count,token)f.emissions[#f.emissions+1]={token=token,count=count}end,
        stopHitscan=function()end,update=function()f.updates=f.updates+1 end,
        reset=function()f.resets=f.resets+1 end,resetStreams=function()f.resets=f.resets+1 end}
    reloadStatus();f.module=dofile('scripts/Requiem/stream_channel.lua')
    return f
end
for _,spell in ipairs({'requiem_icewind','requiem_lightning_ray'})do
    f=streamFixture();f.silence=1
    assert(not f.module.start(spell,false) and f.sounds==0 and f.fighting)
    f.silence=0;assert(f.module.start(spell,false));f.module.update(.1)
    assert(#f.emissions==1 and not f.fighting and f.updates==1)
    local token=f.emissions[1].token;f.silence=1;f.module.update(.1)
    assert(#f.emissions==1 and f.updates==1 and f.fighting and f.stops==1 and f.resets==1)
    f.module.hit({token=token});assert(f.xp==0,'a late interrupted-channel hit cannot award XP')
    f.silence=0;f.module.update(.5);assert(#f.emissions==1)
    assert(f.module.start(spell,false));f.module.update(.1)
    assert(#f.emissions==2 and f.emissions[2].token~=token)
    f.module.hit({token=f.emissions[2].token});assert(f.xp==1)
    f.module.stop('release');assert(f.fighting and f.stops==2)
end
report('PASS: actual projectile/hitscan stream starts and emission ticks check native Silence; interruption restores Fighting/sustain sound and cancels late XP without automatic resumption')

local telePrefix=assert(read('tools/test_telekinesis_player.lua'):match('^(.-)\nlocal function failed'))
local teleFactory=assert(loadstring(telePrefix..'\nreturn fixture'))()
local function teleFixture()
    package.loaded['scripts.Requiem.balance_config']=balance
    package.loaded['scripts.Requiem.casting_status_rules']=nil
    local t=teleFactory();t.silence=0
    package.loaded['openmw.types'].Actor.activeEffects=function(o)
        assert(o==t.player);return {getEffect=function(_,key)
            assert(key=='silence');return {magnitude=t.silence}end}
    end
    return t
end
f=teleFixture();f.silence=1
assert(not f.interface.setExternalActive(true,'channel-prepared'))
assert(f.rayCalls==0 and #f.animationStarts==0 and not f.interface.isActive());near(f.stat.current,100)
f.silence=0;f.phase='hold';assert(f.interface.setExternalActive(true,'channel-prepared'))
f.handlers.onFrame(.1);assert(#f.pulls==1 and f.interface.isEngaged());near(f.stat.current,99)
f.silence=1;local token=f.pulls[1].token
f.module.eventHandlers.RequiemTelekinesisPhysicsMissing({target=f.item,token=token})
assert(not f.interface.isActive() and #f.globalEvents==0 and #f.releases==1
    and f.releases[1].reason=='silence','late fallback cannot relocate an item after Silence')
f.handlers.onFrame(1);assert(#f.pulls==1 and #f.releases==1);near(f.stat.current,99)
f.silence=0;f.handlers.onFrame(1);assert(not f.interface.isActive())
f=teleFixture();f.phase='hold';assert(f.interface.setExternalActive(true,'channel-prepared'))
f.silence=1;f.handlers.onFrame(1)
assert(not f.interface.isActive() and #f.pulls==0 and #f.releases==1 and f.costCalls==0)
near(f.stat.current,100)
report('PASS: actual Telekinesis blocks acquisition, stops before first/next upkeep and pull, and rejects queued PhysicsMissing placement after Silence; one release, no auto-resume')

-- Extract the actual public request, state lifecycle and frame/tick functions,
-- as the existing Ward tests do. No copied Silence or Ward resolver.
package.loaded['scripts.Requiem.balance_config']=balance
local source=read('scripts/Requiem/reflect_channel_player.lua')
local function body(name,nextName)
    return assert(source:match('(local function '..name..'%b().-)\nlocal function '..nextName))
end
local activeBody=body('setActive','playWardBreakSound')
local staffProfileBody=body('staffProfile','snapshot')
local staffStoppedBody=body('staffStopped','takeStaffCredit')
local frameBody=body('onFrame','setExternalActive')
local requestBody=body('setExternalActive','onUpdate')
local tickBody=body('onUpdate','reset')
local profiles=require('scripts.Requiem.ward_profiles')
for _,provider in ipairs({'ward','ward2','reflect'})do
    local r={silence=0,magicka={current=100},sends={},starts=0,stops=0,guards=0,fighting=true}
    local actor={};actor.object=actor
    local Actor={activeEffects=function(o)assert(o==actor);return {getEffect=function(_,key)
        assert(key=='silence');return {magnitude=r.silence}end}end,
        isDead=function()return false end,stats={dynamic={magicka=function()return r.magicka end}}}
    package.loaded['openmw.types']={Actor=Actor}
    local status=reloadStatus();local env
    env=setmetatable({castingStatus=status,Actor=Actor,self=actor,active=false,externalRequested=false,
        balance=balance,I={},wardProfiles=profiles,actorAnimationValid=function()return true end,actorCanMaintain=function()return true end,lowerOrdinaryGuard=function()return true end,blockingReady=function()return false end,
        currentProvider=provider,requestedProvider=provider,requestedEmpowered=false,
        cfg=balance.reflectChannel,testCfg={},wardBreakLockout=0,wardBreakStaggerTimer=0,useActionBound=true,
        core={isWorldPaused=function()return r.paused end},ui={showMessage=function()end},L=function(k)return k end,
        number=function(v,d)return tonumber(v) or d or 0 end,normalizeProvider=profiles.provider,
        snapshot=function(p,e)local s=profiles.snapshot(p,100,false,e);s.baseUpkeep=s.upkeep;return s end,
        activeProfile=function()return profiles.definition(env.currentProvider)end,
        costRules={getChannelCost=function(_,rate)return rate end},
        removeGuard=function()r.guards=r.guards+1 end,blockWeaponAttacks=function()r.fighting=false end,
        restoreWeaponAttacks=function()r.fighting=true end,
        channelAnimationStart=function()r.starts=r.starts+1;return true end,
        channelAnimationStop=function(reason)assert(reason=='silence');r.stops=r.stops+1 end,
        startReflectVfx=function()end,removeReflectVfx=function()end,
        sendState=function()r.sends[#r.sends+1]=env.active end,
        neutralizeActorUse=function()end,updateReflectVisualCameraMode=function()end,
        requiemDebugEnabled=function()return false end},{__index=_G})
    local chunk=assert(loadstring(staffProfileBody..'\n'..staffStoppedBody..'\n'..activeBody..'\n'..frameBody..'\n'..requestBody..'\n'..tickBody..
        '\nreturn {request=setExternalActive,frame=onFrame,tick=onUpdate}'))
    setfenv(chunk,env);local api=chunk()
    r.silence=1;assert(not api.request(true,'channel-prepared',provider))
    assert(not env.active and not env.externalRequested and r.starts==0 and r.stops==0)
    r.silence=0;assert(api.request(true,'channel-prepared',provider));assert(env.active and not r.fighting)
    api.tick(.1);local paid=r.magicka.current;assert(paid<100)
    r.silence=1;api.tick(1)
    assert(not env.active and not env.externalRequested and r.fighting and r.stops==1
        and r.sends[#r.sends]==false);near(r.magicka.current,paid)
    api.frame();api.tick(1);assert(r.stops==1);near(r.magicka.current,paid)
    r.silence=0;api.frame();assert(not env.active,'cleared Silence cannot restart a stopped Ward')
    assert(api.request(true,'channel-prepared',provider));r.silence=1;api.frame()
    assert(not env.active and not env.externalRequested and r.stops==2);near(r.magicka.current,paid)
end
package.loaded['scripts.Requiem.balance_config']=balance
report('PASS: actual two Ward/Mirror request, native aggregate status, frame and final upkeep owners block/interrupt before payment; restore Fighting, publish inactive once and never resume automatically')
