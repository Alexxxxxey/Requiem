-- Focused Restoration perk behavior with mocked OpenMW actor state.
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local ids={
    'requiem_rest_heal_self_1','requiem_rest_heal_self_2',
    'requiem_rest_healing_touch_1','requiem_rest_healing_aura_1',
    'requiem_rest_healing_aura_1_touch','requiem_rest_healing_aura_2',
    'requiem_rest_healing_aura_2_touch',
}
local actor={baseSkill=100,modifiedSkill=200,category='living',
    health={current=95,base=100,modifier=0},
    fatigue={current=60,base=100,modifier=0},active={}}
local types={Player={}}
types.NPC={stats={skills={restoration=function(a)
    return {base=a.baseSkill,modified=a.modifiedSkill}
end}}}
types.Actor={isDead=function(a)return a.dead==true end,
    activeSpells=function(a)return a.active end,
    stats={dynamic={health=function(a)return a.health end,
        fatigue=function(a)return a.fatigue end,
        magicka=function(a)return a.magicka end},
        attributes={willpower=function(a)return {modified=a.willpower or 30}end}}}
package.loaded['openmw.types']=types
package.loaded['scripts.Requiem.detection_actor']={classify=function(a)return a.category end}
local perks=require('scripts.Requiem.restoration_perks')
local healing=require('scripts.Requiem.restoration_healing')
local own={}
local function has(id)return own[id]==true end
assert(not perks.healingSpell('requiem_rest_cure_poison'))
assert(not perks.healingSpell('requiem_rest_protection_poison_1'))
assert(not perks.healingSpell('requiem_rest_sunfire'))
for _,id in ipairs(ids) do assert(perks.healingSpell(id)) end
assert(perks.sunSpell('requiem_rest_sunfire') and perks.sunSpell('requiem_rest_sunburst'))
assert(not perks.sunSpell('requiem_firebolt'))
assert(perks.healingMultiplier(actor,has)==1 and perks.sunMultiplier(actor,has)==1)
assert(perks.focusedMindMultiplier(has)==1 and not perks.respiteEnabled(has))
own[perks.ids.improvedHealing]=true
for _,row in ipairs({{25,1.0625},{50,1.125},{75,1.1875},{100,1.25}}) do
    actor.baseSkill=row[1]
    actor.modifiedSkill=200 -- temporary Fortify is deliberately ignored.
    assert(math.abs(perks.healingMultiplier(actor,has)-row[2])<1e-10)
end
actor.baseSkill=100
own[perks.ids.respite]=true
local power=perks.snapshot(actor,has)
assert(power.healingMultiplier==1.25 and power.respiteEnabled)
local health,stamina=healing.apply(actor,40*power.healingMultiplier,true)
assert(health==5 and stamina==40 and actor.health.current==100 and actor.fatigue.current==100)
actor.fatigue.current=60
health,stamina=healing.apply(actor,50,true)
assert(health==0 and stamina==40)
own[perks.ids.respite]=false
actor.fatigue.current=60
health,stamina=healing.apply(actor,50,false)
assert(health==0 and stamina==0 and actor.fatigue.current==60)
for _,fps in ipairs({30,60,144}) do
    actor.health.current=40;actor.fatigue.current=40
    for _=1,fps do healing.apply(actor,12.5/fps,true) end
    assert(math.abs(actor.health.current-52.5)<1e-8)
    assert(math.abs(actor.fatigue.current-52.5)<1e-8)
end
actor.category='undead'
health,stamina=healing.apply(actor,50,true)
assert(health==0 and stamina==0)
actor.category='living'

own[perks.ids.focusedMind]=true
assert(perks.focusedMindMultiplier(has)==1.5)
for _,rate in ipairs({1,.3,2}) do assert(rate*perks.focusedMindMultiplier(has)==rate*1.5) end
local self={type=types.Player,willpower=50,
    magicka={current=30,base=100,modifier=0},
    health={current=100,base=100,modifier=0}}
package.loaded['openmw.self']=self
package.loaded['openmw.interfaces']={RequiemPerks={isActive=has},
    RequiemResourceRegen={getMultiplier=function()return 2 end}}
