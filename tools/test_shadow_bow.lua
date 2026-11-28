-- Real concealment owner and weapon controller, with native APIs modeled.
-- No fixture grants or old-save compatibility checks.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_illusion_scroll_invisibility.lua'):match('^(.-)\nlocal provider\n'))
fixture=fixture:gsub('data.id==def.lifetimeSpellId',
 'data.id==def.lifetimeSpellId or data.id==balance.staffTest.shadowBow.spellId',1)
assert(loadstring(fixture..'\n'..[=[
local bow=balance.staffTest.shadowBow
local bowId=bow.spellId
local speedId=balance.pureBonuses.effects.movementSpeed.id
core.magic.spells.records[bowId]=marker(bowId,bowId..'_active',balance.illusion.markerDurationSeconds)
Actor.canMove=function()return true end
local bowSource={kind='staff',recordId=bow.recordId,token='bow1'}
local authorized,credit,stops=true,.5,0
I.RequiemStaffCasting={isActiveSource=function(s,spellId)
 return authorized and spellId==bowId and s.recordId==bow.recordId and s.token==bowSource.token
end,consumePaidTime=function()local n=credit;credit=0;return n end,
onChannelStopped=function()stops=stops+1 end}
I.RequiemSpellNoise=nil
local function start(p)
 authorized=true;credit=.5
 assert(p.interface.setExternalActive(true,'paid',bowId,{castSource=bowSource}))
 p.engineHandlers.onUpdate(0)
 assert(p.interface.isConcealed())
 near(aggregate[speedId],10);near(aggregate.chameleon,74)
 noCharge();foreign()
end
local p=fresh();start(p)
-- Native spell/potion/scroll rendering uses one shared capped contribution.
assert(p.interface.applied(id,false,source));p.engineHandlers.onUpdate(0)
near(aggregate.chameleon,74);near(aggregate[speedId],10)
assert(not p.interface.setExternalActive(false,'stale',bowId,
 {castSource={kind='staff',recordId=bow.recordId,token='old'}}))
assert(p.interface.setExternalActive(false,'release',bowId,{castSource=bowSource}))
near(aggregate[speedId],0);near(aggregate.chameleon,74)
assert(p.interface.isConcealed() and p.interface.isActive(id));noCharge()
p.interface.stop(id);near(aggregate.chameleon,0)
p=fresh();potionActive=true;start(p)
p.interface.setExternalActive(false,'release',bowId,{castSource=bowSource})
near(aggregate.chameleon,74);near(aggregate[speedId],0);assert(p.interface.isConcealed())

for _,reason in ipairs({'release','empty','source','dispel','attack','interaction','death','inactive','disabled'}) do
 p=fresh();start(p);aggregate[speedId]=17 -- retain an unrelated +7 source
 if reason=='release' then p.interface.setExternalActive(false,reason,bowId,{castSource=bowSource})
 elseif reason=='empty' then p.engineHandlers.onUpdate(.51)
 elseif reason=='source' then authorized=false;p.engineHandlers.onUpdate(.01)
 elseif reason=='dispel' then removeMarker(bowId);p.engineHandlers.onUpdate(.01)
 elseif reason=='death' then dead=true;p.engineHandlers.onUpdate(.01)
 elseif reason=='inactive' then p.engineHandlers.onInactive()
 elseif reason=='disabled' then balance.staffTest.enabled=false;p.engineHandlers.onUpdate(.01);balance.staffTest.enabled=true
 else p.interface.interrupt(reason) end
 near(aggregate[speedId],7);near(aggregate.chameleon,0)
 assert(not p.interface.isConcealed() and count(bowId)==0,reason)
 noCharge();foreign()
end
-- A queued private marker is not visual concealment and still spends paid time.
p=fresh();queued=true;authorized=true;credit=.5
assert(p.interface.setExternalActive(true,'paid',bowId,{castSource=bowSource}))
assert(not p.interface.isConcealed());p.engineHandlers.onUpdate(.51);flush();p.engineHandlers.onUpdate(0)
near(aggregate[speedId],0);near(aggregate.chameleon,0);assert(count(bowId)==0)
-- Current load cleans up a held channel without resuming or doubling deltas.
p=fresh();start(p);aggregate[speedId]=17
local saved=p.engineHandlers.onSave();local oldAdds=adds
p=dofile('scripts/Requiem/maintained_self_buff_actor.lua');p.engineHandlers.onLoad(saved)
assert(not p.interface.isConcealed());p.engineHandlers.onUpdate(0)
near(aggregate[speedId],7);near(aggregate.chameleon,0);assert(adds==oldAdds);noCharge()
-- Cleanup errors retain ownership, suppress concealment and retry, without cost.
p=fresh();start(p);failCleanup=true;p.interface.interrupt('interaction')
assert(not p.interface.isConcealed());failCleanup=false;p.engineHandlers.onUpdate(.01)
near(aggregate[speedId],0);near(aggregate.chameleon,0);noCharge()
p=fresh();authorized=false;credit=.5
assert(not p.interface.setExternalActive(true,'forged',bowId,{castSource=bowSource}))
assert(not p.interface.canRelease(bowId),'private channel became a free public release')
report('PASS Shadow Bow maintained owner: exact source/paid time, +10 movement, shared spell/scroll/potion concealment, reveal/Dispel/expiry/load/failed-cleanup isolation, no Magicka/skill/XP')
]=]))()

