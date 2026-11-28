-- Actual LOAD records, paid bow delivery and pure-effect consumers; native APIs
-- are modeled, not an OpenMW gameplay test. No starter issuance checks.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_bow_enchantments.lua'):match('^(.-)\nlocal a=attack%(%)'))
local run=assert(loadstring(fixture..'\n'..[=[
local bone=balance.enchantingMvp.bowOnStrike.bonebiter
local defs=balance.pureBonuses.effects
local content={magicEffects={records={firedamage={},frostdamage={},shockdamage={},
 damagemagicka={},damagefatigue={},
 soultrap={},absorbmagicka={},absorbfatigue={},
 restorehealth={},drainattribute={},demoralizecreature={},dispel={}}},
 enchantments={records={},TYPE=core.magic.ENCHANTMENT_TYPE},spells={records={},TYPE={Spell=1}},RANGE=core.magic.RANGE}
-- Like OpenMW, reject references before the effect has been registered. A
-- plain table store silently accepted the broken production LOAD order.
local function checkedStore()
 local backing={}
 return setmetatable({}, {__index=backing,__newindex=function(_,id,record)
  for _,e in ipairs(record.effects or {})do
   assert(content.magicEffects.records[e.id], 'EffectParams require a valid magic effect id: '..e.id)
  end
  backing[id]=record
 end})
end
content.enchantments.records=checkedStore();content.spells.records=checkedStore()
content.magicEffects.records.demoralizehumanoid={}
content.magicEffects.records.fortifymagicka={}
local source=read('scripts/Requiem/content.lua')
local loc=assert(source:match('local effectLocalization = %b{}'))
local pureBlock=assert(source:match('(local function registerPureEffect.-)\nlocal function registerTestSpell'))
local bowBlock=assert(source:match('(local function registerSupernaturalWeaponEffects.-)\nlocal function registerDaedraControlSpells'))
local load=assert(loadstring(loc..'\n'..pureBlock..'\n'..bowBlock..'\nreturn registerPureEffect,registerSupernaturalWeaponEffects'))
setfenv(load,setmetatable({content=content,balance=balance,L=core.l10n('Requiem'),
 LPreferred=core.l10n('Requiem')},{__index=_G}))
local registerPure,registerBow=load()
-- Execute the real startup registration order instead of sorting prerequisites
-- inside this test. Adjacent unrelated registration functions are inert spies.
local startup=assert(source:match('(local spellCount = 0.-)\n    for key, spellDef in pairs%(testSpells%)'))
local initialize=assert(loadstring('local effectCount=0\n'..startup))
setfenv(initialize,setmetatable({pureEffects=defs,registerPureEffect=registerPure,
 registerSupernaturalWeaponEffects=registerBow,registerDaedraControlSpells=function()return 0,0 end,
 registerConjurationSummonPerkMarkers=function()return 0,0 end},{__index=_G}))
initialize()
-- The same production LOAD order must register Sanguine's passive effect
-- before its constant ENCH; it replaces the original skill buff at the WEAP link.
local sanguine=balance.combat.rangedHandling.sanguineBow
local drawDef=assert(content.magicEffects.records[defs.bowDrawSpeed.id])
assert(not drawDef.harmful and drawDef.hasMagnitude and not drawDef.hasSkill
 and not drawDef.allowsEnchanting and not drawDef.allowsSpellmaking)
local passive=assert(content.enchantments.records[sanguine.enchantmentId])
assert(passive.type==core.magic.ENCHANTMENT_TYPE.ConstantEffect and not passive.isAutocalc)
assert(passive.cost==0 and passive.charge==0 and #passive.effects==1)
local draw=passive.effects[1]
assert(draw.id==defs.bowDrawSpeed.id and draw.range==core.magic.RANGE.Self
 and draw.duration==0 and draw.area==0 and draw.magnitudeMin==25 and draw.magnitudeMax==25)
for _,key in ipairs({'movementSlow','attackSlow'})do
 local def=content.magicEffects.records[defs[key].id]
 assert(def.harmful and def.hasDuration and def.hasMagnitude and not def.hasAttribute
  and not def.hasSkill and not def.isAppliedOnce and not def.allowsEnchanting and not def.allowsSpellmaking)
 effects[defs[key].id]=def
end
local enchant=assert(content.enchantments.records[bone.enchantmentId])
enchantments[bone.enchantmentId]=enchant
assert(enchant.type==core.magic.ENCHANTMENT_TYPE.CastOnStrike and not enchant.isAutocalc)
assert(#enchant.effects==2 and enchant.effects[1].magnitudeMin==20 and enchant.effects[2].magnitudeMin==15)
for _,e in ipairs(enchant.effects)do assert(e.duration==5 and e.area==0 and e.range==core.magic.RANGE.Touch)end
for _,lang in ipairs({'ru','en'})do
 local text=read('l10n/Requiem/'..lang..'.yaml')
 for _,key in ipairs({'MovementSlowEffectName','MovementSlowEffectDescription','AttackSlowEffectName','AttackSlowEffectDescription',
  'BowDrawSpeedEffectName','BowDrawSpeedEffectDescription'})do
  assert(text:find('\n'..key..':',1,true))
 end
end
f.records[bone.recordId]={id=bone.recordId,kind='weapon',type=20,enchant=bone.enchantmentId}
bow=f.object(bone.recordId);bow.data.enchantmentCharge=48
-- Model native source replacement, duration and absorption, retaining actual
-- native options from the common bow owner. Consumers only read active effects.
local live={}
local function rows(a)live[a]=live[a] or {};return live[a]end
types.Actor.activeSpells=function(a)
 return setmetatable(rows(a),{__index={add=function(_,p)
  assert(p.ignoreReflect and not p.ignoreResistances and not p.ignoreSpellAbsorption and not p.stackable)
  if a.absorb then return end
  local key=tostring(p.caster)..':'..tostring(p.item)..':'..p.id
  local row={id=p.id,effects={}}
  for _,n in ipairs(p.effects)do
   local e=enchant.effects[n+1]
   row.effects[#row.effects+1]={id=e.id,magnitudeThisFrame=e.magnitudeMin,durationLeft=e.duration}
  end
  rows(a)[key]=row
 end}})
end
types.Actor.activeEffects=function(a)return {getEffect=function(_,id)
 local sum=(a.resistances or {})[id] or 0
 for _,r in pairs(rows(a))do for _,e in ipairs(r.effects)do
  if e.id==id and e.durationLeft>0 then sum=sum+e.magnitudeThisFrame end
 end end
 return {magnitude=sum}
end}end
package.loaded['scripts.Requiem.pure_bonuses']=nil
local pure=require('scripts.Requiem.pure_bonuses')
local function check(a,m,s)local v=pure.get(a);near(v.movementSlowMultiplier,m);near(v.attackSlowMultiplier,s)end
local function tick(dt)
 for _,list in pairs(live)do for key,row in pairs(list)do
  for _,e in ipairs(row.effects)do e.durationLeft=e.durationLeft-dt end
  if row.effects[1].durationLeft<=0 then list[key]=nil end
 end end
end
local function fire(opts)bow.data.enchantmentCharge=48;attack(opts);drain()end
assert(bone.charge==300 and bone.cost==6)
fire();check(victim,.8,.85);near(bow.data.enchantmentCharge,48-bone.cost)
check(nearby,1,1);check(shooter,1,1)
victim.resistances={resistmagicka=50};check(victim,.9,.925)
victim.resistances.resistmagicka=100;check(victim,1,1)
victim.resistances.weaknesstomagicka=50;check(victim,.9,.925)
victim.resistances={weaknesstomagicka=50};check(victim,.7,.775)
victim.resistances={};check(victim,.8,.85)
tick(4);fire();tick(2);check(victim,.8,.85)
-- Two item instances and two casters still give only the strongest penalty.
local copy=f.object(bone.recordId);copy.data.enchantmentCharge=100
fire({weapon=copy});fire({attacker=nearby});check(victim,.8,.85)
tick(5);check(victim,1,1)
victim.absorb=true;fire();check(victim,1,1);victim.absorb=false
local wardCalls=0
I.RequiemWard={resolveEnchantmentHit=function()wardCalls=wardCalls+1;return 'block'end}
fire();check(victim,.8,.85);check(shooter,1,1)
I.RequiemWard.resolveEnchantmentHit=function()wardCalls=wardCalls+1;return 'reflect'end
fire();check(victim,.8,.85);check(shooter,1,1)
assert(wardCalls==0) -- Contact enchantments never request Ward/Mirror resolution.
live[victim]={};check(victim,1,1) -- native Dispel/removal
I.RequiemWard=nil
local charge=bow.data.enchantmentCharge
attack({successful=false});drain();near(bow.data.enchantmentCharge,charge-bone.cost);check(victim,1,1)
bow.data.enchantmentCharge=0;attack();drain();check(victim,1,1)
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}));run()
report('PASS: Bonebiter LOAD/localization, actual paid bow path, two timed slows, refresh/nonstack across copies/casters, expiry/dispel, absorption, Ward/Mirror bypass, miss/empty charge, no area or damage payload')
