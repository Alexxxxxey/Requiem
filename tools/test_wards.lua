local profiles=require('scripts.Requiem.ward_profiles')
local function near(a,b)assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b))end
package.loaded['openmw.core']={}
local ownedWardRules=require('scripts.Requiem.ward_power')
for _,power in ipairs({4,7,8})do
    local resolved,details=ownedWardRules.sourcePower('requiem_stream_segment',
        {requiemOwnedElementalPower=power},{incomingPowerScale=1})
    near(resolved,power);assert(details.sourceType=='requiem-owned')
end
for i,id in ipairs({'ward','ward2','reflect'})do
 local base=({20,60,200})[i];local upkeep=({12,20,8})[i]
 for _,skill in ipairs({0,50,75,100,150})do
  for _,perk in ipairs({false,true})do for _,emp in ipairs({false,true})do
   local p=profiles.snapshot(id,skill,perk,emp);local t=math.max(0,math.min(1,(skill-50)/50))
   near(p.maxPower,base*(perk and 1.15+.2*t or 1)*(emp and 1.5 or 1))
   near(p.refundFraction,perk and .1+.15*t or 0)
   near(p.upkeep,upkeep*(perk and .95-.1*t or 1)*(emp and 1.5 or 1))
   near(p.physicalDR,(emp and {65,80,80}or{50,65,75})[i])
  end end
 end