fixture=assert(read('tools/test_staff_healing.lua'):match('^(.-)\n%-%- Early release'))
fixture=fixture:gsub('local profile=cfg.healing','local profile=cfg.shadowBow',1)
fixture=fixture:gsub("recordId='healing%-staff'",'recordId=profile.recordId',1)
assert(loadstring(fixture..'\n'..[=[
local core=require('openmw.core')
local types=require('openmw.types')
local Actor=types.Actor
self.id='player';self.type=types.Player
staff.id='shadow-bow';staff.count=1;staff.parentContainer=self
types.Player.objectIsInstance=function(a)return a==self end
Actor.objectIsInstance=function(a)return a==self end
types.Weapon.TYPE={MarksmanBow=9,BluntTwoWide=5}
types.Weapon.record=function(item)return {id=item.recordId,type=9,enchant=profile.enchantmentId} end
local nativeData=setmetatable({}, {__index=function()return charge end,
 __newindex=function(_,key,value)assert(key=='enchantmentCharge');charge=value end})
types.Item={itemData=function(item)assert(item==staff);return nativeData end}
core.magic={RANGE={Self=0},ENCHANTMENT_TYPE={CastOnUse=2,CastOnStrike=1},spells={records={
 [profile.spellId]={id=profile.spellId,effects={{id=profile.spellId..'_active'}}}}},
 enchantments={records={[profile.enchantmentId]={cost=1,charge=600,type=2}}}}
local aggregate,active,serial={},nil,0
local speedId=balance.pureBonuses.effects.movementSpeed.id
local effects={modify=function(_,n,id)aggregate[id]=(aggregate[id] or 0)+n end,
 getEffect=function(_,id)return {magnitude=aggregate[id] or 0}end}
active=setmetatable({}, {__index={add=function(t,d)
 assert(d.id==profile.spellId and d.effects[1]==0 and d.caster==self and d.ignoreReflect)
 serial=serial+1;t[serial]={id=d.id,caster=d.caster,activeSpellId=serial}
end,remove=function(t,id)t[id]=nil end}})
Actor.activeEffects=function()return effects end;Actor.activeSpells=function()return active end
Actor.stats={dynamic={magicka=function()error('bow channel accessed Magicka')end}}
package.loaded['openmw.input'].ACTION={Use=1,Activate=2}
package.loaded['openmw.world']={}
package.loaded['scripts.Requiem.staff_charge']=nil
package.loaded['scripts.Requiem.enchanting_rules']=nil
package.loaded['scripts.Requiem.maintained_self_buff']=nil
package.loaded['scripts.Requiem.illusion_rules']=nil
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
script=dofile('scripts/Requiem/staff_test_player.lua');h=script.engineHandlers
script.eventHandlers.RequiemStaffTestRecord({records={}})
I.RequiemStaffCasting=script.interface
local provider=dofile('scripts/Requiem/maintained_self_buff_actor.lua')
I.RequiemMaintainedSelfBuff=provider.interface
local chargeOwner=dofile('scripts/Requiem/staff_test_global.lua')
function self:sendEvent(name,data)script.eventHandlers[name](data)end
local send=core.sendGlobalEvent
core.sendGlobalEvent=function(name,data)
 send(name,data)
 if name=='RequiemStaffTestCancel' or name=='RequiemStaffTestFinalize' then chargeOwner.eventHandlers[name](data) end
end
local delay=false
advance=function(seconds)
 for _=1,math.floor(seconds/.01+.5) do
  now=now+.01
  if not delay then local ready=queue;queue={}
   for _,data in ipairs(ready) do chargeOwner.eventHandlers.RequiemStaffTestPay(data) end
  end
  if group then animTime=math.min(keys.stop,animTime+speed*.01) end
  provider.engineHandlers.onUpdate(.01);h.onUpdate(.01);frame()
 end
end
local function cleared()
 assert(not provider.interface.isConcealed());assert((aggregate[speedId] or 0)==0)
 assert((aggregate.chameleon or 0)==0 and next(active)==nil)
end
charge=600;press();advance(.2);release();cleared();assert(charge==600)
press();advance(.9);assert(provider.interface.isConcealed() and aggregate[speedId]==10)
local pose,count=animTime,plays
local beforeHoldCharge=charge
advance(5);assert(provider.interface.isConcealed() and aggregate[speedId]==10)
assert(math.abs((beforeHoldCharge-charge)-10)<1e-7,'five held seconds must cost exactly10 charge')
assert(group:find('requiemcastaimed',1,true)==1 and speed==0 and animTime==pose and plays==count and charge<600 and charge>550)
release();cleared();advance(2);assert(not group and self.controls.use==1 and magicka==100 and xp==0)
-- Physical stats/class are unchanged by the artifact's channel profile.
assert(require('scripts.Requiem.equipment_database').items[profile.recordId].rangedClass=='light')
for _,why in ipairs({'menu','unequip','pose','load','reveal','payment-delay'}) do
 charge=100;press();advance(.9);assert(provider.interface.isConcealed())
 if why=='menu' then menu='Inventory';frame();menu=nil
 elseif why=='unequip' then equipped=nil;frame();equipped=staff
 elseif why=='pose' then group=nil;advance(.01)
 elseif why=='load' then
  local saved=provider.engineHandlers.onSave();h.onLoad(h.onSave());provider.engineHandlers.onLoad(saved)
  provider.engineHandlers.onUpdate(0)
 elseif why=='reveal' then provider.interface.interrupt('interaction')
 else delay=true;advance(1.5);delay=false;advance(.1) end
 cleared();held=false;frame();advance(2)
end
charge=1;press();advance(2);cleared();assert(charge==0 and not group)
-- Shared native records/UI cost stay authored; no native Invisibility payload.
local info=require('scripts.Requiem.enchanting_rules').rechargeInfo(staff)
assert(info.maxCharge==600 and info.currentCharge==0)
print('PASS Shadow Bow integrated input/timeline/real GLOBAL charge/maintained owner: prepare+hold, paid concentration, both bonuses stop, recovery, source/pose/load/reveal/latency/empty interruptions')
]=]))()
