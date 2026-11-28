-- Actual shared reader, live effect boundaries and bounded native query work.
-- Does not measure native LuaJIT allocation or gameplay performance.
local balance = require('scripts.Requiem.balance_config')
local buffs = require('scripts.Requiem.timed_self_buff')
local defs = balance.pureBonuses.effects
local counts, queries = {}, {}
local function reset()
    counts.effects, counts.spells = 0, 0
    queries = {}
end
local Actor = {
    objectIsInstance = function(actor) return actor.actor == true end,
    activeEffects = function(actor)
        counts.effects = counts.effects + 1
        if actor.noEffects then return nil end
        return {getEffect = function(_, id)
            queries[#queries + 1] = id
            if actor.missing == id then error('missing native magic-effect record') end
            if actor.absent == id then return nil end
            return {magnitude = actor.effects[id] or 0}
        end}
    end,
    activeSpells = function(actor)
        counts.spells = counts.spells + 1
        return actor.spells
    end,
}
package.loaded['openmw.types'] = {Actor = Actor}
local pure = require('scripts.Requiem.pure_bonuses')
local function near(a, b) assert(math.abs(a - b) < 1e-8, tostring(a)..' != '..tostring(b)) end
local function size(t) local n = 0; for _ in pairs(t) do n = n + 1 end; return n end
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local a = {actor = true, effects = {}, spells = {}}
local other = {actor = true, effects = {}, spells = {}}
reset()
local full = pure.get(a)
assert(size(full) == 31 and counts.effects == 1)
assert(full.movementSlowMultiplier == 1 and full.attackSlowMultiplier == 1)
for field, value in pairs(full) do
    reset()
    local part = pure.get(a, field)
    assert(size(part) == 1 and part[field] == value and counts.effects == 1)
end

-- A no-slow movement check must not build the other 30 native effect results
-- or enumerate active spells. This fails against the old full-only reader.
reset()
near(pure.get(a, 'movementSlowMultiplier').movementSlowMultiplier, 1)
assert(counts.effects == 1 and counts.spells == 0 and #queries == 1)
assert(queries[1] == defs.movementSlow.id)
reset()
local tempo = pure.get(a, 'attackSpeedPercent', 'attackSlowMultiplier')
assert(size(tempo) == 2 and counts.effects == 1 and counts.spells == 0)
assert(#queries == 3 + #buffs.effectAliases('attackSpeed'))
reset()
a.effects[defs.bowDrawSpeed.id]=25
near(pure.get(a,'bowDrawSpeedPercent').bowDrawSpeedPercent,25)
assert(counts.effects==1 and counts.spells==0 and #queries==1)
a.effects[defs.bowDrawSpeed.id]=0

-- Regeneration drawbacks are independent nonnegative values. Full/selective
-- reads stay live and do not fold them into positive regeneration bonuses.
local healthPenalty,fatiguePenalty=defs.healthRegenerationPenalty.id,defs.fatigueRegenerationPenalty.id
a.effects[defs.fatigueRegeneration.id]=25
a.effects[defs.magickaRegeneration.id]=30
other.effects[healthPenalty],other.effects[fatiguePenalty]=7,11
for _,row in ipairs({{50,20},{0,75},{-5,-10},{100,150},{0,0}})do
    a.effects[healthPenalty],a.effects[fatiguePenalty]=row[1],row[2]
    local complete=pure.get(a)
    near(complete.healthRegenerationPenaltyPercent,math.max(0,row[1]))
    near(complete.fatigueRegenerationPenaltyPercent,math.max(0,row[2]))
    near(complete.fatigueRegenerationPercent,25);near(complete.magickaRegenerationPercent,30)
    reset()
    local selected=pure.get(a,'healthRegenerationPenaltyPercent','fatigueRegenerationPenaltyPercent')
    assert(size(selected)==2 and counts.effects==1 and counts.spells==0 and #queries==2)
    assert(queries[1]==healthPenalty and queries[2]==fatiguePenalty)
    near(selected.healthRegenerationPenaltyPercent,complete.healthRegenerationPenaltyPercent)
    near(selected.fatigueRegenerationPenaltyPercent,complete.fatigueRegenerationPenaltyPercent)
    selected.healthRegenerationPenaltyPercent,selected.fatigueRegenerationPenaltyPercent=999,999
    near(pure.get(a,'healthRegenerationPenaltyPercent').healthRegenerationPenaltyPercent,math.max(0,row[1]))
    near(pure.get(a,'fatigueRegenerationPenaltyPercent').fatigueRegenerationPenaltyPercent,math.max(0,row[2]))
    near(pure.get(other).healthRegenerationPenaltyPercent,7);near(pure.get(other).fatigueRegenerationPenaltyPercent,11)
end
a.effects[healthPenalty],a.effects[fatiguePenalty]=50,50
a.effects[healthPenalty]=nil
near(pure.get(a).healthRegenerationPenaltyPercent,0);near(pure.get(a).fatigueRegenerationPenaltyPercent,50)
a.effects[fatiguePenalty]=nil
near(pure.get(a,'fatigueRegenerationPenaltyPercent').fatigueRegenerationPenaltyPercent,0)
near(pure.get(a).fatigueRegenerationPercent,25);near(pure.get(a).magickaRegenerationPercent,30)
a.effects[defs.fatigueRegeneration.id],a.effects[defs.magickaRegeneration.id]=nil,nil
other.effects[healthPenalty],other.effects[fatiguePenalty]=nil,nil
io.write('PASS: two independent regeneration penalty fields in31-field breakdown, live full/selective reads, negative clamp/removal, actor/output isolation and exactly two selected native queries; positive regeneration remains separate\n')

-- Independent worn visual/cast-time modifiers are live in full/selective
-- reads and never contaminate resource regeneration or each other's actor.
local visual,preparation=defs.visualDetectionReduction.id,defs.spellPreparationPenalty.id
other.effects[visual],other.effects[preparation]=9,13
for _,row in ipairs({{25,25},{0,50},{-10,-20},{35,0}})do
    a.effects[visual],a.effects[preparation]=row[1],row[2]
    local complete=pure.get(a)
    near(complete.visualDetectionReductionPercent,math.max(0,row[1]))
    near(complete.spellPreparationPenaltyPercent,math.max(0,row[2]))
    reset();local selected=pure.get(a,'visualDetectionReductionPercent','spellPreparationPenaltyPercent')
    assert(size(selected)==2 and counts.effects==1 and counts.spells==0 and #queries==2)
    near(selected.visualDetectionReductionPercent,complete.visualDetectionReductionPercent)
    near(selected.spellPreparationPenaltyPercent,complete.spellPreparationPenaltyPercent)
    near(pure.get(other).visualDetectionReductionPercent,9);near(pure.get(other).spellPreparationPenaltyPercent,13)
    near(complete.fatigueRegenerationPercent,0);near(complete.magickaRegenerationPercent,0)
end
a.effects[visual],a.effects[preparation]=nil,nil
near(pure.get(a).visualDetectionReductionPercent,0);near(pure.get(a).spellPreparationPenaltyPercent,0)
other.effects[visual],other.effects[preparation]=nil,nil
io.write('PASS: visual/preparation modifiers in31-field live full/selective reader, negative/removal/actor isolation and exactlytwo selected nativequeries\n')

-- Real alias catalog, additive sources and no retained results/actor handles.
local carryAlias = assert(buffs.effectAliases('carryWeight')[1])
a.effects[defs.carryWeight.id], a.effects[carryAlias] = 10, 30
a.effects[defs.maxHealth.id] = 100
local first = pure.get(a)
near(first.carryWeight, 40); near(first.maxHealth, 100)
first.carryWeight, first.maxHealth = 999, 999
a.effects[carryAlias], a.effects[defs.maxHealth.id] = 50, 0
near(pure.get(a, 'carryWeight').carryWeight, 60)
near(pure.get(a, 'maxHealth').maxHealth, 0)
near(pure.get(other, 'carryWeight').carryWeight, 0)
near(pure.effectMagnitude(a, 'carryWeight'), 60)
a.effects[defs.carryWeight.id] = -10
near(pure.get(a, 'carryWeight').carryWeight, 50)
a.effects[carryAlias] = nil
near(pure.get(a, 'carryWeight').carryWeight, 0)

-- Worn drawbacks are signed direct movement bonuses, not resisted hostile
-- Slow sources. Full/selective readers must preserve the same negative value.
local positiveId,penaltyId=defs.movementSpeed.id,defs.movementSpeedPenalty.id
a.effects[penaltyId]=10
local function movementValue(actor,expected)
    near(pure.get(actor,'movementSpeedPercent').movementSpeedPercent,expected)
    near(pure.get(actor).movementSpeedPercent,expected)
end
movementValue(a,-10)
near(pure.effectMagnitude(a,'movementSpeedPenalty'),10)
near(pure.effectMagnitude(a,'movementSpeed'),0)
for _,value in ipairs({5,10,25})do
    a.effects[positiveId]=value
    movementValue(a,value-10)
end
-- Defensive effects and unrelated source lists cannot reduce this drawback.
a.effects[positiveId]=0
a.effects.resistmagicka,a.effects.weaknesstomagicka=100,200
a.effects[defs.spellAbsorption.id],a.effects.reflect,a.effects.requiem_ward=80,100,100
a.spells={{effects={{id=penaltyId,magnitudeThisFrame=10},{id=defs.movementSlow.id,magnitudeThisFrame=90}}}}
reset()
near(pure.get(a,'movementSpeedPercent').movementSpeedPercent,-10)
assert(counts.effects==1 and counts.spells==0)
assert(#queries==3+#buffs.effectAliases('movementSpeed')+#buffs.effectAliases('movementSpeedPenalty'))
for _,id in ipairs(queries)do assert(id~=defs.spellAbsorption.id and id~='resistmagicka' and id~='reflect' and id~='requiem_ward')end
movementValue(a,-10)
other.effects[positiveId],other.effects[penaltyId]=7,4
movementValue(other,3);movementValue(a,-10)
a.effects[positiveId]=25;a.effects[penaltyId]=nil
movementValue(a,25);movementValue(other,3)
a.effects[positiveId]=nil
movementValue(a,0)
-- Reapply/remove does not retain any prior signed result or merge the actors.
a.effects[penaltyId]=10;movementValue(a,-10)
a.effects[penaltyId]=nil;movementValue(a,0)

-- Actual movement target and Character Sheet code retain the signed value for
-- both humanoid routes. Only engine boundaries/unrelated modifiers are mocked.
local movementSource=read('scripts/Requiem/movement.lua')
local targetBody=assert(movementSource:match('(local function calculateMovementTarget.-)\nlocal function npcExternalSpeedComponents'))
local runtimeHead=assert(movementSource:match('(local function getRuntimeBreakdown%b().-)\n        equippedArmorRawWeight'))
local sheetSource=read('scripts/Requiem/attribute_effects.lua')
local sheetBody=assert(sheetSource:match('\n(    local movement = I%.RequiemMovement and.-)\n    b%.willpower%.attributeMagickaRegenPercent'))
local player,npc,creature={},{},{}
local interfaces={}
local derived=require('scripts.Requiem.derived_attributes')
local env=setmetatable({self=a,types={Creature=creature},Player=player,I=interfaces,pure=pure,
    core={getGMST=function(id)return assert(({fMinWalkSpeed=100,fMaxWalkSpeed=200})[id],id)end},
    Actor={isSwimming=function()return false end},derived=derived,
    speedCfg=balance.derivedAttributes.speed,cfg=balance.movement,EPSILON=.0001,
    number=function(v,f)return tonumber(v)or f or 0 end,
    clamp=function(v,low,high)return math.max(low,math.min(high,v))end,
    armorSpeedMultiplier=function()return 1 end,evasionMovementSpeedBonusPercent=function()return 0 end,
    intoxicationMovementMultipliers=function()return 1,1 end,
    getSourceSpeed=function()return 30 end,getEquippedArmorWeights=function()return 0,0,0 end,
    getAthletics=function()return 0 end,armorSpeedPenaltyPercent=function()return 0 end}, {__index=_G})
local function compiled(body)local fn=assert(loadstring(body));setfenv(fn,env);return fn()end
local calculate=compiled(targetBody..'\nreturn calculateMovementTarget')
local runtime=compiled(runtimeHead..'\n    }\nend\nreturn getRuntimeBreakdown')
local sheet=compiled('return function(b,bonuses)\n'..sheetBody..'\nreturn b.speed\nend')
for _,kind in ipairs({player,npc})do
    a.type=kind;a.effects[penaltyId]=nil;a.effects[positiveId]=nil
    local _,_,_,_,normalWalk=calculate(30,0,false,false)
    for _,row in ipairs({{0,10,-10},{5,10,-5},{10,10,0},{25,10,15},{25,0,25},{0,0,0}})do
        a.effects[positiveId],a.effects[penaltyId]=row[1],row[2]
        local _,_,_,_,walk=calculate(30,0,false,false)
        near(walk/normalWalk,1+row[3]/100)
        local state=runtime()
        near(state.pureSpeedBonusPercent,row[3]);near(state.speedBonusPercent,row[3])
        for _,hasOwner in ipairs({false,true})do
            interfaces.RequiemMovement=hasOwner and {getBreakdown=runtime}or nil
            local b={speed={movementPercent=0}}
            local shown=sheet(b,pure.get(a))
            near(shown.pureMovementPercent,row[3]);near(shown.movementPercent,row[3])
            assert(shown.implemented==hasOwner)
        end
    end
end
a.type=nil;a.effects[positiveId],a.effects[penaltyId]=nil,nil
a.effects.resistmagicka,a.effects.weaknesstomagicka=0,0
a.effects[defs.spellAbsorption.id],a.effects.reflect,a.effects.requiem_ward=nil,nil,nil
a.spells={};other.effects[positiveId],other.effects[penaltyId]=nil,nil
io.write('PASS: fixed worn movement penalty10, signed full/selective reads, positive stacking/cancellation/removal and actor isolation; no MR/Ward/Absorption/source scan; actual player/NPC target and Character Sheet retain negative values\n')

-- Duplicate sources never add slow; unscanned modifiers remain a source.
local id = defs.movementSlow.id
local function source(value)
    return {effects = {{id = id, magnitudeThisFrame = value}}}
end
a.effects[id], a.spells = 40, {source(20), source(20)}
near(pure.get(a, 'movementSlowMultiplier').movementSlowMultiplier, .8)
a.effects[id], a.spells = 100, {source(20), source(30)}
near(pure.get(a, 'movementSlowMultiplier').movementSlowMultiplier, .5)
a.effects.resistmagicka = 50
near(pure.get(a, 'movementSlowMultiplier').movementSlowMultiplier, .75)
a.effects.weaknesstomagicka = 25
near(pure.get(a, 'movementSlowMultiplier').movementSlowMultiplier, .625)
a.effects.resistmagicka = 200
near(pure.get(a, 'movementSlowMultiplier').movementSlowMultiplier, 1)
a.effects.resistmagicka, a.effects.weaknesstomagicka = 0, 200
near(pure.get(a, 'movementSlowMultiplier').movementSlowMultiplier, 0)
a.effects[id], a.spells = 0, {}
reset()
near(pure.get(a, 'movementSlowMultiplier').movementSlowMultiplier, 1)
assert(counts.spells == 0 and #queries == 1)

-- Full/selected reads see the same current strongest sources, including fallback
-- native magnitudes. Existing multiplicative damage reductions retain layers.
a.effects.resistmagicka, a.effects.weaknesstomagicka = 0, 0
a.effects[defs.attackSlow.id] = 15
near(pure.get(a, 'attackSlowMultiplier').attackSlowMultiplier, .85)
near(pure.get(a).attackSlowMultiplier, .85)
local physical = defs.lessPhysicalDamage.id
a.effects[physical] = 30
a.spells = {{effects = {{id = physical, magnitudeThisFrame = 15}}},
    {effects = {{id = physical, magnitudeThisFrame = 15}}}}
near(pure.multiplicativeReduction(a, 'lessPhysicalDamage').reductionPercent, 27.75)

-- Missing/foreign records remain harmless; nil effects/invalid actor are neutral.
a.missing = defs.attackSpeed.id
near(pure.get(a, 'attackSpeedPercent').attackSpeedPercent, 0)
a.missing, a.absent = nil, defs.attackSlow.id
near(pure.get(a, 'attackSlowMultiplier').attackSlowMultiplier, 1)
a.noEffects = true
near(pure.get(a, 'attackSlowMultiplier').attackSlowMultiplier, 1)
reset()
near(pure.get(nil, 'movementSlowMultiplier').movementSlowMultiplier, 1)
near(pure.get({}, 'maxHealth').maxHealth, 0)
assert(counts.effects == 0 and counts.spells == 0 and #queries == 0)
assert(not pcall(pure.get, a, 'movementSpeedPercnet'), 'typo must not silently read an unrelated bonus')
io.write('PASS: bounded selective native reads, full breakdown, live aliases/actor isolation, strongest slow/MR/expiry, multiplicative layers and missing records\n')
