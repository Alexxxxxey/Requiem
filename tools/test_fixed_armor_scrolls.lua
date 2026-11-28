-- Actual self-buff controller + PLAYER/GLOBAL receipts + combat/pure/VFX readers.
-- OpenMW ActiveSpells persistence/expiry is modeled, not native gameplay proof.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local balance=require('scripts.Requiem.balance_config')
local rules=require('scripts.Requiem.channel_scroll_rules')
local armor=require('scripts.Requiem.mage_armor_duration')
-- Reuse the shared controller fixture, including its real extracted input,
-- payment callback and executor functions. Its Jump/targeted spies are unused.
local prefix=assert(read('tools/test_release_scroll_controller.lua'):match('^(.-)local releaseDefinitions={}'))
local exports=[[
return {env=env,Actor=Actor,core=core,I=I,self=self,select=select,begin=begin,
 prepared=prepared,release=release,complete=payAndComplete,drain=drain,reset=reset,
 frame=frame,global=global,count=count,
 counts=function()return removals,refunds,costCalls,statReads,empowerCalls,native end,
 stopHeld=function(quick)if quick then physicalQuick=false else physicalUse=false;handlers.Use(nil,false)end end,
 loadCurrent=function(nativeRestore)
  local savedLocal=localScript.engineHandlers.onSave()
  local savedGlobal=globalScript.engineHandlers.onSave()
  local savedController=env.onSave()
  env.resetInput('load');globalEvents={};playerEvents={}
  runtime();globalScript.engineHandlers.onLoad(savedGlobal);localScript.engineHandlers.onLoad(savedLocal)
  nativeRestore();env.onLoad(savedController);drain()
  assert(not env.readyProfile and not env.pressKind and not env.pendingScrollRelease)
  assert(not localScript.engineHandlers.onSave().context)
 end}
]]
local fixture=assert(loadstring(prefix..exports))()
local env,Actor,core,I,self=fixture.env,fixture.Actor,fixture.core,fixture.I,fixture.self
local types=package.loaded['openmw.types']
Actor.EQUIPMENT_SLOT={Cuirass=1,CarriedLeft=2,Helmet=3,Greaves=4,Boots=5,
 LeftPauldron=6,RightPauldron=7,LeftGauntlet=8,RightGauntlet=9}
