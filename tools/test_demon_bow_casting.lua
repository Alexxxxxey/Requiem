-- Actual shared casting/payment/bound owners, parameterized by original source.
-- Independent authored TEST balance facts; never infer the expected charge from config.
local report=print
local cases=(...) or {
 {'demonLongbow','demon longbow',300,20,'requiem_demon_longbow_binding'},
 {'devilLongbow','devil longbow',300,20,'requiem_devil_longbow_binding'},
 {'fiendLongbow','fiend longbow',300,20,'requiem_fiend_longbow_binding'},
}
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local healingFixture=assert(read('tools/test_staff_healing.lua'):match('^(.-)\n%-%- Early release'))
local nativeConsumers={'staff_profiles','staff_enchanting','staff_charge','enchanting_rules','bow_enchantments','cast_animation','gameplay_input',
 'smithing_upgrade_cache','weapon_poison_cache','bound_weapon_records'}
for _,case in ipairs(cases)do
 for _,name in ipairs(nativeConsumers)do package.loaded['scripts.Requiem.'..name]=nil end
 local configured=require('scripts.Requiem.staff_profiles').byRecord(case[2])
 local fixture,count=healingFixture:gsub('local profile=cfg.healing','local profile=select(7,...) or cfg[(...)]',1)
 assert(count==1)
 fixture,count=fixture:gsub("recordId='healing%-staff'",'recordId=profile.recordId',1)
 assert(count==1)
 assert(loadstring('local report=select(6,...)\n'..fixture..'\n'..[=[
local sourceKey,expectedRecordId,expectedMaxCharge,expectedChargeCost=...
local expectedSpell=select(8,...) or cfg.demonLongbow.spellId
local expectedGroup=select(9,...) or 'bowandarrow'
local expectedType=select(10,...) or 9
local expectedItem=select(11,...) or 'requiem_bound_heavy_bow'
assert(profile.recordId==expectedRecordId)
assert(profile.maxCharge==expectedMaxCharge and profile.chargeCost==expectedChargeCost)
assert(profile.durationSeconds==60 and profile.spellId==expectedSpell and profile.allowRegisteredTransforms)
assert(profile.animation==cfg.healing.animation and profile.weaponAnimationGroup==expectedGroup)
assert((profile.boundItemId or require('scripts.Requiem.spell_catalog').get(profile.spellId).boundItemId)==expectedItem)
local core=require('openmw.core')
local types=require('openmw.types')
local Actor=types.Actor
self.id='player';self.type=types.Player
staff.id='original-weapon';staff.count=1;staff.parentContainer=self
types.Player.objectIsInstance=function(a)return a==self end
types.Weapon.TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,BluntOneHand=3,
 BluntTwoWide=5,SpearTwoWide=6,AxeTwoHand=8,MarksmanBow=9}
types.Weapon.record=function(item)
 return {id=item.recordId,type=expectedType,enchant=item==staff and profile.enchantmentId or ''}
end
local context='player'
local nativeData=setmetatable({}, {__index=function(_,key)
 assert(key=='enchantmentCharge');return charge
end,__newindex=function(_,key,value)
 assert(context=='global','PLAYER inventory ItemData is read-only')
 assert(key=='enchantmentCharge');charge=value
end})
types.Item={itemData=function(item)assert(item==staff);return nativeData end}
assert(not pcall(function()nativeData.enchantmentCharge=1 end))
local sections={RequiemWeaponPoisonCache={origins={}},RequiemSmithingUpgradeCache={entries={},variants={}},
 RequiemBoundWeaponRecords={records={}},RequiemEnchantingOrigins={origins={}}}
local function copy(value)
 if type(value)~='table' then return value end
 local result={};for k,v in pairs(value)do result[k]=copy(v)end;return result
end
require('openmw.storage').globalSection=function(name)
 local section=assert(sections[name]);return {getCopy=function(_,key)return copy(section[key])end}
end
core.magic={RANGE={Self=0},ENCHANTMENT_TYPE={CastOnUse=2,CastOnStrike=1},
 spells={records={[profile.boundMarkerSpellId]={id=profile.boundMarkerSpellId}}},
 enchantments={records={[profile.enchantmentId]={cost=expectedChargeCost,charge=expectedMaxCharge,type=2,
 isAutocalc=false,effects={{id=profile.markerEffectId,range=0}}}}}}
package.loaded['openmw.world']={}
package.loaded['scripts.Requiem.staff_charge']=nil
local realCharge=require('scripts.Requiem.staff_charge')
-- The reused healing harness initially imports its mock charge reader. Reload
-- the real input owner after native APIs exist so its LOCAL reader is real too.
script=dofile('scripts/Requiem/staff_test_player.lua');h=script.engineHandlers
script.eventHandlers.RequiemStaffTestRecord({records={}})
local chargeOwner=dofile('scripts/Requiem/staff_test_global.lua')
local function globalEvent(name,data)
 local previous=context;context='global';chargeOwner.eventHandlers[name](data);context=previous
end
function self:sendEvent(name,data)
 local previous=context;context='player';script.eventHandlers[name](data);context=previous
end
local send=core.sendGlobalEvent
core.sendGlobalEvent=function(name,data)
 send(name,data)
 if name=='RequiemStaffTestCancel' or name=='RequiemStaffTestFinalize' then
  globalEvent(name,data)
 end
end
paid=function()
 local request=assert(table.remove(queue,1))
 globalEvent('RequiemStaffTestPay',request)
 return request
end
local markers={}
Actor.activeSpells=function()return {add=function(_,data)
 assert(data.id==profile.boundMarkerSpellId and data.effects[1]==0)
 assert(data.ignoreReflect and data.ignoreResistances and data.ignoreSpellAbsorption)
 markers[#markers+1]=data
end}end
local bound={recordId='temporary-bound-bow',isValid=function()return true end}
I.RequiemBoundWeapons={isEnchantmentReplacement=function(item,original)
 return item==bound and original==staff
end}
local castingProfiles=require('scripts.Requiem.spell_cast_profiles')
local f=assert(io.open('scripts/Requiem/casting_controller_player.lua'));local source=f:read('*a');f:close()
local body=assert(source:match('(local function executeProfiledRelease%b().-)\nlocal function requestScrollRelease'))
local env=setmetatable({I=I,Actor=Actor,self=self,core=core,balance=balance,profiles=castingProfiles,cfg={},
 gameplayInput=require('scripts.Requiem.gameplay_input'),
 number=function(v,d)return tonumber(v) or d end,
 commitDirectMagicCost=function()error('item cast spent Magicka')end,
 playPreparedReleaseSound=function()error('duplicate item release audio')end,setCastMode=function()end,
 requiemDebugEnabled=function()return false end,
},{__index=_G})
local chunk=assert(loadstring(body..'\nreturn executeProfiledRelease'));setfenv(chunk,env)
env.executeProfiledRelease=chunk()
local apiBody=assert(source:match('releaseStaff=(function%b().-)\n        end,\n        interrupt'))..'\nend'
chunk=assert(loadstring('return '..apiBody));setfenv(chunk,env)
I.RequiemCastingController={getMode=function()return 'none' end,releaseStaff=chunk()}
charge=nil
local full=assert(realCharge.inspect(staff))
assert(full.currentCharge==expectedMaxCharge and full.maxCharge==expectedMaxCharge)
charge=expectedMaxCharge
local info=assert(realCharge.inspect(staff));assert(info.cost==expectedChargeCost and info.profile==profile)
assert(not require('scripts.Requiem.bow_enchantments').source(staff),'binding must not be on-strike')
local impostor={recordId='another-bow',isValid=function()return true end}
local record=types.Weapon.record
types.Weapon.record=function()return {enchant=profile.enchantmentId,type=expectedType}end
assert(not realCharge.isStaff(impostor),'shared ENCH must not claim another weapon')
equipped=impostor;press();assert(not group and #queue==0,'foreign source started owned cast')
equipped=staff
types.Weapon.record=record
local registry=require('scripts.Requiem.staff_profiles')
assert(registry.forItem(staff)==profile and registry.byRecord(expectedRecordId)==profile)
assert(registry.byEnchantment(profile.enchantmentId)==profile)
assert(registry.byBoundMarker(profile.boundMarkerSpellId)==profile)
-- A correct original record with a foreign/native selector is also rejected.
for _,foreignEnchant in ipairs({'native_self','bound longbow_en','devil longbow_en','fiend_longbow_en',
 cfg.demonLongbow.enchantmentId,cfg.devilLongbow.enchantmentId,cfg.fiendLongbow.enchantmentId})do
 if foreignEnchant~=profile.enchantmentId then
  types.Weapon.record=function(item)return {id=item.recordId,enchant=foreignEnchant,type=expectedType}end
  assert(not realCharge.isStaff(staff) and not registry.forItem(staff),'wrong ENCH claimed exact source')
  press();assert(not group and #queue==0,'foreign ENCH started owned cast')
 end
end
types.Weapon.record=record

-- Early release and arbitrarily long READY do not charge or materialize.
press();advance(.2);release();assert(#markers==0 and #queue==0 and charge==expectedMaxCharge)
press();advance(cfg.prepareSeconds);local readyPose=animTime;local playCount=plays
advance(5);assert(speed==0 and animTime==readyPose and #markers==0 and #queue==0)
release();assert(#queue==1 and #markers==0 and charge==expectedMaxCharge and speed==0)
advance(.3);assert(#markers==0 and equipped==staff,'before payment '..#markers..' '..tostring(equipped==staff))
local receipt=paid();assert(#markers==1 and charge==expectedMaxCharge-expectedChargeCost and speed>0,'paid result '..#markers..' '..charge..' '..speed)
assert(plays==playCount and magicka==100 and xp==0)
-- Current-save terminal receipt never replays the paid effect or charge.
local saved=chargeOwner.engineHandlers.onSave();chargeOwner.engineHandlers.onLoad(saved)
globalEvent('RequiemStaffTestPay',receipt)
assert(#markers==1 and charge==expectedMaxCharge-expectedChargeCost)
-- Deliberate replacement preserves recovery on the same animation instance.
equipped=bound;advance(.15);assert(group:find('requiemcastaimed',1,true)==1 and plays==playCount and speed>0)
advance(2);assert(not group and #markers==1)
equipped=staff

-- Interruption before payment cannot create a bow or spend its charge.
for _,reason in ipairs({'menu','unequip','cell','load'})do
 press();advance(cfg.prepareSeconds);release();local previousCell=self.cell
 if reason=='menu' then menu='Inventory'
 elseif reason=='unequip' then equipped=impostor
 elseif reason=='cell' then self.cell={id='other'}
 else h.onLoad(h.onSave()) end
 frame();paid();assert(#markers==1 and charge==expectedMaxCharge-expectedChargeCost and not group)
 menu=nil;equipped=staff;self.cell=previousCell;advance(2)
end
-- Missing native marker fails after reservation and rolls payment back.
press();advance(cfg.prepareSeconds);release()
local marker=core.magic.spells.records[profile.boundMarkerSpellId]
core.magic.spells.records[profile.boundMarkerSpellId]=nil
paid();assert(#markers==1 and charge==expectedMaxCharge-expectedChargeCost and not group)
core.magic.spells.records[profile.boundMarkerSpellId]=marker
-- Actual bow attack group, even after button-up, blocks cast preparation.
local playing=animation.isPlaying
animation.isPlaying=function(_,g)return g==profile.weaponAnimationGroup or playing(self,g)end
press();assert(not group);animation.isPlaying=playing;advance(2)
-- A live Conjuration duration perk must not change the item's fixed60s marker.
I.RequiemPerks={isActive=function()error('item duration must not consult spell-duration perks')end}
press();advance(cfg.prepareSeconds);release();paid()
assert(#markers==2 and charge==expectedMaxCharge-2*expectedChargeCost)
equipped=impostor;frame();assert(not group,'manual switch must cancel recovery')
equipped=staff;advance(2)
charge=0;press();assert(not group and #markers==2)
-- The exact source instance may have a registered generated record. Exercise
-- the real input, GLOBAL authentication/debit and release for each provenance.
for _,variant in ipairs({'poison','temper','poison-temper'})do
 local id='generated:'..variant..':'..profile.key
 if variant=='poison' then sections.RequiemWeaponPoisonCache.origins[id]=expectedRecordId
 elseif variant=='temper' then sections.RequiemSmithingUpgradeCache.variants[id]={originalRecordId=expectedRecordId,multiplier=1.25}
 else
  local tempered='generated:temper:'..profile.key
  sections.RequiemWeaponPoisonCache.origins[id]=tempered
  sections.RequiemSmithingUpgradeCache.variants[tempered]={originalRecordId=expectedRecordId,multiplier=1.25}
 end
 staff.recordId=id;charge=expectedMaxCharge
 assert(registry.forItem(staff)==profile and realCharge.inspect(staff).cost==expectedChargeCost)
 local before=#markers
 press();advance(cfg.prepareSeconds);release();assert(#queue==1)
 paid();assert(#markers==before+1 and charge==expectedMaxCharge-expectedChargeCost)
 advance(2);assert(not group)
end
staff.recordId=expectedRecordId
assert(magicka==100 and xp==0)
report('PASS '..expectedRecordId..': actual PLAYER/GLOBAL native charge and release, exact/poison/temper/stacked sources, hold, one paid binding, source/ENCH guards, cancel/refund/replay, recovery, no Magicka/XP')
]=]))(case[1],case[2],case[3],case[4],case[5],report,configured,case[6],case[7],case[8],case[9])
end

-- The actual bound lifecycle must restore each distinct source, not just Demon.
local boundFixture=assert(read('tools/test_bound_weapon_equip.lua'):match('^(.-)\nstart%(%)'))
for _,case in ipairs(cases)do
 package.loaded['scripts.Requiem.staff_profiles']=nil
 package.loaded['scripts.Requiem.smithing_upgrade_cache']=nil
 package.loaded['scripts.Requiem.weapon_poison_cache']=nil
 local fixture,count=boundFixture:gsub("id='requiem_conj_bound_heavy_bow'",'id=fixtureMarkerId',1)
 assert(count==1)
 fixture,count=fixture:gsub('ok=true,item=new,ammo=ammo','ok=true,item=new,ammo=fixtureAmmo and ammo or nil',1)
 assert(count==1)
 fixture,count=fixture:gsub('queued%[2%]==ammo','(not fixtureAmmo or queued[2]==ammo)',1)
 assert(count==1)
 assert(loadstring('local fixtureMarkerId=select(2,...)\nlocal fixtureAmmo=select(5,...)\n'..fixture..'\n'..[=[
local sourceKey,markerId,report,expectedRecordId,hasAmmo,expectedSpell,expectedItem=...
local types=require('openmw.types')
local W={MarksmanBow=9}
local records={}
types.Weapon={TYPE=W,objectIsInstance=function(object)return object and object.recordId~=nil end,
 record=function(object)return records[type(object)=='string' and object or object.recordId]end}
local sections={RequiemWeaponPoisonCache={origins={}},RequiemSmithingUpgradeCache={entries={},variants={}}}
local function copy(value)
 if type(value)~='table' then return value end
 local result={};for k,v in pairs(value)do result[k]=copy(v)end;return result
end
package.loaded['openmw.storage']={globalSection=function(name)
 local section=assert(sections[name]);return {getCopy=function(_,key)return copy(section[key])end}
end}
local registry=require('scripts.Requiem.staff_profiles')
local cfg=assert(registry.byRecord(expectedRecordId))
require('openmw.interfaces').RequiemPerks={isActive=function(id)
 return id=='requiem.conjuration.mystic_maelstrom' or id=='requiem.conjuration.mystic_banishment'
  or id=='requiem.conjuration.mystic_disruption'
end}
expectedSpell=expectedSpell or 'requiem_conj_bound_heavy_bow'
expectedItem=expectedItem or 'requiem_bound_heavy_bow'
assert(cfg.boundMarkerSpellId==markerId and cfg.durationSeconds==60)
records[cfg.recordId]={id=cfg.recordId,enchant=cfg.enchantmentId,type=hasAmmo and 9 or 1}
local oldAmmo=item('original-arrows')
old.recordId=cfg.recordId;old.parentContainer=self;oldAmmo.parentContainer=self
equip[2]=oldAmmo
-- Public provenance resolver is actual code, including poison over temper.
local upgrade=require('scripts.Requiem.smithing_upgrade_cache')
for _,variant in ipairs({'exact','poison','temper','poison-temper'})do
 local id=variant=='exact' and cfg.recordId or 'generated:'..variant..':'..cfg.key
 old.recordId=id
 records[id]={id=id,enchant=cfg.enchantmentId,type=hasAmmo and 9 or 1}
 if variant=='poison' then sections.RequiemWeaponPoisonCache.origins[id]=cfg.recordId
 elseif variant=='temper' then sections.RequiemSmithingUpgradeCache.variants[id]={originalRecordId=cfg.recordId,multiplier=1.25}
 elseif variant=='poison-temper' then
  local tempered='generated:temper:'..cfg.key
  sections.RequiemWeaponPoisonCache.origins[id]=tempered
  sections.RequiemSmithingUpgradeCache.variants[tempered]={originalRecordId=cfg.recordId,multiplier=1.25}
 end
 assert(upgrade.originalRecordId(old)==cfg.recordId and registry.forItem(old)==cfg)
 old.condition=417;old.enchantmentCharge=73;old.coating='source-only-poison'
 equip[2]=oldAmmo
 start()
 local request
 for _,event in ipairs(events)do if event.name=='RequiemBoundWeaponCreate' then request=event.data end end
 assert(request and request.spellId==expectedSpell and request.itemId==expectedItem)
 assert(request.mysticMaelstrom and request.mysticBanishment and request.mysticDisruption)
 assert(hasAmmo and request.ammoId=='requiem_bound_arrow' or not hasAmmo and request.ammoId==nil)
 flush();api.engineHandlers.onUpdate(.01)
 assert(api.interface.isEnchantmentReplacement(new,old),'source identity lost for '..variant)
 local saved=api.engineHandlers.onSave()
 api=dofile('scripts/Requiem/bound_weapons.lua');api.engineHandlers.onLoad(saved)
 assert(api.interface.isEnchantmentReplacement(new,old))
 local traits=assert(api.interface.getTraitsForItem(new))
 assert(traits.mysticMaelstrom and traits.mysticBanishment and traits.mysticDisruption)
 active={};api.engineHandlers.onUpdate(.1);flush()
 assert(equip[1]==old and equip[2]==oldAmmo,'expiry/Dispel must restore exact '..variant..' instance')
 assert(old.condition==417 and old.enchantmentCharge==73 and old.coating=='source-only-poison')
end
old.recordId=cfg.recordId
start();flush();api.engineHandlers.onUpdate(.01)
assert(api.interface.isEnchantmentReplacement(new,old))
local saved=api.engineHandlers.onSave()
api=dofile('scripts/Requiem/bound_weapons.lua');api.engineHandlers.onLoad(saved)
assert(api.interface.isEnchantmentReplacement(new,old))
active={};api.engineHandlers.onUpdate(.1);flush()
assert(equip[1]==old and equip[2]==oldAmmo,'expiry must restore source and original ammunition')
-- A later weapon/ammo choice remains authoritative.
start();flush();api.engineHandlers.onUpdate(.01)
local chosen,arrows=item('chosen'),item('chosen-arrows')
equip[1]=chosen;equip[2]=arrows
active={};api.engineHandlers.onUpdate(.1);flush()
assert(equip[1]==chosen and equip[2]==arrows)
-- Dropping/transferring the source cannot equip it from another inventory.
equip[2]=oldAmmo;start();flush();api.engineHandlers.onUpdate(.01)
old.parentContainer=nil;active={};api.engineHandlers.onUpdate(.1);flush()
assert(equip[1]~=old and equip[2]==oldAmmo)
-- Empty original ammo slot is preserved as an intentional empty slot.
old.parentContainer=self;equip[2]=nil
start();flush();api.engineHandlers.onUpdate(.01)
active={};api.engineHandlers.onUpdate(.1);flush()
assert(equip[1]==old and equip[2]==nil)
-- Intentional sheath ends the marker and restores the original source too.
start();flush();api.engineHandlers.onUpdate(.01);api.engineHandlers.onUpdate(.4)
stance=0;api.engineHandlers.onUpdate(.1);flush()
assert(equip[1]==old and events[#events].name=='RequiemBoundWeaponCleanup')
report('PASS '..cfg.recordId..': actual bound mapping/deferred equip, exact+poison+temper+stacked provenance, exact current-save restore, source charge/coating preserved, Dispel/sheath, empty ammo/manual/drop isolation')
]=]))(case[1],case[5],report,case[2],case[8]==nil or case[8]==9,case[6],case[9])
end
