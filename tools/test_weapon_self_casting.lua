-- The existing registry/timeline/payment owner accepts any explicitly reworked
-- weapon type. These synthetic profiles never add items to the game or test grants.
local file=assert(io.open('tools/test_staff_healing.lua'))
local fixture=file:read('*a');file:close()
fixture=assert(fixture:match('^(.-)\n%-%- Early release'))
assert(loadstring(fixture..'\n'..[=[
local core=require('openmw.core')
local types=require('openmw.types')
local profiles=require('scripts.Requiem.staff_profiles')
local Weapon,Actor=types.Weapon,types.Actor
Weapon.TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,
 BluntOneHand=3,BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,
 AxeTwoHand=8,MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13}
local kinds={
 {'ShortBladeOneHand','weapononehand'}, {'LongBladeOneHand','weapononehand'},
 {'LongBladeTwoHand','weapontwohand'}, {'BluntOneHand','weapononehand'},
 {'BluntTwoClose','weapontwohand'}, {'BluntTwoWide','weapontwowide'},
 {'SpearTwoWide','weapontwowide'}, {'AxeOneHand','weapononehand'},
 {'AxeTwoHand','weapontwohand'}, {'MarksmanBow','bowandarrow'},
 {'MarksmanCrossbow','crossbow'}, {'MarksmanThrown','throwweapon'},
}
-- Simulate one exact, approved Self weapon profile, using the existing heal
-- interface contract and actual timeline. No catch-all native Self/ENCH discovery.
profile.recordId='requiem_model_self_weapon'
staff.recordId=profile.recordId;staff.type=Weapon;staff.count=1
staff.id='held-owned-weapon';staff.parentContainer=self
self.id='player';self.type=types.Player
types.Player.objectIsInstance=function(a)return a==self end
local records={[staff.recordId]={id=staff.recordId,type=0,enchant=profile.enchantmentId}}
Weapon.objectIsInstance=function(item)return item and item.type==Weapon end
Weapon.record=function(value)return records[type(value)=='string' and value or value.recordId] end
local nativeData=setmetatable({}, {__index=function(_,key)
 assert(key=='enchantmentCharge');return charge
end,__newindex=function(_,key,value)assert(key=='enchantmentCharge');charge=value end})
types.Item={itemData=function(item)assert(item==staff);return nativeData end}
core.magic={RANGE={Self=0,Target=2},ENCHANTMENT_TYPE={CastOnUse=2,CastOnStrike=1},
 enchantments={records={[profile.enchantmentId]={cost=40,charge=600,type=2,
 effects={{id=profile.markerEffectId,range=0}}}}}}
package.loaded['openmw.world']={}
package.loaded['scripts.Requiem.staff_charge']=nil
local realCharge=require('scripts.Requiem.staff_charge')
local chargeOwner=dofile('scripts/Requiem/staff_test_global.lua')
-- Reload the actual input owner after installing the real charge reader.
script=dofile('scripts/Requiem/staff_test_player.lua');h=script.engineHandlers
script.eventHandlers.RequiemStaffTestRecord({records={}})
function self:sendEvent(name,data)script.eventHandlers[name](data)end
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
local activeAttack,attackHeld=nil,false
local isPlaying=animation.isPlaying
animation.isPlaying=function(actor,g)return g==activeAttack or isPlaying(actor,g)end
require('openmw.input').getBooleanActionValue=function(key)return key=='Use' and attackHeld end

for _,entry in ipairs(kinds) do
 records[staff.recordId].type=assert(Weapon.TYPE[entry[1]])
 assert(profiles.forItem(staff)==profile,entry[1]..' rejected an owned weapon')
 local before,previous=charge,heals
 held=false;frame();assert(self.controls.use==1,'ordinary attack input was suppressed')
 activeAttack=entry[2];press()
 assert(not group and #queue==0,entry[1]..' cast started during physical attack')
 activeAttack=nil
 attackHeld=true;press();assert(not group and #queue==0);attackHeld=false
 press();advance(.2);release()
 assert(charge==before and heals==previous and #queue==0,'early release paid/applied')
 press();advance(cfg.prepareSeconds);local startCount=plays
 advance(2);assert(speed==0 and heals==previous and charge==before and #queue==0)
 release();assert(#queue==1 and heals==previous and charge==before)
 local receipt=paid()
 assert(charge==before-40 and heals==previous+1 and magicka==100 and xp==0)
 assert(plays==startCount and group:find('requiemcastaimed',1,true)==1,'release restarted or changed the pose')
 chargeOwner.eventHandlers.RequiemStaffTestPay(receipt)
 assert(charge==before-40 and heals==previous+1,'payment reply replayed cast')
 advance(2);assert(not group)
end
-- The supported alternate one-handed animation must also exclude casting.
activeAttack='weapononehand1';press();assert(not group and #queue==0);activeAttack=nil
profile.weaponAnimationGroup='custom_owned_attack'
activeAttack=profile.weaponAnimationGroup;press();assert(not group and #queue==0)
activeAttack=nil;profile.weaponAnimationGroup=nil

-- A native Self enchantment and a foreign copy of a reviewed ENCH are neither
-- admitted into the registry nor charged by this controller.
local foreign={recordId='unreviewed_weapon',type=Weapon,isValid=function()return true end}
records[foreign.recordId]={id=foreign.recordId,type=0,enchant='native_self'}
core.magic.enchantments.records.native_self={type=2,cost=5,charge=100,
 effects={{id='restorehealth',range=0,duration=1,magnitudeMin=10,magnitudeMax=10}}}
for _,enchant in ipairs({'native_self',profile.enchantmentId}) do
 records[foreign.recordId].enchant=enchant;equipped=foreign
 assert(not profiles.forItem(foreign) and not realCharge.isStaff(foreign))
 press();assert(not group and #queue==0 and self.controls.use==1)
end
equipped=staff;charge=80
-- Current owner still cancels before an asynchronous debit, even for a 1H weapon.
records[staff.recordId].type=Weapon.TYPE.ShortBladeOneHand
local previous=heals
press();advance(cfg.prepareSeconds);release();menu='Inventory';frame();paid()
assert(charge==80 and heals==previous and not group)
menu=nil;advance(2)
-- A failed effect after GLOBAL payment rolls back that exact reservation.
press();advance(cfg.prepareSeconds);release();blocked=true;paid()
assert(charge==80 and heals==previous and not group)
blocked=false;advance(2);charge=0;press();assert(not group and #queue==0)
print('PASS owned Self weapon casting: 12 weapon types, all attack groups, explicit registry isolation, actual timeline/charge, hold/release, cancellation/refund, empty charge, unchanged ordinary attacks and no Magicka/XP')
]=]))()