local equipment,skill,skillReads={},100,0
types.Armor={objectIsInstance=function(o)return o.armor==true end}
types.Creature={objectIsInstance=function()return false end}
types.NPC={objectIsInstance=function()return true end,stats={skills={alteration=function()
 skillReads=skillReads+1;return {base=skill,modified=skill}
end}}}
Actor.objectIsInstance=function()return true end
Actor.getEquipment=function()return equipment end
core.magic.SPELL_TYPE={Spell=0,Ability=1};core.magic.RANGE={Self=0,Touch=1}
core.magic.EFFECT_TYPE={Shield='shield'};core.magic.spells={records={}}
core.magic.effects={records={}}
local defs={}
for _,def in ipairs(rules.recordDefinitions()) do
 if def.armorSpellId then
 defs[#defs+1]=def
 assert(def.armorRating>=20 and def.armorRating<=140 and def.armorRating%20==0
  and def.armorDuration==300 and def.spellId=='requiem_alt_mage_armor_1')
 local effect={id=assert(balance.pureBonuses.effects.mageArmorScroll).id,
  range=0,area=0,duration=def.armorDuration,magnitudeMin=def.armorRating,magnitudeMax=def.armorRating}
 core.magic.spells.records[def.armorSpellId]={type=0,effects={effect}}
 core.magic.enchantments.records[def.enchantmentId]={type=0}
 assert(armor.isArmorSpell(def.armorSpellId) and not armor.preview(def.armorSpellId,100,function()return true end))
 assert(not armor.isArmorSpell(def.armorSpellId..'_fake'))
 end
end
assert(#defs==19) --7 canonical ranks +12 approved original armor replacements.
local perks={}
I.RequiemPerks={isActive=function(id)return perks[id]==true end}
I.RequiemLeveling={getSkillBase=function()skillReads=skillReads+1;return skill end}
I.SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function()error('armor scroll granted spell XP')end}
env.balance=balance;env.mageArmorDuration=armor
env.mageArmorDurationPreview=function()error('fixed armor scroll read ordinary duration/skill/perks')end
local active,serial,applications,failAdd={},0,{},false
local function bindNative()
 return setmetatable(active,{__index={
  remove=function(_,id)for i=#active,1,-1 do if active[i].activeSpellId==id then table.remove(active,i)end end end,
  add=function(_,opts)
   if failAdd then error('native add unavailable')end
   assert(opts.stackable==false and opts.ignoreResistances and opts.ignoreSpellAbsorption and opts.ignoreReflect)
   local payload=assert(core.magic.spells.records[opts.id],opts.id)
   serial=serial+1
   local entry={id=opts.id,activeSpellId='native'..serial,effects={}}
   for _,index in ipairs(opts.effects)do
    local e=assert(payload.effects[index+1])
    entry.effects[#entry.effects+1]={id=e.id,minMagnitude=e.magnitudeMin,maxMagnitude=e.magnitudeMax,
     magnitudeThisFrame=e.magnitudeMin,remaining=e.duration}
   end
   active[#active+1]=entry;applications[#applications+1]=opts
  end}})
end
Actor.activeSpells=function()return bindNative()end
local external={}
Actor.activeEffects=function()return {getEffect=function(_,id)
 local value=external[id] or 0
 for _,entry in ipairs(active)do for _,effect in ipairs(entry.effects or {})do
  if effect.id==id then value=value+effect.magnitudeThisFrame end
 end end
 return {magnitude=value}
end}end
package.loaded['scripts.Requiem.pure_bonuses']=nil
package.loaded['scripts.Requiem.mage_armor_state']=nil
local pure=require('scripts.Requiem.pure_bonuses')
local state=require('scripts.Requiem.mage_armor_state')
local function nativeTick(dt)
 for i=#active,1,-1 do
  local alive=false
  for _,e in ipairs(active[i].effects or {})do e.remaining=e.remaining-dt;alive=alive or e.remaining>0 end
  if not alive then table.remove(active,i)end
 end
end
local function cast(def,quick,count,expires)
 fixture.select(def,count or 1,expires);fixture.begin(quick);fixture.prepared(quick)
 fixture.release(quick);fixture.complete()
 assert(#active==1 and active[1].id==def.armorSpellId)
 local opts=applications[#applications]
 assert(opts.id==def.armorSpellId and #opts.effects==1 and opts.effects[1]==0 and opts.caster==self)
 near(active[1].effects[1].remaining,300)
end
local baseline={fixture.counts()}
for _,def in ipairs(defs)do for _,quick in ipairs({false,true})do
 for _,value in ipairs({0,25,100,175})do
  skill=value;perks={['requiem.alteration.novice']=true,['requiem.alteration.apprentice']=true,
   ['requiem.alteration.adept']=true,['requiem.alteration.expert']=true,['requiem.alteration.master']=true,
   ['requiem.alteration.improved_mage_armor']=true,['requiem.alteration.stability']=true,
   ['requiem.alteration.spell_armor']=true,['requiem.alteration.empowered_casting']=true}
  -- Recasting all ranks also replaces ordinary/master duration markers.
  active={{id=armor.markerId('requiem_alt_mage_armor_3',100,true,true),activeSpellId='ordinary',effects={}},
   {id='unrelated',activeSpellId='other',effects={}}}
  local other=active[2]
  fixture.select(def,1,true);fixture.begin(quick);fixture.prepared(quick);fixture.release(quick);fixture.complete()
  assert(#active==2 and active[1]==other and active[2].id==def.armorSpellId)
  local opts=applications[#applications]
  assert(#opts.effects==1 and opts.effects[1]==0);near(active[2].effects[1].remaining,300)
  near(state.raw(self,pure.effectMagnitude),0);near(state.fixedRaw(self,pure.effectMagnitude,pure.effectSourceMagnitudes),def.armorRating)
  local reductions=pure.getDamageTakenReductions(self)
  near(reductions.effective.physical,0);near(reductions.effective.fire,0)
  near(reductions.effective.frost,0);near(reductions.effective.shock,0)
 end
end end
local counters={fixture.counts()}
assert(counters[3]==0 and counters[4]==0 and counters[5]==0 and counters[6]==0 and skillReads==0)
report('PASS: all19 canonical/original fixed armor sources through actual Quick/Ready controller + PLAYER/GLOBAL last-copy receipts; skills 0/25/100/175, fixed AR/300s, no Magicka/XP/skill reads or hidden DR')

-- Early button-up never debits; failed preflight after payment refunds while
-- preserving the previous family. Dispatch errors stay spent once consumed.
for _,quick in ipairs({false,true})do
 local stack=fixture.select(defs[1],2);local before={fixture.counts()};local applied=#applications
 fixture.begin(quick);fixture.frame(.1);fixture.stopHeld(quick);fixture.frame(0);fixture.drain()
 assert(stack.count==2 and #applications==applied and fixture.counts()==before[1])
end
local def=defs[7]
for _,failure in ipairs({'record','effect','range','magnitude','duration','extra','rating','cfgDuration','add','remove','consume'})do
 active={};cast(defs[2],true)
 local previous=active[1];local applied=#applications
 local stack=fixture.select(def,2);fixture.begin(true);fixture.prepared(true);fixture.release(true);fixture.global()
 local payload=core.magic.spells.records[def.armorSpellId];local e=payload.effects[1]
 local rating,duration=def.armorRating,def.armorDuration
 local originalActive,originalConsume=Actor.activeSpells,I.RequiemChannelScrolls.consumeRelease
 local undo=function()end
 if failure=='record' then core.magic.spells.records[def.armorSpellId]=nil
 elseif failure=='effect' then local old=e.id;e.id='lessPhysicalDamage';undo=function()e.id=old end
 elseif failure=='range' then e.range=1;undo=function()e.range=0 end
 elseif failure=='magnitude' then e.magnitudeMax=rating+1;undo=function()e.magnitudeMax=rating end
 elseif failure=='duration' then e.duration=duration+1;undo=function()e.duration=duration end
 elseif failure=='extra' then payload.effects[2]=e;undo=function()payload.effects[2]=nil end
 elseif failure=='rating' then def.armorRating=math.huge
 elseif failure=='cfgDuration' then def.armorDuration=0/0
 elseif failure=='add' then Actor.activeSpells=function()return {remove=function()end}end
 elseif failure=='remove' then Actor.activeSpells=function()return {add=function()end}end
 else I.RequiemChannelScrolls.consumeRelease=function()return false end end
 local _,refundedBefore=fixture.counts()
 fixture.complete()
 local _,refundedAfter=fixture.counts()
 assert(refundedAfter==refundedBefore+1 and #applications==applied and active[1]==previous,failure)
 undo();def.armorRating=rating;def.armorDuration=duration
 core.magic.spells.records[def.armorSpellId]=payload;Actor.activeSpells=originalActive
 I.RequiemChannelScrolls.consumeRelease=originalConsume
end
active={};fixture.select(defs[1],1);fixture.begin(true);fixture.prepared(true);fixture.release(true)
local _,beforeRefund=fixture.counts();failAdd=true;fixture.complete();failAdd=false
local _,afterRefund=fixture.counts();assert(beforeRefund==afterRefund and #active==0)
-- All seven records share one public profile; the paid exact identity is still
-- authoritative and neither a forged rank nor replay can apply another armor.
local stack=fixture.select(defs[3],1)
local source=assert(I.RequiemChannelScrolls.begin(stack,function()return true end,function()return true end))
assert(I.RequiemChannelScrolls.latchRelease(source))
local paid=false;assert(I.RequiemChannelScrolls.requestActivation(source,function(ok)paid=ok end));fixture.drain();assert(paid)
local profile=balance.magicCasting.spells[defs[3].spellId];local applied=#applications
assert(not env.executeProfiledRelease(defs[3].spellId,profile,'test',true,profile.empowered,nil,
 {kind='scroll',token=source.token,recordId=defs[7].recordId}))
assert(#applications==applied)
assert(env.executeProfiledRelease(defs[3].spellId,profile,'test',true,profile.empowered,nil,source))
assert(applications[#applications].id==defs[3].armorSpellId)
assert(not env.executeProfiledRelease(defs[3].spellId,profile,'test',false,nil,nil,source))
I.RequiemChannelScrolls.finish(source);fixture.drain()
assert(not env.executeProfiledRelease(defs[3].spellId,profile,'test',false,nil,nil,source))
report('PASS: cancellation, eleven refundable exact-payload/API/config preflight failures, post-dispatch error spent, same-profile forged rank/stale receipt/replay rejected without replacing armor')

-- Native active payload persists remaining lifetime; transient cast owners do
-- not. Native Dispel/expiry remove both AR and its existing particle visual.
active={};cast(defs[6],false);nativeTick(17);near(active[1].effects[1].remaining,283)
local snapshot=active;fixture.loadCurrent(function()active=snapshot end)
assert(active==snapshot and active[1].id==defs[6].armorSpellId);near(active[1].effects[1].remaining,283)
local enabled=balance.channelScrolls.enabled;balance.channelScrolls.enabled=false
assert(armor.isArmorSpell(defs[6].armorSpellId));near(state.fixedRaw(self,pure.effectMagnitude,pure.effectSourceMagnitudes),120)
balance.channelScrolls.enabled=enabled
nativeTick(282.9);near(state.fixedRaw(self,pure.effectMagnitude,pure.effectSourceMagnitudes),120)
nativeTick(.11);near(state.fixedRaw(self,pure.effectMagnitude,pure.effectSourceMagnitudes),0)
local live,created={},0
package.loaded['openmw.animation']={addVfx=function(_,model,opts)
 assert(model==balance.pureBonuses.mageArmorVisual.model and opts.loop)
 if not live[opts.vfxId]then live[opts.vfxId]=true;created=created+1 end
end,removeVfx=function(_,id)live[id]=nil end}
types.Static={record=function()return {model='shield.nif'}end}
core.magic.effects.records[balance.pureBonuses.effects.mageArmorScroll.id]={particle='white.dds'}
local vfx=dofile('scripts/Requiem/casting_vfx.lua')
cast(defs[5],true);vfx.updateMageArmor();assert(created==1)
for _=1,10 do vfx.updateMageArmor()end;assert(created==1)
live={};vfx.updateMageArmor();assert(created==2)
vfx.clearMageArmor();vfx.updateMageArmor();assert(created==3)
bindNative():remove(active[1].activeSpellId);vfx.updateMageArmor();assert(next(live)==nil)
-- Current paid-before-dispatch load refunds one copy, unlike active payloads.
fixture.select(defs[4],1);fixture.begin(true);fixture.prepared(true);fixture.release(true);fixture.global()
local _,refunded=fixture.counts();fixture.loadCurrent(function()end)
local _,loadedRefunds=fixture.counts();assert(loadedRefunds==refunded+1 and #active==0)
report('PASS: fixed native active lifetime/current-load and disabled-catalog family recognition; early pending load refund, native expiry/Dispel, particles dedup/recovery/load cleanup')

-- Execute the actual combat rating and Character Sheet defense getter with
-- the real pure-bonus reader; gear remains additive and cannot amplify scrolls.
local combatSource=assert(read('scripts/Requiem/combat.lua'):match('(local mageArmorRuntime = {}.-)\nlocal function getAttackTypeName'))
I.Combat={getEffectiveArmorRating=function()return 100 end}
local combatEnv=setmetatable({balance=balance,I=I,self=self,NPC=types.NPC,Actor=Actor,Armor=types.Armor,
 Creature=types.Creature,core=core,pure=pure,ARMOR_RATING_SLOTS=state.slots,
 baseCombat={getArmorRating=function()return 0 end},DEBUG_LOGGING=false,
 DAMAGE_REDUCTION_PER_AR=balance.combat.armorRating.damageReductionPerAR,
 MAX_DAMAGE_REDUCTION=balance.characterSheet.caps.physicalDamageReductionPercent/100,
 MAX_ARMOR_PENETRATION=balance.characterSheet.caps.armorPenetrationPercent/100,
},{__index=_G})
local loader=assert(loadstring(combatSource..'\nreturn mageArmorRuntime,getArmorRating,getRequiemDefenseDisplayStats'))
setfenv(loader,combatEnv);local runtime,rating,display=loader()
for _,definition in ipairs(defs)do
 active={};cast(definition,true)
 for _,value in ipairs({0,25,100,175})do for _,armored in ipairs({false,true})do
  skill=value;equipment=armored and {[1]={armor=true}} or {}
  local reads=skillReads
  near(runtime.getRating(self,armored),definition.armorRating)
  near(rating(self),definition.armorRating+(armored and 30 or 0))
  local stats=display(self);near(stats.armorRating,definition.armorRating+(armored and 30 or 0))
  local enabledPerks=perks;perks={}
  near(runtime.getRating(self,armored),definition.armorRating)
  near(rating(self),definition.armorRating+(armored and 30 or 0))
  near(active[1].effects[1].remaining,300)
  perks=enabledPerks
  assert(skillReads==reads)
 end end
end
-- Even an unusual queued overlap has one strongest armor-family result.
active={};cast(defs[7],true)
bindNative():add({id=defs[3].armorSpellId,effects={0},caster=self,stackable=false,
 ignoreResistances=true,ignoreSpellAbsorption=true,ignoreReflect=true})
near(runtime.getRating(self,false),140)
local ordinaryId=balance.pureBonuses.effects.mageArmor2.id
external[ordinaryId]=80;skill=100;equipment={}
near(runtime.getRating(self,false),140) -- ordinary 80 * 1.75 and fixed140: max, not280
external[balance.pureBonuses.effects.mageArmor3.id]=120
near(runtime.getRating(self,false),210) -- ordinary perk still works
external={};active={}
near(runtime.getRating(self,false),0)
-- Ordinary release still pays/reserves, scales duration, preserves III's two
-- components and replaces all seven fixed private payloads in the same family.
active={};cast(defs[7],true);local previous=active[1].activeSpellId
env.mageArmorDurationPreview=function(id)return armor.preview(id,100,function()return true end)end
local ordinary='requiem_alt_mage_armor_3';local preview=env.mageArmorDurationPreview(ordinary)
core.magic.spells.records[preview.empoweredRecordId]={type=0,effects={
 {id=balance.pureBonuses.effects.mageArmor3.id,magnitudeMin=120,magnitudeMax=120,duration=preview.empoweredDuration},
 {id=balance.pureBonuses.effects.lessPhysicalDamage.id,magnitudeMin=50,magnitudeMax=50,duration=preview.empoweredDuration}}}
local committed=0;I.RequiemMagicCostTransaction.commitDirectReservation=function()committed=committed+1;return true end
assert(env.executeProfiledRelease(ordinary,balance.magicCasting.spells[ordinary],'test',true,
 balance.magicCasting.spells[ordinary].empowered,'ordinary-reservation'))
assert(#active==1 and active[1].activeSpellId~=previous and active[1].id==preview.empoweredRecordId)
assert(committed==1 and #applications[#applications].effects==2)
near(active[1].effects[1].remaining,preview.empoweredDuration)
near(pure.getDamageTakenReductions(self).effective.physical,50)
near(pure.getDamageTakenReductions(self).effective.fire,15)
report('PASS: actual combat + Character Sheet fixed AR with gear/skills/perks, max family/nonstacking and ordinary Improved Mage Armor, mastery/Stability/empowered duration, III DR and Spell Armor regressions')
