-- Actual Jump, targeted release, projectile/mobility and scroll payment modules.
-- OpenMW/SFP contracts are mocked; this is not an in-game test.
local report=print
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local balance=require('scripts.Requiem.balance_config')
local rules=require('scripts.Requiem.channel_scroll_rules')
local controlEnabled={}
local V={};V.__index=V
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},V)end
function V.__add(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function V.__sub(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
function V.__mul(a,b)return vec(a.x*b,a.y*b,a.z*b)end
function V:dot(b)return self.x*b.x+self.y*b.y+self.z*b.z end
function V:length()return math.sqrt(self:dot(self))end
function V:normalize()return self*(1/self:length())end
local Player={objectIsInstance=function(a)return a.player==true end,CONTROL_SWITCH={Jumping=1,Controls=2},
 getControlSwitch=function(_,switch)return controlEnabled[switch]~=false end}
local actor={id='player',recordId='player',actor=true,player=true,type=Player,position=vec(0,0,0),
 cell={isInSameSpace=function(_,target)return target.sameSpace~=false end},isValid=function()return true end}
local target={id='victim',recordId='victim',actor=true,position=vec(0,200,0),isValid=function()return true end}
local selectedItem, selectedSpell
local self={object=actor,type=Player,position=actor.position,controls={run=false},
 getBoundingBox=function()return {halfSize=vec(20,20,70)}end}
local facing=vec(0,1,0)
self.rotation=setmetatable({}, {__mul=function()return facing end})
local grounded,paused,dead,movable,swimming=true,false,false,true,false
local capacity,encumbrance=500,100
local magnitudes={jump=7,levitate=0}
local active,payloads,launches,events,messages={},{},{},{},{}
local rays,rayMode,synchronousHit={},'forbid',nil
local unlocks,impacts,lastResult=0,0,nil
local noise,xp,removeCount,refundCount=0,0,0,0
local failLaunch=false
local skill={base=100,modified=100}
local alterationReads=0
local effects={getEffect=function(_,id)return {magnitude=magnitudes[id] or 0}end,
 modify=function(_,value,id)magnitudes[id]=(magnitudes[id] or 0)+value end}
local Actor={objectIsInstance=function(a)return a.actor==true end,isDead=function()return dead end,
 canMove=function()return movable end,isOnGround=function()return grounded end,isSwimming=function()return swimming end,
 getCapacity=function()return capacity end,getEncumbrance=function()return encumbrance end,activeEffects=function()return effects end,
 getSelectedSpell=function()return selectedSpell end,getSelectedEnchantedItem=function()return selectedItem end,
 inventory=function()return actor end,
 stats={dynamic={fatigue=function()return {base=100,modifier=0,current=100}end,
 magicka=function()error('scroll executors must never read Magicka')end}}}
Actor.activeSpells=function(a)
 active[a]=active[a] or {}
 return setmetatable(active[a],{__index={add=function(_,opts)payloads[#payloads+1]={actor=a,opts=opts}end,
 remove=function(_,id)active[a][id]=nil end}})
end
local Book={objectIsInstance=function(o)return o.book==true end,record=function(o)
 local def=rules.byRecord(o.recordId);return def and {isScroll=true,enchant=def.enchantmentId}
end}
local types={Actor=Actor,Player=Player,Book=Book,Item={itemData=function(o)return o.data end},
 Door={objectIsInstance=function(o)return o.kind=='door' end},
 Container={objectIsInstance=function(o)return o.kind=='container' end},
 Lockable={isLocked=function(o)return o.locked end,getKeyRecord=function(o)return o.key end,
 getLockLevel=function(o)return o.level end,unlock=function(o)o.locked=false;unlocks=unlocks+1 end},
 NPC={stats={skills={alteration=function()alterationReads=alterationReads+1;return skill end,
 acrobatics=function()return {modified=20}end}}},
 Static={record=function()return {model='hit.nif'}end}}
local gmst={fJumpAcroMultiplier=2,fJumpAcrobaticsBase=128,fJumpEncumbranceBase=1,fJumpEncumbranceMultiplier=0,
 fJumpRunMultiplier=1.25,fFatigueBase=1.25,fFatigueMult=.5}
local core={getSimulationTime=function()return 0 end,isWorldPaused=function()return paused end,getGMST=function(k)return assert(gmst[k],k)end,
 l10n=function()return function(k)return k end end,sendGlobalEvent=function(name,data)
 events[#events+1]={name=name,data=data}
 end,magic={ENCHANTMENT_TYPE={CastOnce=1},enchantments={records={}},effects={records={}}}}
for _,def in ipairs(rules.recordDefinitions())do core.magic.enchantments.records[def.enchantmentId]={type=1}end
local skillHandler
local I={RequiemSpellNoise={emitCast=function(id,empowered)
 assert(id=='requiem_alt_jump' or id=='requiem_alt_burden' or id:match('^requiem_alt_knock_[123]$'));noise=noise+1
 end},SkillProgression={SKILL_USE_TYPES={Acrobatics_Jump=0,Spellcast_Success=1},
 addSkillUsedHandler=function(fn)skillHandler=fn end,skillUsed=function(s)assert(s=='alteration');xp=xp+1 end},
 MagExp={launchSpell=function(data)
 if failLaunch then return nil end
 launches[#launches+1]=data;return {id='p'..#launches}
 end}}
local inventory={}
local function item(recordId,count)
 local object={id='book'..(#inventory+1),recordId=recordId,book=true,parentContainer=actor,count=count or 1,
 owner={recordId='owner',factionId='faction',factionRank=2},data={condition=30,enchantmentCharge=0}}
 function object:isValid()return self.count>0 end
 function object:remove(n)
 assert(self==selectedItem and n==1);self.count=self.count-n;removeCount=removeCount+1
 if self.count==0 then selectedItem=nil end
 end
 function object:moveInto(container)assert(container==actor);refundCount=refundCount+1 end
 inventory[#inventory+1]=object
 return object
end
actor.sendEvent=function(_,name,data)events[#events+1]={player=true,name=name,data=data}end
package.loaded['openmw.core']=core;package.loaded['openmw.self']=self
package.loaded['openmw.types']=types;package.loaded['openmw.interfaces']=I
package.loaded['openmw.util']={vector2=function()return {}end,vector3=vec}
package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function()return 0 end,
 getPosition=function()return vec(0,-150,140)end,
 viewportToWorldVector=function()return vec(0,1,0)end}
local function scheduleRay(callback,from,to,options)
 assert(rayMode~='forbid','Burden must use actor aim')
 if rayMode=='throw' then error('rendering ray unavailable') end
 rays[#rays+1]={callback=callback,from=from,to=to,options=options}
 if synchronousHit then callback(synchronousHit) end
end
package.loaded['openmw.nearby']={asyncCastRenderingRay=scheduleRay,castRay=function()return {hit=false}end}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
-- Palm placement has its own projectile-aim model. Keep actor-centered
-- emission here to focus on exact payment, delivery and effect ownership.
package.loaded['scripts.Requiem.casting_muzzle']={localPoint=function()return nil end}
package.loaded['openmw.ui']={showMessage=function(key)messages[#messages+1]=key end}
package.loaded['openmw.world']={players={},vfx={spawn=function()impacts=impacts+1 end},createObject=function(id,count)return item(id,count)end}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.pure_bonuses']={get=function()return {}end,effectMagnitude=function()return 0 end}
local payer=dofile('scripts/Requiem/channel_scroll_global.lua');I.RequiemScrollPayments=payer.interface
local selector=dofile('scripts/Requiem/channel_scroll_player.lua');I.RequiemChannelScrolls=selector.interface
local client=dofile('scripts/Requiem/targeted_spells_player.lua')
local server=dofile('scripts/Requiem/targeted_spells_global.lua')
local jump=dofile('scripts/Requiem/jump_charge_player.lua')
local lastCast
local passedWards=0
local function flush()
 while #events>0 do
  local event=table.remove(events,1)
  if event.player then
   if event.name=='RequiemTargetedSpellResult' then lastResult=event.data end
   local handler=selector.eventHandlers[event.name] or client.eventHandlers[event.name]
   assert(handler,'missing PLAYER handler '..event.name);handler(event.data)
  else
   if event.name=='RequiemTargetedSpellCast' then lastCast=event.data end
   if event.name=='RequiemTargetedProjectileWardCheck' then
    -- The shared Ward resolver is an external boundary of this scroll/payment
    -- model. Replay its neutral PASS through the real pending-flight consumer.
    local response={}
    for key,value in pairs(event.data)do response[key]=value end
    assert(response.target==target and response.attacker==actor
     and response.spellId=='requiem_alt_burden' and response.projectileId)
    response.decision='PASS';passedWards=passedWards+1
    local before=#payloads
    server.eventHandlers.RequiemTargetedProjectileWardResult(response)
    assert(#payloads==before+1,'accepted Ward result must deliver exactly once')
    server.eventHandlers.RequiemTargetedProjectileWardResult(response)
    assert(#payloads==before+1,'duplicate Ward replies must remain inert')
   else
    local handler=payer.eventHandlers[event.name] or server.eventHandlers[event.name]
    assert(handler,'missing GLOBAL handler '..event.name);handler(event.data)
   end
  end
 end
end
local held,releasedCurrent=true,true
local function paidSource(key,count)
 assert(not selector.engineHandlers.onSave().context,'previous source must finish')
 local def=assert(balance.channelScrolls[key] or rules.byRecord(key))
 selectedSpell=nil;selectedItem=item(def.recordId,count)
 held,releasedCurrent=true,true
 local source=assert(selector.interface.begin(selectedItem,function()return held end,function()return releasedCurrent end))
 held=false;assert(selector.interface.latchRelease(source))
 local paid=false
 assert(selector.interface.requestActivation(source,function(ok)paid=ok end));flush()
 assert(paid and selector.interface.isActiveSource(source))
 return source
end
local function finish(source)assert(selector.interface.finish(source));flush()end
local function totalCopies(id)local n=0;for _,o in ipairs(inventory)do if o.recordId==id then n=n+o.count end end;return n end
-- Unauthenticated sources cannot replace a live spell charge or spend copies.
assert(jump.interface.release('requiem_alt_jump',false));near(jump.interface.getCharge().multiplier,2.5)
assert(jump.interface.release('requiem_alt_jump',true));near(jump.interface.getCharge().multiplier,3.25)
local oldNoise,oldXp=noise,xp
local bogus={kind='scroll',token='1',recordId=balance.channelScrolls.jump.recordId}
assert(not jump.interface.release('requiem_alt_jump',true,bogus))
near(jump.interface.getCharge().multiplier,3.25);assert(noise==oldNoise and xp==oldXp and removeCount==0)
-- Last scroll copy is consumed once; skill 25 is used without reading Alteration.
local source=paidSource('jump',1)
local paidCopies=removeCount
local readsBefore=alterationReads
assert(selectedItem==nil and jump.interface.release('requiem_alt_jump',true,source))
near(jump.interface.getCharge().multiplier,1.5);assert(alterationReads==readsBefore)
assert(removeCount==paidCopies and xp==oldXp and noise==oldNoise+1)
assert(not jump.interface.release('requiem_alt_jump',true,source));assert(noise==oldNoise+1)
finish(source);assert(refundCount==0)
local fixedNativeMagnitude=magnitudes.jump
for _,actualSkill in ipairs({0,25,100,175})do
 skill.base=actualSkill;skill.modified=actualSkill
 source=paidSource('jump',1)
 readsBefore=alterationReads
 assert(jump.interface.release('requiem_alt_jump',true,source))
 near(jump.interface.getCharge().multiplier,1.5)
 near(magnitudes.jump,fixedNativeMagnitude)
 assert(alterationReads==readsBefore)
 -- The charge snapshots spell power at release; later skill changes cannot alter it.
 skill.base=225;skill.modified=225
 jump.engineHandlers.onUpdate(0)
 near(jump.interface.getCharge().multiplier,1.5)
 near(magnitudes.jump,fixedNativeMagnitude)
 assert(alterationReads==readsBefore)
 finish(source)
end
skill.base=100;skill.modified=100
-- It is the existing next native jump charge, unaffected by release/load of the selector.
local boost=magnitudes.jump;assert(boost>7)
paused=true;jump.engineHandlers.onUpdate(99);near(jump.interface.getCharge().remaining,15);paused=false
jump.engineHandlers.onUpdate(1);near(jump.interface.getCharge().remaining,14)
grounded=false;jump.engineHandlers.onUpdate(.1);near(magnitudes.jump,7);assert(jump.interface.getCharge())
grounded=true;jump.engineHandlers.onUpdate(.1);assert(magnitudes.jump>7)
skillHandler('acrobatics',{useType=0});assert(not jump.interface.getCharge());near(magnitudes.jump,7)
assert(xp==oldXp);skillHandler('acrobatics',{useType=0});near(magnitudes.jump,7)
for _,reason in ipairs({'expiry','load','inactive'})do
 source=paidSource('jump',1);assert(jump.interface.release('requiem_alt_jump',false,source));finish(source)
 if reason=='expiry' then jump.engineHandlers.onUpdate(balance.jumpCharge.lifetime)
 elseif reason=='load' then jump.engineHandlers.onLoad(jump.engineHandlers.onSave())
 else jump.engineHandlers.onInactive()end
 assert(not jump.interface.getCharge());near(magnitudes.jump,7)
end
report('PASS: actual paid Jump receipt at skills 0/25/100/175 always snapshots x1.5 height without Alteration reads; ordinary x2.5/x3.25, one native jump/lifetime/pause/load/inactive, external Jump preservation, no scroll XP/no double dispatch')
-- Two exact BOOK identities share Jump, but only the configured fixed-potency
-- record receives its own multiplier. It never reads real magic-school skill.
local icarian=assert(balance.channelScrolls.icarianFlight)
local height=icarian.jumpHeightMultiplier
assert(icarian.spellId==balance.channelScrolls.jump.spellId and icarian.recordId~=balance.channelScrolls.jump.recordId)
assert(type(height)=='number' and height>balance.jumpCharge.maxMultiplier and height<math.huge)
local expectedBase=gmst.fJumpAcrobaticsBase+(20/15)^gmst.fJumpAcroMultiplier+7*64
local expectedOwned=(math.sqrt(height)-1)*(expectedBase*gmst.fFatigueBase+balance.fallDamage.gravityUnits)/(64*gmst.fFatigueBase)
local icarianNativeMagnitude
for _,actualSkill in ipairs({0,25,100,175})do
 skill.base=actualSkill;skill.modified=actualSkill
 source=paidSource('icarianFlight',1);readsBefore=alterationReads
 local forged={kind=source.kind,token=source.token,recordId=balance.channelScrolls.jump.recordId}
 local noiseBeforeDispatch=noise
 assert(not jump.interface.release('requiem_alt_jump',true,forged))
 assert(selector.engineHandlers.onSave().context.phase=='paid' and noise==noiseBeforeDispatch)
 assert(jump.interface.release('requiem_alt_jump',true,source))
 near(jump.interface.getCharge().multiplier,height)
 near(jump.interface.getCharge().remaining,balance.jumpCharge.lifetime)
 near(jump.interface.getOwnedMagnitude(),expectedOwned)
 assert(magnitudes.jump==magnitudes.jump and magnitudes.jump<math.huge and magnitudes.jump>fixedNativeMagnitude)
 icarianNativeMagnitude=icarianNativeMagnitude or magnitudes.jump
 near(magnitudes.jump,icarianNativeMagnitude)
 assert(alterationReads==readsBefore and xp==oldXp and noise==noiseBeforeDispatch+1)
 local copiesAfterPay=removeCount
 assert(not jump.interface.release('requiem_alt_jump',false,source))
 assert(removeCount==copiesAfterPay and noise==noiseBeforeDispatch+1)
 skill.base=225;skill.modified=225;jump.engineHandlers.onUpdate(0)
 near(jump.interface.getCharge().multiplier,height);near(magnitudes.jump,icarianNativeMagnitude)
 assert(alterationReads==readsBefore)
 finish(source)
end
-- Replacing the pending charge keeps one owned contribution, in both directions.
source=paidSource('jump',1)
local forged={kind=source.kind,token=source.token,recordId=icarian.recordId}
assert(not jump.interface.release('requiem_alt_jump',false,forged))
near(jump.interface.getCharge().multiplier,height)
assert(jump.interface.release('requiem_alt_jump',false,source));finish(source)
near(jump.interface.getCharge().multiplier,1.5);near(magnitudes.jump,fixedNativeMagnitude)
source=paidSource('icarianFlight',1)
assert(jump.interface.release('requiem_alt_jump',false,source));finish(source)
near(jump.interface.getCharge().multiplier,height);near(magnitudes.jump,icarianNativeMagnitude)
-- The ordinary native-ground-jump gates still hide only our contribution and
-- retain the charge until the actor can perform its next native jump.
local guards={
 {function()movable=false end,function()movable=true end},
 {function()grounded=false end,function()grounded=true end},
 {function()swimming=true end,function()swimming=false end},
 {function()magnitudes.levitate=1 end,function()magnitudes.levitate=0 end},
 {function()controlEnabled[Player.CONTROL_SWITCH.Jumping]=false end,
  function()controlEnabled[Player.CONTROL_SWITCH.Jumping]=true end},
 {function()controlEnabled[Player.CONTROL_SWITCH.Controls]=false end,
  function()controlEnabled[Player.CONTROL_SWITCH.Controls]=true end},
 {function()encumbrance=501 end,function()encumbrance=100 end},
}
for _,guard in ipairs(guards)do
 guard[1]();jump.engineHandlers.onUpdate(0)
 near(magnitudes.jump,7);near(jump.interface.getOwnedMagnitude(),0)
 assert(jump.interface.getCharge().multiplier==height)
 if swimming or magnitudes.levitate>0 then
  skillHandler('acrobatics',{useType=0});assert(jump.interface.getCharge())
 end
 guard[2]();jump.engineHandlers.onUpdate(0);near(magnitudes.jump,icarianNativeMagnitude)
end
paused=true;jump.engineHandlers.onUpdate(99);near(jump.interface.getCharge().remaining,15);paused=false
jump.engineHandlers.onUpdate(1);near(jump.interface.getCharge().remaining,14)
-- A new foreign Jump contribution is included in the inverse calculation and
-- remains after the one native jump consumes the pending scroll charge.
magnitudes.jump=magnitudes.jump+3;jump.engineHandlers.onUpdate(0)
assert(magnitudes.jump>icarianNativeMagnitude+3)
skillHandler('acrobatics',{useType=0});assert(not jump.interface.getCharge());near(magnitudes.jump,10)
skillHandler('acrobatics',{useType=0});near(magnitudes.jump,10);assert(xp==oldXp)
magnitudes.jump=7
for _,reason in ipairs({'expiry','load','inactive','death'})do
 source=paidSource('icarianFlight',1)
 assert(jump.interface.release('requiem_alt_jump',false,source));finish(source)
 if reason=='expiry' then jump.engineHandlers.onUpdate(balance.jumpCharge.lifetime)
 elseif reason=='load' then
  local saved=jump.engineHandlers.onSave()
  jump=dofile('scripts/Requiem/jump_charge_player.lua');jump.engineHandlers.onLoad(saved)
 elseif reason=='inactive' then jump.engineHandlers.onInactive()
 else dead=true;jump.engineHandlers.onUpdate(0);dead=false end
 assert(not jump.interface.getCharge());near(magnitudes.jump,7)
end
-- Invalid fixed potency rejects before activation, keeps an existing charge
-- untouched and refunds the already-paid copy through the actual authority.
assert(jump.interface.release('requiem_alt_jump',false));near(jump.interface.getCharge().multiplier,2.5)
oldXp=xp
for _,invalid in ipairs({0,.5,-1,math.huge,-math.huge,0/0,'1000',false})do
 source=paidSource('icarianFlight',1)
 local copies=totalCopies(icarian.recordId)
 local savedMagnitude,savedNoise,savedRemoves=magnitudes.jump,noise,removeCount
 icarian.jumpHeightMultiplier=invalid
 assert(not jump.interface.release('requiem_alt_jump',false,source))
 assert(selector.engineHandlers.onSave().context.phase=='paid')
 near(jump.interface.getCharge().multiplier,2.5);near(magnitudes.jump,savedMagnitude)
 assert(noise==savedNoise and xp==oldXp and removeCount==savedRemoves)
 icarian.jumpHeightMultiplier=height
 finish(source);assert(totalCopies(icarian.recordId)==copies+1)
end
jump.engineHandlers.onInactive();near(magnitudes.jump,7)
skill.base=100;skill.modified=100
report('PASS: exact Icarian/ordinary Jump mappings; fixed high native height at skills 0/25/100/175 without school reads, one charge/replacement/guards/pause/lifetime/fresh-load/inactive/death, foreign Jump preservation and invalid-potency refund before dispatch')
-- Still-held release scroll cannot request payment or dispatch before release.
local refundsBefore=refundCount
selectedItem=item(balance.channelScrolls.jump.recordId,1);held=true
source=assert(selector.interface.begin(selectedItem,function()return held end,function()return true end))
assert(not selector.interface.requestActivation(source,function()end));flush()
assert(not jump.interface.release('requiem_alt_jump',false,source));finish(source)
assert(refundCount==refundsBefore)
-- Bad source/spell/cost and failed aim reject before consume, then refund once.
source=paidSource('burden',1)
local copies=totalCopies(balance.channelScrolls.burden.recordId)
local noiseBefore=noise
assert(not jump.interface.release('requiem_alt_jump',false,source))
assert(not client.interface.release('requiem_alt_feather',false,nil,source))
assert(not client.interface.release('requiem_alt_burden',false,'magicka-token',source))
local rotation=self.rotation;self.rotation=nil
assert(not client.interface.release('requiem_alt_burden',false,nil,source))
self.rotation=rotation
assert(selector.engineHandlers.onSave().context.phase=='paid' and noise==noiseBefore)
finish(source);assert(totalCopies(balance.channelScrolls.burden.recordId)==copies+1)
-- Existing travelling Burden: no effect until collision, one GLOBAL claim/launch.
source=paidSource('burden',1)
local xpBefore=xp;local launchBefore=#launches;local payloadBefore=#payloads
assert(client.interface.release('requiem_alt_burden',true,nil,source));flush()
assert(#launches==launchBefore+1 and #payloads==payloadBefore)
assert(lastCast.empowered==false and lastCast.castSource.kind=='scroll'
 and lastCast.castSource.token==source.token and lastCast.castSource.recordId==source.recordId)
assert(getmetatable(lastCast.castSource)==nil,'GLOBAL source must be serializable')
local receipt=payer.engineHandlers.onSave().ledger[actor.id..':'..source.token]
assert(receipt.releaseDispatched and receipt.status=='active' and receipt.properties==nil)
server.eventHandlers.RequiemTargetedSpellCast(lastCast);assert(#launches==launchBefore+1)
local bolt=launches[#launches];assert(bolt.spellId=='requiem_alt_burden_projectile' and bolt.isFree)
near(bolt.startPos.z,105);near(bolt.direction.y,1)
server.eventHandlers.MagExp_ProjectileCollision({projectileId='p'..#launches,hitObject=target,hitPos=target.position})
assert(#payloads==payloadBefore,'collision must wait for the owned Ward decision')
local wardsBefore=passedWards
server.eventHandlers.MagExp_ProjectileCollision({projectileId='p'..#launches,hitObject=target,hitPos=target.position})
assert(#payloads==payloadBefore,'duplicate collision must not bypass pending Ward')
flush();assert(passedWards==wardsBefore+1)
assert(#payloads==payloadBefore+1)
local native=payloads[#payloads].opts
assert(native.id=='requiem_alt_burden' and native.effects[1]==0 and native.caster==actor)
assert(not native.ignoreResistances and not native.ignoreSpellAbsorption and native.ignoreReflect==true)
active[target][1]={id='requiem_alt_burden',activeSpellId='burden-scroll',
 effects={{id='requiem_alt_burden_mobility',magnitudeThisFrame=40,durationLeft=20}}}
server.engineHandlers.onUpdate(.1);flush();assert(xp==xpBefore)
client.eventHandlers.RequiemTargetedSpellResult({token=lastCast.token,result='APPLIED'});assert(xp==xpBefore)
finish(source);assert(receipt.status=='active')
report('PASS: actual Burden PLAYER/GLOBAL payment and SFP transport; serializable source, centered aim, ordinary payload/defenses, impact confirmation without XP and duplicate launch/result rejection')
-- Burden has fixed spell strength, while Stability keeps its flat duration variant.
assert(balance.mobilityMagic.burden.normal==40 and balance.mobilityMagic.burden.duration==20)
local stability=false
I.RequiemActorPerks={isActive=function(id)
 assert(id=='requiem.alteration.stability');return stability
end}
for _,actualSkill in ipairs({0,25,100,175})do
 skill.base=actualSkill;skill.modified=actualSkill
 stability=actualSkill==175
 active[target]={}
 source=paidSource('burden',1);readsBefore=alterationReads
 assert(client.interface.release('requiem_alt_burden',true,nil,source));flush()
 assert(lastCast.empowered==false and lastCast.stability==stability)
 server.eventHandlers.MagExp_ProjectileCollision({projectileId='p'..#launches,hitObject=target})
 flush()
 assert(payloads[#payloads].opts.effects[1]==(stability and 2 or 0))
 active[target][1]={id='requiem_alt_burden',activeSpellId='fixed-burden-'..actualSkill,
  effects={{id='requiem_alt_burden_mobility',magnitudeThisFrame=40,durationLeft=stability and 30 or 20}}}
 server.engineHandlers.onUpdate(.1);flush()
 assert(alterationReads==readsBefore and xp==xpBefore)
 finish(source)
end
I.RequiemActorPerks=nil;skill.base=100;skill.modified=100
report('PASS: paid Burden at skills 0/25/100/175 reads no Alteration and retains fixed normal payload plus existing flat Stability duration variant')
-- Paid attempts stay consumed after SFP failure, miss/wall, timeout, and load.
for _,reason in ipairs({'launch-failed','wall','expiry','load'})do
 source=paidSource('burden',1);local refunds=refundCount
 failLaunch=reason=='launch-failed'
 assert(client.interface.release('requiem_alt_burden',false,nil,source));flush()
 failLaunch=false
 if reason=='wall' then server.eventHandlers.MagExp_ProjectileCollision({projectileId='p'..#launches,
 hitObject={isValid=function()return true end}});flush()
 elseif reason=='expiry' then server.eventHandlers.MagExp_ProjectileExpired({projectileId='p'..#launches});flush()
 elseif reason=='load' then
  local dispatched=lastCast
  client.engineHandlers.onLoad();server.engineHandlers.onLoad()
  payer.engineHandlers.onLoad(payer.engineHandlers.onSave())
  server.eventHandlers.RequiemTargetedSpellCast(dispatched)
  server.eventHandlers.MagExp_ProjectileCollision({projectileId='p'..#launches,hitObject=target})
 end
 finish(source);assert(refundCount==refunds and xp==xpBefore)
end
-- Unpaid/foreign/mismatched global sources never launch.
local before=#launches
for _,bad in ipairs({{kind='scroll',token='9999',recordId=balance.channelScrolls.burden.recordId},
 {kind='scroll',token=source.token,recordId=balance.channelScrolls.jump.recordId},
 {kind='native',token=source.token,recordId=balance.channelScrolls.burden.recordId}})do
 server.eventHandlers.RequiemTargetedSpellCast({actor=actor,spellId='requiem_alt_burden',castSource=bad,
 origin=vec(0,0,100),direction=vec(0,1,0)})
end
assert(#launches==before)
-- Ordinary Burden retains empowered payload, reservation commit and success XP.
local commits,refunds=0,0
I.RequiemMagicCostTransaction={commitDirectReservation=function(token,id)
 assert(token=='normal-cost' and id=='requiem_alt_burden');commits=commits+1 end,
 refundDirectReservation=function()refunds=refunds+1 end}
assert(client.interface.release('requiem_alt_burden',true,'normal-cost')==nil);flush()
local ordinary=lastCast;assert(ordinary.castSource==nil and ordinary.empowered)
server.eventHandlers.MagExp_ProjectileCollision({projectileId='p'..#launches,hitObject=target})
flush()
assert(payloads[#payloads].opts.effects[1]==1)
active[target][2]={id='requiem_alt_burden',activeSpellId='burden-spell',
 effects={{id='requiem_alt_burden_mobility',magnitudeThisFrame=60,durationLeft=20}}}
server.engineHandlers.onUpdate(.1);flush()
assert(xp==xpBefore+1 and commits==1 and refunds==0)
client.eventHandlers.RequiemTargetedSpellResult({token=ordinary.token,result='APPLIED'})
assert(xp==xpBefore+1 and commits==1)
assert(jump.interface.release('requiem_alt_jump',true));near(jump.interface.getCharge().multiplier,3.25)
assert(xp==xpBefore+2)
report('PASS: pre-dispatch failures refund; post-dispatch launch failure/wall/expiry/load remain spent; paid GLOBAL dedup survives load; ordinary empowered Burden/Jump, Magicka reservation and Alteration XP preserved')

-- Paid Knock scrolls reuse the actual async targeting, canonical lock resolver
-- and receipt authority; none learns a spell or consults school/Magicka stats.
rayMode='async'
I.RequiemMagicCostTransaction=nil
core.magic.effects.records.open={hitStatic='open_hit',particle='open.dds'}
local security=require('scripts.Requiem.security_rules')
local variants={
 {key='knockApprentice',tier=2,spellId='requiem_alt_knock_1'},
 {key='knockExpert',tier=4,spellId='requiem_alt_knock_2'},
 {key='knockMaster',tier=5,spellId='requiem_alt_knock_3'},
}
assert(balance.channelScrolls.knockAdept==nil and rules.byRecord('requiem_scroll_knock_adept')==nil
 and rules.declaredByRecord('requiem_scroll_knock_adept')==nil)
local function locked(tier,kind)
 local row=assert(security.config().lockTiers[tier])
 return {kind=kind or 'door',level=row.maxLevel,recordId='ordinary_test_lock',locked=true,
  owner='owner',faction='faction',crime=17,trap='active_trap',script='quest_script',stolen=true,
  isValid=function()return true end,position=vec(0,200,0)}
end
local function untouched(object)
 assert(object.trap=='active_trap' and object.owner=='owner' and object.faction=='faction'
  and object.crime==17 and object.stolen and object.script=='quest_script')
end
local knockXp=xp
local function dispatchKnock(key,object,tamper)
 local def=assert(balance.channelScrolls[key] or rules.byRecord(key))
 local paid=paidSource(key,1)
 local n,beforeImpacts,copiesBefore,reads=noise,impacts,removeCount,alterationReads
 local beforeRefund=refundCount
 assert(client.interface.release(def.spellId,true,nil,paid))
 assert(selectedItem==nil and selector.engineHandlers.onSave().context.phase=='active')
 assert(noise==n and removeCount==copiesBefore and alterationReads==reads) -- wait for the ray/result
 local ray=rays[#rays]
 assert(not client.interface.release(def.spellId,true,nil,paid))
 near((ray.to-ray.from):length(),balance.magicCasting.targeted.range)
 assert(ray.options.ignore==actor)
 flush()
 -- The actual controller finishes selection ownership immediately after the
 -- accepted dispatch; the pending callback must remain independently valid.
 finish(paid)
 lastCast,lastResult=nil,nil
 ray.callback(object and {hitObject=object,hitPos=object.position} or nil)
 if tamper then
  local queued=events[#events];assert(queued.name=='RequiemTargetedSpellCast')
  tamper(queued.data)
 end
 flush()
 assert(lastCast and lastCast.spellId==def.spellId and not lastCast.empowered)
 assert(lastCast.castSource.recordId==def.recordId and lastCast.castSource.token==paid.token)
 assert(lastCast.knockMaxTier==def.knockMaxTier and lastResult.maxTier==def.knockMaxTier)
 assert(xp==knockXp and alterationReads==reads and refundCount==beforeRefund)
 local receipt=payer.engineHandlers.onSave().ledger[actor.id..':'..paid.token]
 assert(receipt.status=='active' and receipt.releaseDispatched and receipt.properties==nil)
 local other=locked(1)
 local duplicate={actor=actor,target=other,spellId=def.spellId,empowered=true,
  token=lastCast.token,castSource=lastCast.castSource,knockMaxTier=5,hitPosition=other.position}
 server.eventHandlers.RequiemTargetedSpellCast(duplicate)
 client.eventHandlers.RequiemTargetedSpellResult(lastResult)
 ray.callback({hitObject=other,hitPos=other.position});flush()
 assert(other.locked and xp==knockXp and impacts==beforeImpacts+(object and 1 or 0))
 return lastResult
end
for _,variant in ipairs(variants)do
 local def=assert(balance.channelScrolls[variant.key])
 assert(def.knockMaxTier==variant.tier and def.spellId==variant.spellId)
 for _,actualSkill in ipairs({0,25,100})do
  skill.base,skill.modified=actualSkill,actualSkill
  for tier=1,5 do
   for _,kind in ipairs({'door','container'})do
    local object=locked(tier,kind)
    local result=dispatchKnock(variant.key,object,function(event)
     event.knockMaxTier=999;event.maxTier=999;event.empowered=true
    end)
    assert(result.result==(tier<=variant.tier and 'OPEN' or 'TOO_STRONG'))
    assert(result.tier==tier and object.locked==(tier>variant.tier));untouched(object)
   end
  end
 end
end
report('PASS: all three paid Knock caps2/4/5 x all five canonical tiers x doors/containers x skills0/25/100; removed Adept absent, exact one last-copy dispatch, range1000, no skill/Magicka reads, XP or empowerment; forged numeric caps ignored, duplicate callbacks/events/results rejected, trap/owner/crime unchanged')
-- The original Ondusi BOOK has its own paid identity while selecting exactly
-- the Apprentice ceiling: Novice/Apprentice succeed, Adept+ and Key Only fail.
local ondusi=assert(rules.byRecord('sc_ondusisunhinging'))
assert(ondusi.replacementKey=='knockApprentice' and ondusi.knockMaxTier==2
 and ondusi.spellId==balance.channelScrolls.knockApprentice.spellId)
for _,actualSkill in ipairs({0,25,100}) do
 skill.base,skill.modified=actualSkill,actualSkill
 for tier=1,5 do
  for _,kind in ipairs({'door','container'}) do
   local object=locked(tier,kind)
   local result=dispatchKnock(ondusi.recordId,object,function(event)
    event.knockMaxTier=5;event.maxTier=5;event.empowered=true
   end)
   assert(result.result==(tier<=2 and 'OPEN' or 'TOO_STRONG')
    and result.maxTier==2 and result.tier==tier and object.locked==(tier>2))
   untouched(object)
  end
 end
 local object=locked(1);object.key={id='KEY_NUNCIUS'}
 assert(dispatchKnock(ondusi.recordId,object).result=='KEY_ONLY' and object.locked);untouched(object)
end
report('PASS: actual paid original Ondusi casts retain their exact BOOK receipt and Apprentice ceiling at all tested skills on Door/Container; Novice/Apprentice open, Adept/Expert/Master and Key Only protected, forged caps cannot elevate power')
-- Key-only flags retain the same shared rules, including Master scrolls.
for _,variant in ipairs(variants)do
 local object=locked(1);object.key={id='KEY_NUNCIUS'}
 assert(dispatchKnock(variant.key,object).result=='KEY_ONLY' and object.locked);untouched(object)
 local list=security.config().specialLocks.keyOnlyRecordIds
 list[#list+1]='ordinary_test_lock'
 object=locked(1)
 assert(dispatchKnock(variant.key,object).result=='KEY_ONLY' and object.locked)
 list[#list]=nil;untouched(object)
 object=locked(1);object.locked=false
 assert(dispatchKnock(variant.key,object).result=='UNLOCKED');untouched(object)
 assert(dispatchKnock(variant.key,nil).result=='INVALID_TARGET')
 object=locked(1);object.kind='scenery'
 assert(dispatchKnock(variant.key,object).result=='INVALID_TARGET' and object.locked);untouched(object)
 object=locked(1);object.sameSpace=false
 assert(dispatchKnock(variant.key,object).result=='INVALID_TARGET' and object.locked);untouched(object)
end
-- Apprentice payment cannot be relabeled as Expert or spend the stronger
-- spell profile. Rejected forgery must leave the genuine receipt unclaimed.
source=paidSource('knockApprentice',1)
local apprentice=balance.channelScrolls.knockApprentice
local expert=balance.channelScrolls.knockExpert
local object=locked(4)
local forged={kind='scroll',token=source.token,recordId=expert.recordId}
local priorNoise,priorUnlock=noise,unlocks
assert(not client.interface.release(apprentice.spellId,true,nil,forged))
assert(not client.interface.release(expert.spellId,true,nil,source))
server.eventHandlers.RequiemTargetedSpellCast({actor=actor,spellId=expert.spellId,
 target=object,castSource=forged,knockMaxTier=5,empowered=true})
assert(object.locked and noise==priorNoise and unlocks==priorUnlock)
assert(selector.engineHandlers.onSave().context.phase=='paid')
assert(client.interface.release(apprentice.spellId,true,nil,source));flush();finish(source)
rays[#rays].callback({hitObject=object,hitPos=object.position});flush()
assert(object.locked and lastResult.result=='TOO_STRONG' and lastResult.maxTier==2)
assert(dispatchKnock('knockExpert',object).result=='OPEN' and not object.locked)
report('PASS: paid Knock retains explicit Key Only record/key flags, unlocked/miss/scenery/space checks; Apprentice/Expert PLAYER and GLOBAL identity/spell forgery fails without elevating cap or claiming the receipt')
-- API/aim/config failure before accepted dispatch preserves the paid copy.
local nearby=package.loaded['openmw.nearby']
local camera=package.loaded['openmw.camera']
local async=package.loaded['openmw.async']
local position,viewport,callback=camera.getPosition,camera.viewportToWorldVector,async.callback
local consume=selector.interface.consumeRelease
local cap=apprentice.knockMaxTier
local failures={
 {function()nearby.asyncCastRenderingRay=nil end,function()nearby.asyncCastRenderingRay=scheduleRay end},
 {function()rayMode='throw' end,function()rayMode='async' end},
 {function()camera.getPosition=nil end,function()camera.getPosition=position end},
 {function()camera.viewportToWorldVector=function()return nil end end,function()camera.viewportToWorldVector=viewport end},
 {function()async.callback=nil end,function()async.callback=callback end},
 {function()async.callback=function()error('callback factory failed')end end,function()async.callback=callback end},
 {function()I.RequiemChannelScrolls=nil end,function()I.RequiemChannelScrolls=selector.interface end},
 {function()selector.interface.consumeRelease=function()return false end end,function()selector.interface.consumeRelease=consume end},
}
for _,invalid in ipairs({0,6,2.5,math.huge,-math.huge,0/0,'2',false})do
 failures[#failures+1]={function()apprentice.knockMaxTier=invalid end,function()apprentice.knockMaxTier=cap end}
end
for _,failure in ipairs(failures)do
 source=paidSource('knockApprentice',1)
 local copies=totalCopies(apprentice.recordId)
 local n,r,u,eventCount=noise,refundCount,unlocks,#events
 failure[1]()
 assert(not client.interface.release(apprentice.spellId,true,nil,source))
 failure[2]()
 assert(selector.engineHandlers.onSave().context.phase=='paid' and noise==n and unlocks==u)
 assert(#events==eventCount and xp==knockXp)
 finish(source);assert(refundCount==r+1 and totalCopies(apprentice.recordId)==copies+1)
 -- A callback scheduled just before consume rejected cannot apply afterwards.
 if rays[#rays] then rays[#rays].callback({hitObject=locked(1)});flush() end
 assert(unlocks==u and xp==knockXp)
end
-- A synchronous callback is buffered until receipt consumption, then dispatches
-- once. A throw after synchronously invoking the callback still refunds.
source=paidSource('knockMaster',1);object=locked(5);synchronousHit={hitObject=object,hitPos=object.position}
assert(client.interface.release(balance.channelScrolls.knockMaster.spellId,true,nil,source));flush();finish(source)
synchronousHit=nil
assert(not object.locked and lastResult.maxTier==5 and xp==knockXp)
source=paidSource('knockMaster',1);object=locked(5)
local n,r,u=noise,refundCount,unlocks
nearby.asyncCastRenderingRay=function(cb)cb({hitObject=object,hitPos=object.position});error('schedule rejected')end
assert(not client.interface.release(balance.channelScrolls.knockMaster.spellId,true,nil,source))
nearby.asyncCastRenderingRay=scheduleRay
assert(object.locked and noise==n and unlocks==u)
finish(source);assert(refundCount==r+1)
report('PASS: paid Knock refunds missing/throwing ray/camera/callback/API, failed consumption and noncanonical caps before dispatch; immediate callback buffered until payment consumption and schedule exception remains refundable')
-- Accepted scheduling spends the copy even if no target/result arrives. Native
-- pause delays timeout; a later callback or current-load callback is inert.
for _,reason in ipairs({'timeout','load'})do
 source=paidSource('knockMaster',1);object=locked(5)
 local r,u=refundCount,unlocks
 assert(client.interface.release(balance.channelScrolls.knockMaster.spellId,false,nil,source))
 local ray=rays[#rays];flush();finish(source)
 if reason=='timeout' then
  paused=true;client.engineHandlers.onUpdate(balance.magicCasting.targeted.resultTimeout+1);paused=false
  client.engineHandlers.onUpdate(balance.magicCasting.targeted.resultTimeout+1)
 else
  local saved=payer.engineHandlers.onSave()
  client.engineHandlers.onLoad();server.engineHandlers.onLoad();payer.engineHandlers.onLoad(saved)
 end
 local eventCount=#events
 ray.callback({hitObject=object,hitPos=object.position});flush()
 assert(#events==eventCount and object.locked and unlocks==u and refundCount==r and xp==knockXp)
end
-- A claimed receipt survives a current-version load and rejects replay; no new
-- pending cast can be opened by a stale earlier callback after a load.
object=locked(1);assert(dispatchKnock('knockMaster',object).result=='OPEN')
local replay=lastCast
local saved=payer.engineHandlers.onSave();server.engineHandlers.onLoad();payer.engineHandlers.onLoad(saved)
object=locked(5);replay.target=object
server.eventHandlers.RequiemTargetedSpellCast(replay);assert(object.locked)
source=paidSource('knockApprentice',1)
assert(client.interface.release(apprentice.spellId,false,nil,source));local stale=rays[#rays];flush();finish(source)
client.engineHandlers.onLoad()
source=paidSource('knockMaster',1)
assert(client.interface.release(balance.channelScrolls.knockMaster.spellId,false,nil,source));local current=rays[#rays];flush();finish(source)
object=locked(5);stale.callback({hitObject=object,hitPos=object.position});flush();assert(object.locked)
current.callback({hitObject=object,hitPos=object.position});flush();assert(not object.locked and lastResult.maxTier==5)
assert(xp==knockXp)
report('PASS: accepted Knock miss/no callback stays spent; paused timeout, current-load stale callbacks/new cast separation and GLOBAL claimed-receipt replay rejection preserve one dispatch and no XP')
