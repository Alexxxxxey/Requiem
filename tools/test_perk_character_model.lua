-- Execute the real read-only profile model and shared attribute presenter.
local model = require('scripts.Requiem.perk_character_model')
local attributes = require('scripts.Requiem.character_attribute_presentation')
local function copy(value)
    if type(value) ~= 'table' then return value end
    local out = {}; for key, item in pairs(value) do out[key] = copy(item) end; return out
end
local function same(actual, expected)
    assert(type(actual) == type(expected))
    if type(actual) ~= 'table' then assert(actual == expected); return end
    for key, value in pairs(expected) do same(actual[key], value) end
    for key in pairs(actual) do assert(expected[key] ~= nil) end
end
local function locale(name)
    local file = assert(io.open('l10n/Requiem/' .. name .. '.yaml'))
    local source = file:read('*a'); file:close()
    local labels = {}
    for key, value in source:gmatch('\n([%w_]+): "([^\n]*)"') do labels[key] = value end
    return function(key, params)
        return (assert(labels[key], 'Missing ' .. name .. ' key ' .. key):gsub('{([%w_]+)}', function(param)
            return assert(params and params[param], 'Missing parameter ' .. key .. '.' .. param)
        end))
    end
end
local function section(rows, title)
    for _, row in ipairs(rows) do if row.title == title then return row end end
    error('Missing section ' .. title)
end
local function fixture(L)
    local actor = {}
    local state = { className = 'Rune #keeper', specialization = 'magic',
        favoredAttributes = { 'intelligence', 'willpower' },
        majorSkills = { 'destruction', 'armor', 'armorer' }, minorSkills = { 'enchant', 'pickpocket', 'speechcraft' },
        characterLevel = 7, levelXp = 125, levelXpRequired = 90 }
    local calls = { definitions = 0, breakdown = 0, points = 0, skills = 0, stats = {} }
    local breakdown = {
        personality = { value = 42, dispositionBonus = 24 },
        strength = { value = 85.5, attributeMeleeDamagePercent = 21.24, attributeCarryBonus = 36.27,
            attributeHandToHandFlatBonus = 12.25, meleeDamagePercent = 999, carryBonus = 999 },
        intelligence = { value = 105, spellCostReductionPercent = 25.98 },
        willpower = { value = 80, attributeMagickaRegenPercent = 138.564, attributeMagicResistancePercent = 15.811 },
        agility = { value = 70, attributeShortBladeDamagePercent = 35.25, attributeRangedDamagePercent = 45.18 },
        speed = { value = 55, attributeMovementPercent = 7.15 },
        endurance = { value = 65, attributeDiseaseResistancePercent = 43.28,
            attributePoisonResistancePercent = 23.36, attributeFatigueRegenPercent = 115.46 },
    }
    local definitions = {
        { id = 'destruction', name = 'Разрушение / Destruction' }, { id = 'armor', name = 'Доспехи / Armor' },
        { id = 'armorer', name = 'Кузнечное дело / Smithing' }, { id = 'enchant', name = 'Зачарование / Enchanting' },
        { id = 'pickpocket', name = 'Карманные кражи / Pickpocket' }, { id = 'speechcraft', name = 'Красноречие / Speechcraft' },
    }
    local native = {}
    local npc = { name = 'Нереварин / Nerevarine', race = 'dark elf', class = 'native-carrier' }
    local dynamic = { health = { current = 84, base = 100, modifier = 25 },
        fatigue = { current = 0, base = 90, modifier = -15 }, magicka = { current = 140, base = 120, modifier = 40 } }
    local types = { NPC = { record = function(target) assert(target == actor); return npc end,
        races = { records = { ['dark elf'] = { name = 'Данмер / Dark Elf' } } } },
        Player = { getBirthSign = function(target) assert(target == actor); return 'fay' end,
            birthSigns = { records = { fay = { name = 'Маг / Mage' } } } },
        Actor = { stats = { attributes = {}, dynamic = {} } } }
    for _, entry in ipairs(attributes.order) do
        native[entry.id] = { base = 40, modified = 42 }
        types.Actor.stats.attributes[entry.id] = function(target)
            assert(target == actor); calls.stats[entry.id] = (calls.stats[entry.id] or 0) + 1
            return native[entry.id]
        end
    end
    native.speed.modified = 220 -- The movement adapter is not the source attribute.
    native.personality.base = 42
    for id, stat in pairs(dynamic) do
        types.Actor.stats.dynamic[id] = function(target) assert(target == actor); return stat end
    end
    local interfaces = {
        RequiemLeveling = { getAvailableSkills = function() calls.definitions = calls.definitions + 1; return definitions end,
            getState = function() error('Use the supplied snapshot, not a second progression read') end,
            setClassProfile = function() error('Character pages must never edit the profile') end },
        RequiemPerks = { getPerkPoints = function() calls.points = calls.points + 1; return 0 end,
            purchasePerk = function() error('Character pages must never buy perks') end },
        RequiemDerivedAttributes = { getBreakdown = function() calls.breakdown = calls.breakdown + 1; return breakdown end },
    }
    local settings={fDispPersonalityBase=50,fDispPersonalityMult=.5}
    local opts = { state = state, actor = actor, types = types, interfaces = interfaces, l10n = L,
        getGMST=function(key)return settings[key]end,
        skillValue = function() calls.skills = calls.skills + 1; error('Class skill lists must not read values') end }
    return opts, calls, breakdown, native, definitions, npc, dynamic,settings
