-- Reuse the engine/input fixture, then connect the real charge and effect owners.
-- No inventory grants, native creature creation or animation assets are modeled.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_staff_healing.lua'):match('^(.-)\n%-%- Early release'))
local count
fixture,count=fixture:gsub('local profile=cfg.healing','local profile=assert(cfg[requestedKey])',1);assert(count==1)
fixture,count=fixture:gsub("recordId='healing%-staff'",'recordId=profile.recordId',1);assert(count==1)
local common=[=[
local core,types=require('openmw.core'),require('openmw.types')
local Actor=types.Actor
Actor.objectIsInstance=function(a)return a==self end
self.id='player';self.recordId='player';self.type=types.Player
staff.id=profile.key..'-instance';staff.count=1;staff.parentContainer=self
types.Player.objectIsInstance=function(a)return a==self end
types.Weapon.TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,
 BluntOneHand=3,BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,
 AxeTwoHand=8,MarksmanBow=9,MarksmanCrossbow=10}
local weaponRecords={[staff.recordId]={id=staff.recordId,type=5,enchant=profile.enchantmentId,mwscript=''}}
types.Weapon.record=function(item)return weaponRecords[type(item)=='string' and item or item.recordId]end
local sections={RequiemSmithingUpgradeCache={variants={}},RequiemWeaponPoisonCache={origins={}}}
require('openmw.storage').globalSection=function(name)
 sections[name]=sections[name] or {}
 return {getCopy=function(_,key)return sections[name][key] end,get=function(_,key)return sections[name][key] end}
end
local nativeData=setmetatable({}, {__index=function(_,key)
 assert(key=='enchantmentCharge');return charge
end,__newindex=function(_,key,value)assert(key=='enchantmentCharge');charge=value end})
types.Item={itemData=function(item)assert(item==staff);return nativeData end}
local stance=Actor.STANCE.Weapon
Actor.getStance=function()return stance end
Actor.getSelectedSpell=function()return nil end
Actor.getSelectedEnchantedItem=function()return staff end
local vitals={health={current=10,base=100,modifier=0},fatigue={current=10,base=100,modifier=0}}
Actor.stats={dynamic={health=function()return vitals.health end,fatigue=function()return vitals.fatigue end,
 magicka=function()error('staff activation read or spent Magicka')end}}
Actor.activeEffects=function()return {getEffect=function(_,id)
 return {magnitude=id=='vampirism' and (self.vampire and 1 or 0) or self.effects and self.effects[id] or 0} end}end
Actor.spells=function()return {} end
local skill,perks,summonCap=50,{},2
types.NPC={objectIsInstance=function(a)return a==self end,record=function()return {class='commoner'}end,
 stats={skills={conjuration=function()return {base=skill,modified=200}end,
 restoration=function()return {base=skill,modified=200}end}}}
types.Creature={TYPE={Undead=1,Daedra=2,Humanoid=3},objectIsInstance=function()return false end}
types.Static={record=function(id)assert(id=='VFX_RestoreHealthHit');return {model='restore_health_hit.nif'}end}
I.RequiemPerks={isActive=function(id)return perks[id]==true end,
 getConjurationSummonLimit=function()return summonCap end}
I.SkillProgression={skillUsed=function()error('staff activation awarded school XP')end}
local spells,active,timerAdds={},{},0
Actor.activeSpells=function()return setmetatable(active,{__index={add=function(_,data)
 assert(data.id:match('^requiem_summon_status_') and spells[data.id],
  'native summon/healing payload escaped the direct owner')
 timerAdds=timerAdds+1;active['timer:'..timerAdds]={id=data.id,activeSpellId='timer:'..timerAdds}
end,remove=function(_,id)active[id]=nil end}})end
core.magic={RANGE={Self=0,Touch=1,Target=2},ENCHANTMENT_TYPE={CastOnUse=2,CastOnStrike=1},
 effects={records={restorehealth={hitStatic='VFX_RestoreHealthHit',particle='heal.dds'}}},
 spells={records=spells},enchantments={records={[profile.enchantmentId]={id=profile.enchantmentId,
 cost=profile.chargeCost,charge=profile.maxCharge,type=2,isAutocalc=false,
 effects={{id=profile.markerEffectId,range=0,duration=0,area=0}}}}}}
package.loaded['openmw.world']={}
package.loaded['scripts.Requiem.staff_charge']=nil
local realCharge=require('scripts.Requiem.staff_charge')
local registry=require('scripts.Requiem.staff_profiles')
assert(registry.forItem(staff)==profile and registry.byKey(profile.key)==profile)
assert(registry.byRecord(staff.recordId)==profile and registry.byEnchantment(profile.enchantmentId)==profile)
assert(profile.animation==cfg.healing.animation and profile.allowRegisteredTransforms)
assert(not profile.hybridActivation and not profile.boundMarkerSpellId)
local learnKey,learnReason=require('scripts.Requiem.staff_enchanting').learnableSource(staff,weaponRecords[staff.recordId])
assert(not learnKey and learnReason~='ok','reviewed casting staff became an ordinary learning source')
local chargeOwner=dofile('scripts/Requiem/staff_test_global.lua')
script=dofile('scripts/Requiem/staff_test_player.lua');h=script.engineHandlers
script.eventHandlers.RequiemStaffTestRecord({records={}})
local deferred,replies=false,{}
function self:sendEvent(name,data)
 if deferred then replies[#replies+1]={name=name,data=data} else script.eventHandlers[name](data) end
end
local send=core.sendGlobalEvent
core.sendGlobalEvent=function(name,data)
 send(name,data)
 if name=='RequiemStaffTestCancel' or name=='RequiemStaffTestFinalize' then chargeOwner.eventHandlers[name](data) end
end
paid=function()
 local request=assert(table.remove(queue,1));chargeOwner.eventHandlers.RequiemStaffTestPay(request);return request
end
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local function eventCount(name)
 local n=0;for _,event in ipairs(events)do if event.name==name then n=n+1 end end;return n
end
local function cast()
 press();advance(cfg.prepareSeconds);release();assert(#queue==1)
 local receipt=paid();advance(2);return receipt
end
local effectCount,saveEffect,loadEffect,reject
]=]
local summon=[=[
assert(profile.key=='fleshChannel' and profile.recordId=='bm_ebony_staff_necro')
assert(profile.enchantmentId=='requiem_staff_flesh_channel_en' and profile.kind=='spell' and profile.targetSelf)
assert(profile.spellId=='requiem_conj_summon_bonewalker' and profile.maxCharge==1500
 and profile.chargeCost==50 and profile.durationSeconds==60)
local status=require('scripts.Requiem.conjuration_status')
spells[profile.spellId]={id=profile.spellId,name='Bonewalker'}
for _,duration in ipairs(status.possibleDurations(profile.spellId))do
 local id=status.recordId(profile.spellId,duration);spells[id]={id=id,name='Bonewalker timer'}
end
local summons=dofile('scripts/Requiem/conjuration.lua')
local rejected=false
I.RequiemConjuration={canDirectCast=function(id)return not rejected and summons.interface.canDirectCast(id)end,
 castDirect=summons.interface.castDirect}
local castingProfiles=require('scripts.Requiem.spell_cast_profiles')
local controller=read('scripts/Requiem/casting_controller_player.lua')
local body=assert(controller:match('(local function executeProfiledRelease%b().-)\nlocal function requestScrollRelease'))
local env=setmetatable({I=I,Actor=Actor,self=self,core=core,balance=balance,profiles=castingProfiles,cfg={},
 gameplayInput=require('scripts.Requiem.gameplay_input'),
 number=function(v,d)return tonumber(v)or d end,
 commitDirectMagicCost=function()error('item cast spent Magicka')end,
 reserveDirectMagicCost=function()error('item cast reserved Magicka')end,
 commitReservedMagicCost=function()error('item cast committed Magicka')end,
 playPreparedReleaseSound=function()end,setCastMode=function()end,
 resolveSummonPlacement=function()return {spawnX=10,spawnY=20,spawnZ=30,spawnRange=450}end,
 requiemDebugEnabled=function()return false end},{__index=_G})
local chunk=assert(loadstring(body..'\nreturn executeProfiledRelease'));setfenv(chunk,env)
env.executeProfiledRelease=chunk()
body=assert(controller:match('releaseStaff=(function%b().-)\n        end,\n        interrupt'))..'\nend'
chunk=assert(loadstring('return '..body));setfenv(chunk,env)
I.RequiemCastingController={getMode=function()return 'none' end,releaseStaff=chunk()}
effectCount=function()return eventCount('RequiemConjurationSpawn')end
saveEffect=summons.engineHandlers.onSave;loadEffect=summons.engineHandlers.onLoad
reject=function(value)rejected=value end
local function latest()
 local entries=summons.interface.getActiveSummons();return entries[#entries],entries
end
local function checks()
 local entry=latest()
 assert(entry.duration==60 and not entry.variantTier and not entry.empowered and entry.source=='staff')
 perks['requiem.conjuration.necromancy']=true
 cast();entry=latest();assert(entry.duration==75 and not entry.variantTier)
 local oldest=summons.interface.getActiveSummons()[1].instanceId
 perks['requiem.conjuration.ritualism']=true;perks['requiem.conjuration.dark_infusion']=true
 perks['requiem.conjuration.oblivion_knowledge']=true;perks['requiem.conjuration.oblivion_dominion']=true
 cast();local entries;entry,entries=latest()
 assert(entry.duration==90 and not entry.variantTier and not entry.empowered)
 assert(#entries==2 and entries[1].instanceId~=oldest and eventCount('RequiemConjurationDespawn')==1,
  'staff bypassed the ordinary summon cap or oldest-first replacement')
 local saved=saveEffect();assert(saved.activeSummons[#saved.activeSummons].darkInfusion)
 assert(saved.activeSummons[#saved.activeSummons].spawnX==10
  and saved.activeSummons[#saved.activeSummons].spawnRange==450)
end
]=]
local healing=[=[
assert(profile.key=='luckyBreak' and profile.recordId=='lucky_break')
assert(profile.enchantmentId=='requiem_staff_lucky_break_en' and profile.kind=='self')
assert(profile.spellId=='requiem_rest_heal_self_2' and profile.releaseInterface=='RequiemRestorationHealing'
 and profile.maxCharge==1000 and profile.chargeCost==20 and profile.restoreHealth==40)
local impacts=0
animation.addVfx=function(_,model,options)
 assert(model=='restore_health_hit.nif' and not options.loop
  and options.vfxId=='requiem_restoration_heal_self_2_impact');impacts=impacts+1
end
animation.removeVfx=function()end
local owner=dofile('scripts/Requiem/restoration_healing_player.lua')
I.RequiemRestorationHealing=owner.interface
assert(owner.interface.canRelease(profile.spellId),'living Lucky Break user could not heal')
effectCount=function()return impacts end
saveEffect=owner.engineHandlers.onSave;loadEffect=owner.engineHandlers.onLoad
reject=function(value)self.vampire=value end
local function checks()
 assert(vitals.health.current==50 and vitals.fatigue.current==10)
 perks['requiem.restoration.improved_healing']=true;perks['requiem.restoration.respite']=true
 skill=100;vitals.health.current=10
 cast();assert(vitals.health.current==60 and vitals.fatigue.current==60,
  'Lucky Break skipped ordinary base-skill Improved Healing/Respite or used scroll25/modified200')
 vitals.health.current=90;vitals.fatigue.current=90
 cast();assert(vitals.health.current==100 and vitals.fatigue.current==100)
 vitals.fatigue.current=10
 cast();assert(vitals.health.current==100 and vitals.fatigue.current==60,
  'full-health accepted cast lost ordinary Respite')
 reject(true);local before=charge;press();assert(not group and #queue==0 and charge==before)
 assert(not owner.interface.canRelease(profile.spellId))
 reject(false)
end
]=]
local checks=[=[
charge=profile.maxCharge
frame();assert(self.controls.use==1,'ordinary physical Use was blocked')
stance=Actor.STANCE.Spell;frame();assert(self.controls.use==0,'native enchanted-item Use escaped the guard')
stance=Actor.STANCE.Weapon
press();advance(.2);release();assert(not group and #queue==0 and effectCount()==0)
missing=true;press();assert(not group and #queue==0);missing=false
press();advance(cfg.prepareSeconds);local pose,playCount=animTime,plays
advance(3);assert(speed==0 and animTime==pose and plays==playCount and #queue==0 and effectCount()==0,
 'READY released without a real release input')
release();assert(#queue==1 and effectCount()==0 and charge==profile.maxCharge,
 'release never requested payment: '..profile.key..' queue='..#queue..' effects='..effectCount()..' charge='..tostring(charge))
local receipt=paid()
assert(charge==profile.maxCharge-profile.chargeCost and effectCount()==1 and plays==playCount and speed>0)
chargeOwner.eventHandlers.RequiemStaffTestPay(receipt)
assert(charge==profile.maxCharge-profile.chargeCost and effectCount()==1,'receipt replayed debit/effect')
advance(2);checks()
local beforeCharge,beforeEffects=charge,effectCount()
local effectSave,inputSave,paymentSave=saveEffect(),h.onSave(),chargeOwner.engineHandlers.onSave()
loadEffect(effectSave);chargeOwner.engineHandlers.onLoad(paymentSave);h.onLoad(inputSave)
chargeOwner.eventHandlers.RequiemStaffTestPay(receipt)
assert(charge==beforeCharge and effectCount()==beforeEffects,'current save replayed a completed effect')
for _,reason in ipairs({'menu','unequip','cell','load','inactive'})do
 local cell=self.cell
 press();advance(cfg.prepareSeconds);release();assert(#queue==1)
 if reason=='menu' then menu='Inventory'
 elseif reason=='unequip' then equipped=nil
 elseif reason=='cell' then self.cell={id='other'}
 elseif reason=='load' then h.onLoad(h.onSave()) else h.onInactive() end
 frame();paid();assert(charge==beforeCharge and effectCount()==beforeEffects and not group,reason)
 menu=nil;equipped=staff;self.cell=cell;advance(2)
end
-- Persist a paid, unsubmitted receipt; input load cancels and refunds it once.
charge=300;deferred=true
press();advance(cfg.prepareSeconds);release();receipt=paid()
assert(charge==300-profile.chargeCost and #replies==1 and effectCount()==beforeEffects)
inputSave=h.onSave();paymentSave=chargeOwner.engineHandlers.onSave()
chargeOwner=dofile('scripts/Requiem/staff_test_global.lua');chargeOwner.engineHandlers.onLoad(paymentSave)
h.onLoad(inputSave);assert(charge==300)
script.eventHandlers[replies[1].name](replies[1].data);replies={}
chargeOwner.eventHandlers.RequiemStaffTestCancel(receipt);chargeOwner.eventHandlers.RequiemStaffTestPay(receipt)
assert(charge==300 and effectCount()==beforeEffects,'current-save cancelled receipt replayed/refunded twice')
replies={};deferred=false;advance(2)
-- The actual effect owner may reject after payment without retaining a debit.
deferred=true
press();advance(cfg.prepareSeconds);release();paid();assert(charge==300-profile.chargeCost)
reject(true);deferred=false
local reply=table.remove(replies,1);script.eventHandlers[reply.name](reply.data)
assert(charge==300 and effectCount()==beforeEffects and not group)
reject(false);advance(2)
charge=profile.chargeCost-1;press();assert(not group and #queue==0 and effectCount()==beforeEffects)
local original=staff
for _,kind in ipairs({'temper','poison'})do
 local id='Generated:'..profile.key..':'..kind
 local item={id=id,recordId=id,count=1,parentContainer=self,isValid=function()return true end}
 weaponRecords[id]={id=id,type=5,enchant=profile.enchantmentId,mwscript=''}
 assert(not registry.forItem(item),'unregistered borrowed private ENCH became a casting staff')
 if kind=='temper' then
  sections.RequiemSmithingUpgradeCache.variants[id:lower()]={originalRecordId=profile.recordId,multiplier=1.2}
 else sections.RequiemWeaponPoisonCache.origins[id:lower()]='Generated:'..profile.key..':temper' end
 assert(registry.forItem(item)==profile and realCharge.isStaff(item))
 local key,reason=require('scripts.Requiem.staff_enchanting').learnableSource(item,weaponRecords[id])
 assert(not key and reason~='ok','registered transform bypassed learning protection')
 staff=item;equipped=item;charge=200;cast()
 assert(charge==200-profile.chargeCost and effectCount()==beforeEffects+1)
 beforeEffects=effectCount()
 weaponRecords[id].enchant='foreign-enchantment'
 assert(not registry.forItem(item));press();assert(not group and #queue==0)
end
staff=original;equipped=original
assert(magicka==100 and xp==0 and heals==0,'mock healing or ordinary spell resources/XP were used')
if requestedKey=='fleshChannel' then
 self.effects={[balance.pureBonuses.effects.summonDuration.id]=15};charge=200
 cast();local entry=latest()
 assert(math.abs(entry.duration-103.5)<.000001 and charge==150,'glove changed casting cost or applied twice')
 local saved=saveEffect();self.effects={};loadEffect(saved)
 assert(math.abs(latest().duration-103.5)<.000001)
end
report('PASS '..profile.key..': actual input/READY/GLOBAL charge/effect owner, perks/caps/current save, cancellation/refund/empty/replay and exact registered transforms')
]=]
for _,case in ipairs({{'fleshChannel',summon},{'luckyBreak',healing}})do
 for _,name in ipairs({'staff_profiles','staff_charge','staff_enchanting','enchanting_rules','cast_animation','gameplay_input',
  'enchanting_item_overrides','bow_enchantments','bound_weapon_records','smithing_upgrade_cache',
  'weapon_poison_cache','detection_actor','restoration_healing','restoration_healing_player',
  'restoration_aura_state','restoration_perks'})do package.loaded['scripts.Requiem.'..name]=nil end
 assert(loadstring('local report,requestedKey,read=...\n'..fixture..'\n'..common..case[2]..checks))(report,case[1],read)
end
