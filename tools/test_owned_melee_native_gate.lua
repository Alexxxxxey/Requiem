-- Actual native correction/early gate, actual Combat normalization/admission
-- functions, and Cleave -> existing pending/save/resume consumers.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local harness=assert(read('tools/test_owned_melee_contact.lua'):match('^(.-)\n%-%- Late approach'))
local run=assert(loadstring(harness..'\n'..[=[
local ended=fixture();local staleTarget=ended:target('stale-completion',0,40)
ended:strike('NORMAL')
for _,handler in ipairs(ended.animationEnded)do
 handler('weapononehand',{startKey='chop max attack',stopKey='chop hit',completion=1})
end
ended:key();staleTarget.adapter.notifyNative(staleTarget,{attacker=ended.actor,weapon=ended.equipped,sourceType='melee'})
assert(#ended.queue==0,'completed release reused a late Hit/native acknowledgement')
local f=fixture()
local modules=f.modules
local types,core,I=modules['openmw.types'],modules['openmw.core'],modules['openmw.interfaces']
local Actor,Weapon=types.Actor,types.Weapon
local victim=f:target('primary',0,40)
-- The async enchantment continuation now observes the same real victim adapter;
-- retain its existing environment instead of replacing the Combat call with a stub.
modules['scripts.Requiem.charge_contact_fallback']=victim.adapter
local weapon=f.equipped
local oldEquipment=Actor.getEquipment
Actor.getEquipment=function(actor,slot)
 if slot==nil then return{[Actor.EQUIPMENT_SLOT.CarriedRight]=f.equipped}end
 if actor~=f.actor then return f.equipped end
 return oldEquipment(actor,slot)
end
Actor.isInActorsProcessingRange=function()return true end
local effectWrites=0
Actor.activeEffects=function(actor)
 actor.effects=actor.effects or {}
 return{modify=function(_,delta,id)effectWrites=effectWrites+1;actor.effects[id]=(actor.effects[id]or 0)+delta end,
 getEffect=function(_,id)return{magnitude=actor.effects[id]or 0}end}
end
core.magic.EFFECT_TYPE={FortifyAttack='fortifyattack',Sanctuary='sanctuary'}
f.actor.effects={fortifyattack=7,sanctuary=3}
local function accuracy(actor)
 local localModules={};for key,value in pairs(modules)do localModules[key]=value end
 localModules['openmw.self']=actor
 return loadModule('scripts/Requiem/combat_accuracy.lua',localModules)
end
local adapter=accuracy(f.actor)
adapter.engineHandlers.onUpdate(.016)
near(f.actor.effects.fortifyattack,7-balance.combat.meleeContact.nativeMissPenalty)
local writes=effectWrites;adapter.engineHandlers.onUpdate(.016);assert(effectWrites==writes)
local save=adapter.engineHandlers.onSave();adapter.engineHandlers.onLoad(save);adapter.engineHandlers.onUpdate(.016)
assert(effectWrites==writes,'current load doubled the native miss correction')
local originalType=weapon.record.type
for _,kind in ipairs({'ranged','unarmed','foreign-strike','constant','manual'})do
 f.equipped=weapon;weapon.record.type=originalType;weapon.record.enchant=nil
 local expected=-balance.combat.meleeContact.nativeMissPenalty
 if kind=='ranged'then weapon.record.type=9;expected=balance.combat.accuracy.physicalContactFortifyAttack
 elseif kind=='unarmed'then f.equipped=nil;expected=balance.combat.accuracy.physicalContactFortifyAttack
 else
  weapon.record.enchant='fixture:'..kind
  local cast=kind=='foreign-strike'and core.magic.ENCHANTMENT_TYPE.CastOnStrike
   or kind=='constant'and core.magic.ENCHANTMENT_TYPE.ConstantEffect or core.magic.ENCHANTMENT_TYPE.CastOnUse
  core.magic.enchantments.records[weapon.record.enchant]={type=cast}
  if kind=='foreign-strike'then expected=balance.combat.accuracy.physicalContactFortifyAttack end
 end
 adapter.engineHandlers.onUpdate(.016);near(f.actor.effects.fortifyattack,7+expected,kind)
end
weapon.record.enchant=nil;weapon.record.type=originalType;f.equipped=weapon
for _,actorType in ipairs({types.NPC,{}})do
 local other={type=actorType,effects={fortifyattack=4},controls={}}
 local npc=accuracy(other);npc.engineHandlers.onUpdate(.016)
 near(other.effects.fortifyattack,4+(actorType==types.NPC and -balance.combat.meleeContact.nativeMissPenalty
  or balance.combat.accuracy.physicalContactFortifyAttack))
end
balance.combat.meleeContact.enabled=false;adapter.engineHandlers.onUpdate(.016)
near(f.actor.effects.fortifyattack,7+balance.combat.accuracy.physicalContactFortifyAttack)
balance.combat.meleeContact.enabled=true;adapter.engineHandlers.onUpdate(.016)
near(f.actor.effects.fortifyattack,7-balance.combat.meleeContact.nativeMissPenalty)
near(f.actor.effects.sanctuary,3)
report('PASS: actual native accuracy switches owned Player weapon to negative miss correction; owned NPC is suppressed; ranged/unarmed/foreign strike/Creature retain native-success route; CE/manual, toggle and current-save offsets')

local source=read('scripts/Requiem/combat.lua')
local gateBlock=assert(source:match('%-%- Run before every victim observer%..-(I.Combat.addOnHitHandler%(function%(attack%).-\nend%))'))
local gateFn=assert(gateBlock:match('I.Combat.addOnHitHandler%((function%(attack%).-\nend)%)'))
local gateChunk=assert(loadstring('return '..gateFn))
local environment=setmetatable({I=I,types=types,require=function(name)
 if name=='scripts.Requiem.charge_contact_fallback'then return victim.adapter end
 return assert(modules[name],name)
end},{__index=_G})
setfenv(gateChunk,environment);local gate=gateChunk()
assert(source:find(gateBlock,1,true)>assert(source:find("require('scripts.Requiem.charge_contact_fallback').notifyNative",1,true)))
local function attack(owned,mode)
 return{attacker=f.actor,weapon=weapon,sourceType=I.Combat.ATTACK_SOURCE_TYPES.Melee,
 type='Chop',strength=.5,damage={health=70},successful=true,hitPos=victim.position,
 requiemOwnedMelee=owned,requiemMeleeMode=mode}
end
local native=attack(false);assert(gate(native)==false)
local owned=attack(true,'NORMAL');assert(gate(owned)==nil)
local ranged=attack(false);ranged.sourceType=I.Combat.ATTACK_SOURCE_TYPES.Ranged;assert(gate(ranged)==nil)
local unarmed=attack(false);unarmed.weapon=nil;assert(gate(unarmed)==nil)
local npc=attack(false);npc.attacker={type=types.NPC};assert(gate(npc)==false)
weapon.record.enchant='unsupported';core.magic.enchantments.records.unsupported={type=core.magic.ENCHANTMENT_TYPE.CastOnStrike}
assert(gate(attack(false))==nil);weapon.record.enchant=nil
report('PASS: actual first Combat native gate drops owned Player/NPC weapon entries before observers and permits owned synthetic/ranged/unarmed/foreign-native entries')

local normalizeBody=assert(source:match('(local function normalizeMeleeDamage%(attack%).-)\n\ngetWeaponConditionMultiplier'))
local classify=assert(source:match('(local function getPowerAttackStrengthThreshold%(%).-)\nlocal function getActorAttribute'))
local xpBody=assert(source:match('(local function sendConvertedContactSkillUse%(%s*.-)\nlocal function convertFailedMeleeAttack'))
local infoByAttack={}
local profiles={[0]={skill='shortblade',subtype='shortblade'},[2]={skill='twohanded',subtype='greatsword'}}
local explicit={attackDamageMultiplier=function()return 1 end,powerAttackDamageMultiplier=function()return 1 end,
 runningMeleeDamageMultiplier=function()return 1 end}
local env=setmetatable({self=victim,I=I,types=types,Actor=Actor,Weapon=Weapon,Player=types.Player,
 rescuedAttacks={},glancingAttacks={},MELEE_DAMAGE_PROFILES={[0]={name='short'},[2]={name='twohanded'}},
 WEAPON_PROFILES=profiles,attackModeCfg=balance.combat.attackModes,
 damageInfoByAttack=infoByAttack,DEBUG_LOGGING=false,CONVERTED_CONTACT_SKILL_EVENT='Requiem_ConvertedContactSkillUse',
 clamp=function(v,low,high)return math.max(low,math.min(high,v))end,
 getRecordAttackRange=function(record,kind)return record[kind:lower()..'MinDamage'],record[kind:lower()..'MaxDamage']end,
 equipmentRuntime={detectWeaponMaterial=function()return'Basic',1 end,getTargetWeaponMax=function()return 50 end},
 getNativeStrengthDamageMultiplier=function()return 3.5 end,getMeleeAttributeDamageData=function()return 1,0,'Strength',30 end,
 getSmithingTemperingMultiplier=function()return 1 end,getAttackTypeName=function(kind)return kind end,
 logDamageNormalization=function()end,require=function(name)
  if name=='scripts.Requiem.directional_melee'then return{multiplier=function()return 1 end}end
  if name=='scripts.Requiem.explicit_skill_effects'then return explicit end
  return assert(modules[name],name)
 end},{__index=_G})
local chunk=assert(loadstring(classify..'\n'..normalizeBody..'\n'..xpBody..'\nreturn normalizeMeleeDamage,sendConvertedContactSkillUse'))
setfenv(chunk,env);local normalize,notifySkill=chunk()
local normal=attack(true,'NORMAL');normalize(normal)
near(normal.damage.health,50);near(normal.strength,.5);assert(infoByAttack[normal].attackMode=='NORMAL')
local power=attack(true,'POWER');power.strength=1;power.damage.health=105;normalize(power)
near(power.damage.health,75);assert(infoByAttack[power].attackMode=='POWER')
local original=attack(false);normalize(original)
near(original.damage.health,75);assert(infoByAttack[original].attackMode=='POWER','legacy classifier changed')
report('PASS: actual complete melee normalizer honors owned NORMAL raw .5 as Normal50, POWER as75, while native legacy charge classification remains unchanged')

local notifications,events,poisons,admissions={},{},0,0
function f.actor:sendEvent(name,data)
 if name=='Requiem_ConvertedContactSkillUse'then notifications[#notifications+1]=data
 else events[#events+1]={name=name,data=data}end
end
types.Player.objectIsInstance=function(actor)return actor.type==types.Player end
local physicalAvoidance=loadModule('scripts/Requiem/physical_avoidance.lua',modules)
local apply=physicalAvoidance.apply
physicalAvoidance.apply=function(...)admissions=admissions+1;return apply(...)end
modules['scripts.Requiem.physical_avoidance']=physicalAvoidance
local bow=loadModule('scripts/Requiem/bow_enchantments_actor.lua',modules)
modules['scripts.Requiem.bow_enchantments_actor']=bow
local specialModules={};for key,value in pairs(modules)do specialModules[key]=value end
specialModules['scripts.Requiem.weapon_specializations']={forWeaponType=function(t)
 return{skill=t==2 and'twohanded'or'onehanded',id=t==2 and'greatsword'or'sword'}end}
local specials=loadModule('scripts/Requiem/melee_perk_specials.lua',specialModules)
local hookBody=assert(source:match("I.Combat.addOnHitHandler%(function%(attack%)\n(    if not attack.requiemAvoidanceResolved then.-)\nend%)"))
local hookChunk=assert(loadstring('return function(attack)\n'..hookBody..'\nend'))
env.sendConvertedContactSkillUse=notifySkill;setfenv(hookChunk,env);local admission=hookChunk()
I.RequiemWeaponPoisonHit={observeHit=function()poisons=poisons+1 end}
local completed={}
I.Combat.onHit=function(a)
 if gate(a)==false or admission(a)==false then return false end
 normalize(a);completed[#completed+1]=a
 specials.afterMeleeNormalization(victim,a,infoByAttack[a],{specials={cleave=true,devastatingCleave=true}})
end
local direct=attack(true,'NORMAL');I.Combat.onHit(direct)
assert(#notifications==1 and notifications[1].skillId=='shortblade'and notifications[1].scale==1
 and notifications[1].outcome=='OWNED_CONTACT')
assert(direct.requiemWeaponSkillNotified)
-- Admission does not pay skill XP for a same-attack retry or active Dodge.
admission(direct);assert(#notifications==1)
I.RequiemMovement={isDodgeInvulnerable=function()return true end}
local avoided=attack(true,'NORMAL');I.Combat.onHit(avoided)
assert(not avoided.successful and #notifications==1)
I.RequiemMovement={}
report('PASS: actual post-Avoidance hook and actual converted-skill sender notify once; same receipt retry/active Dodge do not grant extra weapon XP')

-- A genuine queued enchanted Cleave secondary must cross the new native gate,
-- defer to the existing item payment owner, survive loss of weak-key tables,
-- and resume with serializable recursion/knockdown/no-XP flags intact.
local profile
for _,row in ipairs(balance.enchantingMvp.elementalMelee.profiles)do
 if row.recordId:find('claymore',1,true)then profile=row;break end
end
assert(profile)
local visible,payload=f:elementalSource(profile)
weapon.record.type=2
local _,logical,descriptor=f.rules.meleeSource(weapon)
assert(require('scripts.Requiem.equipment_display_effects').matchesContact(visible.effects,payload.effects)
 and logical.id==visible.id and logical.effects==payload.effects
 and descriptor.payloadEnchantmentId==payload.id)
local beforeXP,beforePoison,beforeComplete=#notifications,poisons,#completed
local anchor=f:target('cleave-primary',20,20) -- Do not physically occlude the separate secondary at (0,40).
local cleavePackets={}
function victim:sendEvent(name,data)
 assert(name=='RequiemMeleeCleaveSecondary');cleavePackets[#cleavePackets+1]=data
end
specials.afterMeleeNormalization(anchor,{attacker=f.actor,weapon=weapon,successful=true,
 sourceType=I.Combat.ATTACK_SOURCE_TYPES.Melee,type='Slash'},
 {attackMode='POWER',rawCharge=1,originalRaw=105,weaponId=profile.recordId},
 {specials={cleave=true,devastatingCleave=true}})
assert(#cleavePackets==1 and cleavePackets[1].weapon==weapon)
local sameIdCopy={weapon=true,recordId=weapon.recordId,record=weapon.record,stats=weapon.stats}
function sameIdCopy:isValid()return true end
f.equipped=sameIdCopy -- Current source cannot substitute for the released one.
specials.onCleaveSecondary(victim,cleavePackets[1])
assert(#completed==beforeComplete and #notifications==beforeXP and poisons==beforePoison)
assert(#events==1 and events[1].name=='RequiemMeleeEnchantContact')
local row=events[1].data;local saved=bow.save()
local pending=assert(saved.pending[row.contactId]).attack
assert(pending.requiemOwnedMelee and pending.requiemMeleeMode=='POWER'and pending.requiemCleaveSecondary
 and pending.requiemCleaveKnockdown and pending.requiemWeaponSkillNotified)
assert(row.weapon==weapon and pending.weapon==weapon and row.weapon~=f.equipped)
local globalRequests={}
core.sendGlobalEvent=function(name,data)
 assert(name=='RequiemMeleeEnchantHit');globalRequests[#globalRequests+1]=data
end
bow.meleeContact(f.actor,row)
assert(#globalRequests==1 and globalRequests[1].weapon==weapon
 and globalRequests[1].weapon~=sameIdCopy,'same-ID equipped copy received another item payment request')
-- Model native save table serialization while preserving engine GameObjects.
local function copy(value)
 if type(value)~='table'or value.isValid or value.ATTACK_TYPE then return value end
 local out={};for k,v in pairs(value)do out[k]=copy(v)end;return out
end
saved=copy(saved);specials=loadModule('scripts/Requiem/melee_perk_specials.lua',specialModules)
bow.load(saved);events={}
bow.prepared(victim,{actor=f.actor,weapon=weapon,contactId=row.contactId,paid=false})
for _=1,balance.combat.meleeContact.effectUpdateFrames do bow.update(victim,.016)end
assert(#completed==beforeComplete+1 and #notifications==beforeXP and poisons==beforePoison+1)
assert(#events==0,'saved secondary recursively emitted a new Cleave')
local resumed=completed[#completed]
assert(resumed.requiemCleaveSecondary and resumed.requiemWeaponSkillNotified and resumed.requiemMeleeCommitted)
assert(specials.forcedKnockdownReason(resumed,infoByAttack[resumed],{specials={}})=='DEVASTATING_CLEAVE')
assert(gate(resumed)==nil)
local priorEvents=#events
weapon.valid=false
specials.onCleaveSecondary(victim,cleavePackets[1])
assert(#events==priorEvents and #completed==beforeComplete+1,'invalid released exact source was replaced with current copy')
weapon.valid=true
report('PASS: actual enchanted Cleave exact-source send/same-ID swap/payment request/invalid source; native gate, defer/save/resume once, persistent recursion/knockdown/no-extra-XP flags after fresh weak tables')
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}));run()
