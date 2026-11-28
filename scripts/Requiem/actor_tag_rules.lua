-- Morrowind Requiem v0.96z81gv
-- Canonical actor tag classification rules for Morrowind / Tribunal / Bloodmoon.
-- Tags are additive/non-exclusive facts. They never grant perks/effects by themselves.

local M = {}

local function lower(v) return string.lower(tostring(v or '')) end
local function add(set, tag) if tag and tag ~= '' then set[lower(tag)] = true end end
local function containsAny(value, needles)
    value = lower(value)
    for _, needle in ipairs(needles or {}) do
        if string.find(value, lower(needle), 1, true) then return true end
    end
    return false
end

local raceAliases = {
    ['high elf']='altmer', ['wood elf']='bosmer', ['dark elf']='dunmer',
    ['orc']='orc', ['orcish']='orc',
    ['argonian']='argonian', ['khajiit']='khajiit',
    ['breton']='breton', ['imperial']='imperial', ['nord']='nord', ['redguard']='redguard',
}

local merRaces = { altmer=true, bosmer=true, dunmer=true, orc=true }
local humanRaces = { breton=true, imperial=true, nord=true, redguard=true }
local beastRaces = { argonian=true, khajiit=true }

local function normalizedRace(race)
    race = lower(race)
    return raceAliases[race] or race
end

local function classifyNpc(d, set)
    add(set, 'actor'); add(set, 'npc'); add(set, 'humanoid')
    local race = normalizedRace(d.race)
    if race ~= '' then
        add(set, race)
        if merRaces[race] then add(set, 'mer') end
        if humanRaces[race] then add(set, 'human') end
        if beastRaces[race] then
            add(set, 'beastfolk')
            add(set, 'beastRace') -- compatibility alias for the design terminology
        end
    end

    local idNameClass = lower(d.id) .. ' ' .. lower(d.name) .. ' ' .. lower(d.class)

    -- In the official games vampires use NPC records rather than Creature.TYPE.
    if containsAny(idNameClass, { 'vampire', 'vamp_' }) then
        add(set, 'vampire'); add(set, 'undead')
    end

    -- Ash vampires / named Dagoths are humanoid Sixth House entities. Keep
    -- ashCreature orthogonal to vampire: "Ash Vampire" is not normal vampirism.
    if containsAny(idNameClass, { 'ash vampire', 'ash_vampire', 'dagoth ' }) then
        add(set, 'ashCreature')
        -- Morrowind's "Ash Vampire" is a Sixth House creature-name, not the
        -- ordinary vampirism state represented by the vampire tag.
        set.vampire = nil
        set.undead = nil
    end
end

