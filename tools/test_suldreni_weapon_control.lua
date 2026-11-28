-- Existing Illusion victim owner, then actual source/GLOBAL charge/Prepared
-- integration. Engine native spell scheduling is modeled; gameplay UNTESTED.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=read('tools/test_illusion_control_actor.lua')
local fixture=assert(loadstring(assert(source:match('^(.-)\nlocal f=fixture%(%)'))..'\nreturn fixture'))()
local balance=require('scripts.Requiem.balance_config')
local profile=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey.suldreni)
assert(profile.recordId=='dwarven mace_salandas' and profile.trigger=='on_strike'
 and profile.cost==10 and profile.charge==1000 and #profile.effects==0)
assert(profile.mentalControl.kind=='frenzy' and profile.mentalControl.power==30
 and profile.mentalControl.durationSeconds==5)
local spell='requiem_illusion_frenzy_target'
local def=assert(balance.illusion.controls[spell])
local oldSource=package.loaded['scripts.Requiem.bow_enchantments']
local boundary={}
package.loaded['scripts.Requiem.bow_enchantments']=boundary
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function setup(options)
 local f=fixture(options);f.interfaces.Combat.ATTACK_SOURCE_TYPES.Melee='melee'
 f.weapon={id='suldreni-instance',recordId=profile.recordId,isValid=function()return true end}
 boundary.meleeSource=function(item)
  if item==f.weapon and not f.rejectSource then
   return {id=profile.recordId,enchant=profile.enchantmentId},{id=profile.enchantmentId},f.profile or profile
  end
 end
 f.attack={successful=true,attacker=f.player,weapon=f.weapon,sourceType='melee',
  requiemMeleeEnchantment=true,power=99999,durationSeconds=99999}
 f.contact=function(id)return f.owner.interface.onWeaponContact(f.attack,id or 'suldreni:1')end
 return f
end
local function noSpellSideEffects(f)
 assert(#f.xp==0,'paid weapon control trained Illusion')
 for _,event in ipairs(f.globals)do
  assert(event.event~='RequiemIllusionControlWardCheck','contact requested Ward/Mirror')
  assert(event.event~='RequiemIllusionCrimeConfirmed','contact added spell crime')
 end
end
local function reload(f)
 local saved=f.owner.engineHandlers.onSave();local adds=f.adds
 f.owner=dofile('scripts/Requiem/illusion_control_actor.lua')
 f.interfaces.RequiemIllusionControl=f.owner.interface
 f.owner.engineHandlers.onLoad(saved);assert(f.adds==adds,'load replayed a native add')
 return saved
end
for _,kind in ipairs({'npc','creature'})do
 local f=setup({kind=kind})
 f.victim.effects.resistmagicka=50;f.victim.effects.spellabsorption=50;f.victim.effects.reflect=100
 assert(f.contact('fixed'))
 local saved=f.owner.engineHandlers.onSave();local owner=assert(saved.state)
 assert(f.adds==1 and f.rolls==1 and owner.kind=='frenzy' and owner.fromWeapon)
 assert(owner.sourceId=='requiem:weapon-mental:player:fixed:frenzy' and not owner.crimeEligible)
 near(owner.power,15);near(owner.remaining,5)
 assert(f.lastAdd.id==(kind=='npc' and def.humanoidPayloadId or def.creaturePayloadId)
  and f.lastAdd.caster==f.player and f.lastAdd.ignoreReflect
  and f.lastAdd.ignoreResistances and f.lastAdd.ignoreSpellAbsorption)
 f.contact('fixed');assert(f.adds==1 and f.rolls==1)
 f.step(.1);assert(f.owner.interface.isFrenzied() and f.victim.fight.modifier==1000)
 f.owner.interface.onHostileHit({successful=true,damage={health=100}})
 assert(f.owner.interface.isFrenzied(),'ordinary damage incorrectly ended Frenzy')
 f.step(5.1);f.step(.1);assert(not f.owner.interface.isFrenzied() and f.victim.fight.modifier==0)
 noSpellSideEffects(f);near(f.player.magicka.current,80);f.close()
end
for _,mode in ipairs({'high-level','resistance','absorption'})do
 local f=setup()
 if mode=='high-level'then f.victim.level.current=16;f.victim.effects.resistmagicka=50
 elseif mode=='resistance'then f.victim.effects.resistmagicka=100
 else f.victim.effects.spellabsorption=100 end
 f.contact(mode);assert(f.adds==0 and not f.owner.engineHandlers.onSave().state)
 assert(f.rolls==(mode=='absorption' and 1 or 0))
 local mana=mode=='absorption' and math.min(100,80+10*balance.spellAbsorptionReturn.magickaPerCost) or 80
 near(f.victim.magicka.current,mana)
 f.victim.magicka.current=mana-1;reload(f);f.contact(mode)
 near(f.victim.magicka.current,mana-1);assert(f.adds==0 and f.rolls==(mode=='absorption' and 1 or 0))
 noSpellSideEffects(f);f.close()
end
for _,options in ipairs({{kind='player'},{kind='creature',nativeType='undead'},
 {kind='creature',nativeType='daedra'},{kind='creature',recordId='centurion_sphere'},
 {recordId='vampire_berne',vampirism=100},{}})do
 local f=setup(options);if not next(options)then f.victim.dead=true end
 f.victim.effects.spellabsorption=100;f.contact('ineligible')
 assert(f.adds==0 and f.rolls==0);noSpellSideEffects(f);f.close()
end
do
 local f=setup();f.attack.attacker=f.victim;f.contact('self')
 assert(f.adds==0 and f.rolls==0);noSpellSideEffects(f);f.close()
end
-- Both queued and confirmed owners survive a current save without a second
-- defense, native source, or initial AI target-selection attempt.
for _,confirmed in ipairs({false,true})do
 local f=setup();f.packages={{type='Travel'}};f.contact('saved')
 if confirmed then f.step(1)end
 local saved=reload(f);near(saved.state.remaining,confirmed and 4 or 5)
 f.contact('saved');assert(f.adds==1 and f.rolls==0)
 f.step(.1);assert(f.aiStarts==1 and f.owner.interface.isFrenzied())
 reload(f);f.step(.1);assert(f.aiStarts==1)
 f.step(6);f.step(.1);assert(f.aiStarts==1 and f.victim.fight.modifier==0)
 noSpellSideEffects(f);f.close()
end
-- Reuse the strongest-source control slot and deferred native retirement;
-- accepted weapon ownership resumes even if saved before its add is submitted.
for _,oldSpell in ipairs({'requiem_illusion_calm_touch','requiem_illusion_fear_touch',spell})do
 local f=setup();f.cast(10,'old-control',true,oldSpell)
 f.contact('replacement');local saved=f.owner.engineHandlers.onSave()
 assert(saved.state.fromWeapon and saved.state.kind=='frenzy' and saved.state.deferredAdd)
 reload(f);f.step(.1);f.step(.1);f.step(.1)
 assert(f.owner.interface.isFrenzied() and f.victim.fight.modifier==1000)
 assert(f.adds==2);noSpellSideEffects(f);f.close()
end
do
 local f=setup();f.cast(40,'strong-calm',true,'requiem_illusion_calm_touch');f.step(.1)
 local native=f.owner.engineHandlers.onSave().state.activeSpellId;local adds=f.adds
 f.contact('weaker');assert(f.adds==adds and f.sources[native] and f.owner.interface.isCalmed())
 f.close()
end
for _,mode in ipairs({'unpaid','failed','foreign','ranged','bad-kind','bad-duration'})do
 local f=setup()
 if mode=='unpaid'then f.attack.requiemMeleeEnchantment=false
 elseif mode=='failed'then f.attack.successful=false
 elseif mode=='foreign'then f.rejectSource=true
 elseif mode=='ranged'then f.attack.sourceType='ranged'
 elseif mode=='bad-kind'then f.profile={mentalControl={kind='fear',power=30,durationSeconds=5}}
 else f.profile={mentalControl={kind='frenzy',power=30,durationSeconds=0}}end
 assert(f.contact(mode)==false and f.adds==0 and f.rolls==0);noSpellSideEffects(f);f.close()
end
package.loaded['scripts.Requiem.bow_enchantments']=oldSource

-- Compose the real GLOBAL payer and LOCAL Prepared adapter with a real victim
-- owner. The two fixture APIs represent distinct OpenMW script sandboxes.
local illusion=fixture();illusion.interfaces.Combat.ATTACK_SOURCE_TYPES.Melee='melee'
local prefix=assert(read('tools/test_bow_enchantments.lua'):match('^(.-)\nlocal a=attack%(%)'))
local run=assert(loadstring(prefix..'\n'..[=[
local rules=require('scripts.Requiem.bow_enchantments')
local p=balance.enchantingMvp.reviewedUniqueMelee.byKey.suldreni
core.isWorldPaused=function()return false end
enchantments[p.enchantmentId]={id=p.enchantmentId,type=core.magic.ENCHANTMENT_TYPE.CastOnUse,
 isAutocalc=false,charge=1000,cost=10,effects={}}
enchantments[p.enchantmentId..'_payload']={id=p.enchantmentId..'_payload',
 type=core.magic.ENCHANTMENT_TYPE.CastOnUse,isAutocalc=false,charge=1000,cost=10,effects={}}
f.records[p.recordId]={id=p.recordId,kind='weapon',type=3,enchant=p.enchantmentId}
local weapon=f.object(p.recordId);weapon.data.enchantmentCharge=1000
local oldVictim=victim;victim=illusion.victim;victim.isActor=true;victim.sendEvent=oldVictim.sendEvent
illusion.interfaces.Combat.ATTACK_SOURCE_TYPES.Melee='melee'
I.RequiemIllusionControl=illusion.owner.interface
local _,logical,source=rules.meleeSource(weapon)
assert(source.mentalControl.kind=='frenzy' and #logical.effects==0)
local commits,latest=0
I.Combat.onHit=function(a)
 assert(a.weapon==weapon and a.successful and a.requiemMeleeEnchantment and not a.requiemMeleePending)
 commits=commits+1
end
local function drain()
 while #queue>0 do
  local e=table.remove(queue,1)
  if e.name=='RequiemMeleeEnchantContact'then localBow.meleeContact(e.target,e.data)
  elseif e.name=='RequiemMeleeEnchantHit'then latest=e.data;global.meleeHit(e.data)
  elseif e.name=='RequiemMeleeEnchantPrepared'then localBow.prepared(e.target,e.data)
  elseif e.name~='RequiemTargetedSpellResult'then error(e.name)end
 end
end
local serial=0
local function strike()
 serial=serial+1
 local a={attacker=shooter,weapon=weapon,successful=true,sourceType='melee',
  requiemOwnedMelee=true,requiemContactId='owned-melee:suldreni:'..serial,damage={health=20}}
 assert(localBow.observeHit(victim,a)==false);return a
end
local function frame()localBow.update(victim,.016);drain()end
local function copy(t)
 if type(t)~='table' or t.isActor or t.recordId and t.isValid then return t end
 local out={};for k,v in pairs(t)do out[k]=copy(v)end;return out
end
localBow.load(nil);global.load(nil)
victim.effects.resistmagicka=50;victim.effects.spellabsorption=50
local a=strike();drain()
near(weapon.data.enchantmentCharge,990)
assert(illusion.adds==1 and illusion.rolls==1 and #spells==0 and commits==0)
local state=illusion.owner.engineHandlers.onSave().state
assert(state.fromWeapon and state.kind=='frenzy' and state.sourceId:match(':frenzy$'))
near(state.power,15);near(state.remaining,5)
assert(not global.save().meleeCarriers[p.enchantmentId..'_payload'])
local request=latest;global.meleeHit(request);drain()
assert(illusion.adds==1 and illusion.rolls==1);near(weapon.data.enchantmentCharge,990)
illusion.step(.1);frame();frame();assert(commits==1)
-- Lost first payment event and current save recover the same exact hit.
a=strike();local ls,gs=copy(localBow.save()),copy(global.save());queue={}
localBow.load(ls);global.load(gs);frame()
near(weapon.data.enchantmentCharge,980);assert(illusion.rolls==2 and #spells==0)
illusion.step(.1);illusion.step(.1);frame();frame();assert(commits==2)
-- Save after Prepared preserves the accepted effect; payment/defense/native
-- application cannot restart when the physical continuation is restored.
ls,gs=copy(localBow.save()),copy(global.save())
local owned=illusion.owner.engineHandlers.onSave();local adds,rolls=illusion.adds,illusion.rolls
localBow.load(ls);global.load(gs);illusion.owner.engineHandlers.onLoad(owned)
global.meleeHit(latest);drain();frame();frame()
assert(commits==2 and illusion.adds==adds and illusion.rolls==rolls and #spells==0)
near(weapon.data.enchantmentCharge,980)
weapon.data.enchantmentCharge=9;strike();drain();frame()
assert(commits==3 and illusion.adds==adds and illusion.rolls==rolls and #spells==0)
near(weapon.data.enchantmentCharge,9)
assert(#illusion.xp==0)
for _,event in ipairs(illusion.globals)do
 assert(event.event~='RequiemIllusionControlWardCheck' and event.event~='RequiemIllusionCrimeConfirmed')
end
assert(shooter==a.attacker,'paid contact attacker identity changed')
]=]))
setfenv(run,setmetatable({illusion=illusion},{__index=_G}));run();illusion.close()
report('PASS Suldreni: real paid contact→existing Frenzy owner, fixed30/5s, one debit/defense, no generic carrier/Ward/spell XP/crime; living/level gates, native confirmation, strongest/deferred control, expiry and current-save dedup')
