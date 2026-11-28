-- Read-only character pages for the owned perk window. Progression and derived
-- attributes remain authoritative in their existing owners.
local attributes = require('scripts.Requiem.character_attribute_presentation')
local birthsigns = require('scripts.Requiem.birthsign_catalog')
local M = {}
local unknown = '—'

local function read(object, key)
    if object == nil then return nil end
    local ok, value = pcall(function() return object[key] end)
    if ok then return value end
end
local function invoke(fn, ...)
    if type(fn) ~= 'function' then return nil end
    local ok, value = pcall(fn, ...)
    if ok then return value end
end
local function call(object, key, ...) return invoke(read(object, key), ...) end
local function finite(value)
    if type(value) ~= 'number' and type(value) ~= 'string' then return nil end
    local number = tonumber(value)
    if number and number == number and number > -math.huge and number < math.huge then return number end
end
local function numberText(value)
    local number = finite(value)
    return number and string.format('%.0f', number) or unknown
end
local function precise(value)
    local number=finite(value)
    if not number then return unknown end
    if math.abs(number)<.0005 then number=0 end
    return (string.format('%.3f',number):gsub('(%..-)0+$','%1'):gsub('%.$',''))
end
local function text(value)
    if type(value) ~= 'string' then return unknown end
    value = value:gsub('\r\n', '\n'):gsub('\r', '\n'):gsub('[%z\1-\9\11-\31\127]', '')
    return value:find('%S') and value or unknown
end
local function each(list, fn)
    if type(list) ~= 'table' then return end
    local index = 1
    while read(list, index) ~= nil do
        fn(read(list, index), index)
        index = index + 1
    end
end

function M.snapshot(opts)
    opts = opts or {}
    local state, interfaces, types, actor = opts.state, opts.interfaces, opts.types, opts.actor
    local function L(key, params)
        -- core.l10n returns a callable context, not necessarily a Lua function.
        -- Keep missing/error handling without rejecting its __call interface.
        local ok, value = pcall(function() return opts.l10n(key, params) end)
        return text(ok and value or nil)
    end
    local function line(key, value) return L(key) .. ': ' .. value end
    local function section(key, value) return { title = L(key), text = value } end
    if opts.page=='statistics' then
        return {statistics=call(read(interfaces,'RequiemCharacterStats'),'getSnapshot')
            or {{title=L('PerkCharacterStatistics'),text=unknown}}}
    end
    local player = read(types, 'Player')
    local signId = call(player, 'getBirthSign', actor)
    local sign = read(read(read(player, 'birthSigns'), 'records'), signId)
    if opts.page=='birthsign' then
        local presentation=birthsigns.presentation({id=signId,name=read(sign,'name'),
            description=read(sign,'description'),texture=read(sign,'texture')},L)
        presentation.name=text(presentation.name)
        if not presentation.description:find('%S') then presentation.description=L('StatsUnavailable') end
        return {birthsign=presentation}
    end
    local actorStats = read(read(types, 'Actor'), 'stats')
    local npc = call(read(types, 'NPC'), 'record', actor)
    local races = read(read(read(types, 'NPC'), 'races'), 'records')
    local race = read(races, read(npc, 'race'))
    local skillNames = {}
    each(call(read(interfaces, 'RequiemLeveling'), 'getAvailableSkills'), function(definition)
        local id = read(definition, 'id')
        if type(id) == 'string' then skillNames[id] = text(read(definition, 'name')) end
    end)
    local function skills(key)
        local rows = {}
        each(read(state, key), function(id)
            local name = type(id) == 'string' and skillNames[id] or nil
            rows[#rows + 1] = name or unknown
        end)
        return #rows > 0 and table.concat(rows, '\n') or unknown
    end
    local attributeLabels = {}
    for _, entry in ipairs(attributes.order) do attributeLabels[entry.id] = entry.labelKey end
    local favored = {}
    each(read(state, 'favoredAttributes'), function(id)
        favored[#favored + 1] = attributeLabels[id] and L(attributeLabels[id]) or unknown
    end)
    local specializations = { combat = 'ClassProfileCombat', magic = 'ClassProfileMagic', stealth = 'ClassProfileStealth' }
    local specialization = specializations[read(state, 'specialization')]
    local points = call(read(interfaces, 'RequiemPerks'), 'getPerkPoints')
    local vitals = {}
    for _, entry in ipairs({ { 'health', 'ResourceHealth' }, { 'fatigue', 'ResourceFatigue' }, { 'magicka', 'ResourceMagicka' } }) do
        local stat = call(read(actorStats, 'dynamic'), entry[1], actor)
        local base, modifier = finite(read(stat, 'base')), finite(read(stat, 'modifier'))
        local maximum = base and modifier and math.max(0, base + modifier) or nil
        vitals[#vitals + 1] = line(entry[2], numberText(read(stat, 'current')) .. ' / ' .. numberText(maximum))
    end
    local result = { profile = {
        section('StatsClassName', table.concat({ text(read(state, 'className')),
            line('PerkCharacterRace', text(read(race, 'name'))),
            line('PerkCharacterBirthsign', text(read(sign, 'name'))),
            line('ClassProfileSpecialization', specialization and L(specialization) or unknown),
            line('ChargenFavoredSidebarTitle', #favored > 0 and table.concat(favored, ', ') or unknown) }, '\n')),
        section('ClassProfileMajorSkills', skills('majorSkills')),
        section('ClassProfileMinorSkills', skills('minorSkills')),
        section('PerkCharacterProgress', table.concat({
            L('PerkCharacterLevel', { value = numberText(read(state, 'characterLevel')) }),
            L('ConstellationPoints', { value = numberText(points) }),
        }, '\n')),
        section('PerkCharacterVitals', table.concat(vitals, '\n')),
    }, attributes = {} }
    -- One owner snapshot serves all active entries; never recalculate gameplay
    -- formulas or use total equipment bonuses as attribute contributions.
    local breakdown = call(read(interfaces, 'RequiemDerivedAttributes'), 'getBreakdown')
    for _, entry in ipairs(attributes.order) do
        local native = call(read(actorStats, 'attributes'), entry.id, actor)
        local value = invoke(attributes.value, entry.id, breakdown, native)
        local body = text(invoke(attributes.contribution, entry.id, breakdown, L))
        local base = finite(read(native, 'base'))
        local calculation=base~=nil and finite(value)~=nil
            and L('PerkCharacterAttributeCalculation',{base=precise(base),adjustment=precise(value-base),current=precise(value)})
            or L('StatsUnavailable')
        result.attributes[#result.attributes + 1] = {
            id=entry.id,title=L(entry.labelKey),text=numberText(value),hasTooltip=true,
            description=L(entry.labelKey..'DescriptionRequiem')..'\n\n'..calculation..'\n\n'..body,
        }
    end
    return result
end

return M
