-- Exercise actual equipment-aware routes; no OSSC interface is available.
local balance=require('scripts.Requiem.balance_config')
local actor={}
local stance,left,right=0,nil,nil
local weaponTypes={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,BluntOneHand=3,
 BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,MarksmanBow=9,MarksmanCrossbow=10}
local types={Actor={STANCE={Nothing=0,Weapon=1,Spell=2},EQUIPMENT_SLOT={CarriedLeft=1,CarriedRight=2},
 getStance=function(a)assert(a==actor);return stance end,
 getEquipment=function(a,slot)assert(a==actor);return slot==1 and left or slot==2 and right or nil end},
 Weapon={TYPE=weaponTypes,objectIsInstance=function(o)return o.weapon==true end,record=function(o)return {type=o.kind} end}}
package.loaded['openmw.types']=types
package.loaded['openmw.self']=actor
package.loaded['openmw.interfaces']={}
package.loaded['openmw.animation']={}
local cast=require('scripts.Requiem.cast_animation')
local profile={animationProfile='boundWeapon'}
local function check(expected)
 for _,mode in ipairs({'quick','preparedNormal','channel','staffPrepared'})do
  local route=cast.resolve(profile,mode)
  assert(route.group=='requiemcastaimed'..(mode=='channel' and 'channel' or '')..expected,mode..' '..route.group)
  assert(route.readyKey=='ready' and route.backend=='Requiem')
  assert(route.leftArmOnly==(expected:sub(1,4)=='left'))
  assert(route.rightArmOnly==(expected=='right' or expected=='rightweapon'))
 end
end
check('left')
stance=1;right={weapon=true,kind=weaponTypes.LongBladeOneHand};check('left1h')
left={shield=true};check('rightweapon')
left={torch=true};check('rightweapon')
right=nil;check('right')
for _,kind in ipairs({'LongBladeTwoHand','BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeTwoHand','MarksmanCrossbow'})do
 right={weapon=true,kind=weaponTypes[kind]};check(kind=='MarksmanCrossbow' and 'leftcrossbow' or (kind=='BluntTwoWide' or kind=='SpearTwoWide') and 'left2w' or 'left2c')
end
right={weapon=true,kind=weaponTypes.MarksmanBow};check('right')
assert(cast.resolve({animationHand='right'},'quick').group=='requiemcastselfright')
stance=2;check('left') -- ready-magic has freed the casting hands
local fire=balance.magicCasting.spells.requiem_fire_storm
assert(fire.animationHand=='both' and fire.requireFreeHands)
local ritual=cast.resolve(fire,'preparedNormal')
assert(ritual.hands=='both' and ritual.group=='requiemcastritualboth' and not ritual.isChannel)
assert(not require('scripts.Requiem.spell_cast_profiles').empoweredDefinition(fire))
for _,key in ipairs({'default','reflect','summon','bound','masterRitual'})do
 local route=cast.resolve({animationProfile=key},'preparedEmpowered')
 assert(route.hands=='both' and route.group:sub(-4)=='both')
 assert(not route.leftArmOnly and not route.rightArmOnly)
end
for id,p in pairs(balance.magicCasting.spells)do
 local route=cast.resolve(p,'preparedEmpowered')
 assert((route.group:find('channel',1,true)~=nil)==(p.type=='channel'),id..' mixed release/channel choreography')
 if p.releaseExecutor=='bound-weapon-direct' then
  local hand=id=='requiem_conj_bound_heavy_bow' and 'left' or 'right'
  assert(p.animationHand==hand,id)
  local route=cast.resolve(p,'preparedNormal')
  assert(route.group=='requiemcastbound'..hand and route.hands==hand,id)
  assert(route.leftArmOnly==(hand=='left') and route.rightArmOnly==(hand=='right'),id)
 elseif p.releaseExecutor=='conjuration-direct' then
  for _,mode in ipairs({'quick','preparedNormal','preparedEmpowered'})do
   local route=cast.resolve(p,mode)
   local aimed=cast.resolve({animationProfile='boundWeapon'},mode)
   assert(route.group==aimed.group and route.hands==aimed.hands,id..' summon must share the aimed gesture')
  end
 end
end
for _,p in ipairs(balance.staffTest.boundWeaponItems)do
 assert(p.animationHand=='right' and p.boundMarkerSpellId,p.recordId)
end
for _,name in ipairs({'demonLongbow','devilLongbow','fiendLongbow'})do
 local p=balance.staffTest[name]
 assert(p.animationHand=='left',name)
 stance=1;left=nil;right={weapon=true,kind=weaponTypes.MarksmanBow}
 local route=cast.resolve({animationProfile=p.animation.profile,animationHand=p.animationHand},'staffPrepared')
 assert(route.group=='requiemcastaimedleft1h' and route.leftArmOnly and not route.rightArmOnly,name)
end
stance=2
local normalRitual=cast.resolve({masterRitual=true},'preparedNormal')
assert(normalRitual.group=='requiemcastritualleft')
local preparedOnly=cast.resolve({quickCast={enabled=false}},'preparedNormal')
assert(preparedOnly.group=='requiemcastselfleft')
-- The real controller's Quick edge processing must not depend on an external API.
local f=assert(io.open('scripts/Requiem/casting_controller_player.lua'));local source=f:read('*a');f:close()
local edges=assert(source:match('rawQuickCast = quickInput(.-)\n    if rawReadyCast'))
assert(not edges:find('osscApiReady',1,true))
print('PASS: actual free-left, shield/torch-right, weapon grip, all supporting two-hand grips, prepared-only/ritual one hand and empowered two-hand routes without OSSC')
