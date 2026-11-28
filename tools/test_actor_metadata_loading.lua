local contactCfg=require('scripts.Requiem.balance_config').combat.meleeContact.npc
local contactEnabled=contactCfg.enabled;contactCfg.enabled=false
-- Actual actor scripts with cold import traps; not a native heap/FPS test.
local report = print
local balance = require('scripts.Requiem.balance_config')
local derived = require('scripts.Requiem.derived_attributes')
local function near(a, b) assert(math.abs(a-b) < 1e-7, tostring(a)..' ~= '..tostring(b)) end
local function forbid(name)
    package.loaded[name] = nil
    package.preload[name] = function() error('unused actor metadata imported: '..name) end
end
local function provide(name, loader)
    package.loaded[name] = nil
    package.preload[name] = loader
end
package.loaded['scripts.Requiem.debug_log'] = {print=function() end, enabled=function() return false end}

local Player, NPC, Creature = {}, {}, {}
local actor = {type=NPC, recordId='test_actor', equipment={}, armor={}}
local magnitudes = {}
local effects = {
    getEffect=function(_, id) return {magnitude=magnitudes[id] or 0} end,
    modify=function(_, delta, id) magnitudes[id]=(magnitudes[id] or 0)+delta end,
}
local stats = {attributes={}, dynamic={}}
for _, id in ipairs({'strength','endurance','agility','speed','intelligence','willpower'}) do
    local stat = {base=50, modified=50, modifier=0}
    stats.attributes[id] = function() return stat end
end
for _, id in ipairs({'health','magicka','fatigue'}) do
    local stat = {base=100, current=100, modifier=0}
    stats.dynamic[id] = function() return stat end
end
local Actor = {
    stats=stats, EQUIPMENT_SLOT={CarriedRight=1},
    objectIsInstance=function() return true end,
    isInActorsProcessingRange=function() return true end,
    activeEffects=function() return effects end,
    getEquipment=function(a, slot) return slot and a.equipment[slot] or a.equipment end,
    inventory=function(a) return {getAll=function() return a.armor end} end,
}
local types = {Actor=Actor, Player=Player, NPC=NPC, Creature=Creature}
local I = {}
package.loaded['openmw.types'] = types
package.loaded['openmw.self'] = actor
package.loaded['openmw.interfaces'] = I
package.loaded['openmw.core'] = {
    magic={EFFECT_TYPE=setmetatable({}, {__index=function(_, id) return id end})},
    getGMST=function(id) if id=='fEncumbranceStrMult' then return 5 end end,
}
package.loaded['scripts.Requiem.pure_bonuses'] = {
    get=function() return setmetatable({movementSlowMultiplier=1, attackSlowMultiplier=1},
        {__index=function() return 0 end}) end,
    effectMagnitude=function() return 0 end,
    getDamageTakenReductions=function() return {sources={}, effective={}} end,
}
package.loaded['scripts.Requiem.native_knockout'] = {isActive=function() return false end}

-- Non-player derived updates and live character snapshots never need armor
-- inventory metadata. Current save/load remains an owned-state round trip.
forbid('scripts.Requiem.armor_weight')
for _, kind in ipairs({NPC, Creature}) do
    actor.type=kind
    local script=dofile('scripts/Requiem/attribute_effects.lua')
    script.engineHandlers.onUpdate(.1)
    if kind==NPC then
        near(script.interface.getBreakdown().strength.carryCapacity,
            derived.strengthCarryCapacity(50))
    end
    local saved=script.engineHandlers.onSave()
    script.engineHandlers.onLoad(saved)
    script.engineHandlers.onUpdate(.1)
    assert(package.loaded['scripts.Requiem.armor_weight']==nil)
end

-- The genuine player path still loads the same owner, includes its correction,
-- and shares the normal require cache between update and sheet query.
local imports, queries=0, 0
provide('scripts.Requiem.armor_weight', function()
    imports=imports+1
    return {getInventoryTotals=function(a)
        assert(a==actor); queries=queries+1; return {totalCorrection=17}
    end}
end)
actor.type=Player
local attributes=dofile('scripts/Requiem/attribute_effects.lua')
assert(imports==0)
attributes.engineHandlers.onUpdate(.1)
assert(imports==1 and queries==1)
local breakdown=attributes.interface.getBreakdown()
near(breakdown.strength.armorWeightReduction,17)
near(breakdown.strength.carryCorrection,
    breakdown.strength.carryCapacity-50*5+17)
assert(imports==1 and queries==2)

-- Unarmed physical/creature, melee, non-SHOOT and thrown animations never
-- classify a bow. Real bow/crossbow SHOOT still composes class/perk/slow once.
local animationHandler
I.AnimationController={addPlayBlendedAnimationHandler=function(fn) animationHandler=fn end}
local Weapon={TYPE={MarksmanBow=9, MarksmanCrossbow=10, MarksmanThrown=11},
    objectIsInstance=function(item) return item.weapon==true end,
    record=function(item) return item.record end}
types.Weapon=Weapon
local speedBonus, slow=20, .8
package.loaded['scripts.Requiem.pure_bonuses'].get=function()
    return {attackSpeedPercent=speedBonus, attackSlowMultiplier=slow}