package.loaded['scripts.Requiem.derived_attributes']={
    willpowerMagickaRegenBonusPercent=function()return 20 end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
types.Actor.activeEffects=function()return {getEffect=function(_,id)
    return {magnitude=id==balance.magickaRegen.externalEffectId and 10 or 0}
end}end
types.Actor.isInActorsProcessingRange=function()return true end
local regen=require('scripts.Requiem.magicka_regen')
local breakdown=regen.interface.getBreakdown()
local canonical=.3*(1+(20+10)/100)*2
assert(math.abs(breakdown.finalPercentPerSecond-canonical*1.5)<1e-10)
assert(breakdown.focusedMindMultiplier==1.5 and self.magicka.base==100)
own[perks.ids.focusedMind]=false
assert(math.abs(regen.interface.getBreakdown().finalPercentPerSecond-canonical)<1e-10)

own[perks.ids.exorcism]=true
for _,row in ipairs({{75,1.1875},{100,1.25}}) do
    actor.baseSkill=row[1]
    assert(perks.sunMultiplier(actor,has)==row[2])
end
actor.baseSkill=100
local resolver=require('scripts.Requiem.elemental_hit_resolver')
for _,row in ipairs({{50,62.5},{100,125}}) do
    local base,expected=row[1],row[2]
    assert(base*perks.sunMultiplier(actor,has)==expected)
    local hit=resolver.resolvePayload({healthMagic=expected},50,0,0,0,function()return 1 end,false)
    assert(hit.outcome=='damage' and hit.health==expected*.5)
    local absorbed=resolver.resolvePayload({healthMagic=expected},0,0,0,100,function()return 0 end,false)
    assert(absorbed.outcome=='absorb' and absorbed.health==0)
end
local otherCaster={baseSkill=100,modifiedSkill=100}
local without=function()return false end
own[perks.ids.respite]=true
assert(perks.snapshot(otherCaster,without).respiteEnabled==false)
assert(perks.snapshot(otherCaster,has).respiteEnabled==true)

-- Actual target-owned Aura state snapshots the caster's scaled rate/Respite.
package.loaded['openmw.core']={isWorldPaused=function()return false end}
local aura=require('scripts.Requiem.restoration_aura_state')
actor.health.current=50;actor.fatigue.current=50
actor.active={{id='requiem_rest_healing_aura_1',activeSpellId=1}}
local state=aura.new(actor)
assert(state.applied('requiem_rest_healing_aura_1',perks.snapshot(actor,has)))
state.update(1)
assert(math.abs(actor.health.current-50.25)<1e-10)
assert(math.abs(actor.fatigue.current-50.25)<1e-10)
local saved=state.save()
assert(saved.healthPerSecond==.25 and saved.respiteEnabled==true)
own[perks.ids.improvedHealing]=false
own[perks.ids.respite]=false
local loaded=aura.new(actor)
loaded.load(saved);loaded.update(1)
assert(math.abs(actor.health.current-50.5)<1e-10)
assert(math.abs(actor.fatigue.current-50.5)<1e-10)
local plain=aura.new(actor)
assert(plain.applied('requiem_rest_healing_aura_1',perks.snapshot(actor,has)))
plain.update(1)
assert(math.abs(actor.health.current-50.7)<1e-10)
assert(math.abs(actor.fatigue.current-50.5)<1e-10)
own[perks.ids.improvedHealing]=true
actor.active={{id='requiem_rest_healing_aura_2',activeSpellId=2}}
local strong=aura.new(actor)
assert(aura.definition('requiem_rest_healing_aura_2_touch').healthPerSecond==2)
local strongPower=perks.snapshot(actor,has)
strongPower.healingMultiplier=strongPower.healingMultiplier*perks.empoweredMultiplier(true)
assert(strong.applied('requiem_rest_healing_aura_2',strongPower))
assert(strong.save().healthPerSecond==5)
strong.update(1)
assert(math.abs(actor.health.current-55.7)<1e-10)

local source=assert(io.open('scripts/Requiem/perk_framework_integration.lua')):read('*a')
for _,piece in ipairs({"suffix='focused_mind'", "suffix='improved_healing'",
    "suffix='respite'", "suffix='exorcism'"}) do
    assert(source:find(piece,1,true))
end
assert(balance.restorationPerks.improvedHealing.minimumBaseSkill==25)
assert(balance.restorationPerks.respite.minimumBaseSkill==nil)
assert(balance.restorationPerks.exorcism.minimumBaseSkill==75)
for _,language in ipairs({'ru','en'}) do
    local file=assert(io.open('l10n/Requiem/'..language..'.yaml')):read('*a')
    for _,name in ipairs({'FocusedMind','ImprovedHealing','Respite','Exorcism'}) do
        assert(file:find('PerkRestoration'..name..'Name:',1,true))
        assert(file:find('PerkRestoration'..name..'Description:',1,true))
    end
end
print('PASS Restoration perks: regen, base-skill healing, Respite caps/snapshot, Sun defenses, tags and descriptions')
