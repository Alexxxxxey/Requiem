-- Real shared presentation and the existing Stats Window attribute readers.
-- Engine attributes/owners are modeled; formatting consumes their contributions.
local presentation = require('scripts.Requiem.character_attribute_presentation')
local function read(path)
    local file = assert(io.open(path)); local text = file:read('*a'); file:close(); return text
end
local function locale(name)
    local labels = {}
    for key, value in read('l10n/Requiem/' .. name .. '.yaml'):gmatch('\n([%w_]+): "([^\n]*)"') do
        labels[key] = value:gsub('\\n','\n')
    end
    return function(key, params)
        return (assert(labels[key], 'Missing ' .. name .. ' key ' .. key):gsub('{([%w_]+)}', function(param)
            return assert(params and params[param], 'Missing localization parameter ' .. param)
        end))
    end
end

local breakdown = {
    personality = { value = 42.5, dispositionBonus = 25 },
    strength = { value = 85.5, attributeMeleeDamagePercent = 21.24, attributeCarryBonus = 36.27,
        attributeHandToHandFlatBonus = 12.25, meleeDamagePercent = 999, carryBonus = 999,
        handToHandFlatBonus = 999 },
    intelligence = { value = 105, spellCostReductionPercent = 25.98 },
    willpower = { value = 80, attributeMagickaRegenPercent = 138.564,
        attributeMagicResistancePercent = 15.811, magickaRegenPercent = 999, magicResistancePercent = 90 },
    agility = { value = 70, attributeShortBladeDamagePercent = 35.25,
        attributeRangedDamagePercent = 45.18, shortBladeDamagePercent = 999, rangedDamagePercent = 999 },
    speed = { value = 55.75, attributeMovementPercent = 7.15, movementPercent = 999 },
    endurance = { value = 65, severeIntoxicationThreshold = 75, attributeDiseaseResistancePercent = 43.28,
        attributePoisonResistancePercent = 23.36, attributeFatigueRegenPercent = 115.46,
        diseaseResistancePercent = 100, poisonResistancePercent = 100, fatigueRegenPercent = 999 },
}
local expectedParams = {
    strength = { melee = '+21.2%', carry = '+36.3', unarmed = '+12.2' },
    intelligence = { cost = '-26.0%' },
    willpower = { regen = '+138.6%', magic = '+15.8%' },
    agility = { short = '+35.2%', ranged = '+45.2%' },
    speed = { movement = '+7.2%' },
    endurance = { alcohol = '75', disease = '+43.3%', poison = '+23.4%', fatigue = '+115.5%' },
}
local ids = { 'strength', 'intelligence', 'willpower', 'agility', 'speed', 'endurance', 'personality' }
assert(#presentation.order == #ids)
for index, attribute in ipairs(presentation.order) do
    assert(attribute.id == ids[index] and type(attribute.labelKey) == 'string')
    local native = { base = 30, modified = 42.5 }
    local expected = breakdown[attribute.id] and breakdown[attribute.id].value or native.modified
    assert(presentation.value(attribute.id, breakdown, native) == expected,
        'Current values use the owner snapshot, including source Speed, before native modified values')
    assert(presentation.value(attribute.id, nil, native) == 42.5)
    assert(presentation.value(attribute.id, nil, { base = 99 }) == nil, 'Base must not disguise an unavailable current value')
    for _, lang in ipairs({ 'ru', 'en' }) do
        local L = locale(lang)
        assert(L(attribute.labelKey) ~= '')
        local called
        local result = presentation.contribution(attribute.id, breakdown, function(key, params)
            called = { key = key, params = params }
            return L(key, params)
        end,{value=42.5,getGMST=function(key)return({fDispPersonalityBase=50,fDispPersonalityMult=.5})[key]end})
        assert(result ~= '' and not result:find('{', 1, true) and not result:find('999', 1, true))
        local lineCounts={strength=3,endurance=4,agility=2,willpower=2,speed=1,intelligence=1,personality=1}
        local _,breaks=result:gsub('\n','')
        assert(breaks+1==lineCounts[attribute.id] and not result:find(';',1,true),
            'Each attribute benefit needs its own localized line')
        if expectedParams[attribute.id] then
            for key, expectedText in pairs(expectedParams[attribute.id]) do
                assert(called.params[key] == expectedText, attribute.id .. '.' .. key .. ': ' .. tostring(called.params[key]))
            end
            assert(presentation.contribution(attribute.id, nil, L) == '—')
            assert(presentation.contribution(attribute.id, {}, L) == '—')
        else
            assert(called.key=='StatsAttributePersonalityContribution'and called.params.contribution=='+25',
                'Personality shows the signed change in disposition')
        end
    end
end

local L = locale('en')
for _,language in ipairs({'ru','en'})do
    local translate=locale(language)
    for _,case in ipairs({{0,'+0'},{4,'+4'},{25,'+25'},{100,'+100'}})do
        local value,expected=unpack(case)
        local rendered=presentation.contribution('personality',{personality={dispositionBonus=value}},function(key,params)
            assert(params.contribution==expected)
            return translate(key,params)
        end)
        assert(rendered:find(expected,1,true)and not rendered:find('{',1,true),
            'Personality displays the actual owned whole-point contribution, before final NPC disposition')
    end
end
for _,invalid in ipairs({false,math.huge,-math.huge,0/0,'missing'})do
    assert(presentation.contribution('personality',{personality={dispositionBonus=invalid}},L)=='—')
end
assert(presentation.contribution('personality',nil,L)=='—')
assert(presentation.contribution('personality',{personality={value=30}},L)=='—')
assert(presentation.value('speed', { speed = { value = 0 } }, { modified = 80 }) == 0)
assert(presentation.value('strength', { strength = { value = '103.75' } }) == 103.75)
for _, invalid in ipairs({ math.huge, -math.huge, 0/0, 'invalid' }) do
    assert(presentation.value('strength', { strength = { value = invalid } }, { modified = 27 }) == 27)
    assert(presentation.value('strength', nil, { modified = invalid }) == nil)
    assert(presentation.contribution('intelligence', { intelligence = { spellCostReductionPercent = invalid } }, L):find('—', 1, true))
end
assert(presentation.contribution('speed', { speed = { attributeMovementPercent = -.01 } }, L):find('+0.0%%'))
assert(presentation.contribution('intelligence', { intelligence = { spellCostReductionPercent = 0 } }, L):find('0.0%%'))
assert(presentation.contribution('unknown', { unknown = { value = 99 } }, L) == '—')
local incomplete = presentation.contribution('strength', { strength = { attributeCarryBonus = 0 } }, L)
assert(incomplete:find('—', 1, true) and incomplete:find('+0.0', 1, true) and not incomplete:find('+0.0%%'),
    'Partial owner snapshots preserve known zero and show unavailable remaining contributions')
assert(breakdown.strength.value == 85.5 and breakdown.strength.meleeDamagePercent == 999,
    'Formatting must not overwrite owner data')

-- Actual shared gameplay curves, with independent threshold/anchor expectations.
for _,language in ipairs({'ru','en'})do
    local translate=locale(language)
    local expected={
        strength={melee='+48.0%',carry='+60.0',unarmed='+10.0'},
        endurance={disease='+53.0%',poison='+35.0%',fatigue='+138.0%'},
        agility={short='+40.0%',ranged='+55.0%'},speed={movement='+10.0%'},
        intelligence={cost='-26.0%'},
        willpower={regen='+138.6%',magic='+15.8%'},personality={contribution='+50'},
    }
    for id,params in pairs(expected)do
        local current=presentation.previewContribution(id,80,0,function(key,actual)
            for param,value in pairs(params)do assert(actual[param]==value,id..'.'..param)end
            return translate(key,actual)
        end)
        assert(not current:find(' -> ',1,true),'An unselected reward shows current benefits only')
    end
    presentation.previewContribution('endurance',35,1,function(key,params)
        assert(params.disease=='+0.0% -> +7.9%')
        assert(params.poison=='+0.0% -> +0.0%','Locked secondary bonuses remain zero in the preview')
        assert(params.fatigue=='+43.6% -> +47.8%')
        assert(params.alcohol=='75 -> 76')
        return translate(key,params)
    end,30)
    presentation.previewContribution('strength',80,1,function(key,params)
        assert(params.melee=='+48.0% -> +48.6%' and params.carry=='+60.0 -> +60.6'
            and params.unarmed=='+10.0 -> +10.1','Percent and flat bonuses keep different units')
        return translate(key,params)
    end)
    for _,id in ipairs(ids)do
        for _,value in ipairs({30,35,40,45,80,105.5})do
            local plain=presentation.previewContribution(id,value,0,translate)
            local selected=presentation.previewContribution(id,value,1,translate)
            local _,plainLines=plain:gsub('\n','')
            local _,arrows=selected:gsub(' %-> ','')
            assert(arrows==plainLines+1,'Every selected benefit compares before and after, including unchanged zeros')
            assert(not selected:find('nan',1,true) and not selected:find('{',1,true))
            assert(presentation.previewContribution(id,value,0,translate)==plain,
                'Deselect/reset returns to current values without a permanent write')
        end
    end
    assert(presentation.previewContribution('luck',80,1,translate)=='—')
    for _,value in ipairs({false,math.huge,-math.huge,0/0,'invalid'})do
        assert(presentation.previewContribution('endurance',value,1,translate)=='—')
    end
end

-- Run actual SWE readers: ordinary values never request the broad derived
-- snapshot; source Speed removes the hidden engine modifier without a scan.
local source = read('scripts/Requiem/stats_window_integration.lua')
local first = assert(source:find('local function attributeContributionText(', 1, true))
local last = assert(source:find('\nif supported then SW.trackStat(ATTRIBUTE_STAT, attributeSnapshot)end', first, true))
local scans, speedReads = 0, 0
local actor, interfaces, stats = {}, {}, {
    strength = { base = 30, modified = 85.5 },
    speed = { base = 30, modified = 200 },
    personality={base=30,modified=30},
}
interfaces.RequiemMovement = { getSourceSpeed = function() speedReads = speedReads + 1; return 55.75 end }
local chunk = assert(loadstring(source:sub(first, last - 1)
    .. '\nreturn attributeCurrentValue, attributeContributionText, attributeTooltipText, attributeSnapshot', '@actual_swe_attribute_readers'))
setfenv(chunk, setmetatable({
    attributePresentation = presentation, I = interfaces, self = actor, L = L, ATTRIBUTE_ORDER = { 'strength', 'speed' },
    core={getGMST=function(key)return({fDispPersonalityBase=50,fDispPersonalityMult=.5})[key]end},
    Actor = { stats = { attributes = {
        strength = function(target) assert(target == actor); return stats.strength end,
        speed = function(target) assert(target == actor); return stats.speed end,
        personality=function(target)assert(target==actor);return stats.personality end,
    } } },
    derivedBreakdown = function() scans = scans + 1; return breakdown end,
}, { __index = _G }))
local current, contribution, tooltip, snapshot = chunk()
assert(current('strength') == 85.5 and current('speed') == 55.75 and current('unknown') == nil)
assert(snapshot():find('speed=56', 1, true) and scans == 0 and speedReads == 2,
    'SWE numeric rows must use the lightweight source-Speed reader')
assert(contribution('strength') == presentation.contribution('strength', breakdown, L) and scans == 1)
assert(tooltip('speed'):find('56', 1, true) and scans == 2)
interfaces.RequiemMovement.getSourceSpeed = function() return 0 end
assert(current('speed') == 0)
interfaces.RequiemMovement.getSourceSpeed = function() error('unavailable owner') end
assert(current('speed') == 200, 'Unavailable movement API retains the native current value')
interfaces.RequiemMovement = nil
assert(current('speed') == 200 and scans == 2)
stats.strength.modified = nil
assert(tooltip('strength'):find('—', 1, true), 'Missing current value is not displayed as zero')
assert(tooltip('personality'):find(L('StatsAttributePersonalityContribution',{contribution='+25'}),1,true),
    'The optional SWE consumer uses the same owned Personality contribution as Character')

print('PASS shared attribute presentation: all7 RU/EN rows, exact owner contributions, no external-total mixing, current/base/source-Speed distinctions, unavailable/zero/nonfinite values and actual SWE lightweight readers')
