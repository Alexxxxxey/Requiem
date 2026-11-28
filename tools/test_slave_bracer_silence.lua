-- Full existing attribute owner -> native Silence aggregate -> real casting
-- consumers. Native equipment CE may be resisted; owned source may not be.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local actorPrefix=assert(read('tools/test_daedra_normal_weapons.lua'):match('^(.-)\n%-%- Ordinary, quest/unique'))
local ledger=assert(loadstring(actorPrefix..'\n'..[=[
local types=require('openmw.types');local core=require('openmw.core')
Actor.EQUIPMENT_SLOT.LeftGauntlet=2;Actor.EQUIPMENT_SLOT.RightGauntlet=3
Actor.getEquipment=function(a,slot)if slot~=nil then return a.equipment[slot]end;return a.equipment end
Actor.isDead=function(a)return a.dead==true end
local inventoryReads=0
Actor.inventory=function()inventoryReads=inventoryReads+1;error('bracer Silence must not scan inventory')end
Creature.record=function(a)return{isBiped=a.biped==true}end
local armorRecords,weaponRecords={},{}
types.Armor={TYPE={LBracer=9,RBracer=10,LGauntlet=6,RGauntlet=7},
 objectIsInstance=function(o)return o.armor==true end,record=function(o)return armorRecords[o.recordId]end}
types.Weapon={objectIsInstance=function(o)return o.weapon==true end,record=function(o)return weaponRecords[o.recordId]end}
types.Item={itemData=function()error('bracer Silence must not access item charge')end}
core.magic.ENCHANTMENT_TYPE={ConstantEffect=3};core.magic.enchantments={records={}}
local profiles={}
for _,p in ipairs(balance.enchantingMvp.gauntletPassives.profiles)do
 if p.recordId=='slave_bracer_left'or p.recordId=='slave_bracer_right'then
  profiles[p.recordId]=p
  assert(p.sourceFile=='Morrowind.esm'and p.sourceEnchantmentId=='slave_bracer_en'
   and p.trigger=='constant'and p.disenchantable==false and p.reason=='item-blocked')
  assert(#p.effects==1 and p.effects[1].id=='silence'and p.effects[1].magnitude==1)
  assert(p.sourceArmorType==(p.recordId=='slave_bracer_left'and types.Armor.TYPE.LBracer or types.Armor.TYPE.RBracer))
  core.magic.enchantments.records[p.enchantmentId]={type=3}
 end
end
assert(profiles.slave_bracer_left.enchantmentId=='requiem_gauntlet_slave_l_en'
 and profiles.slave_bracer_right.enchantmentId=='requiem_gauntlet_slave_r_en')
local function bracer(a,id,private)
 local p=assert(profiles[id]);armorRecords[id]={id=id,type=p.sourceArmorType,enchant=private or p.enchantmentId}
 return {id='copy:'..id,recordId=id,count=1,armor=true,parentContainer=a,
  data={enchantmentCharge=0,condition=37},isValid=function(o)return o.valid~=false end}
end
local function actor(kind,mr)
 local a,runtime=fixture({kind=kind==Player and'player'or kind==NPC and'npc'or'creature',id='slave-test',creatureType='creature'},kind)
 a.object=a;a.biped=true;a.values.ResistMagicka=mr;a.values.Silence=0
 local get=a.effects.getEffect
 a.effects.getEffect=function(e,id)return get(e,id=='silence'and'Silence'or id)end
 return a,runtime,dofile('scripts/Requiem/casting_status_rules.lua')
end
for _,kind in ipairs({Player,NPC,Creature})do for _,mr in ipairs({0,100})do
 local a,runtime,casting=actor(kind,mr)
 local left=bracer(a,'slave_bracer_left');local right=bracer(a,'slave_bracer_right')
 local native=0
 local function equip(l,r,amount)
  a.values.Silence=(a.values.Silence or 0)-native
  a.equipment[2],a.equipment[3]=l,r
  native=amount or 0;a.values.Silence=a.values.Silence+native
 end
 local function own(value,foreign)
  near(runtime.engineHandlers.onSave().applied.equippedArmorSilence,value)
  near(a.values.Silence,native+value+(foreign or 0))
  assert(casting.blocksSpell(a)==(native+value+(foreign or 0)>0))
 end
 tick(runtime);own(0)
 local nativeMagnitude=mr==0 and 1 or 0
 equip(left,nil,nativeMagnitude);tick(runtime);own(1)
 assert(not casting.blocksSpell(a,{kind='scroll'})and not casting.blocksSpell(a,{kind='enchantedItem'}))
 local changes=changed(a,'Silence');for _=1,8 do tick(runtime)end;own(1)
 assert(changed(a,'Silence')==changes,'steady bracer accumulated offsets')
 local saved=snapshot(runtime.engineHandlers.onSave());runtime=install(a,saved);tick(runtime);own(1)
 assert(changed(a,'Silence')==changes,'current load doubled owned Silence')
 equip(left,right,nativeMagnitude*2);tick(runtime);own(1)
 equip(nil,right,nativeMagnitude);tick(runtime);own(1)
 equip(left,nil,nativeMagnitude);tick(runtime);own(1)
 equip(nil,nil);tick(runtime);own(0)
 -- Exact slot/type/source/private CE. A stowed or borrowed source grants no
 -- unresistible offset, even if its native CE could silence naturally.
 equip(nil,left);tick(runtime);own(0);equip(right,nil);tick(runtime);own(0)
 equip(nil,nil);a.equipment[1]=left;tick(runtime);own(0);a.equipment[1]=nil
 for _,o in ipairs({left,right})do
  local slot=o==left and 2 or 3;equip(nil,nil);a.equipment[slot]=o
  local record=armorRecords[o.recordId];local p=profiles[o.recordId]
  for _,value in ipairs({6,7,o==left and 10 or 9})do record.type=value;tick(runtime);own(0)end
  record.type=p.sourceArmorType
  record.enchant=p.sourceEnchantmentId;tick(runtime);own(0);record.enchant=p.enchantmentId
  local ce=core.magic.enchantments.records[p.enchantmentId]
  core.magic.enchantments.records[p.enchantmentId]=nil;tick(runtime);own(0)
  core.magic.enchantments.records[p.enchantmentId]={type=2};tick(runtime);own(0)
  core.magic.enchantments.records[p.enchantmentId]=ce
  for _,bad in ipairs({{'count',0},{'valid',false},{'armor',false},{'parentContainer',left==o and right or left}})do
   local key,value=bad[1],bad[2];local prior=o[key];o[key]=value;tick(runtime);own(0);o[key]=prior
  end
  local foreign=bracer(a,o.recordId);foreign.recordId='foreign:'..o.recordId
  armorRecords[foreign.recordId]={id=foreign.recordId,type=p.sourceArmorType,enchant=p.enchantmentId}
  a.equipment[slot]=foreign;tick(runtime);own(0)
  a.equipment[slot]=o;tick(runtime);own(1)
  local twin=bracer(a,o.recordId);a.equipment[slot]=twin;tick(runtime);own(1)
 end
 equip(nil,nil);tick(runtime);own(0)
 -- Keep other native sources independent across their expiry, current saves,
 -- removal during load and death/revival. No Magicka/charge side effects.
 equip(left,right,nativeMagnitude*2);a.values.Silence=a.values.Silence+4;tick(runtime);own(1,4)
 saved=snapshot(runtime.engineHandlers.onSave());runtime=install(a,saved);tick(runtime);own(1,4)
 a.values.Silence=a.values.Silence-4;tick(runtime);own(1)
 a.values.Silence=a.values.Silence+3;equip(nil,nil)
 saved=snapshot(runtime.engineHandlers.onSave());runtime=install(a,saved);tick(runtime);own(0,3)
 a.values.Silence=a.values.Silence-3;tick(runtime);own(0)
 equip(left,nil,nativeMagnitude);tick(runtime);own(1)
 a.dead=true;tick(runtime);own(0);a.dead=false;tick(runtime);own(1)
 if kind==Creature then a.biped=false;tick(runtime);own(0);a.biped=true;tick(runtime);own(1)end
 if kind~=Player then
  a.processing=false;equip(nil,nil);tick(runtime)
  near(runtime.engineHandlers.onSave().applied.equippedArmorSilence,1)
  a.processing=true;tick(runtime);own(0)
 end
 equip(nil,nil);tick(runtime);own(0)
 local fork=balance.enchantingMvp.reviewedUniqueMelee.byKey.fork
 weaponRecords[fork.recordId]={id=fork.recordId,enchant=fork.enchantmentId}
 local held={recordId=fork.recordId,weapon=true,isValid=function()return true end}
 a.equipment[1]=held;equip(left,right);tick(runtime)
 near(runtime.engineHandlers.onSave().applied.equippedWeaponSilence,0)
 near(runtime.engineHandlers.onSave().applied.equippedArmorSilence,1);near(a.values.Silence,1)
 equip(nil,nil);tick(runtime);near(a.values.Silence,0)
 a.equipment[1]=nil;tick(runtime);own(0)
 for _,o in ipairs({left,right})do assert(o.data.enchantmentCharge==0 and o.data.condition==37)end
 near(a.resources.magicka.current,100);near(a.resources.magicka.modifier,0)
 near(a.values.Reflect,0)
end end
assert(inventoryReads==0)
report('PASS: full attribute owner Slave bracer Silence at MR0/100 for Player/NPC/biped, exact source/type/private CE/slot/owner/copies and invalid-source rejection; binary either/both/removing-one, foreign-source expiry/current-save/remove/death/processing lifecycle, Fork isolation, no MP/charge/inventory scan')
-- Independent closure remains wired to the actual attribute owner after the
-- real casting fixture changes its own public engine services below.
local a,runtime=actor(Player,100);local left=bracer(a,'slave_bracer_left');local foreign=0
return {
 update=function(worn,value)
  a.values.Silence=(a.values.Silence or 0)-foreign+value;foreign=value
  a.equipment[2]=worn and left or nil;tick(runtime);return a.values.Silence or 0
 end,
 own=function()return runtime.engineHandlers.onSave().applied.equippedArmorSilence end,
}
]=]))()
print=report
-- Reuse the real Quick/Prepared/channel/scroll input and payment cases already
-- feed them the bracer's actual aggregate, not a new gate.
local silenceSource=read('tools/test_illusion_silence_casting.lua')
local castingPrefix=assert(silenceSource:match('^(.-)\n%-%- Native aggregate'))
local cases=[=[local equipped,foreign=false,0
local function nativeAggregate()
 -- Model the native CE fully resisted at MR100: only the actual existing
 -- equipped ledger guarantees the native Silence aggregate used by casting.
 silence=ledger.update(equipped,foreign)
 assert(ledger.own()==(equipped and effect.magnitude or 0))
end
local function equip(value)equipped=value;nativeAggregate()end
local function foreignSource(value)foreign=value;nativeAggregate()end
local function unpress()f.quick(false);f.use(false);f.frame(0)end

for _,quick in ipairs({true,false})do
 selectSpell();equip(true);local before=reserves
 if quick then e.beginPress();assert(e.pressKind=='blocked');e.endPress()
 else e.beginReadyPress();assert(not e.readyProfile)end
 assert(reserves==before and bank==100 and next(owed)==nil)
 assert(e.castingStatus.isSilenced(f.self) and e.castingStatus.blocksSpell(f.self))
 assert(not e.castingStatus.blocksSpell(f.self,{kind='scroll'}))
 equip(false);unpress()
end
-- A restorative selection cannot cure its own equipped source by entering
-- the spell path, nor can expiration of an unrelated Silence clear the Slave bracer.
selectSpell();f.choose('requiem_rest_cure_poison');equip(true);foreignSource(1)
e.beginPress();assert(e.pressKind=='blocked');e.endPress()
foreignSource(0);assert(e.castingStatus.isSilenced(f.self))
e.beginReadyPress();assert(not e.readyProfile and bank==100)
foreignSource(2);equip(false);assert(e.castingStatus.isSilenced(f.self))
foreignSource(0);assert(not e.castingStatus.isSilenced(f.self));unpress()

for _,quick in ipairs({true,false})do for _,ready in ipairs({false,true})do
 selectSpell();equip(false);local r,rr,d=reserves,refunds,f.counters().dispatch
 held(quick,ready and 3 or .01);assert(reserves==r+1 and bank==90)
 equip(true);f.frame(.01)
 assert(refunds==rr+1 and bank==100 and not e.readyProfile and not e.channelPreparation)
 equip(false);f.frame(1)
 assert(reserves==r+1 and refunds==rr+1 and f.counters().dispatch==d,
  'removing Slave bracer restarted a held spell or refunded twice: quick='..tostring(quick)..' ready='..tostring(ready)
   ..' reserves='..reserves..'/'..r..' refunds='..refunds..'/'..rr..' dispatch='..f.counters().dispatch..'/'..d)
 unpress()
end end

-- Actual channel preparation and active ownership use the same native gate.
local channelId='requiem_detect_life_spell'
local active,starts,stops=false,0,0
I.RequiemDetectChannel={canStart=function()return true end,isActive=function()return active end,
 cancelPreparation=function()end,setExternalActive=function(v)
  active=v;if v then starts=starts+1 else stops=stops+1 end;return true
 end}
for _,prepared in ipairs({false,true})do
 equip(false);f.choose(channelId);local before=starts
 held(true,prepared and 3 or .01)
 if prepared then assert(active and starts==before+1)else assert(e.channelPreparation)end
 equip(true);f.frame(.01);assert(not active and not e.channelPreparation)
 equip(false);f.frame(1);assert(starts==before+(prepared and 1 or 0))
 unpress()
end
assert(stops>0)

-- Existing item exceptions remain: charged item release and paid scrolls do
-- not become ordinary spells merely because native Silence comes from a Slave bracer.
f.chooseItem();equip(true)
local itemCasts=0;e.triggerOssc=function()itemCasts=itemCasts+1 end
held(true,.02);assert(e.pressKind=='legacy-normal');f.quick(false);f.frame(0)
assert(itemCasts==1 and bank==100)
for _,quick in ipairs({true,false})do
 equip(false);local stack=f.select(scroll,2);equip(true)
 local r,d,removed=reserves,f.counters().dispatch,f.counters().removed
 f.begin(quick);f.frame(.01);f.prepared(quick);f.release(quick);f.payAndComplete()
 assert(stack.count==1 and f.counters().removed==removed+1 and f.counters().dispatch==d+1)
 assert(reserves==r and bank==100)
end
assert(commits==0 and next(owed)==nil)
report('PASS Slave bracer equipped native Silence1: actual attribute ledger at resisted nativeCE/MR100 feeds real PLAYER Quick/Ready/restorative and channel gates; preparation/READY canceled/refunded once, foreign-source expiry/unequip/no held restart; charged items/paid scrolls unchanged')
]=]
local run=assert(loadstring(castingPrefix..'\nreturn function(ledger)\nlocal effect={magnitude=1}\n'..cases..'\nend'))()
assert(xpcall(function()run(ledger)end,debug.traceback))
print=report