end
local f=assert(io.open('scripts/Requiem/reflect_channel_global.lua'));local src=f:read('*a');f:close()
local chunk=assert(src:match('(local function resetWardPower.-)\n%-%- OpenMW 0.51'))
local stat={current=0,base=100,modifier=0};local events={}
local env=setmetatable({state={active=true,snapshot=profiles.snapshot('reflect',100,true,true)},
 wardPowerCurrent=0,wardRechargeDelay=0,wardCfg={initialPower=0,chargePerSecond=200,rechargeDelaySeconds=.75},cfg={},
 providerProfile=function()return {}end,types={Actor={stats={dynamic={magicka=function()return stat end}}}},
 wardPowerRules={sourcePower=function(_,d)return d.power,{}end},
 number=function(v,f)return tonumber(v)or f or 0 end,
 wardMaxPower=function()return 405 end,publishWardPowerHud=function()end,
 providerName=function()return 'reflect'end,
},{__index=_G})
env.state.player={sendEvent=function(_,name,data)if name=='RequiemWardMagickaRefund' then stat.current=math.min(stat.base+stat.modifier,stat.current+data.amount) else events[#events+1]={name,data} end end}
local fn=assert(loadstring(chunk..'\nreturn {reset=resetWardPower,update=updateWardPower,hit=consumeWardPowerForSpell}'));setfenv(fn,env);local api=fn()
api.reset('start');near(env.wardPowerCurrent,0);api.update(405/200);near(env.wardPowerCurrent,405)
assert(api.hit('attack',{power=200}));near(env.wardPowerCurrent,205);near(stat.current,50)
api.update(.75);near(env.wardPowerCurrent,205)
assert(not api.hit('attack',{power=220}));near(stat.current,50);assert(not env.state.active)
assert(events[1][1]=='RequiemReflectWardBreak')
env.state.active=true;api.reset('restart');near(env.wardPowerCurrent,0);api.update(405/200);near(env.wardPowerCurrent,405)
stat.current=95;assert(api.hit('attack',{power=40}));near(stat.current,100);near(env.wardPowerCurrent,365)
stat.current=0;assert(api.hit('attack',{power=40}));near(stat.current,10)
env.wardPowerCurrent=20;assert(not api.hit('attack',{power=40}));near(stat.current,10)
for _,base in ipairs({20,60,200})do
 env.state.active=true;env.state.snapshot.refundFraction=0;env.wardPowerCurrent=base
 local hit=base==200 and 80 or base/2
 assert(api.hit('attack',{power=hit}));assert(api.hit('attack',{power=hit}))
 assert(not api.hit('attack',{power=hit}));assert(not env.state.active)
end
for _,fps in ipairs({30,60,144})do
 env.state.active=true;env.wardPowerCurrent=100;env.wardRechargeDelay=.75
 for n=1,fps do api.update(1/fps)end
 near(env.wardPowerCurrent,150)
end
print('PASS: all ward profiles, skill clamps50/75/100, empowered WP/upkeep/DR, empty start, charge/regen/delay30/60/144FPS, remaining-WP break, refund/cap/no-break-refund, restart')
-- Execute the actual upkeep owner at different frame rates and exhaustion.
local function read(p)local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
local player=read('scripts/Requiem/reflect_channel_player.lua')
local tick=assert(player:match('(local function onUpdate%b().-)\nlocal function reset'))
local stopped
local penv=setmetatable({isPlayer=true,core={isWorldPaused=function()return false end},number=env.number,
 castingStatus={blocksMagic=function()return false end,magicAttempt=function()return true end,blocksSpell=function()return false end},actorAnimationValid=function()return true end,
 wardBreakLockout=0,wardBreakStaggerTimer=0,active=true,castSnapshot=profiles.snapshot('ward2',100,true,true),
 Actor={stats={dynamic={magicka=function()return stat end}}},self={},guardAccumulator=0,
 costRules={getChannelCost=function(_,base)return base end},activeProfile=function()return {selectorSpellId='requiem_arcane_ward_2'}end,
 ensureGuard=function()end,setActive=function(_,reason)stopped=reason end},{__index=_G})
fn=assert(loadstring(tick..'\nreturn onUpdate'));setfenv(fn,penv);local update=fn();penv.castSnapshot.baseUpkeep=penv.castSnapshot.upkeep
for _,fps in ipairs({30,60,144})do
 stat.current=1000;for n=1,fps do update(1/fps)end;near(stat.current,974.5)
end
penv.costRules.getChannelCost=function(_,base)return base*.5 end
stat.current=100;update(1);near(stat.current,87.25)
penv.costRules.getChannelCost=function(_,base)return base*.25 end
stat.current=100;update(1);near(stat.current,93.625)
stat.current=.1;update(1);near(stat.current,0);assert(stopped=='no-magicka' and penv.externalRequested==false)
-- Canonical controller selects empowerment from the existing perk, not hold duration.
local ctl=read('scripts/Requiem/casting_controller_player.lua')
local prep=assert(ctl:match('(local function beginChannelPreparation%b().-)\nlocal function updateChannelPreparation'))
local ready=assert(ctl:match('(local function empoweredForReady%b().-)\nlocal function channelSpellProvider'))
local owned=false;local mode
local cenv=setmetatable({profiles=require('scripts.Requiem.spell_cast_profiles'),hasPerk=function()return owned end,
 castingStatus={blocksMagic=function()return false end,magicAttempt=function()return true end,blocksSpell=function()return false end,castTimeMultiplier=function()return 1 end},
 channelInterface=function()return {}end,requiemDebugEnabled=function()return false end,
 startCastingVfx=function()end,startPreparationAnimation=function(_,_,m)mode=m;return true end,
 startPreparedWindupSound=function()end,setCastMode=function()end},{__index=_G})
fn=assert(loadstring(ready..'\n'..prep..'\nreturn beginChannelPreparation'));setfenv(fn,cenv);local prepare=fn()
for _,id in ipairs({'requiem_arcane_ward_1','requiem_arcane_ward_2','requiem_shalidors_mirror'})do
 for _,perk in ipairs({false,true})do
  owned=perk
  assert(prepare(id,cenv.profiles.get(id),profiles.provider(id),'ready-channel'))
  assert(cenv.channelPreparation.options.empowered==perk)
  assert(mode==(perk and 'preparedEmpowered' or nil))
  assert(prepare(id,cenv.profiles.get(id),profiles.provider(id),'quick-channel'))
  assert(not cenv.channelPreparation.options.empowered and mode==nil)
 end
end
print('PASS: actual upkeep30/60/144 FPS, zero Magicka stop, canonical perk-gated Ready empowered and Quick normal for all3 wards')
local handler=assert(src:match('(local function handleSfpCollision%b().-)\nlocal function handleMagicHit'))
local onHitEnchantment=assert(src:match('(local function isOnHitEnchantment%b().-)\nlocal function canReflect'))
local reflected,cancelled,veto,consumed=0,0,0,0
local owner={};local currentProvider='reflect';local allowed=true
local senv=setmetatable({core={magic={ENCHANTMENT_TYPE={CastOnStrike=1},enchantments={records={}}}},
 state={active=true,player=owner},cfg=require('scripts.Requiem.balance_config').reflectChannel,
 reflectedSfp={},handledSfp={},handledSfpOrder={},recordId=function(v)return v end,sameObject=function(a,b)return a==b end,
 sfpProjectileKey=function(d)return d.projectile end,requiemDebugEnabled=function()return false end,
 consumeWardPowerForSpell=function()consumed=consumed+1;return allowed end,
 armSfpVetoToken=function()veto=veto+1 end,queuePlayerProtectionCheck=function()end,queueDamageCheck=function()end,
 I={MagExp={cancelSpell=function()cancelled=cancelled+1 end}},providerName=function()return currentProvider end,
 emitReflected=function()reflected=reflected+1 end},{__index=_G})
fn=assert(loadstring(onHitEnchantment..'\n'..handler..'\nreturn handleSfpCollision'));setfenv(fn,senv);local collision=fn()
for n,p in ipairs({'ward','ward2','reflect'})do
 currentProvider=p;local d={actor=owner,attacker={},spellId='hostile',projectile=n}
 collision(d,'collision');collision(d,'magic-hit')
end
assert(reflected==1 and cancelled==3 and veto==3 and consumed==3)
allowed=false;collision({actor=owner,attacker={},spellId='hostile',projectile=4},'collision')
assert(reflected==1 and cancelled==3 and veto==3)
collision({actor=owner,spellId='requiem_arcane_ward_2',projectile=5},'collision');assert(consumed==4)
allowed=true
local returnedCopy={actor=owner,attacker={},spellId='hostile',projectile=6,userData={requiemReflected=true}}
collision(returnedCopy,'collision');collision(returnedCopy,'magic-hit')
assert(consumed==5 and cancelled==4 and veto==4 and reflected==1,'returned copies block once without reflection')
print('PASS: actual SFP dispatch cancels/vetoes successful blocks once, only Mirror emits reflection, break/selector/reflected-copy do not reflect')

local ownedChunk=assert(src:match('(local function handleOwnedElementalWardCheck%b().-)'..string.char(10)..'local function handleMagicHit'))
local forwarded,returned,ownedConsumed=0,0,0
local forwardedData={}
local playerTarget={id='player',kind='player',isValid=function()return true end,
 sendEvent=function(_,name,data)assert(name=='RequiemElementalStreamHit' and data.wardChecked);forwarded=forwarded+1;forwardedData[#forwardedData+1]=data end}
local enemy={id='enemy',isValid=function()return true end,
 sendEvent=function(_,name,data)assert(name=='RequiemElementalStreamHit' and data.reflected);returned=returned+1 end}
local ownedProvider='ward';local ownedBlock=true;local expectNoBurn=false
local ownedEnv=setmetatable({balance={destructionStreams={ownedDelivery={enabled=true,recentHitLimit=8},
    burningEnabled=true,burnDps=5,
    spells={requiem_icewind={element='frost',resourceEffect='damagefatigue'},
        requiem_firesparks={element='fire'},
        requiem_lightning_sparks={element='shock',resourceEffect='damagemagicka'},
        requiem_fireshock={element='fire',burnDps=5},
        requiem_iceshock={element='frost',resourceEffect='damagefatigue'},
        requiem_lightning_ray={element='shock',resourceEffect='damagemagicka'}}},
 destructionProjectiles={empoweredMagnitudeMultiplier=2,spells={
    requiem_firebolt={element='fire',burnDps=5},
    requiem_icy_shard={element='frost'},
    requiem_lightning_bolt={element='shock'},
    requiem_lightning_jolt={element='shock',dotHealthDps=1,dotMagickaDps=2},
    requiem_incinerate={element='fire',burnDps=5},
    requiem_icy_lance={element='frost'},
    requiem_lightning_strike={element='shock'}}},
 destructionAdept={spells={requiem_fireball={element='fire',burnDps=5},
    requiem_icesphere={element='frost'},requiem_chain_lightning={element='shock'}}},
 restorationSun={spells={requiem_rest_sunfire={damageType='sun'},
    requiem_rest_sunburst={damageType='sun'}}},
 destructionExpert={firenova={element='fire',burnDps=5}},
 masterDestruction={fireStorm={element='fire',burnDps=5}},
 destructionCloaks={empoweredMagnitudeMultiplier=2,spells={
    requiem_fire_cloak={element='fire',burnDps=5},
    requiem_frost_cloak={element='frost'},
    requiem_lightning_cloak={element='shock'}}}},
 state={active=true,player=playerTarget},cfg={debugLogging=false},
 require=function(name)
    if name=='scripts.Requiem.bow_enchantments' then
        return {weaponDefinition=function()return nil end}
    end
    return require(name)
 end,
 types={Player={objectIsInstance=function(o)return o.kind=='player'end},Actor={objectIsInstance=function(o)return o.kind~=nil end}},
 handledOwnedElemental={},handledOwnedElementalOrder={},sameObject=function(a,b)return a==b end,
 consumeWardPowerForSpell=function(spellId,data)
    assert(spellId=='requiem_icewind_segment' or spellId=='requiem_icewind_empowered_segment'
        or spellId=='requiem_firesparks_segment' or spellId=='requiem_lightning_sparks_segment'
        or spellId=='requiem_firebolt_bolt' or spellId=='requiem_firebolt_empowered_bolt'
        or spellId=='requiem_icy_shard_bolt' or spellId=='requiem_lightning_bolt_bolt'
        or spellId=='requiem_lightning_jolt_bolt'
        or spellId=='requiem_incinerate_bolt' or spellId=='requiem_incinerate_empowered_bolt'
        or spellId=='requiem_icy_lance_bolt' or spellId=='requiem_icy_lance_empowered_bolt'
        or spellId=='requiem_lightning_strike_bolt' or spellId=='requiem_lightning_strike_empowered_bolt'
        or spellId=='requiem_fireball_bolt' or spellId=='requiem_fireball_empowered_bolt'
        or spellId=='requiem_icesphere_bolt' or spellId=='requiem_icesphere_empowered_bolt'
        or spellId=='requiem_chain_lightning_bolt' or spellId=='requiem_chain_lightning_empowered_bolt'
        or spellId=='requiem_fire_cloak_cloak' or spellId=='requiem_fire_cloak_empowered_cloak'
        or spellId=='requiem_frost_cloak_cloak' or spellId=='requiem_lightning_cloak_cloak'
        or spellId=='requiem_firenova_nova' or spellId=='requiem_firenova_empowered_nova'
        or spellId=='requiem_fireshock_segment' or spellId=='requiem_iceshock_segment'
        or spellId=='requiem_lightning_ray_segment'
        or spellId=='requiem_fire_storm_nova'
        or spellId=='requiem_rest_sunfire_bolt'
        or spellId=='requiem_rest_sunburst_bolt')
    assert(data.attacker==enemy and data.magMin==data.magMax)
    local expected=({requiem_firesparks_segment=7,requiem_icewind_empowered_segment=8,
        requiem_firebolt_bolt=30,requiem_firebolt_empowered_bolt=60,
        requiem_icy_shard_bolt=45,requiem_lightning_bolt_bolt=37.5,
        requiem_lightning_jolt_bolt=3,
        requiem_incinerate_bolt=70,requiem_incinerate_empowered_bolt=140,
        requiem_icy_lance_bolt=105,requiem_icy_lance_empowered_bolt=210,
        requiem_lightning_strike_bolt=97.5,requiem_lightning_strike_empowered_bolt=195,
        requiem_fireball_bolt=45,requiem_fireball_empowered_bolt=90,
        requiem_icesphere_bolt=8,requiem_icesphere_empowered_bolt=16,
        requiem_chain_lightning_bolt=60,requiem_chain_lightning_empowered_bolt=120,
        requiem_fire_cloak_cloak=7,requiem_fire_cloak_empowered_cloak=14,
        requiem_frost_cloak_cloak=4,requiem_lightning_cloak_cloak=3,
        requiem_firenova_nova=45,requiem_firenova_empowered_nova=90,
        requiem_fireshock_segment=9,requiem_iceshock_segment=8,
        requiem_lightning_ray_segment=6,requiem_fire_storm_nova=155,
        })[spellId] or 4
    if spellId=='requiem_fire_storm_nova' and expectNoBurn then
        expected=150
    end
    if spellId:find('requiem_rest_sun',1,true) then
        assert(data.requiemOwnedMagicPower==(spellId=='requiem_rest_sunfire_bolt' and 50 or 100)
            and data.requiemOwnedElementalPower==nil)
    else
        assert(data.requiemOwnedElementalPower==expected,
            tostring(spellId)..' '..tostring(data.requiemOwnedElementalPower)..' ~= '..tostring(expected))
    end
    ownedConsumed=ownedConsumed+1;return ownedBlock
 end,
 providerName=function()return ownedProvider end},{__index=_G})
fn=assert(loadstring(ownedChunk..'\nreturn handleOwnedElementalWardCheck'));setfenv(fn,ownedEnv)
local ownedHandler=fn()
local function owned(data)
 if data.elementalProfile==nil and data.spellId and (data.spellId:find('fire',1,true)
     or data.spellId:find('incinerate',1,true)) then
  -- This regression fixture represents a caster with both Fire Burning tiers.
  data.elementalProfile={element='fire',base=true,advanced=true,baseSkill=0}
 end
 return ownedHandler(data)
end
local function incoming(id)return {hitId=id,target=playerTarget,attacker=enemy,
 damage=2,spellId='requiem_icewind_segment'}end
owned(incoming('ward-block'));owned(incoming('ward-block'))
assert(ownedConsumed==1 and forwarded==0 and returned==0)
ownedProvider='reflect';owned(incoming('mirror-block'))
assert(ownedConsumed==2 and forwarded==0 and returned==1)
ownedBlock=false;owned(incoming('ward-break'))
assert(ownedConsumed==3 and forwarded==1 and returned==1)
assert(forwardedData[1].wardBroke==true)
ownedEnv.state.active=false;owned(incoming('ward-inactive'))
assert(ownedConsumed==3 and forwarded==2)
assert(forwardedData[2].wardBroke==false)
ownedEnv.state.active=true;ownedBlock=true;ownedProvider='ward'
local empowered=incoming('empowered-block')
empowered.spellId='requiem_icewind_empowered_segment';empowered.damage=4
owned(empowered)
assert(ownedConsumed==4 and forwarded==2)
-- The same Ward owner gates Fire and Shock.
local fire=incoming('fire-block-real');fire.spellId='requiem_firesparks_segment';owned(fire)
local shock=incoming('shock-block-real');shock.spellId='requiem_lightning_sparks_segment';owned(shock)
assert(ownedConsumed==6 and forwarded==2)
print('PASS: all owned elemental streams reuse canonical WardPower; Mirror returns, break/inactive passes through')
ownedProvider='ward'
for _,case in ipairs({
    {'requiem_firebolt_bolt',25,0,0},
    {'requiem_firebolt_empowered_bolt',50,0,0},
    {'requiem_icy_shard_bolt',15,15,15},
    {'requiem_lightning_bolt_bolt',25,12.5,0},
    {'requiem_lightning_jolt_bolt',0,0,0},
}) do
    local data=incoming('bolt-ward-'..case[1]);data.spellId=case[1]
    data.damage=case[2];data.resourceDamage=case[3];data.physicalDamage=case[4]
    owned(data)
end
assert(ownedConsumed==11 and forwarded==2)
ownedProvider='reflect'
local reflected=incoming('bolt-mirror');reflected.spellId='requiem_icy_shard_bolt'
reflected.damage=15;reflected.resourceDamage=15;reflected.physicalDamage=15
owned(reflected)
assert(returned==2,'Mirror returned='..tostring(returned))
print('PASS: Apprentice bolts share one WardPower decision; mixed Icy Shard and Mirror use the same payload')

ownedProvider='ward'
for _,case in ipairs({
    {'requiem_incinerate_bolt',65,0,0},
    {'requiem_incinerate_empowered_bolt',130,0,0},
    {'requiem_icy_lance_bolt',35,35,35},
    {'requiem_icy_lance_empowered_bolt',70,70,70},
    {'requiem_lightning_strike_bolt',65,32.5,0},
    {'requiem_lightning_strike_empowered_bolt',130,65,0},
}) do
    local data=incoming('expert-ward-'..case[1]);data.spellId=case[1]
    data.damage=case[2];data.resourceDamage=case[3];data.physicalDamage=case[4]
    owned(data)
end
assert(ownedConsumed==18 and forwarded==2,
    'Expert Ward checks: consumed='..ownedConsumed..' forwarded='..forwarded)
ownedProvider='reflect'
local expertMirror=incoming('expert-mirror');expertMirror.spellId='requiem_icy_lance_bolt'
expertMirror.damage=35;expertMirror.resourceDamage=35;expertMirror.physicalDamage=35
owned(expertMirror)
assert(returned==3,'Mirror must return one Icy Lance hit')
print('PASS: Expert bolts share one WardPower decision; Mirror returns only the struck target payload')

ownedProvider='ward'
for _,case in ipairs({{'requiem_fireball_bolt',40,0},
    {'requiem_fireball_empowered_bolt',80,0},
    {'requiem_icesphere_bolt',4,4},
    {'requiem_icesphere_empowered_bolt',8,8},
    {'requiem_chain_lightning_bolt',40,20},
    {'requiem_chain_lightning_empowered_bolt',80,40}}) do
    local data=incoming('adept-ward-'..case[1]);data.spellId=case[1]
    data.damage=case[2];data.resourceDamage=case[3]
    owned(data)
end
assert(ownedConsumed==25)
ownedProvider='reflect'
local chain=incoming('adept-mirror');chain.spellId='requiem_chain_lightning_bolt'
chain.damage=40;chain.resourceDamage=20
owned(chain)
assert(returned==4,'Mirror must return only its individual chain hit')
print('PASS: Adept Fireball/Icesphere/Chain reuse combined WardPower and individual Mirror return')

ownedProvider='ward'
for _,case in ipairs({{'requiem_fire_cloak_cloak',2,0},
    {'requiem_fire_cloak_empowered_cloak',4,0},
    {'requiem_frost_cloak_cloak',2,2},
    {'requiem_lightning_cloak_cloak',2,1}}) do
    local data=incoming('cloak-ward-'..case[1]);data.spellId=case[1]
    data.damage=case[2];data.resourceDamage=case[3]
    owned(data)
end
assert(ownedConsumed==30 and forwarded==2)
ownedProvider='reflect'
local cloak=incoming('cloak-mirror');cloak.spellId='requiem_fire_cloak_cloak'
owned(cloak)
assert(returned==5,'Mirror must return only a single Cloak tick')
print('PASS: all three Cloaks reuse Ward/Mirror with per-tick combined power')

ownedProvider='ward'
for _,case in ipairs({
    {'requiem_firenova_nova',40,0},
    {'requiem_firenova_empowered_nova',80,0},
    {'requiem_fireshock_segment',4,0},
    {'requiem_iceshock_segment',4,4},
    {'requiem_lightning_ray_segment',4,2},
}) do
    local data=incoming('expert-archetype-ward-'..case[1]);data.spellId=case[1]
    data.damage=case[2];data.resourceDamage=case[3]
    owned(data)
end
assert(ownedConsumed==36)
ownedProvider='reflect'
local expertRay=incoming('expert-ray-mirror')
expertRay.spellId='requiem_lightning_ray_segment'
expertRay.damage=4;expertRay.resourceDamage=2
owned(expertRay)
assert(returned==6,'Mirror must return only one Ray tick')
print('PASS: Nova and Expert channels use combined WardPower and single-tick Mirror')

ownedProvider='ward'
local fireStorm=incoming('master-fire-ward');fireStorm.spellId='requiem_fire_storm_nova'
fireStorm.damage=150;owned(fireStorm)
local noBurn=incoming('master-fire-no-cremation');noBurn.spellId='requiem_fire_storm_nova'
noBurn.damage=150;noBurn.elementalProfile=false;expectNoBurn=true;owned(noBurn)
assert(ownedConsumed==39 and forwarded==2)
print('PASS: Fire Storm Ward recognizes master hit and charges Burning only with Cremation')
local sunFire=incoming('sun-ward');sunFire.spellId='requiem_rest_sunfire_bolt';sunFire.damage=50
owned(sunFire)
ownedProvider='reflect'
local sunBurst=incoming('sun-mirror');sunBurst.spellId='requiem_rest_sunburst_bolt';sunBurst.damage=100
owned(sunBurst)
assert(ownedConsumed==41 and returned==7,
    'Sun Ward/Mirror must use the owned magic power path once per eligible hit')
print('PASS: Restoration Sun reuses Ward/Mirror with a non-elemental combined-power tag')

local refundChunk=assert(player:match('(local function onWardMagickaRefund%b().-)\nreturn {'))
local refundEnv=setmetatable({Actor={stats={dynamic={magicka=function()return stat end}}},self={},number=env.number},{__index=_G})
local refundFn=assert(loadstring(refundChunk..'\nreturn onWardMagickaRefund'));setfenv(refundFn,refundEnv)
local refund=refundFn();stat.current=10;refund({amount=3.75});near(stat.current,13.75)
stat.current=99;refund({amount=3.75});near(stat.current,100)
print('PASS: actual local refund handler adds refund and caps MaxMagicka')
