-- Actual maintained-buff actor/module with mocked native engine contracts.
-- These tests establish ownership/arithmetic, not rendered OpenMW gameplay.
local report = print
local id = 'requiem_illusion_night_eye'
local muffleId = 'requiem_illusion_muffle'
local cfg = {enabled=true, sourceGraceSeconds=.5, markerDurationSeconds=86400,
    markerRenewalSeconds=3600, spells={}}
cfg.spells[id] = {effectId='nighteye', normalMagnitude=50, empoweredMagnitude=100,
    baseUpkeepPerSecond=1, empoweredUpkeepMultiplier=1.5, xpPerSecond=.1}
cfg.spells[muffleId] = {effectId='requiem_muffle',normalMagnitude=50,empoweredMagnitude=100,
    baseUpkeepPerSecond=1,empoweredUpkeepMultiplier=1.5,xpPerSecond=.1}
local I = {}
local paused, dead, perk, costMultiplier = false, false, true, 1
local xp, xpCalls, modifyCalls, addCalls = 0, 0, 0, 0
local applied, magicka, active, pending
local serial, queueAdds, failAdd, failModify, failCleanup = 0, false, false, false, false
local actor = {controls={}, object={}}
local function near(a,b)
    assert(math.abs(a-b) < 1e-7, tostring(a) .. ' ~= ' .. tostring(b))
