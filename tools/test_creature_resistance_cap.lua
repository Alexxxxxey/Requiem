-- Complete actor-local resistance owner with native-shaped effects/stats and
-- current-version save/load. Reuse the existing Player/NPC/Creature fixture.
local function read(path)
    local f=assert(io.open(path));local s=f:read('*a');f:close();return s
end
local fixtureSource=assert(read('tools/test_daedra_normal_weapons.lua')
    :match('^(.-)\n%-%- Ordinary, quest/unique'))
local run=assert(loadstring(fixtureSource..'\n'..[=[
local file=assert(io.open('Requiem.omwscripts','r'))
local manifest=file:read('*a');file:close()
assert(manifest:find('PLAYER, NPC, CREATURE: scripts/Requiem/attribute_effects.lua',1,true))
local elements={
    {name='fire',resist='ResistFire',weakness='WeaknessToFire',bridge='magicFire'},
    {name='frost',resist='ResistFrost',weakness='WeaknessToFrost',bridge='magicFrost'},
    {name='shock',resist='ResistShock',weakness='WeaknessToShock',bridge='magicShock'},
}
local resolver=require('scripts.Requiem.elemental_hit_resolver')
local cap=balance.characterSheet.caps.elementalResistancePercent
local magicCap=balance.characterSheet.caps.magicResistancePercent
near(cap,90);near(magicCap,90)
local function animal(kind)
    local a,r=fixture({kind='creature',id='bm_bear_brown',creatureType='creature'},kind)
    a.attributes.willpower.modified=0
    for _,def in ipairs(elements)do a.values[def.resist]=0;a.values[def.weakness]=0 end
    a.values.ResistMagicka=0;a.values.WeaknessToMagicka=0
    return a,r
end
local function effective(a,runtime,def,ordinary,combined,raw)
    local value=runtime.interface.getOrdinaryElementalResistance(def.name)
    near(value.effective,ordinary)
    near(a.values[def.resist]-(a.values[def.weakness]or 0),combined)
    if raw then near(value.raw,raw)end
    local result=resolver.resolve(100,40,a.values[def.resist],a.values[def.weakness],0,0)
    near(result.health,100*(1-combined/100));near(result.resource,40*(1-combined/100))
end
local function stable(a,runtime)
    local before=#a.changes
    for _=1,10 do tick(runtime)end
    assert(#a.changes==before,'steady defense sources accumulated another correction')
end
local function reload(a,runtime)
    local saved=snapshot(runtime.engineHandlers.onSave())
    local before=#a.changes
    runtime=install(a,saved);tick(runtime)
    assert(#a.changes==before,'current load stacked independent resistance corrections')
    return runtime
end

-- MR protects damage without becoming an elemental source or taking its cap.
-- Stock OpenMW accepts an integer delta, not the floating-point service used
-- by the older fixture. Changing Willpower must not leak the discarded part
-- of the MR correction back into a racial elemental source.
for _,kind in ipairs({Player,NPC,Creature})do
    local a,runtime=animal(kind)
    local modify=a.effects.modify
    a.effects.modify=function(effects,delta,id)
        local integer=delta<0 and math.ceil(delta)or math.floor(delta)
        return modify(effects,integer,id)
    end
    a.values.ResistFire=25
    if kind==Creature then a.values.ResistMagicka=19 else a.attributes.willpower.modified=100 end
    for _=1,30 do tick(runtime)end
    near(runtime.interface.getOrdinaryElementalResistance('fire').raw,25)
    local defense=runtime.interface.getBreakdown().runtime.defenses.fire
    near(defense.effective,25)
    near(defense.nativeProtectionPercent,a.values.ResistFire)
    near(defense.finalProtectionPercent,39.25)
    near(defense.nativeProtectionPercent,39)
    stable(a,runtime);runtime=reload(a,runtime)
    for _,value in ipairs({0,19,33,90,0})do
        local applied=runtime.engineHandlers.onSave().applied
        local rawMR=a.values.ResistMagicka-(applied.magic or 0)-(applied.capMagic or 0)-(applied.postMagic or 0)
        a.values.ResistMagicka=a.values.ResistMagicka+value-rawMR
        tick(runtime)
        near(runtime.interface.getOrdinaryElementalResistance('fire').raw,25)
        near(runtime.interface.getPresentationOffsets().ResistFire,
            a.values.ResistFire-25)
    end
    a.values.ResistFire=a.values.ResistFire+.5
    a.values.WeaknessToFire=100;a.values.WeaknessToMagicka=50
    for _=1,30 do tick(runtime)end
    near(runtime.interface.getOrdinaryElementalResistance('fire').raw,25.5)
    local saved=runtime.engineHandlers.onSave()
    for _,key in ipairs({'magic','capMagic','capFire','postMagic','postFire','magicFire'})do
        near(saved.applied[key],math.modf(saved.applied[key]))
    end
    stable(a,runtime);runtime=reload(a,runtime)
    near(runtime.interface.getOrdinaryElementalResistance('fire').raw,25.5)
end

for _,kind in ipairs({Player,NPC,Creature})do
    local a,runtime=animal(kind)
    a.values.ResistMagicka=10
    tick(runtime)
    for _,def in ipairs(elements)do effective(a,runtime,def,0,10,0)end
    a.values.ResistFire=a.values.ResistFire+50
    tick(runtime)
    effective(a,runtime,elements[1],50,55,50) -- 100*.9*.5 =45 damage
    stable(a,runtime);runtime=reload(a,runtime)
    local b=runtime.interface.getBreakdown()
    near(b.runtime.defenses.fire.effective,50)
    near(b.runtime.defenses.fire.magicResistancePercent,10)
    near(b.runtime.defenses.fire.finalProtectionPercent,55)
    near(b.runtime.defenses.fire.raw,50)
end

local a,runtime=animal(Player)
a.attributes.willpower.modified=80;a.values.ResistMagicka=10
tick(runtime)
local sourced=runtime.interface.getBreakdown()
local attribute=sourced.willpower.attributeMagicResistancePercent
assert(attribute>0,'The actual Willpower owner must contribute at80')
local appliedAttribute=runtime.engineHandlers.onSave().applied.magic
near(appliedAttribute,math.modf(attribute))
near(sourced.runtime.defenses.magic.sourceContributions[1][2],appliedAttribute)
assert(sourced.runtime.defenses.magic.sourceContributions[1][1]=='AttributeWillpower')
near(sourced.runtime.defenses.magic.raw,appliedAttribute+10)
near(sourced.runtime.defenses.magic.sourceContributions[4][2],10)
near(sourced.runtime.defenses.fire.raw,0);near(sourced.runtime.defenses.fire.effective,0)
near(sourced.runtime.resourceMaximums.health.total,sourced.runtime.maxResources.health)
stable(a,runtime);runtime=reload(a,runtime)

a,runtime=animal()
a.values.ResistMagicka=100;a.values.ResistFire=100
tick(runtime)
near(a.values.ResistMagicka,90)
effective(a,runtime,elements[1],90,99,100) -- independent90% caps leave1% damage
near(runtime.engineHandlers.onSave().applied.capFire,-10)
near(runtime.engineHandlers.onSave().applied.magicFire,9)
near(runtime.interface.getPresentationOffsets().ResistFire,-1)
stable(a,runtime);runtime=reload(a,runtime)
a.values.WeaknessToFire=30;tick(runtime)
effective(a,runtime,elements[1],70,97,100)
a.values.WeaknessToMagicka=20;tick(runtime)
near(a.values.ResistMagicka-a.values.WeaknessToMagicka,80)
effective(a,runtime,elements[1],70,94,100)

-- Overcap belongs to its own resistance and only counters its own weakness.
a.values.ResistMagicka=a.values.ResistMagicka+50;a.values.WeaknessToMagicka=80
tick(runtime)
near(a.values.ResistMagicka-a.values.WeaknessToMagicka,70)
effective(a,runtime,elements[1],70,91,100)
effective(a,runtime,elements[2],0,70,0)
stable(a,runtime);runtime=reload(a,runtime)
a.values.ResistMagicka=a.values.ResistMagicka-150;tick(runtime)
near(a.values.ResistMagicka-a.values.WeaknessToMagicka,-80)
effective(a,runtime,elements[1],70,46,100)
effective(a,runtime,elements[2],0,-80,0)
a.values.WeaknessToMagicka=0;tick(runtime)
effective(a,runtime,elements[1],70,70,100)
a.values.WeaknessToFire=0;tick(runtime)
effective(a,runtime,elements[1],90,90,100)
for i=2,3 do effective(a,runtime,elements[i],0,0,0)end
stable(a,runtime);runtime=reload(a,runtime)

-- Elemental weakness and MR weakness multiply rather than share a reserve.
a,runtime=animal();a.values.ResistMagicka=10;a.values.WeaknessToFire=50
tick(runtime)
effective(a,runtime,elements[1],-50,-35,0)
a.values.WeaknessToMagicka=30;tick(runtime)
effective(a,runtime,elements[1],-50,-80,0)
stable(a,runtime);runtime=reload(a,runtime)

-- Non-elemental Less Magic Damage stays separate. Type reductions compose
-- after the ordinary MR and elemental layers, without a second owned-hit roll.
local pure=package.loaded['scripts.Requiem.pure_bonuses']
local originalReductions=pure.getDamageTakenReductions
pure.getDamageTakenReductions=function()return{sources={},effective={magic=50,fire=20}}end
a,runtime=animal(Player);a.values.ResistMagicka=10;a.values.ResistFire=50
tick(runtime)
near(a.values.ResistMagicka,55)
effective(a,runtime,elements[1],50,64,50) -- .9*.5*.8 =.36
local b=runtime.interface.getBreakdown()
near(b.runtime.defenses.magic.effective,10);near(b.runtime.defenses.magic.finalProtectionPercent,55)
near(b.runtime.defenses.fire.elementalProtectionPercent,60)
near(b.runtime.defenses.fire.finalProtectionPercent,64)
stable(a,runtime);runtime=reload(a,runtime)
a.values.ResistMagicka=a.values.ResistMagicka-10;tick(runtime)
near(a.values.ResistMagicka,50)
effective(a,runtime,elements[1],50,60,50)
pure.getDamageTakenReductions=originalReductions

-- Preserve Creature policies outside this correction.
a,runtime=fixture({kind='creature',id='scamp',creatureType='daedra'})
a.values.ResistMagicka=10;a.values.ResistPoison=45
local absorption=120
pure.effectMagnitude=function(_,key)assert(key=='spellAbsorption');return absorption end
tick(runtime)
near(a.values.Reflect,0);near(a.values.ResistNormalWeapons,0)
near(a.values.SpellAbsorption,80);near(a.values.ResistPoison,45)
for _,id in ipairs({'health','magicka','fatigue'})do
    near(a.resources[id].base,100);near(a.resources[id].modifier,0);near(a.resources[id].current,100)
end
stable(a,runtime);runtime=reload(a,runtime)
absorption=30;tick(runtime);near(a.values.SpellAbsorption,30)
report('PASS: independent MR/elemental90 caps for Player/NPC/Creature; MR10+Fire50 leaves45 damage,90+90 leaves1; separate weaknesses/overcap, special layers, native/owned single composition, source removal/no drift/current save-load; existing Creature policies')
]=]))
run()