end
forbid('scripts.Requiem.marksman_weapon_class')
actor.type=NPC; actor.equipment={}
dofile('scripts/Requiem/ranged_handling.lua')
local function playback(first, last, group)
    local options={speed=.75, startKey=first or 'start', stopKey=last or 'stop'}
    animationHandler(group or 'attack1', options)
    return options.speed
end
near(playback(),.75*slow)
actor.type=Creature; actor.recordId='nix-hound'
near(playback(),.75*slow*balance.creatures.byRecordId['nix-hound'].attackSpeedMultiplier)
actor.type=NPC
actor.equipment[1]={weapon=true, record={type=1}}
near(playback('chop start','chop hit'),.75*1.2*slow)
actor.equipment[1].record.type=Weapon.TYPE.MarksmanBow
near(playback('start','stop','idle'),.75)
actor.equipment[1].record.type=Weapon.TYPE.MarksmanThrown
local multipliers=balance.combat.rangedHandling.animationSpeedMultiplier
local function classMultiplier(kind, class)
    local values=multipliers[kind] or {}
    return values[class] or values.default or 1
end
near(playback('shoot start','shoot max attack'),.75*1.2*slow*classMultiplier('thrown','thrown'))
assert(package.loaded['scripts.Requiem.marksman_weapon_class']==nil)
local classifications=0
provide('scripts.Requiem.marksman_weapon_class', function()
    imports=imports+1
    return {classify=function(item)
        assert(item==actor.equipment[1]); classifications=classifications+1; return 'light'
    end}
end)
I.RequiemMarksmanActor={getStatus=function() return {quickShot=true, rapidReload=true} end}
actor.equipment[1].record.type=Weapon.TYPE.MarksmanBow
near(playback('shoot start','shoot max attack'),.75*1.2*slow*classMultiplier('bow','light')
    *balance.perks.marksman.quickShot.bowDrawSpeedMultiplier)
actor.equipment[1].record.type=Weapon.TYPE.MarksmanCrossbow
near(playback('shoot follow start','shoot follow stop'),.75*1.2*slow*classMultiplier('crossbow','light')
    *balance.perks.marksman.rapidReload.crossbowReloadSpeedMultiplier)
assert(imports==2 and classifications==2)

-- Empty armor and nil previews do not load either catalog consumer. An actual
-- equipped piece still uses logical mass, explicit perks and duplicate removal.
types.Armor={TYPE={Shield='shield'}, objectIsInstance=function(item) return item.armor==true end,
    record=function(item) return item end}
NPC.objectIsInstance=function(a) return a.type==NPC or a.type==Player end
NPC.stats={skills={lightarmor=function() return {modified=80} end}}
package.loaded['scripts.Requiem.skill_model']={canonical=function(id) return id end}
forbid('scripts.Requiem.armor_class')
forbid('scripts.Requiem.equipment_stats')
package.loaded['scripts.Requiem.armor_weight']=nil
package.preload['scripts.Requiem.armor_weight']=nil
local weight=require('scripts.Requiem.armor_weight')
actor.type=Player; actor.equipment={}; actor.armor={}
near(weight.getInventoryTotals(actor).totalCorrection,0)
near(weight.getEquippedTotals(actor).rawWeight,0)
assert(weight.getEquippedClassTotals(actor).lightarmor.count==0)
assert(weight.getArmorSkillId(nil)==nil)
near(weight.getRawWeight(nil),0)
near(weight.getItemBreakdown(actor,nil).effectiveWeight,0)
assert(weight.getPreviewBreakdown(actor,nil).skillId==nil)
assert(package.loaded['scripts.Requiem.armor_class']==nil)
assert(package.loaded['scripts.Requiem.equipment_stats']==nil)
local classLoads, statLoads=0, 0
provide('scripts.Requiem.armor_class', function()
    classLoads=classLoads+1; return {getSkillId=function() return 'lightarmor' end}
end)
provide('scripts.Requiem.equipment_stats', function()
    statLoads=statLoads+1; return {getLogicalWeight=function(item) return item.logicalWeight end}
end)
I.RequiemPerks={armorWeightMultiplier=function(id) assert(id=='lightarmor'); return .5 end}
local item={armor=true, weight=30, logicalWeight=20, count=2}
actor.armor={item}; actor.equipment={item,item}
local totals=weight.getInventoryTotals(actor)
near(totals.physicalWeight,60); near(totals.logicalWeight,40)
near(totals.recordCorrection,20); near(totals.equippedReduction,10)
near(totals.totalCorrection,30); near(totals.effectiveWeight,30)
local classes=weight.getEquippedClassTotals(actor)
assert(classes.lightarmor.count==1)
near(classes.lightarmor.rawWeight,20); near(classes.lightarmor.effectiveWeight,10)
local preview=weight.getPreviewBreakdown(actor,item)
near(preview.effectiveWeight,10); near(preview.skill,80)
assert(preview.preview==true and preview.equipped==false)
assert(classLoads==1 and statLoads==1)
report('PASS: cold actor import traps, non-player derived update/save/sheet, player carry correction; deferred ranged SHOOT/perks and armor logical weight/perks/previews/cache')

contactCfg.enabled=contactEnabled
