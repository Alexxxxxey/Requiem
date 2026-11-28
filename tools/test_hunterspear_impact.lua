-- Reuses the existing native-shaped actor/Combat fixture with the actual
-- Impact, reaction-state and knockout owners. No native gameplay assertion.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local setup=assert(read('tools/test_charge_mass.lua'):match('^(.-)\nlocal a=actor%(81%.4'))
local existing=read('tools/test_volendrung_combat.lua')
local first=assert(existing:find('local function between(',1,true))
local last=assert(existing:find('\n-- Identical force',first,true))
local context=existing:sub(first,last-1)
context=context:gsub('dwarven_hammer_volendrung','bm_hunterspear_unique')
 :gsub('type=types.Weapon.TYPE.BluntTwoClose','type=types.Weapon.TYPE.SpearTwoWide')
 :gsub("weaponSubtype='warhammer_2h'","weaponSubtype='spear_2h'")
 :gsub('type=I.Combat.ATTACK_TYPES.Chop','type=I.Combat.ATTACK_TYPES.Thrust')
local run=assert(loadstring(setup..'\n'..context..'\n'..[=[
local cfg=balance.combat.impact
local profile=assert(cfg.artifactWeapons.hunterspear)
assert(profile.recordId=='bm_hunterspear_unique' and profile.descriptionKey=='HunterSpearImpactDescription')
near(profile.staggerForceMultiplier,1.5);near(profile.knockdownForceMultiplier,1.5)
near(cfg.staggerThreshold,1);near(cfg.knockdownThreshold,2)
near(cfg.knockdownDurationSeconds,1.5);near(cfg.controlImmunitySeconds,0)
local selected,key=impact.artifactItemProfile(hammer)
assert(selected==profile and key=='hunterspear')
assert(impact.artifactItemProfile(weapon('$volendrung_poisoned'))==profile)
for _,item in ipairs({foreign,weapon('bm_hunterspear_unique_x')})do
 assert(not impact.artifactItemProfile(item),'unrelated/museum spear inherited artifact permission')
end
records['ordinary_spear']={id='ordinary_spear',type=types.Weapon.TYPE.SpearTwoWide}
local ordinary=weapon('ordinary_spear')
local s=scenario()
local a=s.attack('POWER')
local info=s.env.damageInfoByAttack[a]
local baseAttack=s.attack('POWER',{weapon=ordinary})
local base=impact.calculateOrdinaryStagger(s.victim,baseAttack,info,100,1000)
local boosted=impact.calculateOrdinaryStagger(s.victim,a,info,100,1000)
near(base.rawForce,1.35);near(boosted.rawForce,2.025)
near(boosted.rawForce,base.rawForce*1.5);assert(boosted.weaponKey=='spear_2h')
local knock=impact.calculateArtifactKnockdown(s.victim,a,info,boosted.rawForce)
assert(knock.allowed and knock.succeeds and knock.artifactWeaponKey=='hunterspear')
near(knock.rawForce,boosted.rawForce*1.5);near(knock.force,3.0375)
assert(not impact.calculateArtifactKnockdown(s.victim,baseAttack,info,1000))
local normalInfo={attackMode='NORMAL',weaponSubtype='spear_2h'}
assert(not impact.calculateArtifactKnockdown(s.victim,a,normalInfo,1000),
 'raw strength overrode explicit NORMAL mode')
-- Direction remains a spear property; the artifact force bonus has no extra
-- Chop/Slash gate and never rewrites AP or the weapon's specialization.
for _,direction in ipairs({I.Combat.ATTACK_TYPES.Chop,I.Combat.ATTACK_TYPES.Slash,I.Combat.ATTACK_TYPES.Thrust})do
 local hit=s.attack('POWER',{type=direction})
 near(impact.calculateOrdinaryStagger(s.victim,hit,info,100,1000).rawForce,boosted.rawForce)
end
assert(require('scripts.Requiem.weapon_specializations').forWeaponType(types.Weapon.TYPE.SpearTwoWide).penetratingAttack=='thrust')
for _,kind in ipairs({'original','derivative'})do
 s=scenario()
 local item=kind=='original'and hammer or weapon('$volendrung_poisoned')
 local hit=s.hit('POWER',{weapon=item})
 assert(hit.damage.health==100 and s.api.pending()=='KNOCKDOWN' and s.ledger.has('combat:knockdown'))
 near(s.api.save().customKnockdownTimer,1.5)
end
-- NORMAL can stagger when sufficient; no perk and arbitrarily high ordinary
-- force never give an unrelated spear the explicit Power knockdown source.
s=scenario();s.hit('NORMAL',{damage={health=150}})
assert(s.api.pending()=='STAGGER' and not s.ledger.isActive())
s=scenario();s.hit('NORMAL',{weapon=ordinary,damage={health=150}})
assert(s.api.pending()=='NONE' and s.api.canReact())
s=scenario();s.hit('POWER',{weapon=ordinary,damage={health=500}})
assert(s.api.pending()=='STAGGER' and not s.ledger.isActive())
for _,item in ipairs({foreign,weapon('bm_hunterspear_unique_x')})do
 s=scenario();s.hit('POWER',{weapon=item})
 assert(not s.ledger.isActive())
end
-- Common admission gates and resistance stay authoritative.
for _,kind in ipairs({'exhausted','blocked','zero','lethal','miss','magic','genuineKO'})do
 s=scenario();local options={}
 if kind=='exhausted'then s.attacker.fatigue.current=10
 elseif kind=='blocked'then s.block=true
 elseif kind=='zero'then options.damage={health=0}
 elseif kind=='lethal'then options.damage={health=1000}
 elseif kind=='miss'then options.successful=false
 elseif kind=='magic'then options.sourceType='magic'
 elseif kind=='genuineKO'then s.victim.fatigue.current=-1 end
 s.hit('POWER',options);assert(not s.ledger.isActive(),kind)
 assert(s.api.canReact(),kind..' consumed shared immunity')
end
s=scenario();s.victim.resBonus=75;s.hit('POWER')
assert(s.api.pending()=='NONE' and s.api.canReact() and not s.ledger.isActive())
s=scenario();s.victim.size=3
a=s.attack('POWER');info=s.env.damageInfoByAttack[a]
knock=impact.calculateArtifactKnockdown(s.victim,a,info,1000)
assert(not knock.allowed and not knock.succeeds)
s.api.prepare(a);assert(not s.ledger.isActive())
-- One victim state covers this spear and every other physical source. Its
-- current-save lease persists, with no immunity after native recovery.
s=scenario();s.hit('POWER');s.nativePlaying.knockout=true;s.api.animate('knockout',{})
local fatigue=s.victim.fatigue.current
local state=s.api.save();s.api.load(state);near(s.victim.fatigue.current,fatigue)
s.paused=true;s.api.tick(20);near(s.api.save().customKnockdownTimer,1.5)
s.paused=false;s.api.tick(1.51);assert(not s.ledger.isActive() and not s.api.canReact())
s.hit('POWER');assert(not s.ledger.isActive(),'active native recovery admitted another fall')
s.nativePlaying.knockout=false;s.api.tick(.01)
state=s.api.save();s.api.load(state)
assert(s.api.canReact());near(s.api.save().physicalControl.immunityRemaining,0)
s.hit('POWER');assert(s.ledger.isActive(),'recovered target did not admit the spear immediately')
report('PASS Hunter Spear actual Impact/Combat: exact+registered derivative, spear rating and artifact1.5 once, Power-only no-perk knockdown, ordinary/NORMAL limits, unchanged direction, shared size/IR/exhaustion/Guard/death gates, 1.5s lease and immediate readmission after saved native recovery; no RNG/new runtime owner, native gameplay UNTESTED')
]=]))
run()
