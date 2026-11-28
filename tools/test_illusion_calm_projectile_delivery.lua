-- Real prepared executor -> client -> GLOBAL/SFP transport and transaction
-- lifecycle. Engine flight is mocked; victim defenses/time XP have another model.
local report=print
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local V={};V.__index=V
local function vec(x,y,z)return setmetatable({x=x or 0,y=y or 0,z=z or 0},V)end
function V.__add(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function V.__sub(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
function V.__mul(a,b)return vec(a.x*b,a.y*b,a.z*b)end
function V:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
function V:dot(b)return self.x*b.x+self.y*b.y+self.z*b.z end
function V:normalize()return self*(1/self:length())end
local cell={isInSameSpace=function(_,a)return a.sameSpace~=false end}
local function actor(id,kind,category,distance)
    return {id=id,recordId=id,kind=kind or 'npc',category=category or 'living',
        cell=cell,position=vec(0,distance or 100,0),events={},
        isValid=function(a)return a.valid~=false end,
        sendEvent=function(a,name,data)a.events[#a.events+1]={name=name,data=data}end}
end
local caster=actor('player','player','living',0)
caster.illusionBase=100
local self={object=caster,position=caster.position,
    getBoundingBox=function()return {halfSize=vec(20,20,70)}end}
local facing=vec(0,1,0)
self.rotation=setmetatable({},{__mul=function()return facing end})
local eye=vec(0,-20,120)
local viewInverse=setmetatable({},{__mul=function(_,v)return eye+vec(v.x,-v.z,v.y)end})
local cameraMode,blockedAim=1,false
local camera={MODE={FirstPerson=1},getMode=function()return cameraMode end,
    getViewTransform=function()return {inverse=function()return viewInverse end}end,
    getPosition=function()return eye end,viewportToWorldVector=function()return vec(0,1,0)end}
local globalEvents,rays,messages,launches,replies,commits,refunds={},{},{},{},{},{},{}
local bank,reserveCalls,directPayments={},0,0
local magicka=10000
local ownedPerk,paused,launchFailure=false,false,false
local noise,xp,nativePayloads,hitVfx=0,0,0,0
local I={}
local core={isWorldPaused=function()return paused end,l10n=function()return function(k)return k end end,
    sendGlobalEvent=function(name,data)globalEvents[#globalEvents+1]={name=name,data=data}end,
    magic={effects={records={}}}}
local function ref(a)return a.object or a end
local types={Actor={objectIsInstance=function(a)return a and ref(a).kind~=nil end,
    isDead=function(a)return ref(a).dead==true end,
    activeSpells=function()return {add=function()nativePayloads=nativePayloads+1 end}end},
    Player={objectIsInstance=function(a)return a and ref(a).kind=='player'end},
    NPC={objectIsInstance=function(a)return a and (ref(a).kind=='npc' or ref(a).kind=='player')end},
    Creature={objectIsInstance=function(a)return a and ref(a).kind=='creature'end},
    Static={record=function()return nil end}}
package.loaded['openmw.core']=core;package.loaded['openmw.self']=self
package.loaded['openmw.animation']={}
package.loaded['openmw.types']=types;package.loaded['openmw.interfaces']=I
package.loaded['openmw.util']={vector2=function()return {}end,vector3=vec}
package.loaded['openmw.camera']=camera
package.loaded['openmw.nearby']={castRay=function()return {hit=blockedAim}end,
    asyncCastRenderingRay=function(callback,from,to)rays[#rays+1]={callback=callback,from=from,to=to}end}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
package.loaded['openmw.ui']={showMessage=function(k)messages[#messages+1]=k end}
package.loaded['openmw.world']={vfx={spawn=function()hitVfx=hitVfx+1 end}}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.elemental_stream_player']={reset=function()end,update=function()end}
package.loaded['scripts.Requiem.restoration_perks']={healingSpell=function()return false end}
package.loaded['scripts.Requiem.channel_scroll_rules']={byRecord=function()return nil end,
    restorationDefinition=function()return nil end}
package.loaded['scripts.Requiem.knock']={}
package.loaded['scripts.Requiem.mobility_spells']={update=function()end,reset=function()end,
    apply=function()return {result='APPLIED'}end}
package.loaded['scripts.Requiem.restoration_healing']={canReceiveHealing=function(a)return a.category=='living'end}
package.loaded['scripts.Requiem.restoration_aura_state']={}
package.loaded['scripts.Requiem.detection_actor']={classify=function(a)return ref(a).category end}
package.loaded['scripts.Requiem.illusion_rules']={baseSkill=function(a)return ref(a).illusionBase or 0 end}
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local id='requiem_illusion_calm_target'
local touch='requiem_illusion_calm_touch'
local burden='requiem_alt_burden'
local profile=assert(profiles.get(id))
assert(profile.delivery=='projectile' and profile.projectileAim=='reticle'
    and profile.projectileCommitOnLaunch and profile.deferTargetCost and profile.effectTimeXp)
local function price(spell,multiplier)
    local def=balance.illusion.controls[spell]
    return (def and def.baseCost or 20)*(multiplier or 1)
end
I.RequiemMagicCostTransaction={
    reserveDirectCast=function(spell,multiplier)
        reserveCalls=reserveCalls+1
        local token='reservation:'..reserveCalls
        local amount=price(spell,multiplier)
        bank[token]={spell=spell,amount=amount};magicka=magicka-amount
        return true,token,amount
    end,
    commitDirectReservation=function(token,spell,source)
        assert(bank[token] and bank[token].spell==spell,'only the exact live bank can commit')
        commits[#commits+1]={token=token,source=source};bank[token]=nil;return true
    end,
    refundDirectReservation=function(token,reason)
        assert(bank[token],'spent/duplicate bank must never refund')
        refunds[#refunds+1]={token=token,reason=reason}
        magicka=magicka+bank[token].amount;bank[token]=nil;return true
    end,
    commitDirectCast=function(spell,multiplier)
        directPayments=directPayments+1;magicka=magicka-price(spell,multiplier);return true
    end,
}
I.RequiemActorPerks={isActive=function(perk)
    return ownedPerk and perk=='requiem.illusion.emotional_manipulation'
end}
I.RequiemSpellNoise={emitCast=function()noise=noise+1 end}
I.SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function()xp=xp+1 end}
local sfp={launchSpell=function(data)
    if launchFailure=='throw' then error('unavailable transport')end
    if launchFailure=='false' then return false end
    if launchFailure then return nil end
    launches[#launches+1]=data;return {id='projectile:'..#launches}
end}
I.MagExp=sfp
local client=dofile('scripts/Requiem/targeted_spells_player.lua')
I.RequiemTargetedSpells=client.interface
caster.sendEvent=function(_,name,data)
    assert(name=='RequiemTargetedSpellResult')
    replies[#replies+1]=data;client.eventHandlers.RequiemTargetedSpellResult(data)
end
local server=dofile('scripts/Requiem/targeted_spells_global.lua')
local aim=require('scripts.Requiem.elemental_projectile_aim')

-- Extract the actual release executor and its transaction helpers. The test
-- changes no production branch and supplies only engine/controller UI services.
local controllerSource=read('scripts/Requiem/casting_controller_player.lua')
local costHelpers=assert(controllerSource:match('(local function reserveDirectMagicCost%b().-)\nlocal function prepareMagicCost'))
local directHelper=assert(controllerSource:match('(local function commitDirectMagicCost%b().-)\nlocal function executeProfiledRelease'))
local executor=assert(controllerSource:match('(local function executeProfiledRelease%b().-)\nlocal function'))
local env=setmetatable({I=I,profiles=profiles,balance=balance,cfg=balance.magicCasting,
    number=function(v,f)return tonumber(v) or f or 0 end,
    playPreparedReleaseSound=function()end,setCastMode=function()end,
    requiemDebugEnabled=function()return false end,
},{__index=_G})
local make=assert(loadstring(costHelpers..'\n'..directHelper..'\n'..executor..'\nreturn executeProfiledRelease'))
setfenv(make,env);local execute=make()
local function dispatchLast()
    local event=globalEvents[#globalEvents]
    assert(event and event.name=='RequiemTargetedSpellCast')
    server.eventHandlers.RequiemTargetedSpellCast(event.data)
    return event.data
end
local function flight(spell,empowered,route)
    spell=spell or id;route=route or 'quick'
    local p=profiles.get(spell)
    local token
    if route=='ready' then
        local _,reserved=I.RequiemMagicCostTransaction.reserveDirectCast(spell,
            empowered and p.empowered.magickaMultiplier or 1)
        token=reserved
    end
    local before=#globalEvents
    assert(execute(spell,p,route,empowered,p.empowered,token,nil))
    assert(#globalEvents==before+1,'flight must dispatch without an aimed actor ray')
    local data=dispatchLast()
    return 'projectile:'..#launches,data,token
end
local function collision(projectile,target)
    server.eventHandlers.MagExp_ProjectileCollision({projectileId=projectile,hitObject=target,
        hitPos=target and target.position})
end
local function answer(data,result,reason)
    caster:sendEvent('RequiemTargetedSpellResult',{token=data.token,result=result,reason=reason})
end
local function step(dt)client.engineHandlers.onUpdate(dt);server.engineHandlers.onUpdate(dt)end

-- Prepared uses its one existing bank; Quick reserves one on release. Both
-- commit only once the GLOBAL transport accepted its inert carrier.
local beforeMagicka=magicka
local projectile,data,preparedToken=flight(id,false,'ready')
near(beforeMagicka-magicka,35)
assert(commits[#commits].token==preparedToken and commits[#commits].source=='targeted-projectile-launched')
assert(next(bank)==nil and #refunds==0 and directPayments==0 and xp==0 and #rays==0)
assert(data.target==nil and #replies==1 and replies[1].result=='PROJECTILE_LAUNCHED')
local launch=launches[#launches]
assert(launch.spellId==id..'_projectile' and launch.isFree and launch.unreflectable
    and launch.castSound=='' and launch.muteCastVfx and launch.area==0
    and not launch.bounceEnabled and not launch.piercing)
local aim=require('scripts.Requiem.elemental_projectile_aim')
local hand,direction=aim.resolveBolt(false,profile,false)
assert((launch.startPos-hand):length()<1e-5 and (launch.direction-direction):length()<1e-5)
assert(launch.startPos.x<eye.x,'free left palm must supply the actual GLOBAL/SFP origin')
local commitCount=#commits
answer(data,'PROJECTILE_LAUNCHED');assert(#commits==commitCount and #messages==0 and xp==0)

-- No two-second refund. A different moving actor beyond Touch/ray range is
-- selected only at collision; caster skill/perk are frozen at the release.
step(3)
assert(#refunds==0)
local moving=actor('moving-target','creature','living',3000)
collision(projectile,moving)
assert(#moving.events==1 and moving.events[1].name=='RequiemIllusionControlHit')
local hit=moving.events[1].data
near(hit.power,20);near(hit.durationSeconds,30);near(hit.wardPower,35)
assert(hit.attacker==caster and hit.spellId==id and hit.token==data.token)
answer(data,'SPENT','resisted')
assert(messages[#messages]=='IllusionControlResisted' and #commits==commitCount and #refunds==0 and xp==0)
collision(projectile,moving);answer(data,'APPLIED')
assert(#moving.events==1 and #commits==commitCount and xp==0 and hitVfx==0 and nativePayloads==0)

ownedPerk=true
beforeMagicka=magicka;projectile,data=flight(id,true,'quick')
near(beforeMagicka-magicka,52.5)
ownedPerk=false;caster.illusionBase=0
collision(projectile,moving);hit=moving.events[#moving.events].data
near(hit.power,80);near(hit.wardPower,52.5);near(hit.durationSeconds,30)
answer(data,'SPENT','absorbed');assert(messages[#messages]=='IllusionControlAbsorbed' and xp==0)
caster.illusionBase=100

-- First-person uses the rendered reticle; third-person uses actor orientation
-- even if the camera was orbited behind the character. No homing/target lock.
cameraMode=2;facing=vec(.6,0,.8)
projectile,data=flight();launch=launches[#launches]
hand,direction=aim.resolveBolt(false,profile,false)
assert((launch.startPos-hand):length()<1e-5 and (launch.direction-direction):length()<1e-5)
assert(launch.direction.x>.59 and launch.direction.z>.79,'actor direction survives camera orbit')
cameraMode=1;facing=vec(0,1,0)
server.eventHandlers.MagExp_ProjectileExpired({projectileId=projectile})

-- Launched wall/empty/category/dead/foreign-space hits always stay spent; no
-- late target feedback may resurrect a bank, award cast XP, or double apply.
local wall={isValid=function()return true end}
for _,target in ipairs({wall,actor('undead','creature','undead'),actor('dead'),actor('other-space')})do
    if target.recordId=='dead' then target.dead=true end
    if target.recordId=='other-space' then target.sameSpace=false end
    local beforeRefund=#refunds
    projectile,data=flight();collision(projectile,target)
    assert(#refunds==beforeRefund and next(bank)==nil)
    assert(not target.events or #target.events==0)
end
projectile,data=flight();collision(projectile,nil)
assert(replies[#replies].result=='MISS' and next(bank)==nil)
projectile,data=flight();server.eventHandlers.MagExp_ProjectileExpired({projectileId=projectile})
assert(replies[#replies].result=='MISS' and next(bank)==nil)

-- World pause freezes both flight/result timeout. Timeout covers the complete
-- configured flight plus native confirmation, then forgets final replies.
projectile,data=flight()
paused=true;step(100);paused=false
collision(projectile,moving);answer(data,'SPENT','ward-blocked')
assert(messages[#messages]=='IllusionControlWardBlocked')
projectile,data=flight()
local timeout=math.max(balance.magicCasting.targeted.resultTimeout,
    balance.magicCasting.projectiles.maxLifetime+balance.magicCasting.projectiles.completionGrace
        +balance.magicCasting.targeted.nativeApplicationTimeout)
client.engineHandlers.onUpdate(timeout-.1)
local beforeMessages=#messages
answer(data,'SPENT','stronger-active')
assert(#messages==beforeMessages+1 and messages[#messages]=='IllusionControlStrongerActive')
server.eventHandlers.MagExp_ProjectileExpired({projectileId=projectile})
projectile,data=flight();client.engineHandlers.onUpdate(timeout+.1)
beforeMessages=#messages;answer(data,'SPENT','resisted')
assert(#messages==beforeMessages and next(bank)==nil)
server.engineHandlers.onUpdate(timeout+.1)
local beforeHits=#moving.events
collision(projectile,moving);assert(#moving.events==beforeHits)

-- Current load removes transient ownership; restored SFP carriers are inert,
-- banks already committed stay spent, and stale launch/final replies disappear.
projectile,data=flight();local saved=server.engineHandlers.onSave()
beforeHits=#moving.events;local beforeRefund=#refunds
client.engineHandlers.onLoad();server.engineHandlers.onLoad(saved)
collision(projectile,moving);answer(data,'PROJECTILE_LAUNCHED');answer(data,'APPLIED')
assert(#moving.events==beforeHits and #refunds==beforeRefund and next(bank)==nil and xp==0)

-- Failure before an accepted launch refunds exactly once. The real guarded
-- reticle resolver includes near-wall failure; missing/throwing APIs also fail.
for _,failure in ipairs({'missing-sfp','nil-launch','false-launch','throw-launch','nil-aim','throw-aim','missing-aim','wall-aim'})do
    local oldMagExp,oldAim=I.MagExp,aim.resolveBolt
    local beforeEvents,beforeLaunches=#globalEvents,#launches
    beforeRefund=#refunds;beforeMagicka=magicka
    if failure=='missing-sfp' then I.MagExp=nil
    elseif failure=='nil-launch' then launchFailure=true
    elseif failure=='false-launch' then launchFailure='false'
    elseif failure=='throw-launch' then launchFailure='throw'
    elseif failure=='nil-aim' then aim.resolveBolt=function()return nil end
    elseif failure=='throw-aim' then aim.resolveBolt=function()error('bad view')end
    elseif failure=='missing-aim' then aim.resolveBolt=nil
    elseif failure=='wall-aim' then blockedAim=true end
    assert(execute(id,profile,'quick',false,profile.empowered,nil,nil))
    if #globalEvents>beforeEvents then dispatchLast()end
    assert(#launches==beforeLaunches and #refunds==beforeRefund+1 and next(bank)==nil)
    near(magicka,beforeMagicka)
    I.MagExp=oldMagExp;aim.resolveBolt=oldAim;launchFailure=false;blockedAim=false
end

-- Invalid frozen snapshots are refused before launching/allocating a source;
-- an unacknowledged queued request is still refundable on reset/timeout.
client.interface.release(id,false,'manual-bank') -- provide an exact bank below before dispatch
bank['manual-bank']={spell=id,amount=35};magicka=magicka-35
data=globalEvents[#globalEvents].data;data.illusionControlPower.power=0/0
local beforeLaunches=#launches;beforeRefund=#refunds
dispatchLast();assert(#launches==beforeLaunches and #refunds==beforeRefund+1)
for _,cleanup in ipairs({'reset','timeout'})do
    local _,token=I.RequiemMagicCostTransaction.reserveDirectCast(id,1)
    client.interface.release(id,false,token)
    if cleanup=='reset' then client.engineHandlers.onLoad()
    else client.engineHandlers.onUpdate(balance.magicCasting.targeted.resultTimeout+.1)end
    assert(refunds[#refunds].token==token and next(bank)==nil)
end

-- Touch retains its original hit-dependent bank lifecycle and strict reach.
local _,token=I.RequiemMagicCostTransaction.reserveDirectCast(touch,1)
client.interface.release(touch,false,token)
assert(bank[token] and rays[#rays])
rays[#rays].callback({hitObject=moving,hitPos=moving.position});dispatchLast()
assert(refunds[#refunds].token==token and replies[#replies].result=='OUT_OF_RANGE')
local close=actor('close')
_,token=I.RequiemMagicCostTransaction.reserveDirectCast(touch,1)
client.interface.release(touch,false,token)
rays[#rays].callback({hitObject=close,hitPos=close.position});data=dispatchLast()
assert(bank[token] and close.events[#close.events].name=='RequiemIllusionControlHit')
answer(data,'SPENT','resisted');assert(commits[#commits].token==token and next(bank)==nil)

-- Burden receives no launch ACK and now shares first-person reticle aim. A
-- forged ACK for a profile without the opt-in must not consume its bank.
cameraMode=1
projectile,data=flight(burden,false,'ready')
assert(replies[#replies].result~='PROJECTILE_LAUNCHED' or replies[#replies].token~=data.token)
hand,direction=aim.resolveBolt(false,profiles.get(burden),false)
assert((launches[#launches].startPos-hand):length()<1e-5)
assert(commits[#commits].source=='ready-release')
server.eventHandlers.MagExp_ProjectileExpired({projectileId=projectile})
_,token=I.RequiemMagicCostTransaction.reserveDirectCast(burden,1)
client.interface.release(burden,false,token);data=globalEvents[#globalEvents].data
answer(data,'PROJECTILE_LAUNCHED');assert(bank[token])
client.engineHandlers.onUpdate(balance.magicCasting.targeted.resultTimeout+.1)
assert(refunds[#refunds].token==token and next(bank)==nil)
assert(xp==0 and nativePayloads==0,'mental launch/miss never gives native payload or cast XP')
report('PASS: actual prepared/Quick executor, hand/reticle aim, launch-bank ACK once, frozen power, real collision target beyond Touch, >2s feedback, miss/category failure spent, pause/expiry/current load/timeout, preflight refunds, Touch/payment retained and Burden first-person reticle')

-- Every catalogued inert carrier reaches its typed mental/targeted Ward owner,
-- without an earlier SFP debit, veto or reflection of the carrier itself.
local wardSource=read('scripts/Requiem/reflect_channel_global.lua')
local wardBody=assert(wardSource:match('(local function handleSfpCollision%b().-)\n%-%- Requiem%-owned'))
local onHitEnchantment=assert(wardSource:match('(local function isOnHitEnchantment%b().-)\nlocal function canReflect'))
local defender=actor('ward-player','player')
local attacker=actor('foreign-caster')
local consumed,vetoed,canceled,reflected=0,0,0,0
local provider='ward'
local wardI={MagExp={cancelSpell=function()canceled=canceled+1 end}}
local wardEnv=setmetatable({core=core,state={active=true,player=defender},cfg=balance.reflectChannel,
    castProfiles=profiles,I=wardI,handledSfp={},handledSfpOrder={},reflectedSfp={},
    sameObject=function(a,b)return a==b end,
    recordId=function(a)return a and a.id end,
    sfpProjectileKey=function(data)return data.projectileId end,
    consumeWardPowerForSpell=function()consumed=consumed+1;return true end,
    armSfpVetoToken=function()vetoed=vetoed+1 end,
    queuePlayerProtectionCheck=function()end,
    providerName=function()return provider end,
    emitReflected=function()reflected=reflected+1 end,
    requiemDebugEnabled=function()return false end,
},{__index=_G})
make=assert(loadstring(onHitEnchantment..'\n'..wardBody..'\nreturn handleSfpCollision'))
setfenv(make,wardEnv);local ward=make()
for _,source in ipairs({'collision','magic-hit'})do
    for _,spell in ipairs({id,burden,'requiem_conj_banish_daedra','requiem_conj_command_daedra'})do
        ward({spellId=spell..'_projectile',attacker=attacker,hitObject=defender,
            projectileId=spell,projectile={id=spell}},source)
        ward({spellId=string.upper(spell..'_projectile'),attacker=attacker,target=defender,
            projectileId=spell..'-upper',projectile={id=spell..'-upper'}},source)
    end
end
assert(consumed==0 and vetoed==0 and canceled==0 and reflected==0 and next(wardEnv.handledSfp)==nil)
for n,spell in ipairs({'foreign_bolt',touch..'_projectile',id..'_projectile_extra'})do
    local event={spellId=spell,attacker=attacker,hitObject=defender,projectileId='foreign:'..n,
        projectile={id='foreign:'..n}}
    ward(event,'collision');ward(event,'collision')
    assert(consumed==n and vetoed==n and canceled==n,'ordinary SFP Ward and dedup must remain')
end
provider='reflect'
ward({spellId='foreign_reflectable',attacker=attacker,hitObject=defender,
    projectileId='mirror',projectile={id='mirror'}},'collision')
assert(consumed==4 and vetoed==4 and canceled==4 and reflected==1)
ward({spellId=id..'_projectile',attacker=attacker,hitObject=defender,
    projectileId='mental-mirror',projectile={id='mental-mirror'}},'collision')
assert(consumed==4 and vetoed==4 and canceled==4 and reflected==1)
report('PASS: actual SFP Ward/Mirror bypass for trusted inert mental/Burden/Daedra carriers; foreign and invalid Touch suffixes retain native dedup/block/reflection')
