-- Actual staff input/payment controller plus shared prepared animation timeline.
-- Engine clock and healing interface are mocked; real healing is covered separately.
local cfg=require('scripts.Requiem.balance_config').staffTest
local profile=cfg.healing
local balance=require('scripts.Requiem.balance_config')
local aimed=balance.magicCasting.channelAnimation.profiles[
    balance.magicCasting.spells.requiem_fireball.animationProfile]
assert(profile.animation.profile=='boundWeapon')
assert(aimed.group=='requiemcastaimed','healing staff must use the shared aimed gesture family')
local now,held,menu,dead,eligible=0,false,nil,false,true
local group,animTime,speed,plays=nil,0,0,0
local missing,blocked=false,false
local health,magicka,xp,heals,noise=10,100,0,0,0
local charge=600
local self={cell={id='cell'},controls={},ATTACK_TYPE={NoAttack=0},isValid=function()return true end}
self.object=self
local staff={recordId='healing-staff',isValid=function()return true end}
local equipped=staff
local queue,events={},{}
local keys={start=0,ready=.65,release=.67,stop=1.5}
local animation={BONE_GROUP={RightArm=1,LeftArm=2,Torso=3},PRIORITY={Block=1},BLEND_MASK={LeftArm=4,RightArm=8,UpperBody=14},
 getTextKeyTime=function(_,key)return not missing and keys[key:match(': (.*)')] or -1 end,
 getCurrentTime=function(_,g)return g==group and animTime or -1 end,
 setSpeed=function(_,g,v)assert(g==group);speed=v end,
 cancel=function(_,g)if g==group then group=nil end end,
 isPlaying=function(_,g)return g==group end}
local api={canRelease=function(id)
 assert(id==profile.spellId);return eligible,'RestorationHealingLivingOnly'
end,applied=function(id,empowered,source)
 assert(id==profile.spellId and not empowered and source==nil)
 if blocked then return false end
 health=math.min(100,health+40);heals=heals+1;return true
end}
local I={UI={getMode=function()return menu end},RequiemRestorationHealing=api,
 AnimationController={playBlendedAnimation=function(g,opts)
 assert(g:find('requiemcastaimed',1,true)==1 and not group)
 if profile.boundMarkerSpellId then
  local bow=profile.weaponAnimationGroup=='bowandarrow'
  assert(g==(bow and 'requiemcastaimedleft1h' or 'requiemcastaimedrightweapon')
   and opts.blendMask==(bow and 4 or 8),'binding must use the hand that holds the summoned weapon')
 end
 assert(opts.startKey=='start' and opts.stopKey=='stop' and not opts.autoDisable)
 group=g;animTime=keys.start;speed=opts.speed;plays=plays+1
 end},RequiemSpellNoise={emitCast=function(id,emp)
 assert(id==profile.spellId and not emp);noise=noise+1
 end}}