end
local function nativeAdd(_, data)
    addCalls = addCalls + 1
    assert(data.effects[1] == 0 and #data.effects == 1 and data.caster == actor)
    assert(data.stackable == false and data.ignoreReflect == true)
    assert(data.ignoreResistances == true and data.ignoreSpellAbsorption == true)
    serial = serial + 1
    local entry = {id=data.id, activeSpellId=serial}
    if queueAdds then pending[#pending+1] = entry else active[serial] = entry end
    if failAdd then error('marker add failed after enqueue') end
end
local function nativeRemove(_, activeId) active[activeId] = nil end
local function effectsModify(_, delta, effectId)
    assert(delta == math.floor(delta), 'native API requires integer effect delta')
    if failModify or (failCleanup and delta < 0) then error('native modify failed') end
    modifyCalls = modifyCalls + 1
    applied[effectId] = (applied[effectId] or 0) + delta
end
local effects = {modify=effectsModify}
local Actor = {activeSpells=function() return active end,
    activeEffects=function() return effects end, isDead=function() return dead end,
    stats={dynamic={magicka=function() return magicka end}}}
local core = {isWorldPaused=function() return paused end,
    magic={spells={records={[id]={id=id},[muffleId]={id=muffleId}}}}}
package.loaded['openmw.core'] = core
package.loaded['openmw.types'] = {Actor=Actor}
package.loaded['openmw.interfaces'] = I
package.loaded['openmw.self'] = actor
package.loaded['scripts.Requiem.balance_config'] = {illusion=cfg}
package.loaded['scripts.Requiem.spell_catalog'] = {get=function() return nil end}
package.loaded['scripts.Requiem.debug_log'] = {print=function() end}
package.loaded['scripts.Requiem.illusion_rules'] = {
    definition=function(spellId) return cfg.spells[spellId] end,
    preview=function(_, spellId, empowered)
        local def = cfg.spells[spellId]
        if not def then return nil end
        return {magnitude=empowered and def.empoweredMagnitude or def.normalMagnitude,
            upkeep=def.baseUpkeepPerSecond * costMultiplier
                * (empowered and def.empoweredUpkeepMultiplier or 1),
            empoweredAvailable=perk}
    end,
}
local function leveling()
    return {addSkillUseXp=function(skill, amount, source)
        assert(skill == 'illusion' and source == 'maintained-illusion')
        xp = xp + amount
        xpCalls = xpCalls + 1
    end}
end
local function fresh()
    paused, dead, perk, costMultiplier = false, false, true, 1
    xp, xpCalls, modifyCalls, addCalls = 0, 0, 0, 0
    applied, magicka, pending = {nighteye=37,requiem_muffle=65}, {current=100}, {}
    active = setmetatable({[0]={id='foreign_night_eye', activeSpellId=0},
        [-1]={id='foreign_racial_muffle',activeSpellId=-1},
        [-2]={id='foreign_boots_muffle',activeSpellId=-2}},
        {__index={add=nativeAdd, remove=nativeRemove}})
    serial, queueAdds, failAdd, failModify, failCleanup = 0, false, false, false, false
    I.RequiemLeveling = leveling()
    return dofile('scripts/Requiem/maintained_self_buff_actor.lua')
end
local function flush()
    for _, entry in ipairs(pending) do active[entry.activeSpellId] = entry end
    pending = {}
end
local function sourceCount(spellId)
    local n = 0
    for _, entry in pairs(active) do if entry.id == spellId then n=n+1 end end
    return n
end
local function start(provider, empowered)
    assert(provider.interface.canRelease(id))
    local ok, outcome = provider.interface.applied(id, empowered == true)
    assert(ok and outcome == 'enabled')
    assert(provider.interface.isActive(id))
end
local function stopped(provider)
    assert(not provider.interface.isActive(id))
    near(applied.nighteye, 37)
    assert(sourceCount(id) == 0 and sourceCount('foreign_night_eye') == 1)
end

for _, fps in ipairs({30,60,144}) do
    local provider = fresh()
    start(provider)
    assert(xpCalls == 0 and magicka.current == 100)
    for _=1,fps*10 do provider.engineHandlers.onUpdate(1/fps) end
    near(magicka.current, 90)
    near(xp, 1)
    assert(sourceCount(id) == 1 and applied.nighteye == 87)
    provider.interface.stop(id, 'test')
    stopped(provider)
end
report('PASS: hands-free effect-time XP/upkeep independent of 30/60/144 FPS; no cast XP; other native sources preserved')

local provider = fresh()
start(provider, true)
near(applied.nighteye, 137)
costMultiplier = .45
provider.engineHandlers.onUpdate(2)
near(magicka.current, 100 - 2*1.5*.45)
near(xp, .2)
local beforeMagicka, beforeXp = magicka.current, xp
paused = true
provider.engineHandlers.onUpdate(100)
near(magicka.current, beforeMagicka)
near(xp, beforeXp)
paused = false
magicka.current = .3375 -- half a second of empowered upkeep with mastery
provider.engineHandlers.onUpdate(1)
near(xp, .25)
near(magicka.current, 0)
stopped(provider)
report('PASS: live common cost multiplier, empowerment, pause and proportional XP for final partial paid frame')

provider = fresh()
perk = false
assert(not provider.interface.applied(id, true))
near(applied.nighteye, 37)
start(provider)
magicka.current = 0
assert(provider.interface.canRelease(id))
local ok, outcome = provider.interface.applied(id, false)
assert(ok and outcome == 'disabled' and xp == 0)
stopped(provider)
assert(not provider.interface.canRelease(id))
assert(not provider.interface.applied(id, false, {kind='scroll'}))
report('PASS: empowerment gate; zero-Magicka toggle off costs no XP; unsupported scroll rejected')

provider = fresh()
start(provider)
provider.engineHandlers.onUpdate(.5)
local saved = provider.engineHandlers.onSave()
local savedApplied, savedXp, savedCalls = applied.nighteye, xp, modifyCalls
provider.engineHandlers.onLoad(saved)
near(applied.nighteye, savedApplied)
near(xp, savedXp)
assert(modifyCalls == savedCalls and provider.interface.isActive(id))
provider.engineHandlers.onUpdate(.5)
near(xp, .1)
assert(sourceCount(id) == 1)
provider.interface.stop(id, 'test')
stopped(provider)
report('PASS: current save/load restores ownership without doubling native delta or replaying XP')

provider = fresh()
start(provider)
provider.engineHandlers.onUpdate(.1)
for key, entry in pairs(active) do if entry.id == id then active[key] = nil end end
provider.engineHandlers.onUpdate(10)
near(xp, .01)
stopped(provider)
provider = fresh()
start(provider)
dead = true
provider.engineHandlers.onUpdate(10)
assert(xp == 0 and magicka.current == 100)
stopped(provider)
provider = fresh()
start(provider)
provider.engineHandlers.onInactive()
stopped(provider)
report('PASS: confirmed marker Dispel, death and inactive cleanup produce no phantom effect-time XP')

provider = fresh()
queueAdds, failAdd = true, true
assert(not provider.interface.applied(id, false))
assert(not provider.interface.isActive(id))
near(applied.nighteye, 37)
flush()
assert(sourceCount(id) == 1)
failAdd = false
provider.engineHandlers.onUpdate(.1)
stopped(provider)
assert(xp == 0 and magicka.current == 100)
provider = fresh()
failModify = true
assert(not provider.interface.applied(id, false))
failModify = false
provider.engineHandlers.onUpdate(.1)
stopped(provider)
provider = fresh()
queueAdds = true
start(provider)
provider.engineHandlers.onUpdate(.2)
assert(xp == 0 and magicka.current == 100)
flush()
provider.engineHandlers.onUpdate(.2)
near(xp, .02)
near(magicka.current, 99.8)
provider.interface.stop(id, 'test')
stopped(provider)
report('PASS: atomic native/queued-marker application failures, orphan cleanup, no charge before marker confirmation')

provider = fresh()
start(provider)
failCleanup = true
assert(not provider.interface.stop(id, 'test'))
assert(not provider.interface.isActive(id))
provider.engineHandlers.onUpdate(.5)
assert(xp == 0 and magicka.current == 100)
failCleanup = false
provider.engineHandlers.onUpdate(.5)
stopped(provider)
report('PASS: failed cleanup retains delta ownership for retry without continued cost/XP')

provider = fresh()
start(provider)
provider.engineHandlers.onUpdate(1)
I.RequiemLeveling = nil
provider.engineHandlers.onUpdate(3)
I.RequiemLeveling = leveling()
provider.engineHandlers.onUpdate(1)
near(xp, .2)
provider.interface.stop(id, 'test')
stopped(provider)
report('PASS: missing leveling API causes no deferred XP backlog')

provider = fresh()
cfg.markerRenewalSeconds = 1
start(provider)
provider.engineHandlers.onUpdate(1)
assert(provider.interface.isActive(id) and sourceCount(id) == 1)
near(applied.nighteye, 87)
near(xp, .1)
provider.engineHandlers.onUpdate(.5)
near(xp, .15)
near(applied.nighteye, 87)
provider.interface.stop(id, 'test')
stopped(provider)
provider = fresh()
start(provider)
queueAdds, failAdd = true, true
provider.engineHandlers.onUpdate(1)
near(applied.nighteye, 37)
flush()
failAdd = false
provider.engineHandlers.onUpdate(.1)
stopped(provider)
near(xp, .1)
cfg.markerRenewalSeconds = 3600
report('PASS: marker renewal preserves one owned intensity; renewal failure cleans native delta and queued orphan')

provider = fresh()
cfg.spells[id].normalMagnitude = 50.25
start(provider)
near(applied.nighteye, 87)
provider.interface.stop(id, 'test')
stopped(provider)
cfg.spells[id].normalMagnitude = 50
local second = 'requiem_illusion_future_masking'
cfg.spells[second] = {effectId='nighteye', normalMagnitude=20, empoweredMagnitude=40,
    baseUpkeepPerSecond=.5, empoweredUpkeepMultiplier=2, xpPerSecond=.2}
core.magic.spells.records[second] = {id=second}
start(provider)
assert(provider.interface.applied(second, false))
provider.engineHandlers.onUpdate(1)
near(applied.nighteye, 107)
near(magicka.current, 98.5)
near(xp, .3)
provider.interface.stop(id, 'test')
assert(provider.interface.isActive(second))
near(applied.nighteye, 57)
provider.interface.stop(nil, 'test')
near(applied.nighteye, 37)
assert(sourceCount(second) == 0 and sourceCount('foreign_night_eye') == 1)
cfg.spells[second] = nil
report('PASS: applied integer rounding and independently owned concurrent future buffs')

local function stoppedBoth(p)
    stopped(p)
    assert(not p.interface.isActive(muffleId) and sourceCount(muffleId)==0)
    near(applied.requiem_muffle,65)
    assert(sourceCount('foreign_racial_muffle')==1 and sourceCount('foreign_boots_muffle')==1)
end
for _,fps in ipairs({30,60,144})do
    provider=fresh()
    start(provider)
    assert(provider.interface.applied(muffleId,false))
    for _=1,fps*10 do provider.engineHandlers.onUpdate(1/fps)end
    near(magicka.current,80);near(xp,2)
    near(applied.nighteye,87);near(applied.requiem_muffle,115)
    provider.interface.stop(nil,'test')
    stoppedBoth(provider)
end
report('PASS: two actual masking definitions preserve independent effect/marker ownership and FPS-independent combined upkeep/XP')

provider=fresh()
start(provider)
assert(provider.interface.applied(muffleId,true))
provider.engineHandlers.onUpdate(1)
saved=provider.engineHandlers.onSave()
local savedCalls=modifyCalls
beforeMagicka,beforeXp=magicka.current,xp
provider.engineHandlers.onLoad(saved)
assert(modifyCalls==savedCalls)
near(applied.nighteye,87);near(applied.requiem_muffle,165)
paused=true
provider.engineHandlers.onUpdate(50)
paused=false
near(magicka.current,beforeMagicka);near(xp,beforeXp)
for key,entry in pairs(active)do if entry.id==muffleId then active[key]=nil end end
provider.engineHandlers.onUpdate(1)
near(applied.requiem_muffle,65);near(applied.nighteye,87)
near(magicka.current,beforeMagicka-1);near(xp,beforeXp+.1)
assert(provider.interface.isActive(id) and not provider.interface.isActive(muffleId))
assert(provider.interface.applied(id,false))
stoppedBoth(provider)
report('PASS: current-save of simultaneous masks, pause, single-source Dispel and toggle never erase the other mask or foreign bonuses')

provider=fresh()
start(provider)
assert(provider.interface.applied(muffleId,false))
magicka.current=1.25
provider.engineHandlers.onUpdate(1)
near(magicka.current,0);near(xp,.125)
stoppedBoth(provider)
provider.engineHandlers.onUpdate(1)
near(xp,.125)
report('PASS: simultaneous final shared-Magicka frame clears all effects and awards deterministic paid fractions only')

provider=fresh()
start(provider)
queueAdds,failAdd=true,true
assert(not provider.interface.applied(muffleId,true))
near(applied.requiem_muffle,65)
flush();failAdd=false
provider.engineHandlers.onUpdate(1)
assert(provider.interface.isActive(id))
near(applied.nighteye,87);near(applied.requiem_muffle,65)
near(magicka.current,99);near(xp,.1)
assert(sourceCount(muffleId)==0)
provider.interface.stop(nil,'test')
stoppedBoth(provider)
report('PASS: queued Muffle marker failure cleans only failed source; active Night Eye continues normally')

provider=fresh()
start(provider)
assert(provider.interface.applied(muffleId,false))
saved=provider.engineHandlers.onSave()
cfg.enabled=false
provider.engineHandlers.onLoad(saved)
provider.engineHandlers.onUpdate(10)
cfg.enabled=true
near(xp,0);near(magicka.current,100)
stoppedBoth(provider)
report('PASS: disabled current-load cleanup restores and subtracts both saved deltas without effect-time XP')
