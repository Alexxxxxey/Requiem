-- Real shared executor/camera aim/client/GLOBAL/SFP and typed Ward. Reuse
-- established engine fixture without replacing any production branch.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local source=assert(read('tools/test_illusion_calm_projectile_delivery.lua'):match('^(.-)\n%-%- Prepared uses'))
local old="local id='requiem_illusion_calm_target'"
local first,last=assert(source:find(old,1,true))
source=source:sub(1,first-1).."local id='requiem_illusion_sleep_target'"..source:sub(last+1)
source=source:gsub("perk=='requiem%.illusion%.emotional_manipulation'","perk=='requiem.illusion.mind_manipulation'",1)
local expose=[[
return {flight=flight,collision=collision,answer=answer,step=step,dispatch=dispatchLast,
 actor=actor,caster=caster,client=client,server=server,I=I,aim=aim,profile=profile,execute=execute,
 bank=bank,commits=commits,refunds=refunds,replies=replies,rays=rays,launches=launches,events=globalEvents,
 setPerk=function(value)ownedPerk=value end,setCamera=function(value)cameraMode=value end,
 setPaused=function(value)paused=value end,setBlocked=function(value)blockedAim=value end,
 setLaunchFailure=function(value)launchFailure=value end,
 snapshot=function()return {magicka=magicka,reserves=reserveCalls,direct=directPayments,xp=xp,noise=noise,native=nativePayloads,vfx=hitVfx}end}
]]
local f=assert(loadstring(source..'\n'..expose))()
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local id='requiem_illusion_sleep_target'
for _,route in ipairs({'ready','quick'})do
    local before=f.snapshot();local bolt,data,token=f.flight(id,false,route)
    near(before.magicka-f.snapshot().magicka,50)
    assert(#f.rays==0 and data.target==nil and next(f.bank)==nil and #f.refunds==0 and f.snapshot().direct==0)
    assert(f.commits[#f.commits].source=='targeted-projectile-launched')
    if route=='ready' then assert(f.commits[#f.commits].token==token)end
    local launch=f.launches[#f.launches]
    assert(launch.spellId==id..'_projectile' and launch.isFree and launch.unreflectable and not launch.bounceEnabled
        and not launch.piercing and launch.castSound=='' and launch.muteCastVfx and launch.area==0)
    near(launch.startPos.z,120);near(launch.direction.y,1)
    local commits=#f.commits;f.answer(data,'PROJECTILE_LAUNCHED');assert(#f.commits==commits)
    f.step(3);assert(#f.refunds==0,'accepted flight cannot revert to the old2s refund')
    local moving=f.actor('actual-moving-recipient','creature','living',3000)
    f.collision(bolt,moving);assert(#moving.events==1 and moving.events[1].name=='RequiemIllusionControlHit')
    local hit=moving.events[1].data
    assert(hit.attacker==f.caster and hit.spellId==id and hit.token==data.token)
    near(hit.power,30);near(hit.durationSeconds,30);near(hit.wardPower,50)
    f.collision(bolt,moving);f.answer(data,'SPENT','target-in-combat')
    assert(#moving.events==1 and #f.commits==commits and #f.refunds==0 and f.snapshot().xp==0)
end
f.setPerk(true);local before=f.snapshot();local bolt,data=f.flight(id,true,'quick')
near(before.magicka-f.snapshot().magicka,75)
f.setPerk(false);f.caster.illusionBase=0
local target=f.actor('snapshot-recipient','npc','living',850);f.collision(bolt,target)
near(target.events[1].data.power,120);near(target.events[1].data.wardPower,75);near(target.events[1].data.durationSeconds,30)
f.caster.illusionBase=100
for _,miss in ipairs({'wall','empty','dead','foreign-space','expiry','load'})do
    local refunds=#f.refunds;local commits=#f.commits
    bolt,data=f.flight()
    if miss=='expiry' then f.server.eventHandlers.MagExp_ProjectileExpired({projectileId=bolt})
    elseif miss=='load' then
        local save=f.server.engineHandlers.onSave();f.client.engineHandlers.onLoad();f.server.engineHandlers.onLoad(save)
        local n=#target.events;f.collision(bolt,target);assert(#target.events==n)
    elseif miss=='empty' then f.collision(bolt,nil)else
        local hit=miss=='wall' and {isValid=function()return true end} or f.actor(miss)
        if miss=='dead' then hit.dead=true elseif miss=='foreign-space' then hit.sameSpace=false end
        f.collision(bolt,hit);assert(not hit.events or #hit.events==0)
    end
    assert(#f.refunds==refunds and #f.commits==commits+1 and next(f.bank)==nil and f.snapshot().xp==0,miss)
end
for _,failure in ipairs({'missing-sfp','nil-launch','false-launch','throw-launch','nil-aim','throw-aim','missing-aim','wall-aim'})do
    local oldMagExp,oldAim=f.I.MagExp,f.aim.resolveBolt
    local launchCount,refunds,events=#f.launches,#f.refunds,#f.events;before=f.snapshot()
    if failure=='missing-sfp' then f.I.MagExp=nil
    elseif failure=='nil-launch' then f.setLaunchFailure(true)
    elseif failure=='false-launch' then f.setLaunchFailure('false')
    elseif failure=='throw-launch' then f.setLaunchFailure('throw')
    elseif failure=='nil-aim' then f.aim.resolveBolt=function()return nil end
    elseif failure=='throw-aim' then f.aim.resolveBolt=function()error('camera unavailable')end
    elseif failure=='missing-aim' then f.aim.resolveBolt=nil
    else f.setBlocked(true)end
    assert(f.execute(id,f.profile,'quick',false,f.profile.empowered,nil,nil))
    if #f.events>events then f.dispatch()end
    near(f.snapshot().magicka,before.magicka)
    assert(#f.launches==launchCount and #f.refunds==refunds+1 and next(f.bank)==nil,failure)
    f.I.MagExp=oldMagExp;f.aim.resolveBolt=oldAim;f.setLaunchFailure(false);f.setBlocked(false)
end
assert(f.snapshot().xp==0 and f.snapshot().native==0 and f.snapshot().vfx==0)
report('PASS: ranged Sleep real Quick/prepared executor, reticle/no target lock, exact50/75 bank once, frozen Mind120, actual collision/launch misses spent/current load, preflight refund once and no native payload/cast XP')

-- The public SFP carrier skips its own native Ward; gameplay Ward receives
-- one typed mental payload with explicit50power, then the victim owns MR/absorb.
local wardSource=read('scripts/Requiem/reflect_channel_global.lua')
local body=assert(wardSource:match('(local function handleOwnedElementalWardCheck%b().-)\nlocal function handleMagicHit'))
local defender,attacker=f.actor('ward-player','player'),f.actor('ward-attacker')
local consumed,provider,block=0,'ward',true
local types=package.loaded['openmw.types']
types.Weapon=types.Weapon or {TYPE={}} -- Shared Ward's contact classifier only.
types.Actor.activeEffects=function()error('typed Ward cannot own MR/absorption')end
local env=setmetatable({balance=balance,types=types,state={active=true,player=defender},cfg={debugLogging=false},
    handledOwnedElemental={},handledOwnedElementalOrder={},sameObject=function(a,b)return a==b end,
    providerName=function()return provider end,
    consumeWardPowerForSpell=function(spell,power)
        assert(spell==id and power.attacker==attacker and power.requiemOwnedMagicPower==50)
        consumed=consumed+1;return block,50,10,0
    end},{__index=_G})
local make=assert(loadstring(body..'\nreturn handleOwnedElementalWardCheck'));setfenv(make,env);local ward=make()
local function request(sequence)
    return {target=defender,attacker=attacker,spellId=id,sourceId='requiem:illusion:'..sequence,
        power=60,durationSeconds=30,wardPower=50,token=sequence}
end
ward(request(1));ward(request(1))
assert(consumed==1 and #defender.events==0 and #attacker.events==1 and attacker.events[1].data.result=='SPENT')
provider='reflect';ward(request(2))
assert(consumed==2 and #defender.events==0 and #attacker.events==3)
local returned=attacker.events[2].data
assert(attacker.events[2].name=='RequiemIllusionControlHit' and returned.reflected
    and returned.attacker==defender and returned.sourceId=='requiem:illusion:2:ward-return' and returned.token==nil)
near(returned.power,60);near(returned.durationSeconds,30)
block=false;ward(request(3));assert(consumed==3 and #defender.events==1)
assert(defender.events[1].data.wardChecked and defender.events[1].data.wardBroke)
for _,kind in ipairs({'npc','creature'})do
    local recipient=f.actor('typed-'..kind,kind);local incoming=request('forward-'..kind);incoming.target=recipient
    ward(incoming);assert(consumed==3 and #recipient.events==1 and recipient.events[1].data.wardChecked)
end
report('PASS: actual ranged Sleep typed Ward50 block/pass and Mirror one return/dedup, NPC+Creature forward, no Ward-local MR/absorption/native payload')
