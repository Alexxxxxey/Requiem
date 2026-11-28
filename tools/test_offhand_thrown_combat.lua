-- Actual Combat event/receipt adapter, ranged normalizer and native onHit tail;
-- actual stamina owner. SFP launch/selection/enchantment is a separate model.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function compile(source,name,env)
 local f=assert(loadstring(source..'\nreturn '..name));setfenv(f,setmetatable(env,{__index=_G}));return f()
end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local balance=require('scripts.Requiem.balance_config')
local source=read('scripts/Requiem/combat.lua')
local WT={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,BluntOneHand=3,
 BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
 MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13}
local records={}
for _,name in ipairs({'plain','silver','magic','enchanted','heavy'})do
 records[name]={id=name,type=11,chopMinDamage=2,chopMaxDamage=10,weight=name=='heavy'and 8 or 2}
end
records.silver.isSilver=true;records.magic.isMagical=true;records.enchanted.enchant='native-contact'
records.main={id='main',type=8,chopMinDamage=80,chopMaxDamage=100,weight=200}
records.arrow={id='arrow',type=12,chopMinDamage=1,chopMaxDamage=2,weight=.1}
local Actor,Player,NPC={},{},{}
local actor={id='player',strength=30,type=Player,events={},valid=true}
local target={id='victim',valid=true,health=1000,effects={}}
actor.object=actor;target.object=target
actor.isValid=function(o)return o.valid end;target.isValid=actor.isValid
actor.sendEvent=function(_,name,data)actor.events[#actor.events+1]={name=name,data=data}end
local cell={};cell.isInSameSpace=function(_,other)return other.cell==cell end
actor.cell=cell;target.cell=cell
local globals,logs={},{}
local core={getGMST=function(id)return ({fDamageStrengthBase=.5,fDamageStrengthMult=1,
 fWereWolfSilverWeaponDamageMult=4,fFatigueAttackBase=2,fFatigueAttackMult=4,fWeaponFatigueMult=.1})[id]end,
 sendGlobalEvent=function(name,data)globals[#globals+1]={name=name,data=data}end,
 isWorldPaused=function()return false end}
Actor.objectIsInstance=function(o)return o==actor or o==target end
Actor.isDead=function(o)return o.dead==true end
Actor.activeEffects=function(o)return {getEffect=function(_,id)return {magnitude=o.effects[id]or 0}end}end
Player.objectIsInstance=function(o)return o==actor end
NPC.objectIsInstance=function(o)return o==actor or o==target end
NPC.isWerewolf=function(o)return o.werewolf==true end
local Weapon={TYPE=WT,record=function(v)return records[type(v)=='string'and v or v.recordId]end,
 objectIsInstance=function(o)return o and records[o.recordId]~=nil end}
local types={Actor=Actor,Player=Player,NPC=NPC,Weapon=Weapon}
local I={Combat={ATTACK_SOURCE_TYPES={Ranged='ranged',Melee='melee'},ATTACK_TYPES={Chop=0,Slash=1,Thrust=2}}}
local moduleMap={['openmw.core']=core,['openmw.types']=types,['openmw.interfaces']=I,
 ['scripts.Requiem.balance_config']=balance,['scripts.Requiem.debug_log']={
 enabled=function()return true end,print=function(s)logs[#logs+1]=s end},
 ['scripts.Requiem.bow_enchantments']={}}
local function loadAdapter()
 local fn=assert(loadfile('scripts/Requiem/charge_contact_fallback.lua'))
 setfenv(fn,setmetatable({require=function(name)return assert(moduleMap[name],name)end},{__index=_G}))
 return fn()
end
local adapter=loadAdapter()
moduleMap['scripts.Requiem.charge_contact_fallback']=adapter
local env={core=core,Actor=Actor,Weapon=Weapon,I=I,DEBUG_LOGGING=false,
 getStrength=function(o)return o.strength end,clamp=function(v,a,b)return math.max(a,math.min(b,v))end}
local nativeStrength=compile(assert(source:match('(local function getNativeStrengthDamageMultiplier%b().-)\nlocal function getMeleeAttributeDamageData')),
 'getNativeStrengthDamageMultiplier',env)
local interpolate=compile(assert(source:match('(local function interpolateChopDamage%b().-)\nlocal function interpolateTargetBase')),
 'interpolateChopDamage',env)
local infos={}
env.rescuedAttacks={};env.glancingAttacks={};env.damageInfoByAttack=infos
env.resolveRangedWeaponRecord=compile(assert(source:match('(local function tryGetWeaponRecordById%b().-)\nlocal function logThrownProbe')),
 'resolveRangedWeaponRecord',env)
env.logThrownProbe=function()end
env.RANGED_DAMAGE_PROFILES={[11]={name='Thrown',thrown=true}}
env.equipmentRuntime={detectWeaponMaterial=function()return 'Basic',1 end,
 getTargetWeaponMax=function()return 24 end,getTargetWeaponMinRatio=function()return .35 end,
 detectAmmoMaterial=function()return 'Basic',1,balance.combat.rangedAmmo.materials.basic.arrowArmorPenetration end,
 getRangedClass=function()return nil end}
env.interpolateChopDamage=interpolate
env.interpolateTargetBase=function(max,ratio,charge)return max*(ratio+(1-ratio)*charge)end
env.getNativeStrengthDamageMultiplier=nativeStrength
env.getRangedAttributeDamageData=function()return 1.25,25,'Agility',50 end
env.getMarksmanActorSnapshot=function()return {damageMultiplier=2}end
local normalize=compile(assert(source:match('(local function normalizeRangedDamage%b().-)\nlocal function ')),
 'normalizeRangedDamage',env)
local eventCode=assert(source:match('RequiemOffhandThrownHit = (function%(data%).-\n        end),'))
local eventFn=assert(loadstring('return '..eventCode))
setfenv(eventFn,setmetatable({self=target,interpolateChopDamage=interpolate,
 getNativeStrengthDamageMultiplier=nativeStrength,
 require=function(name)return assert(moduleMap[name],name)end},{__index=_G}))
local receive=eventFn()

-- The installed native tail remains the authority for armor/difficulty and
-- Actor._onHit. We exercise it rather than replacing Health in our adapter.
local nativePath=(os.getenv('REQUIEM_OPENMW_RESOURCES')or '/Applications/OpenMW.app/Contents/Resources/resources')
 ..'/vfs-mw/scripts/omw/combat/local.lua'
local nativeSource=read(nativePath)
local commits,seenAttacks=0,{}
local armorScale,difficultyScale,guardScale,avoid,throwError=1,1,1,false,false
Actor._onHit=function(_,attack)
 commits=commits+1;seenAttacks[#seenAttacks+1]=attack
 if attack.successful then target.health=target.health-(attack.damage.health or 0)end
end
core.sound={playSound3d=function()end}
I.Combat.applyArmor=function(a)a.damage.health=a.damage.health*armorScale end
I.Combat.adjustDamageForDifficulty=function(a)a.damage.health=a.damage.health*difficultyScale end
I.Combat.spawnBloodEffect=function()end
local nativeTail=compile(assert(nativeSource:match('(local function onHit%b().-)\nI.Combat.addOnHitHandler')),
 'onHit',{I=I,self=target,Actor=Actor,Player=Player,core=core,godMode=function()return false end,
 getDamage=function(a,id)return a.damage[id]or 0 end})
I.Combat.onHit=function(a)
 assert(a.weapon==nil and a.ammo~='main'and a.sourceType=='ranged'and a.strength==1)
 if throwError then error('synthetic Combat failure')end
 -- The actual shared observer resolves Avoidance before normalization. One
 -- cancellation/Guard-zero result must still be represented faithfully.
 if avoid then a.successful=false;a.damage.health=0 else normalize(a);a.damage.health=a.damage.health*guardScale end
 nativeTail(a)
end
local serial=0
local function hit(id,extra)
 serial=serial+1
 local d={shotId='owned-throw:'..serial,attacker=actor,recordId=id or 'plain',strength=1,hitPos={x=0,y=30,z=100}}
 for k,v in pairs(extra or {})do d[k]=v end
 receive(d)
 local e=assert(globals[#globals]);assert(e.name=='RequiemOffhandThrownResolved')
 return e.data,d
end
local result,packet=hit();assert(result.landed);near(result.damage,60)
near(infos[seenAttacks[#seenAttacks]].ammoPenetration,balance.combat.rangedAmmo.materials.basic.arrowArmorPenetration)
local n=commits;receive(packet);assert(commits==n and globals[#globals].data==result)
local save=adapter.save();adapter=loadAdapter();adapter.load(save)
moduleMap['scripts.Requiem.charge_contact_fallback']=adapter
receive(packet);assert(commits==n and globals[#globals].data==result,'load replayed damage instead of resending terminal result')
local count=#globals;local forged={};for k,v in pairs(packet)do forged[k]=v end;forged.recordId='silver'
receive(forged);assert(commits==n and #globals==count,'another source reused a saved receipt')
armorScale=.5;difficultyScale=.75;result=hit();near(result.damage,22.5);armorScale=1;difficultyScale=1
avoid=true;result=hit();assert(not result.landed and result.damage==0);avoid=false
guardScale=0;result=hit();assert(result.landed and result.damage==0,'Guard0 stopped a confirmed contact');guardScale=1
target.effects.resistnormalweapons=50;result=hit();near(result.damage,30)
target.effects.weaknesstonormalweapons=25;result=hit();near(result.damage,45)
target.effects.resistnormalweapons=100;target.effects.weaknesstonormalweapons=0
result=hit();assert(result.landed and result.damage==0)
for _,id in ipairs({'silver','magic','enchanted'})do result=hit(id);near(result.damage,60)end
balance.offhandThrowTest.enchantedWeaponsAreMagical=false;result=hit('enchanted');near(result.damage,0)
balance.offhandThrowTest.enchantedWeaponsAreMagical=true
target.werewolf=true;result=hit('silver');near(result.damage,240);target.werewolf=false;target.effects={}
for _,change in ipairs({{recordId='arrow'},{strength=.5},{hitPos={x=0/0,y=0,z=0}},{attacker={}},
 {recordId='missing'}})do n=commits;result=hit('plain',change);assert(not result.landed and commits==n)end
target.dead=true;n=commits;result=hit();assert(not result.landed and commits==n);target.dead=false
target.cell={};n=commits;result=hit();assert(not result.landed and commits==n);target.cell=cell
throwError=true;result,packet=hit();assert(not result.landed);n=commits;throwError=false
receive(packet);assert(commits==n,'failed receipt retried physical damage')
report('PASS offhand physical: actual event/adapter/ranged normalization/native Hit tail; exact ammo, AR/difficulty, terminal Avoidance/Guard0, native normal immunity/silver/werewolf, invalid/error/save/replay')

-- Current-player display must agree with the full-strength contact above, even
-- if a caller presents temper metadata for a type that cannot be improved.
local profiles=compile(assert(source:match('(local RANGED_DAMAGE_PROFILES = %b{})')),
 'RANGED_DAMAGE_PROFILES',{Weapon=Weapon,balance=balance})
local temperReads=0
local displayEnv={Weapon=Weapon,self=actor,RANGED_DAMAGE_PROFILES=profiles,
 WEAPON_PROFILES={},getMeleeTooltipDamageRange=function()return nil end,
 getAmmoTooltipDamageRange=function()return nil end,
 getEquippedAmmoRecordForTooltip=function()return nil end,
 getRangedAttributeDamageData=env.getRangedAttributeDamageData,
 getSmithingTemperingMultiplier=function()temperReads=temperReads+1;return 1.75 end,
 equipmentRuntime={getTargetWeaponMax=function(_,profile)return profile.maxBase end,
 detectAmmoMaterial=function()return 'Basic',1 end,
 getTargetAmmoMax=function(_,fallback)return fallback end},
 require=function(name)
  assert(name=='scripts.Requiem.explicit_skill_effects',name)
  return {attackDamageMultiplier=function()return 2 end}
 end}
displayEnv.getWeaponConditionMultiplier=compile(assert(source:match(
 '(getWeaponConditionMultiplier = function%b().-)\n\nlocal function buildFailedRangedContactInfo')),
 'getWeaponConditionMultiplier',displayEnv)
displayEnv.getRangedTooltipDamageRange=compile(assert(source:match(
 '(local function getRangedTooltipDamageRange%b().-)\n\n\nlocal function getCurrentRequiemWeaponDamageRange')),
 'getRangedTooltipDamageRange',displayEnv)
local display=compile(assert(source:match(
 '(local function getCurrentRequiemWeaponDamageRange%b().-)\nlocal function getCurrentRequiemMeleeAttackDamageValues')),
 'getCurrentRequiemWeaponDamageRange',displayEnv)
local minDisplay,maxDisplay,displayInfo=display({recordId='plain'},records.plain)
near(minDisplay,60);near(maxDisplay,60)
assert(displayInfo.mode=='thrown'and displayInfo.conditionMultiplier==1 and temperReads==0)
for _,kind in ipairs({WT.MarksmanThrown,WT.Arrow,WT.Bolt})do
 near(displayEnv.getWeaponConditionMultiplier({}, {type=kind}),1)
end
assert(temperReads==0,'a projectile consulted unsupported smithing improvements')
for _,kind in ipairs({WT.MarksmanBow,WT.MarksmanCrossbow})do
 local rec={type=kind}
 local lo,hi=displayEnv.getRangedTooltipDamageRange(rec,nil,{})
 near(hi,profiles[kind].maxBase)
 near(lo,hi*(kind==WT.MarksmanBow and profiles[kind].minRatio or 1))
 local _,_,info=display({},rec)
 near(info.conditionMultiplier,1.75)
end
assert(temperReads==2,'ordinary bow/crossbow tempering changed')
report('PASS thrown display: fixed full G damage matches actual normalized contact; projectile tempering ignored; bow draw range/crossbow fixed damage and launcher tempering preserved')

-- Full existing local stamina owner: exact chosen throwing weight, native cost
-- plus its existing additive/training/racial rules; current-right never pays.
local fatigue={base=200,current=200,modifier=0}
local racial,alcohol,training=0,1,1
actor.effects={};actor.controls={use=0};actor.ATTACK_TYPE={NoAttack=0}
Actor.EQUIPMENT_SLOT={CarriedRight=1};Actor.STANCE={Weapon=1}
local equipmentReads=0
Actor.getEquipment=function()equipmentReads=equipmentReads+1;return {recordId='main'}end
Actor.getStance=function()return 1 end
Actor.getEncumbrance=function()return 50 end;Actor.getCapacity=function()return 100 end
Actor.stats={dynamic={fatigue=function()return fatigue end}}
NPC.stats={skills={marksman=function()return {base=100,modified=100}end}}
local skillCalls={}
I.SkillProgression={SKILL_USE_TYPES={Enchant_CastOnStrike=77},skillUsed=function(id,opts)
 skillCalls[#skillCalls+1]={id=id,opts=opts}
end}
I.RequiemMarksmanActor={getStatus=function()return {rangedCombatTraining=training~=1,rangedFatigueMultiplier=training}end}
I.RequiemAlcohol={getState=function()return {attackBlockStaminaCostMultiplier=alcohol}end}
moduleMap['openmw.self']=actor
moduleMap['scripts.Requiem.native_knockout']={isActive=function()return false end}
moduleMap['scripts.Requiem.equipment_stats']={getLogicalWeight=function(v)return Weapon.record(v).weight end}
moduleMap['scripts.Requiem.armor_weight']={}
moduleMap['scripts.Requiem.marksman_weapon_class']={classify=function()error('thrown was classified as bow')end}
moduleMap['scripts.Requiem.pure_bonuses']={get=function()return {staminaCostReductionPercent=racial}end}
local function stamina()
 local fn=assert(loadfile('scripts/Requiem/combat_stamina.lua'))
 setfenv(fn,setmetatable({require=function(name)return assert(moduleMap[name],name)end},{__index=_G}))
 return fn()
end
local owner=stamina()
local fired=owner.eventHandlers.RequiemOffhandThrownFired
local confirmed=owner.eventHandlers.RequiemOffhandThrownHitConfirmed
actor.events={}
local d={shotId='paid:1',recordId='heavy'}
fired(d);near(fatigue.current,200-(2+2+8*.1+2+8*.35));assert(equipmentReads==0)
local paid=fatigue.current;fired(d);near(fatigue.current,paid)
confirmed({shotId=d.shotId,recordId='plain',enchantmentApplied=true});assert(#actor.events==0 and #skillCalls==0)
confirmed({shotId=d.shotId,recordId=d.recordId,enchantmentApplied=true})
assert(#actor.events==1 and actor.events[1].name=='Requiem_ConvertedContactSkillUse'
 and actor.events[1].data.skillId=='marksman'and actor.events[1].data.scale==1)
assert(#skillCalls==1 and skillCalls[1].id=='enchant'and skillCalls[1].opts.useType==77)
local saved=owner.engineHandlers.onSave();owner=stamina();owner.engineHandlers.onLoad(saved)
fired=owner.eventHandlers.RequiemOffhandThrownFired;confirmed=owner.eventHandlers.RequiemOffhandThrownHitConfirmed
fired(d);confirmed({shotId=d.shotId,recordId=d.recordId,enchantmentApplied=true})
near(fatigue.current,paid);assert(#actor.events==1 and #skillCalls==1,'load repeated fatigue or XP')
training=.5;racial=25;alcohol=1.2
fired({shotId='paid:2',recordId='plain'})
near(fatigue.current,paid-((2+2+2*.1)+(2+2*.35)*.5)*.75*1.2)
confirmed({shotId='paid:2',recordId='plain',enchantmentApplied=false})
assert(#actor.events==2 and #skillCalls==1)
-- A physical miss has no confirmed event: it still pays its one thrown use.
fired({shotId='miss:3',recordId='plain'});saved=owner.engineHandlers.onSave()
owner=stamina();owner.engineHandlers.onLoad(saved);local before=fatigue.current
owner.eventHandlers.RequiemOffhandThrownFired({shotId='miss:3',recordId='plain'});near(fatigue.current,before)
owner.eventHandlers.RequiemOffhandThrownHitConfirmed({shotId='not-fired',recordId='plain',enchantmentApplied=true})
owner.eventHandlers.RequiemOffhandThrownFired({shotId='invalid',recordId='main'})
near(fatigue.current,before);assert(#actor.events==2 and #skillCalls==1 and equipmentReads==0)
report('PASS offhand resources: actual stamina owner exact chosen weight/native+existing additive costs/training/racial/alcohol once; Marksman+Enchant confirmed once; miss/invalid/current-save without main-right cost')
