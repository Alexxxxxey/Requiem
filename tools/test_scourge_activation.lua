-- Actual shared weapon input/timeline, GLOBAL charge authority, CastingController
-- release and Conjuration owner. Native animations/objects are engine services.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_staff_healing.lua'):match('^(.-)\n%-%- Early release'))
local count
fixture,count=fixture:gsub('local profile=cfg.healing','local profile=cfg.scourge',1);assert(count==1)
fixture,count=fixture:gsub("recordId='healing%-staff'",'recordId=profile.recordId',1);assert(count==1)
assert(loadstring('local report=...\n'..fixture..'\n'..[=[
assert(profile.key=='scourge' and profile.recordId=='daedric_scourge_unique')
assert(profile.enchantmentId=='requiem_scourge_en' and profile.spellId=='requiem_conj_summon_dremora')
assert(profile.kind=='spell' and profile.targetSelf and profile.hybridActivation)
assert(profile.chargeCost==100 and profile.maxCharge==1500 and profile.durationSeconds==60)
assert(profile.animation==cfg.healing.animation and profile.animation.profile=='boundWeapon')
assert(profile.weaponAnimationGroup=='weapononehand' and not profile.boundMarkerSpellId)
local core=require('openmw.core')
local types=require('openmw.types')
local Actor=types.Actor
Actor.objectIsInstance=function(a)return a==self end
Actor.activeEffects=function()return {getEffect=function(_,id)
 return {magnitude=self.effects and self.effects[id] or 0}
end}end
self.id='player';self.type=types.Player
staff.id='scourge-instance';staff.count=1;staff.parentContainer=self
types.Player.objectIsInstance=function(a)return a==self end
types.Weapon.TYPE={BluntOneHand=3,MarksmanBow=9,BluntTwoWide=8}
local weaponRecords={[staff.recordId]={id=staff.recordId,type=3,enchant=profile.enchantmentId}}
types.Weapon.record=function(item)return weaponRecords[type(item)=='string' and item or item.recordId]end
local origins={}
package.loaded['scripts.Requiem.smithing_upgrade_cache']={originalRecordId=function(item)
 return origins[item.recordId] or item.recordId
end}
local nativeData=setmetatable({}, {__index=function(_,key)
 assert(key=='enchantmentCharge');return charge
end,__newindex=function(_,key,value)assert(key=='enchantmentCharge');charge=value end})
types.Item={itemData=function(item)assert(item==staff);return nativeData end}
local stance=Actor.STANCE.Weapon
Actor.getStance=function()return stance end
Actor.getSelectedSpell=function()return nil end
Actor.getSelectedEnchantedItem=function()return staff end
Actor.stats={dynamic={magicka=function()error('Scourge read or spent Magicka')end}}
local skill,perks=50,{}
types.NPC={stats={skills={conjuration=function()return {base=skill}end}}}
I.RequiemPerks={isActive=function(id)return perks[id]==true end,
 getConjurationSummonLimit=function()return 100 end}
I.SkillProgression={skillUsed=function()error('Scourge awarded school XP')end}
local status=require('scripts.Requiem.conjuration_status')
local spells={[profile.spellId]={id=profile.spellId,name='Dremora'}}
for _,duration in ipairs(status.possibleDurations(profile.spellId))do
 local id=status.recordId(profile.spellId,duration);spells[id]={id=id,name='Dremora timer'}
end
local active,adds={},0
Actor.activeSpells=function()return setmetatable(active,{__index={
 add=function(_,data)
  assert(data.id:match('^requiem_summon_status_') and spells[data.id],
   'native summon/Scamp payload escaped the direct owner')
  adds=adds+1;active['timer:'..adds]={id=data.id,activeSpellId='timer:'..adds}
 end,
 remove=function(_,id)active[id]=nil end,
}})end
core.magic={RANGE={Self=0},ENCHANTMENT_TYPE={CastOnUse=2,CastOnStrike=1},
 effects={records={}},spells={records=spells},enchantments={records={[profile.enchantmentId]={
  id=profile.enchantmentId,cost=100,charge=1500,type=2,isAutocalc=false,
  effects={{id=profile.markerEffectId,range=0}}}}}}
package.loaded['openmw.world']={}
package.loaded['scripts.Requiem.staff_charge']=nil
local realCharge=require('scripts.Requiem.staff_charge')
local registry=require('scripts.Requiem.staff_profiles')
assert(registry.forItem(staff)==profile and registry.byKey('scourge')==profile)
assert(registry.byRecord(staff.recordId)==profile and registry.byEnchantment(profile.enchantmentId)==profile)
local params=registry.descriptionParams(profile)
assert(params.damage==100 and params.duration==60)
local chargeOwner=dofile('scripts/Requiem/staff_test_global.lua')
-- Reopen input after installing the actual charge reader instead of the heal fixture's stub.
script=dofile('scripts/Requiem/staff_test_player.lua');h=script.engineHandlers
script.eventHandlers.RequiemStaffTestRecord({records={}})
local deferred,replies=false,{}
function self:sendEvent(name,data)
 if deferred then replies[#replies+1]={name=name,data=data}
 else script.eventHandlers[name](data) end
end
local send=core.sendGlobalEvent
core.sendGlobalEvent=function(name,data)
 send(name,data)
 if name=='RequiemStaffTestCancel' or name=='RequiemStaffTestFinalize' then
  chargeOwner.eventHandlers[name](data)
 end
end
paid=function()
 local request=assert(table.remove(queue,1))
 chargeOwner.eventHandlers.RequiemStaffTestPay(request)
 return request
end
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local summons=dofile('scripts/Requiem/conjuration.lua')
local rejected=false
I.RequiemConjuration={canDirectCast=function(id)return not rejected and summons.interface.canDirectCast(id)end,
 castDirect=summons.interface.castDirect}
local castingProfiles=require('scripts.Requiem.spell_cast_profiles')
local f=assert(io.open('scripts/Requiem/casting_controller_player.lua'))
local controller=f:read('*a');f:close()
local body=assert(controller:match('(local function executeProfiledRelease%b().-)\nlocal function requestScrollRelease'))
local env=setmetatable({I=I,Actor=Actor,self=self,core=core,balance=balance,profiles=castingProfiles,cfg={},
 gameplayInput=require('scripts.Requiem.gameplay_input'),
 number=function(v,d)return tonumber(v) or d end,
 commitDirectMagicCost=function()error('item cast spent Magicka')end,
 reserveDirectMagicCost=function()error('item cast reserved Magicka')end,
 commitReservedMagicCost=function()error('item cast committed Magicka')end,
 playPreparedReleaseSound=function()end,setCastMode=function()end,
 resolveSummonPlacement=function()return {spawnX=10,spawnY=20,spawnZ=30,spawnRange=450}end,
 requiemDebugEnabled=function()return false end,
},{__index=_G})
local chunk=assert(loadstring(body..'\nreturn executeProfiledRelease'));setfenv(chunk,env)
env.executeProfiledRelease=chunk()
local apiBody=assert(controller:match('releaseStaff=(function%b().-)\n        end,\n        interrupt'))..'\nend'
chunk=assert(loadstring('return '..apiBody));setfenv(chunk,env)
I.RequiemCastingController={getMode=function()return 'none' end,releaseStaff=chunk()}
local function spawnEvents()
 local out={};for _,e in ipairs(events)do if e.name=='RequiemConjurationSpawn' then out[#out+1]=e.data end end
 return out
end
local function cast()
 press();advance(cfg.prepareSeconds);release();assert(#queue==1)
 return paid()
end
charge=nil
assert(realCharge.inspect(staff).currentCharge==1500)
frame();assert(self.controls.use==1,'ordinary physical Use was blocked')
stance=Actor.STANCE.Spell;frame();assert(self.controls.use==0,'native enchanted-item Use escaped the guard')
stance=Actor.STANCE.Weapon
-- Shared ENCH identity alone cannot authorize the activation.
local impostor={recordId='foreign-mace',isValid=function()return true end}
weaponRecords[impostor.recordId]={id=impostor.recordId,type=3,enchant=profile.enchantmentId}
assert(not registry.forItem(impostor) and not realCharge.isStaff(impostor))
equipped=impostor;press();assert(not group and #queue==0);equipped=staff
weaponRecords[staff.recordId].enchant='foreign-enchantment'
press();assert(not group and #queue==0);weaponRecords[staff.recordId].enchant=profile.enchantmentId
press();advance(.2);release();assert(#queue==0 and #spawnEvents()==0 and charge==nil)
missing=true;press();assert(not group and #queue==0);missing=false

press();advance(cfg.prepareSeconds);local pose,playCount=animTime,plays
advance(3);assert(speed==0 and pose==animTime and plays==playCount and charge==nil)
assert(#queue==0 and #spawnEvents()==0,'READY released automatically')
release();assert(#queue==1 and charge==nil and #spawnEvents()==0)
local receipt=paid()
assert(charge==1400 and #spawnEvents()==1 and plays==playCount and speed>0)
local entry=summons.interface.getActiveSummons()[1]
assert(entry.duration==60 and not entry.variantTier and not entry.empowered and entry.source=='staff')
local spawn=spawnEvents()[1]
assert(spawn.spellId==profile.spellId and spawn.spawnX==10 and spawn.spawnRange==450)
chargeOwner.eventHandlers.RequiemStaffTestPay(receipt)
assert(charge==1400 and #spawnEvents()==1,'paid reply replayed the summon')
advance(2)
-- Ordinary summon perks remain authoritative: the artifact does not force Base.
perks['requiem.conjuration.stabilized_binding']=true
perks['requiem.conjuration.adept']=true
perks['requiem.conjuration.oblivion_knowledge']=true
cast();entry=summons.interface.getActiveSummons()[2]
assert(entry.duration==150 and entry.variantTier=='potent' and not entry.empowered)
advance(2);perks['requiem.conjuration.oblivion_dominion']=true
receipt=cast();entry=summons.interface.getActiveSummons()[3]
assert(entry.duration==150 and entry.variantTier=='superior' and charge==1200)
advance(2)
local savedSummons=summons.engineHandlers.onSave()
local savedInput=h.onSave();local savedPayment=chargeOwner.engineHandlers.onSave()
summons.engineHandlers.onLoad(savedSummons);chargeOwner.engineHandlers.onLoad(savedPayment);h.onLoad(savedInput)
chargeOwner.eventHandlers.RequiemStaffTestPay(receipt)
assert(charge==1200 and #spawnEvents()==3 and #summons.interface.getActiveSummons()==3)
assert(summons.interface.getActiveSummons()[3].variantTier=='superior')

-- All pre-payment interruption routes leave charge and effect untouched.
for _,reason in ipairs({'menu','unequip','cell','load','inactive'})do
 local cell=self.cell
 press();advance(cfg.prepareSeconds);release();assert(#queue==1)
 if reason=='menu' then menu='Inventory'
 elseif reason=='unequip' then equipped=impostor
 elseif reason=='cell' then self.cell={id='other'}
 elseif reason=='load' then h.onLoad(h.onSave())
 else h.onInactive() end
 frame();paid();assert(charge==1200 and #spawnEvents()==3 and not group,reason)
 menu=nil;equipped=staff;self.cell=cell;advance(2)
end
rejected=true;cast();assert(charge==1200 and #spawnEvents()==3 and not group)
rejected=false;advance(2)

-- A paid activation and a later paid contact share ItemData, not a snapshot.
-- Persist the pending receipt, then cancel through the actual input load hook.
charge=nil;deferred=true
press();advance(cfg.prepareSeconds);release();receipt=paid()
assert(charge==1400 and #replies==1 and #spawnEvents()==3)
charge=charge-10 -- independently committed contact, covered by the contact-owner model
savedInput=h.onSave();savedPayment=chargeOwner.engineHandlers.onSave()
chargeOwner=dofile('scripts/Requiem/staff_test_global.lua');chargeOwner.engineHandlers.onLoad(savedPayment)
h.onLoad(savedInput)
assert(charge==1490,'activation refund erased the contact debit')
script.eventHandlers[replies[1].name](replies[1].data);replies={}
chargeOwner.eventHandlers.RequiemStaffTestCancel(receipt)
assert(charge==1490 and #spawnEvents()==3,'saved refund replayed')
chargeOwner.eventHandlers.RequiemStaffTestPay(receipt)
assert(charge==1490 and #spawnEvents()==3);replies={}
deferred=false;advance(2)
-- Recharging during an outstanding reservation cannot create above-cap charge.
charge=1400;deferred=true
press();advance(cfg.prepareSeconds);release();receipt=paid();assert(charge==1300)
charge=1500;h.onLoad(h.onSave());assert(charge==1500)
chargeOwner.eventHandlers.RequiemStaffTestCancel(receipt);assert(charge==1500)
replies={};deferred=false;advance(2)
-- Executor rejection after a contact refunds only the activation component too.
charge=500;deferred=true
press();advance(cfg.prepareSeconds);release();paid();assert(charge==400)
charge=390;rejected=true;deferred=false
local reply=table.remove(replies,1);script.eventHandlers[reply.name](reply.data)
assert(charge==490 and #spawnEvents()==3 and not group)
rejected=false;advance(2)
charge=99;press();assert(not group and #queue==0 and #spawnEvents()==3)
-- Only authenticated registered hybrid derivatives inherit activation; exact
-- ENCH and source ownership still apply to each actual carried instance.
local original=staff
for _,id in ipairs({'registered-poison-scourge','registered-temper-scourge'})do
 local item={id=id,recordId=id,count=1,parentContainer=self,isValid=function()return true end}
 weaponRecords[id]={id=id,type=3,enchant=profile.enchantmentId}
 assert(not registry.forItem(item),'unregistered same-ENCH copy became a hybrid')
 origins[id]=profile.recordId
 assert(registry.forItem(item)==profile)
 staff=item;equipped=item;charge=500
 cast();assert(charge==400,'registered hybrid did not pay activation100 from its own pool')
 local latest=summons.interface.getActiveSummons()
 assert(latest[#latest].variantTier=='superior' and latest[#latest].duration==150)
 advance(2)
 weaponRecords[id].enchant='foreign-enchantment'
 assert(not registry.forItem(item),'registered origin bypassed exact ENCH authentication')
 press();assert(not group and #queue==0)
end
staff=original;equipped=original
assert(#spawnEvents()==5)
assert(magicka==100 and xp==0 and heals==0)
-- Helper Aryon changes the result once after the existing duration perk. It
-- neither changes payment100 nor gets applied again on current-save reload.
self.effects={[balance.pureBonuses.effects.summonDuration.id]=15};charge=500
cast();local enhanced=summons.interface.getActiveSummons()
assert(charge==400 and #spawnEvents()==6 and enhanced[#enhanced].duration==172.5)
assert(summons.interface.getDurationPreview(profile.spellId).normalDuration==172.5)
local enhancedSaved=summons.engineHandlers.onSave();self.effects={}
summons.engineHandlers.onLoad(enhancedSaved)
enhanced=summons.interface.getActiveSummons();assert(enhanced[#enhanced].duration==172.5)
assert(summons.interface.getDurationPreview(profile.spellId).normalDuration==150 and #spawnEvents()==6)
report('PASS Scourge: actual input/timeline -> GLOBAL charge -> CastingController -> Conjuration; 100/1500 shared pool, Base/Potent/Superior + duration perks, exact+registered poison/temper, no native/Magicka/XP, isolation/cancel/replay/current-save, contact-preserving capped refunds')
]=]))(report)