package.loaded['openmw.core']={getSimulationTime=function()return now end,isWorldPaused=function()return false end,
 l10n=function()return function(key)return key end end,
 sendGlobalEvent=function(name,data)
 events[#events+1]={name=name,data=data}
 if name=='RequiemStaffTestPay' then queue[#queue+1]=data end
 end}
package.loaded['openmw.self']=self
package.loaded['openmw.interfaces']=I
package.loaded['openmw.animation']=animation
package.loaded['openmw.ui']={showMessage=function()end}
package.loaded['openmw.storage']={playerSection=function()return {get=function()return nil end}end,
 globalSection=function()return {get=function()return {}end,getCopy=function()return {}end}end}
package.loaded['openmw.input']={getBooleanActionValue=function()return false end,isMouseButtonPressed=function()return held end}
package.loaded['openmw.types']={Actor={EQUIPMENT_SLOT={CarriedRight=1},STANCE={Weapon=1,Spell=2},
 getEquipment=function()return equipped end,getStance=function()return 1 end,
 objectIsInstance=function(o)return o==self end,
 activeEffects=function()return {getEffect=function()return nil end}end,
 isDead=function()return dead end,canMove=function()return true end},
 Player={CONTROL_SWITCH={Controls=1,Fighting=2},getControlSwitch=function()return true end},
 Weapon={objectIsInstance=function()return true end,record=function()return {enchant=profile.enchantmentId}end}}
self.type=package.loaded['openmw.types'].Player
package.loaded['openmw.types'].Player.isCharGenFinished=function()return true end
package.loaded['scripts.Requiem.chargen_progress']={isGameplayReady=function()return true end}
package.loaded['scripts.Requiem.ward_actor_rules']=nil
package.loaded['scripts.Requiem.staff_charge']={inspect=function()
 if charge<profile.chargeCost then return nil,'empty' end
 return {profile=profile,currentCharge=charge,cost=profile.chargeCost}
end,isStaff=function(item)return item==staff end}
local script=dofile('scripts/Requiem/staff_test_player.lua')
local h=script.engineHandlers
script.eventHandlers.RequiemStaffTestRecord({records={healing=staff.recordId}})
local function frame()self.controls.use=1;h.onFrame()end
local function advance(seconds)
 for _=1,math.floor(seconds/.01+.5)do
  now=now+.01;if group then animTime=math.min(keys.stop,animTime+speed*.01) end
  h.onUpdate(.01);frame()
 end
end
local function press()held=false;frame();held=true;frame()end
local function release()held=false;frame();advance(.1)end
local function paid()
 local data=assert(table.remove(queue,1));charge=charge-profile.chargeCost
 script.eventHandlers.RequiemStaffTestPaid({token=data.token,item=data.item,recordId=data.recordId,ok=true})
 return data
end
local function lastEvent(name)assert(events[#events].name==name)end
-- Early release and unavailable animation cannot reach payment or healing.
press();advance(.2);release();assert(not group and #queue==0 and heals==0)
missing=true;press();assert(not group);missing=false
eligible=false;press();assert(not group);eligible=true
press();local count=plays;advance(cfg.prepareSeconds);assert(speed==0)
local ready=animTime;advance(5)
assert(animTime==ready and plays==count and #queue==0 and health==10)
release();assert(#queue==1 and heals==0 and speed==0 and plays==count)
local pendingPose=animTime;advance(1);assert(animTime==pendingPose and #queue==1)
local receipt=paid();assert(health==50 and charge==560 and heals==1 and noise==1)
lastEvent('RequiemStaffTestFinalize')
script.eventHandlers.RequiemStaffTestPaid({token=receipt.token,item=staff,recordId=staff.recordId,ok=true})
assert(heals==1 and noise==1 and plays==count)
advance(2);assert(not group and magicka==100 and xp==0)
-- Full health caps in the healing owner; still one accepted cast, not repeated.
health=100;press();advance(cfg.prepareSeconds);release();paid();advance(2)
assert(health==100 and heals==2 and charge==520)
-- Cancellation while awaiting GLOBAL's reply must refund, never heal later.
for _,kind in ipairs({'menu','death','unequip','cell','load','inactive'})do
 press();advance(cfg.prepareSeconds);release();assert(#queue==1)
 local oldCell=self.cell
 if kind=='menu' then menu='Inventory'
 elseif kind=='death' then dead=true
 elseif kind=='unequip' then equipped=nil
 elseif kind=='cell' then self.cell={id='other'}
 elseif kind=='load' then h.onLoad(h.onSave())
 else h.onInactive() end
 frame();lastEvent('RequiemStaffTestCancel');assert(not group)
 local d=table.remove(queue,1)
 script.eventHandlers.RequiemStaffTestPaid({token=d.token,item=d.item,recordId=d.recordId,ok=true})
 assert(heals==2)
 menu=nil;dead=false;equipped=staff;self.cell=oldCell;advance(2)
end
-- Eligibility must be rechecked after async payment. Owner rejection also refunds.
for _,kind in ipairs({'eligibility','executor','animation'})do
 press();advance(cfg.prepareSeconds);release()
 if kind=='eligibility' then eligible=false elseif kind=='animation' then group=nil else blocked=true end
 paid();lastEvent('RequiemStaffTestCancel');assert(not group and heals==2)
 eligible=true;blocked=false;advance(2)
end
-- Lost animation cancels and an empty staff never starts.
press();advance(.2);group=nil;advance(.01);assert(#queue==0)
charge=0;press();assert(not group)
print('PASS: healing staff actual prepared timeline; early cancel; long READY; same-state release; async payment freeze; one heal/noise; interruption/load/rejection refund; empty/lost animation')