local function classifyCreature(d, set)
    add(set, 'actor'); add(set, 'creature')
    local creatureType = lower(d.creatureType or d.type)
    local idNameModel = lower(d.id) .. ' ' .. lower(d.name) .. ' ' .. lower(d.model)

    -- OpenMW official creature categories are authoritative when available.
    if creatureType == 'undead' then add(set, 'undead') end
    if creatureType == 'daedra' then add(set, 'daedra') end
    if creatureType == 'humanoid' then add(set, 'humanoid') end

    -- The audited living Spirit Bear is an ordinary Bloodmoon creature, not a
    -- ghost despite its English name. Native Undead above and explicit tags
    -- below retain precedence; this exception only skips the name heuristic.
    if lower(d.id) ~= 'bm_bear_spr_unique'
        and containsAny(idNameModel, { 'ancestor ghost', 'ghost', 'wraith', 'spirit' }) then
        add(set, 'ghost'); add(set, 'spirit'); add(set, 'undead')
    end
    if containsAny(idNameModel, {
        'skeleton', 'bonewalker', 'bone walker', 'bonelord', 'bone lord',
        'lich', 'draugr'
    }) then add(set, 'undead') end

    -- Lycanthropes remain humanoid creatures but are not tagged animal.
    if containsAny(idNameModel, { 'werewolf' }) then
        add(set, 'werewolf'); add(set, 'humanoid')
    end

    -- Sixth House / Corprus are deliberately independent axes.
    if containsAny(idNameModel, {
        'ash slave', 'ash zombie', 'ash ghoul', 'ash vampire',
        'ascended sleeper', 'ash creature'
    }) then add(set, 'ashCreature') end
    if containsAny(idNameModel, {
        'corprus stalker', 'lame corprus', 'corprus'
    }) then
        add(set, 'corprus'); add(set, 'ashCreature')
    end

    -- Constructs in the official games are mostly ordinary Creature records,
    -- so Creature.TYPE is insufficient. dwemerConstruct is more specific.
    if containsAny(idNameModel, {
        'centurion spider', 'spider centurion', 'sphere centurion', 'dwemer sphere',
        'steam centurion', 'centurion sphere', 'centurion steam'
    }) then
        add(set, 'construct'); add(set, 'dwemerConstruct')
    elseif containsAny(idNameModel, {
        'fabricant', 'imperfect', 'war machine'
    }) then
        add(set, 'construct')
    end

    -- Daedra families. TYPE.Daedra is authoritative; these subtypes make
    -- anatomy / banishment / perk rules addressable without name matching later.
    if containsAny(idNameModel, { 'dremora' }) then
        add(set, 'dremora'); add(set, 'daedra'); add(set, 'humanoid')
    end
    if containsAny(idNameModel, { 'atronach' }) then
        add(set, 'atronach'); add(set, 'daedra')
    end
    if containsAny(idNameModel, { 'golden saint', 'aureal' }) then
        add(set, 'aureal'); add(set, 'daedra'); add(set, 'humanoid')
    end
    if containsAny(idNameModel, { 'dark seducer', 'mazken' }) then
        add(set, 'mazken'); add(set, 'daedra'); add(set, 'humanoid')
    end
    if containsAny(idNameModel, {
        'hunger', 'scamp', 'clannfear', 'winged twilight', 'ogrim', 'daedroth'
    }) then add(set, 'daedra') end

    if containsAny(idNameModel, { 'dragon' }) then add(set, 'dragon') end

    -- Humanoid monster families from Tribunal / Bloodmoon.
    if containsAny(idNameModel, { 'goblin', 'riekling' }) then add(set, 'humanoid') end

    -- Official living-animal families. This is explicit instead of treating all
    -- normal creatures as animals; constructs, plants and humanoid monsters stay out.
    if containsAny(idNameModel, {
        'alit', 'guar', 'kagouti', 'kwama', 'mudcrab', 'mud crab',
        'nix-hound', 'nix hound', 'rat', 'scrib', 'shalk',
        'cliff racer', 'netch', 'dreugh', 'slaughterfish', 'slaughter fish',
        'horker', 'bear', 'wolf', 'grahl', 'durzog'
    }) and not set.werewolf then
        add(set, 'animal')
    end

    -- Spriggans are living but intentionally not animals.
    if containsAny(idNameModel, { 'spriggan' }) then add(set, 'plant') end

    -- Classification diagnostic: every official-style creature should land in
    -- at least one gameplay family. TYPE.Humanoid itself is a valid family.
    if not (set.undead or set.daedra or set.construct or set.animal or set.humanoid
        or set.ashcreature or set.corprus or set.plant or set.dragon) then
        add(set, 'unclassified')
    end
end

local function applyExplicit(set, explicit)
    if type(explicit) ~= 'table' then return end
    for k, v in pairs(explicit) do
        if type(k) == 'number' then
            if tostring(v or '') ~= '' then add(set, v) end
        elseif v == true then
            add(set, k)
        elseif v == false then
            set[lower(k)] = nil
        end
    end
end

function M.classify(descriptor, explicit)
    descriptor = descriptor or {}
    local set = {}
    local kind = lower(descriptor.kind)
    if kind == 'npc' or kind == 'player' then classifyNpc(descriptor, set)
    elseif kind == 'creature' then classifyCreature(descriptor, set) end
    applyExplicit(set, explicit or descriptor.tags)
    return set
end

function M.toList(set)
    local out = {}
    for tag, active in pairs(set or {}) do if active == true then out[#out+1] = lower(tag) end end
    table.sort(out)
    return out
end

function M.has(set, tag) return (set or {})[lower(tag)] == true end
function M.hasAny(set, tags)
    for _, tag in ipairs(tags or {}) do if M.has(set, tag) then return true end end
    return false
end
function M.hasAll(set, tags)
    for _, tag in ipairs(tags or {}) do if not M.has(set, tag) then return false end end
    return true
end

-- Exclusive detection category, native metadata before explicit compatibility records.
-- Do not inherit broad name heuristics (e.g. ash vampires, Dwarven ghosts).
function M.detectionCategory(d)
    if d.creatureType=='undead' then return 'undead' end
    if d.creatureType=='daedra' then return 'daedra' end
    if d.kind=='npc' and (d.vampire or lower(d.class)=='vampire') then return 'undead' end
    local explicit=require('scripts.Requiem.actor_classification_overrides')[lower(d.id)]
    if explicit then return explicit end
    if d.kind=='creature' and require('scripts.Requiem.actor_construct_models')[lower(d.model):gsub('\\','/')] then return 'construct' end
    return 'living'
end
return M
