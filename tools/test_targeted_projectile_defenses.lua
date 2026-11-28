-- Execute actual targeted delivery, its Ward owner and native consumers. Only
-- OpenMW/SFP services are mocked; this does not verify in-game projectile VFX.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local V={};V.__index=V
local function vec(x,y,z)return setmetatable({x=x or 0,y=y or 0,z=z or 0},V)end
function V.__add(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function V.__sub(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
function V.__mul(a,b)return vec(a.x*b,a.y*b,a.z*b)end
function V:dot(b)return self.x*b.x+self.y*b.y+self.z*b.z end
function V:length()return math.sqrt(self:dot(self))end
function V:normalize()return self*(1/self:length())end
local cell={isInSameSpace=function(_,a)return a.sameSpace~=false end}
local function actor(id,kind)
 return {id=id,recordId=id,kind=kind or 'npc',cell=cell,position=vec(0,100,0),events={},
  isValid=function(a)return a.valid~=false end}
end
local caster=actor('caster','player')
local defender=actor('defender','player')
local npc=actor('incoming-caster','npc')
local bystander=actor('bystander','npc')
local self={object=caster,position=caster.position}
local queue,launches,payloads,replies,active={},{},{},{},{}
local xp,noise,commits,refunds,tokenSeq=0,0,0,0,0
local banks={}
local paused,launchFailure=false,false
local Actor={objectIsInstance=function(a)return a and a.kind~=nil end,
 isDead=function(a)return a.dead==true end}
Actor.activeSpells=function(a)
 active[a]=active[a] or {}
 return setmetatable(active[a],{__index={
  add=function(_,opts)payloads[#payloads+1]={target=a,opts=opts}end,
  remove=function(_,id)active[a][id]=nil end}})
end
Actor.stats={dynamic={magicka=function()return {current=0,base=100,modifier=0}end}}
local types={Actor=Actor,
 Player={objectIsInstance=function(a)return a and a.kind=='player'end},
 NPC={objectIsInstance=function(a)return a and a.kind=='npc'end},
 Creature={objectIsInstance=function(a)return a and a.kind=='creature'end},
 Static={record=function()return nil end}}
local core={getSimulationTime=function()return 0 end,isWorldPaused=function()return paused end,l10n=function()return function(k)return k end end,
 sendGlobalEvent=function(name,data)queue[#queue+1]={name=name,data=data}end,
 magic={RANGE={Self=0,Touch=1,Target=2},effects={records={}},spells={records={}},
  enchantments={records={}},ENCHANTMENT_TYPE={CastOnStrike=1}}}
local I={MagExp={launchSpell=function(data)
 if launchFailure then return nil end
 launches[#launches+1]=data;return {id='flight:'..#launches}
end},RequiemSpellNoise={emitCast=function()noise=noise+1 end},
 SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function()xp=xp+1 end},
 RequiemMagicCostTransaction={
  commitDirectReservation=function(token)
   assert(banks[token],'one exact live payment only');banks[token]=nil;commits=commits+1
  end,
  refundDirectReservation=function(token)
   assert(banks[token],'no second refund');banks[token]=nil;refunds=refunds+1
  end}}
package.loaded['openmw.types']=types;package.loaded['openmw.core']=core
package.loaded['openmw.interfaces']=I;package.loaded['openmw.self']=self
package.loaded['openmw.util']={vector3=vec,vector2=function()return {}end}
package.loaded['openmw.camera']={}
package.loaded['openmw.nearby']={};package.loaded['openmw.async']={}
package.loaded['openmw.ui']={showMessage=function()end}
package.loaded['openmw.world']={players={},vfx={spawn=function()error('SFP already presented this impact')end}}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
package.loaded['scripts.Requiem.elemental_projectile_aim']={resolveBolt=function()return vec(0,0,105),vec(0,1,0)end}
package.loaded['scripts.Requiem.elemental_stream_player']={reset=function()end,update=function()end}
package.loaded['scripts.Requiem.restoration_perks']={healingSpell=function()return false end}
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local burden='requiem_alt_burden'
local banish='requiem_conj_banish_daedra'
local command='requiem_conj_command_daedra'
local function effect(id,magnitude,range)
 core.magic.effects.records[id]={baseCost=1}
 return {id=id,magnitudeMin=magnitude,magnitudeMax=magnitude,range=range or core.magic.RANGE.Target}
end
-- Distinct non-selected entries ensure WardPower uses the actual native index,
-- rather than summing the dormant alternatives or reading the inert carrier.
core.magic.spells.records[burden]={effects={
 effect('requiem_alt_burden_mobility',40),effect('requiem_alt_burden_mobility',60),
 effect('requiem_alt_burden_mobility',40),effect('requiem_alt_burden_mobility',60)}}
-- The real custom mobility marker has zero baseCost; Ward must still spend its
-- central 40/60 power, instead of accepting this hostile projectile for free.
core.magic.effects.records.requiem_alt_burden_mobility.baseCost=0
core.magic.spells.records[banish]={effects={effect('banishdaedra',balance.perks.conjuration.daedraControl.banishPower),effect('unused',333)}}
core.magic.spells.records[command]={effects={effect('commandcreature',30),effect('unused',333)}}
local client=dofile('scripts/Requiem/targeted_spells_player.lua')
local server=dofile('scripts/Requiem/targeted_spells_global.lua')
local delivery=require('scripts.Requiem.projectile_delivery')
for _,a in ipairs({caster,defender,npc,bystander})do
 a.sendEvent=function(who,name,data)
  who.events[#who.events+1]={name=name,data=data}
  if name=='RequiemTargetedSpellResult' then
   replies[#replies+1]={actor=who,data=data}
   if who==caster then client.eventHandlers.RequiemTargetedSpellResult(data)end
  end
 end
end

-- Run the actual WardPower state machine and extended shared Ward handler in
-- one environment, preserving its debit, break and dedup behavior.
local source=read('scripts/Requiem/reflect_channel_global.lua')
local pool=assert(source:match('(local function resetWardPower.-)\n%-%- OpenMW 0.51'))
local handler=assert(source:match('(local function handleOwnedElementalWardCheck%b().-)\nlocal function handleMagicHit'))
local wardEnv=setmetatable({balance=balance,castProfiles=profiles,core=core,types=types,I=I,
 state={active=true,player=defender,provider='ward',snapshot={refundFraction=0},
  origin=vec(200,300,120),direction=vec(-1,0,0)},
 wardPowerCurrent=100,wardRechargeDelay=0,wardCfg=balance.reflectChannel.wardPower,
 cfg=balance.reflectChannel,handledOwnedElemental={},handledOwnedElementalOrder={},
 wardPowerRules=require('scripts.Requiem.ward_power'),
 number=function(v,d)return tonumber(v) or d or 0 end,
 sameObject=function(a,b)return a==b end,
 wardMaxPower=function()return 200 end,
 providerProfile=function()return {}end,
 publishWardPowerHud=function()end,requiemDebugEnabled=function()return false end,
},{__index=_G})
wardEnv.providerName=function()return wardEnv.state.provider end
local make=assert(loadstring(pool..'\n'..handler..'\nreturn handleOwnedElementalWardCheck'))
setfenv(make,wardEnv);local ward=make()
local requests,decisions={},{ }
local function flush()
 local guard=0
 while #queue>0 do
  guard=guard+1;assert(guard<30,'one asynchronous exchange must terminate')
  local event=table.remove(queue,1)
  if event.name=='RequiemTargetedSpellCast' then
   server.eventHandlers.RequiemTargetedSpellCast(event.data)
  elseif event.name=='RequiemTargetedProjectileWardCheck' then
   requests[#requests+1]=event.data;ward(event.data)
  elseif event.name=='RequiemTargetedProjectileWardResult' then
   decisions[#decisions+1]=event.data
   server.eventHandlers.RequiemTargetedProjectileWardResult(event.data)
  else error('unexpected GLOBAL event '..tostring(event.name))end
 end
end
local function protection(provider,power,who)
 wardEnv.state.active=provider~=nil;wardEnv.state.provider=provider or 'ward'
 wardEnv.state.player=who or defender;wardEnv.wardPowerCurrent=power or 0
end
local function flight(spell,empowered,stability)
 tokenSeq=tokenSeq+1;local costToken='bank:'..tokenSeq;banks[costToken]=true
 I.RequiemActorPerks={isActive=function(id)return stability==true and id=='requiem.alteration.stability'end}
 local before=#launches
 client.interface.release(spell,empowered,costToken)
 flush();assert(#launches==before+1)
 return 'flight:'..#launches,costToken
end
local function collision(id,target)
 server.eventHandlers.MagExp_ProjectileCollision({projectileId=id,hitObject=target,hitPos=target.position})
end
local activeSeq=0
local function confirm(last)
 local payload=payloads[last or #payloads]
 activeSeq=activeSeq+1
 local opts=payload.opts;local effects={}
 if opts.id==burden then effects={{id=burden..'_mobility',
  magnitudeThisFrame=opts.effects[1]%2==1 and 60 or 40,durationLeft=20}}end
 Actor.activeSpells(payload.target)[activeSeq]={id=opts.id,activeSpellId=activeSeq,effects=effects}
 server.engineHandlers.onUpdate(.1)
end

-- Exact targeted/native whitelist; arbitrary Target suffixes cannot use it.
for _,id in ipairs({burden,banish,command})do assert(profiles.projectileWardRoute(profiles.get(id))=='targeted')end
assert(profiles.projectileWardRoute(profiles.get('requiem_illusion_calm_target'))=='mental')
assert(profiles.projectileWardRoute(profiles.get('requiem_alt_knock_1'))==nil)
assert(profiles.projectileWardRoute(profiles.get('foreign_banish_projectile'))==nil)
assert(profiles.projectileWardRoute({delivery='projectile',targetEffect='unknown'})==nil,
 'an unsupported payload family must not become a trusted carrier')

-- Block spends one accepted cast and one WP debit, with no native payload.
local lightId='requiem_alt_light_target'
assert(profiles.projectileWardRoute(profiles.get(lightId))=='targeted')
local lampHit={hitId='targeted:wisp-in',projectileId='wisp-in',spellId=lightId,target=defender,attacker=caster}
protection('reflect',100)
ward(lampHit);flush()
assert(decisions[#decisions].decision=='REFLECT');near(wardEnv.wardPowerCurrent,70)
ward(lampHit);flush();near(wardEnv.wardPowerCurrent,70)
lampHit.hitId,lampHit.projectileId,lampHit.reflected='targeted:wisp-return','wisp-return',true
ward(lampHit);flush()
assert(decisions[#decisions].decision=='BLOCK');near(wardEnv.wardPowerCurrent,40)

protection('ward',100)
local id=flight(burden,false)
local beforePayload,beforeCommits,beforeXp=#payloads,commits,xp
collision(id,defender)
assert(#payloads==beforePayload and #queue==1,'wait for the Ward result')
collision(id,defender);assert(#queue==1,'duplicate collision cannot ask Ward twice')
flush();near(wardEnv.wardPowerCurrent,60)
assert(decisions[#decisions].decision=='BLOCK' and #payloads==beforePayload)
assert(commits==beforeCommits+1 and xp==beforeXp and replies[#replies].data.result=='SPENT')
local request=requests[#requests];ward(request);flush();near(wardEnv.wardPowerCurrent,60)
server.eventHandlers.RequiemTargetedProjectileWardResult(decisions[#decisions])
assert(commits==beforeCommits+1 and #payloads==beforePayload)

-- Actual selected native indices include empowerment and Stability, without
-- converting one record's unused alternatives into extra WardPower charges.
for _,row in ipairs({{burden,false,true,40},{burden,true,false,60},
 {burden,true,true,60},{banish,false,false,balance.perks.conjuration.daedraControl.banishPower},{command,false,false,30}})do
 protection('ward',200)
 id=flight(row[1],row[2],row[3]);collision(id,defender);flush()
 near(wardEnv.wardPowerCurrent,200-row[4])
 assert(decisions[#decisions].decision=='BLOCK' and #payloads==beforePayload)
end

-- Even an empty Ward breaks on the nonzero hostile mobility power. The inert
-- carrier and zero-cost custom marker never turn this into a free block.
protection('ward',0)
id=flight(burden,false);beforePayload=#payloads
collision(id,defender);flush()
assert(decisions[#decisions].decision=='PASS' and decisions[#decisions].wardBroke)
assert(#payloads==beforePayload+1 and not wardEnv.state.active)
confirm();active[defender]={}

-- Breaking a weak Ward passes the complete original payload once. Native
-- absorption/MR remain enabled, and native Reflect cannot run after ownership.
for _,spell in ipairs({burden,banish,command})do
 protection('ward',10)
 id=flight(spell,true,true);beforeCommits=commits;beforeXp=xp
 local before=#payloads
 collision(id,defender);flush()
 assert(decisions[#decisions].decision=='PASS' and decisions[#decisions].wardBroke)
 assert(not wardEnv.state.active and wardEnv.wardPowerCurrent==0 and #payloads==before+1)
 local payload=payloads[#payloads]
 assert(payload.target==defender and payload.opts.caster==caster and payload.opts.id==spell)
 assert(payload.opts.ignoreReflect==true and not payload.opts.ignoreResistances
  and not payload.opts.ignoreSpellAbsorption)
 assert(payload.opts.effects[1]==(spell==burden and 3 or 0))
 assert(commits==beforeCommits and xp==beforeXp,'native confirmation still owns cast success')
 collision(id,defender);flush();assert(#payloads==before+1)
 confirm();assert(commits==beforeCommits+1 and xp==beforeXp+1)
 server.engineHandlers.onUpdate(.1);assert(commits==beforeCommits+1 and xp==beforeXp+1)
 active[defender]={}
end

-- Inactive/other-target Ward does not consume power or suppress native defense.
protection(nil,100)
id=flight(banish,false);collision(id,bystander);flush()
assert(decisions[#decisions].decision=='PASS' and not decisions[#decisions].wardBroke)
near(wardEnv.wardPowerCurrent,100);confirm()

-- Mirror returns a real free carrier in the Ward's current outward direction;
-- the original payer finishes once before the returning projectile can hit.
for _,spell in ipairs({burden,banish,command})do
 protection('reflect',200)
 id=flight(spell,true,true)
 local before=#payloads;beforeCommits=commits;beforeXp=xp
 local beforeNoise,beforeLaunches,beforeReplies=noise,#launches,#replies
 collision(id,defender);flush()
 assert(decisions[#decisions].decision=='REFLECT' and #launches==beforeLaunches+1)
 assert(#payloads==before and commits==beforeCommits+1 and xp==beforeXp)
 -- This fixture passed a reserved token. SPENT commits the original release and its noise.
 assert(noise==beforeNoise+1 and replies[#replies].data.result=='SPENT')
 local reflected=launches[#launches]
 assert(reflected.attacker==defender and reflected.spellId==spell..'_projectile'
  and reflected.isFree and reflected.unreflectable and reflected.userData.requiemTargetedReturn)
 assert(reflected.userData.requiemTargetedToken==nil and reflected.castSound=='' and reflected.muteCastVfx)
 near(reflected.startPos.x,wardEnv.state.origin.x);near(reflected.direction.x,-1)
 near(reflected.direction.y,0);near(reflected.direction.z,0)
 local returned='flight:'..#launches
 protection(nil,200)
 collision(returned,bystander);flush()
 assert(#payloads==before+1 and payloads[#payloads].target==bystander)
 assert(payloads[#payloads].opts.caster==defender and payloads[#payloads].opts.id==spell)
 assert(payloads[#payloads].opts.ignoreReflect and not payloads[#payloads].opts.ignoreSpellAbsorption)
 assert(payloads[#payloads].opts.effects[1]==(spell==burden and 3 or 0),
  'a return preserves the original empowerment and Stability selection')
 confirm();collision(returned,bystander);flush();server.engineHandlers.onUpdate(2)
 assert(#payloads==before+1 and commits==beforeCommits+1 and xp==beforeXp and #replies==beforeReplies+1)
 active[bystander]={}
end

-- A returned hit can be blocked by another Ward, but Mirror cannot bounce it.
protection('reflect',200)
id=flight(banish,false);collision(id,defender);flush()
local returned='flight:'..#launches
local beforeLaunches=#launches;beforePayload=#payloads;beforeCommits=commits
protection('reflect',200,caster)
collision(returned,caster);flush()
assert(decisions[#decisions].decision=='BLOCK' and #launches==beforeLaunches)
near(wardEnv.wardPowerCurrent,200-balance.perks.conjuration.daedraControl.banishPower)
assert(#payloads==beforePayload and commits==beforeCommits)

-- NPC incoming flight uses the same player Ward owner and can be reflected.
protection('reflect',200)
delivery.launch({actor=npc,spellId=command,origin=vec(0,0,60),direction=vec(0,1,0)})
id='flight:'..#launches;beforePayload=#payloads
collision(id,defender);flush()
assert(decisions[#decisions].decision=='REFLECT' and #payloads==beforePayload)
assert(launches[#launches].attacker==defender)
returned='flight:'..#launches;protection(nil,0)
collision(returned,npc);flush();assert(#payloads==beforePayload+1)
assert(payloads[#payloads].opts.caster==defender and payloads[#payloads].target==npc)
confirm()

-- Foreign identity, forged cast flags and invalid decisions cannot steal a
-- pending payload. A real reply remains usable after rejected impostors.
protection(nil,0)
tokenSeq=tokenSeq+1
server.eventHandlers.RequiemTargetedSpellCast({actor=caster,spellId=banish,token=999,
 origin=vec(0,0,100),direction=vec(0,1,0),reflected=true,projectileWardChecked=true})
id='flight:'..#launches;collision(id,defender)
request=queue[1].data
assert(request.reflected==false,'a new cast cannot forge reflection immunity')
beforePayload=#payloads
for _,change in ipairs({{target=bystander},{attacker=npc},{spellId=command},{decision='APPLY'}})do
 local forged={projectileId=id,target=defender,attacker=caster,spellId=banish,decision='PASS'}
 for k,v in pairs(change)do forged[k]=v end
 server.eventHandlers.RequiemTargetedProjectileWardResult(forged)
 assert(#payloads==beforePayload)
end
flush();assert(#payloads==beforePayload+1);confirm()

-- Ward-phase expiry cannot cancel the accepted decision; pausing freezes its
-- watchdog, while current-load reset invalidates both waiting and flying hits.
protection('ward',200)
id=flight(banish,false);collision(id,defender)
beforePayload=#payloads
server.eventHandlers.MagExp_ProjectileExpired({projectileId=id})
paused=true;server.engineHandlers.onUpdate(100);paused=false
flush();assert(decisions[#decisions].decision=='BLOCK' and #payloads==beforePayload)
protection(nil,0)
id=flight(banish,false);collision(id,defender)
local saved=server.engineHandlers.onSave()
client.engineHandlers.onLoad();server.engineHandlers.onLoad(saved)
flush();assert(#payloads==beforePayload)
server.eventHandlers.MagExp_ProjectileCollision({projectileId='foreign',hitObject=defender})
assert(#payloads==beforePayload and next(banks)==nil)
-- The DLC Command scroll uses this same live projectile/defense route. Mock
-- only its receipt API (exact inventory payment has its own controller model).
local scrollRules=require('scripts.Requiem.channel_scroll_rules')
local scrollDef=assert(scrollRules.byRecord('sc_savagetyranny'))
assert(scrollRules.daedraDefinition(command,{kind='scroll',recordId=scrollDef.recordId})==scrollDef)
assert(not scrollRules.daedraDefinition(command,{kind='scroll',recordId='sc_bodily_restoration'}))
assert(not scrollRules.daedraDefinition(banish,{kind='scroll',recordId=scrollDef.recordId}))
local activeSource,consumed,claimed
I.RequiemChannelScrolls={isActiveSource=function(source)return source==activeSource end,
 consumeRelease=function(source,spell)
  assert(source==activeSource and spell==command and not consumed)
  consumed=true;return true,source
 end}
I.RequiemScrollPayments={claimRelease=function(actor,source,spell)
 if actor~=caster or not source or source.recordId~=activeSource.recordId
  or source.token~=activeSource.token or spell~=command or not consumed or claimed then return false end
 claimed=true;return true
end}
for _,provider in ipairs({'ward','reflect','pass'})do
 protection(provider=='pass' and nil or provider,provider=='pass' and 0 or 100)
 activeSource={kind='scroll',recordId=scrollDef.recordId,token='dlc-'..provider}
 consumed,claimed=false,false
 local launchesBefore,commitsBefore,xpBefore,noiseBefore=#launches,commits,xp,noise
 local payloadBefore=#payloads
 assert(client.interface.release(command,true,nil,activeSource)) -- cannot empower the scroll
 flush();assert(consumed and claimed and #launches==launchesBefore+1)
 id='flight:'..#launches;collision(id,defender);flush()
 if provider=='ward' then
  assert(#payloads==payloadBefore and decisions[#decisions].decision=='BLOCK')
 elseif provider=='reflect' then
  assert(#payloads==payloadBefore and decisions[#decisions].decision=='REFLECT')
  local returned='flight:'..#launches
  collision(returned,caster);flush();assert(#payloads==payloadBefore+1)
  assert(payloads[#payloads].target==caster and payloads[#payloads].opts.caster==defender)
  confirm();active[caster]={}
 else
  assert(#payloads==payloadBefore+1 and payloads[#payloads].target==defender)
  local opts=payloads[#payloads].opts
  assert(opts.effects[1]==0 and opts.ignoreReflect and not opts.ignoreResistances and not opts.ignoreSpellAbsorption)
  confirm();active[defender]={}
 end
 assert(commits==commitsBefore and xp==xpBefore and noise==noiseBefore+1)
 -- A claimed receipt cannot launch a second projectile through GLOBAL.
 local before=#launches
 server.eventHandlers.RequiemTargetedSpellCast({actor=caster,spellId=command,castSource=activeSource,
  origin=vec(0,0,100),direction=vec(0,1,0),token='replay'})
 assert(#launches==before)
end
report('PASS: actual generic projectile/Ward/native consumers and DLC Command receipt: one WP debit; block/break/pass/outward Mirror; no scroll empowerment/XP/Magicka/native Reflect or receipt replay; original caster, collision/reply dedup, pause/expiry/current load')