end

for _, language in ipairs({ 'ru', 'en' }) do
    local L = locale(language)
    local opts, calls, breakdown, native, definitions, npc, dynamic = fixture(L)
    local before = copy({ opts.state, breakdown, native, definitions, npc, dynamic })
    local result = model.snapshot(opts)
    assert(#result.profile == 5 and #result.attributes == 7)
    assert(calls.definitions == 1 and calls.breakdown == 1 and calls.points == 1,
        'One snapshot batches public skill definitions, derived attributes and perk currency once')
    local profile = section(result.profile, L('StatsClassName')).text
    assert(profile:find('Rune #keeper', 1, true) and profile:find(L('ClassProfileMagic'), 1, true)
        and profile:find(L('AttributeIntelligence') .. ', ' .. L('AttributeWillpower'), 1, true)
        and not profile:find('native-carrier', 1, true), 'Stored Requiem class remains the profile authority')
    assert(profile:find(L('PerkCharacterRace') .. ': Данмер / Dark Elf', 1, true)
        and profile:find(L('PerkCharacterBirthsign') .. ': Маг / Mage', 1, true),
        'The class section retains native localized race and birthsign names')
    for index, key in ipairs({ 'StatsClassName', 'ClassProfileMajorSkills', 'ClassProfileMinorSkills',
        'PerkCharacterProgress', 'PerkCharacterVitals' }) do
        local row = result.profile[index]
        assert(row.title == L(key) and not row.title:find(npc.name, 1, true) and not row.text:find(npc.name, 1, true),
            'The five profile sections omit the separate identity section and player name')
    end
    local major = section(result.profile, L('ClassProfileMajorSkills')).text
    local minor = section(result.profile, L('ClassProfileMinorSkills')).text
    assert(major == table.concat({ definitions[1].name, definitions[2].name, definitions[3].name }, '\n')
        and minor == table.concat({ definitions[4].name, definitions[5].name, definitions[6].name }, '\n')
        and not major:find('%d') and not minor:find('%d') and calls.skills == 0,
        'Major/Minor lists contain only canonical names in profile order, without reading skill values')
    local progress = section(result.profile, L('PerkCharacterProgress')).text
    assert(progress==L('PerkCharacterLevel', { value = '7' }) .. '\n'
        .. L('ConstellationPoints', { value = '0' }), 'Profile progress retains level and perk points without numeric XP')
    local vitals = section(result.profile, L('PerkCharacterVitals')).text
    assert(vitals:find('84 / 125', 1, true) and vitals:find('0 / 75', 1, true) and vitals:find('140 / 160', 1, true))
    for index, entry in ipairs(attributes.order) do
        local row = result.attributes[index]
        local value = attributes.value(entry.id, breakdown, native[entry.id])
        assert(row.id==entry.id and row.title==L(entry.labelKey)and row.text==string.format('%.0f',value)
            and row.hasTooltip,'Attributes use the same separate label/value/hover contract as Statistics')
        local contribution = attributes.contribution(entry.id, breakdown, L,{value=value,getGMST=opts.getGMST})
        assert(row.description:find(contribution,1,true)and calls.stats[entry.id]==1
            and row.description:find(L(entry.labelKey..'DescriptionRequiem'),1,true),
            'Hover retains canonical descriptions and the shared attribute-only contributions')
        assert(not row.description:find('≈',1,true)and not row.description:find('−',1,true),
            'Calculations use native-font-safe symbols')
        assert(not row.description:find('999', 1, true), 'Equipment totals must not appear as attribute-only bonuses')
    end
    assert(result.attributes[1].description:find(L('PerkCharacterAttributeCalculation',{
        base='40',adjustment='45.5',current='85.5'}),1,true),'Tooltip arithmetic preserves the actual fractional current attribute')
    assert(result.attributes[5].description:find(L('PerkCharacterAttributeCalculation',{
        base='40',adjustment='15',current='55'}),1,true)
        and not result.attributes[5].description:find('220',1,true),'Speed calculations exclude the movement adapter')
    same({ opts.state, breakdown, native, definitions, npc, dynamic }, before)
    result.profile[1].text = 'changed'; result.attributes[1].title = 'changed'
    same({ opts.state, breakdown, native, definitions, npc, dynamic }, before)
    opts.state.className = 'Updated class'; breakdown.strength.value = 0; dynamic.health.current = 70
    definitions[1].name = 'Обновлённое Разрушение / Updated Destruction'
    local refreshed = model.snapshot(opts)
    assert(section(refreshed.profile, L('StatsClassName')).text:find('Updated class', 1, true)
        and section(refreshed.profile, L('ClassProfileMajorSkills')).text ==
            table.concat({ definitions[1].name, definitions[2].name, definitions[3].name }, '\n')
        and section(refreshed.profile, L('PerkCharacterVitals')).text:find('70 / 125', 1, true)
        and refreshed.attributes[1].text=='0'and refreshed.attributes[1].description:find(
            L('PerkCharacterAttributeCalculation',{base='40',adjustment='-40',current='0'}),1,true)
        and calls.breakdown == 2 and calls.definitions == 2 and calls.skills == 0,
        'A new snapshot reads current owner/native data instead of retaining a previous page cache')
end

-- OpenMW localization contexts are callable objects. The ordinary function
-- fixture used to conceal a type guard that replaced every translated label
-- and bonus with an em dash while leaving native names and numbers intact.
for _, language in ipairs({ 'ru', 'en' }) do
    local translate = locale(language)
    local callableTable = setmetatable({}, { __call = function(_, ...) return translate(...) end })
    local callableUserdata = newproxy(true)
    getmetatable(callableUserdata).__call = function(_, ...) return translate(...) end
    local expected = model.snapshot(fixture(translate))
    for _, context in ipairs({ callableTable, callableUserdata }) do
        local opts = fixture(context)
        local actual = model.snapshot(opts)
        same(actual, expected)
        assert(actual.profile[1].title ~= '—' and actual.attributes[1].text ~= '—',
            'Callable localization must preserve profile headings and live bonus descriptions')
    end
end

local L = locale('en')
do
    local opts,_,breakdown,native=fixture(L)
    local function personality()return model.snapshot(opts).attributes[7]end
    local row=personality()
    assert(row.description:find(L('StatsAttributePersonalityContribution',{contribution='+24'}),1,true))
    native.personality.modified=80
    breakdown.personality={value=80,dispositionBonus=50}
    row=personality()
    assert(row.text=='80'and row.description:find(L('StatsAttributePersonalityContribution',{contribution='+50'}),1,true),
        'Personality contribution refreshes from the current modified value')
    breakdown.personality.dispositionBonus=nil
    row=personality()
    assert(row.text=='80'and row.description:find('—',1,true)
        and not row.description:find(L('StatsAttributePersonalityContribution',{contribution='+50'}),1,true),
        'Unavailable ownership never retains a previous invented contribution')
end
local empty = model.snapshot({ l10n = L })
assert(#empty.profile == 5 and #empty.attributes == 7)
assert(section(empty.profile, L('StatsClassName')).text:find('—', 1, true))
assert(section(empty.profile, L('ClassProfileMajorSkills')).text == '—')
assert(section(empty.profile, L('PerkCharacterVitals')).text:find('— / —', 1, true))
for index,entry in ipairs(attributes.order)do
    assert(empty.attributes[index].title==L(entry.labelKey)and empty.attributes[index].text=='—'
        and empty.attributes[index].description:find(L('StatsUnavailable'),1,true))
end

local opts, calls, breakdown, native = fixture(L)
opts.interfaces.RequiemLeveling.getAvailableSkills = function() error('Unavailable definitions') end
opts.interfaces.RequiemPerks.getPerkPoints = function() error('Unavailable points') end
opts.interfaces.RequiemDerivedAttributes.getBreakdown = function() calls.breakdown = calls.breakdown + 1; error('Unavailable derived owner') end
opts.types.NPC.record = function() error('Unavailable native record') end
opts.types.Player.getBirthSign = function() error('Unavailable sign') end
opts.types.Actor.stats.dynamic.health = function() error('Unavailable health') end
opts.types.Actor.stats.dynamic.fatigue = function() return { current = 0, base = 90 } end
opts.types.Actor.stats.dynamic.magicka = function() return { current = math.huge, base = 120, modifier = 0/0 } end
opts.types.Actor.stats.attributes.strength = function() error('Unavailable attribute') end
native.intelligence = { base = 90 }
native.willpower = { modified = math.huge, base = 30 }
native.agility = { modified = 0, base = 0 }
opts.state.characterLevel = math.huge; opts.state.levelXp = 0/0; opts.state.levelXpRequired = {}
local failed = model.snapshot(opts)
assert(calls.breakdown == 1)
local failedClass = section(failed.profile, L('StatsClassName')).text
assert(failedClass:find('Rune #keeper', 1, true) and failedClass:find(L('PerkCharacterRace') .. ': —', 1, true)
    and failedClass:find(L('PerkCharacterBirthsign') .. ': —', 1, true),
    'Unavailable identity records do not discard the known class profile')
assert(section(failed.profile, L('ClassProfileMajorSkills')).text == '—\n—\n—' and calls.skills == 0)
assert(section(failed.profile, L('PerkCharacterProgress')).text == L('PerkCharacterLevel', { value = '—' }) .. '\n'
    .. L('ConstellationPoints', { value = '—' }))
assert(section(failed.profile, L('PerkCharacterVitals')).text:find('0 / —', 1, true),
    'Missing modifiers must not be silently invented as zero')
assert(failed.attributes[1].title==L('AttributeStrength')and failed.attributes[1].text=='—')
assert(failed.attributes[2].text=='—','Base must not masquerade as an unavailable effective attribute')
assert(failed.attributes[3].text=='—')
assert(failed.attributes[4].title==L('AttributeAgility')and failed.attributes[4].text=='0')
local explosive = setmetatable({}, { __index = function() error('Unavailable property') end })
assert(#model.snapshot({ state = explosive, interfaces = explosive, types = explosive, l10n = L }).attributes == 7)
assert(#model.snapshot({ l10n = function() error('Unavailable localization') end }).profile == 5)
for _, context in ipairs({ {}, setmetatable({}, { __call = function() error('Unavailable context') end }) }) do
    local unavailable = model.snapshot({ l10n = context })
    assert(unavailable.profile[1].title=='—'and unavailable.attributes[1].title=='—'and unavailable.attributes[1].text=='—',
        'Unavailable localization remains safe without mistaking a callable context for missing data')
end
print('PASS RU/EN read-only five-section character profile, class/race/birthsign without player name, names-only Major/Minor skills without value queries, callable localization, live resources, shared attributes and missing/error/invalid data')

-- Birthsign is a lazy, read-only page of the actual native selection. Both
-- consumers get the same catalogue prose and native/replacer texture reference.
do
    local signs=require('scripts.Requiem.birthsign_catalog')
    for _,language in ipairs({'ru','en'})do
        local translate=locale(language)
        local context=newproxy(true);getmetatable(context).__call=function(_,...)return translate(...)end
        local opts,calls=fixture(context)
        opts.page='birthsign'
        local current
        opts.types.Player.getBirthSign=function(actor)assert(actor==opts.actor);return current end
        local records=opts.types.Player.birthSigns.records
        local before=copy(opts.state)
        for _,sign in ipairs(signs.all())do
            current=sign.id
            records[current]={name=translate(sign.nameKey),description='STALE NATIVE EFFECTS',texture=sign.texture}
            local result=model.snapshot(opts)
            local expected=signs.presentation({id=current,name=records[current].name,
                description=records[current].description,texture=records[current].texture},context)
            same(result.birthsign,expected)
            assert(not result.profile and not result.attributes and not result.statistics)
            assert(result.birthsign.description==translate(sign.descriptionKey,sign.params)
                and not result.birthsign.description:find('{[%w_]+}'))
        end
        assert(calls.definitions==0 and calls.breakdown==0 and calls.points==0 and next(calls.stats)==nil,
            'Birthsign view must not request progression, derived or attribute data')
        same(opts.state,before)
        current='foreign_sign'
        records[current]={name='Foreign sign',description='Full native text\nSecond paragraph.',texture='BookArt/foreign.tga'}
        local result=model.snapshot(opts).birthsign
        assert(result.name=='Foreign sign'and result.description==records[current].description
            and result.texture==records[current].texture,'Unknown native signs retain their own description/art')
        current=nil
        result=model.snapshot(opts).birthsign
        assert(result.name=='—'and result.description==translate('StatsUnavailable')and result.texture=='')
        opts.types.Player.getBirthSign=function()error('Missing current sign')end
        assert(model.snapshot(opts).birthsign.description==translate('StatsUnavailable'))
    end
    local paths={['textures/Birthsigns/sign.dds']=true,['textures/Birthsigns/sign.tga']=true,
        ['BookArt/foreign.tga']=true,['textures/foreign.tga']=true}
    local function exists(path)return paths[path]==true end
    assert(signs.artworkPath('Birthsigns\\sign.tga',exists)=='textures/Birthsigns/sign.dds')
    assert(signs.artworkPath('BookArt/foreign.tga',exists)=='BookArt/foreign.tga')
    assert(signs.artworkPath('textures/foreign.tga',exists)=='textures/foreign.tga')
    assert(signs.artworkPath('missing.tga',exists)==nil and signs.artworkPath('',exists)==nil)
end
print('PASS Character Birthsign RU/EN: all13 canonical picker descriptions, native names/art, callable localization, lazy reads, foreign/missing signs, no state writes and shared VFS DDS/TGA resolution')
