-- Read-only race information for Requiem-owned chargen presentation.
-- Native race/appearance selection remains owned by OpenMW. No actor/stat writes.
local core = require('openmw.core')
local I = require('openmw.interfaces')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local skills = require('scripts.Requiem.skill_model')
local racial = require('scripts.Requiem.racial_traits')
local abilityCatalog = require('scripts.Requiem.ability_catalog')
local L = core.l10n('Requiem')
local M = {}

local function nativeRace(id)
    if type(id) ~= 'string' or id == '' then return nil end
    return types.NPC.races.records[id:lower()]
end

function M.list()
    local out = {}
    for _, race in ipairs(types.NPC.races.records) do
        if race.isPlayable then
            out[#out+1] = {id=race.id,name=race.name or race.id,description=race.description or ''}
        end
    end
    table.sort(out,function(a,b)
        if a.name==b.name then return a.id<b.id end
        return a.name<b.name
    end)
    return out
end

local function amount(value)
    value = tonumber(value) or 0
    if value==math.floor(value) then return string.format('%.0f',value) end
    return string.format('%.2f',value):gsub('0+$',''):gsub('%.$','')
end

-- A caller may supply the existing public InventoryExtender effect formatter.
-- Without that optional UI dependency, retain native effect names and literal
-- parameters. Known Requiem racial effects always use their authored full prose.
local function nativeEffectText(effect, constant, formatter, localize)
    if formatter then
        local ok, text = pcall(formatter,effect,constant)
        if ok and type(text)=='string' and text~='' then return text end
    end
    local magic = core.magic or {}
    local record = effect.effect or magic.effects and magic.effects.records[effect.id]
    local name = record and record.name or ''
    if name=='' then return '' end
    local parts = {name}
    local parameter = effect.affectedSkill or effect.affectedAttribute
    if parameter then
        local kind = effect.affectedSkill and 'Skill' or 'Attribute'
        local stat = core.stats[kind] and core.stats[kind].records[parameter]
        parts[#parts+1] = stat and stat.name or parameter
    end
    if effect.magnitudeMin~=nil and (not record or record.hasMagnitude~=false) then
        local value = amount(effect.magnitudeMin)
        if effect.magnitudeMax~=nil and effect.magnitudeMax~=effect.magnitudeMin then
            value = value..'–'..amount(effect.magnitudeMax)
        end
        parts[#parts+1] = localize('ChargenEffectMagnitude')..': '..value
    end
    if not constant then
        if (tonumber(effect.duration) or 0)>0 then
            parts[#parts+1] = localize('ChargenEffectDuration')..': '..amount(effect.duration)
                ..' '..localize('ChargenEffectSeconds')
        end
        if (tonumber(effect.area) or 0)>0 then
            parts[#parts+1] = localize('ChargenEffectArea')..': '..amount(effect.area)
        end
        local range = magic.RANGE or {}
        local key = effect.range==range.Self and 'Self'
            or effect.range==range.Touch and 'Touch' or effect.range==range.Target and 'Target'
        if key then parts[#parts+1] = localize('ChargenEffectRange'..key) end
    end
    return table.concat(parts,'; ')
end

local function abilitiesFor(race, localize, options)
    local out, seen, replaced = {}, {}, {}
    local enabled = (balance.racialTraits or {}).enabled~=false
    local profile = enabled and racial.profile(race.id) or nil
    local function add(id,name,description)
        if seen[id] then return end
        seen[id] = true
        out[#out+1] = {id=id,name=name or '',description=description or ''}
    end
    if enabled then
        for _, id in ipairs(racial.legacySpellIds()) do replaced[id]=true end
        for _, id in ipairs(racial.allTraitSpellIds()) do replaced[id]=true end
    end
    if profile then
        for _, spell in ipairs(profile.spells or {}) do
            add(spell.id,localize(spell.nameKey),localize(spell.descriptionKey))
        end
        for _, id in ipairs(profile.activeAbilities or {}) do
            local ability = abilityCatalog.get(id)
            if ability then
                replaced[ability.spellId] = true
                add(ability.spellId,localize(ability.nameKey),localize(ability.descriptionKey))
            end
        end
    end
    local magic = core.magic or {}
    local nativeSpells = magic.spells and magic.spells.records or {}
    for _, id in ipairs(race.spells or {}) do
        if not replaced[id] and not seen[id] then
            local spell = nativeSpells[id]
            if spell then
                local lines = {}
                local constant = magic.SPELL_TYPE and spell.type==magic.SPELL_TYPE.Ability or false
                for _, effect in ipairs(spell.effects or {}) do
                    local text = nativeEffectText(effect,constant,options.effectFormatter,localize)
                    if text~='' then lines[#lines+1]=text end
                end
                add(id,spell.name,table.concat(lines,'\n'))
            end
        end
    end
    return out
end

-- options.effectFormatter(effect,isConstant) is optional and read-only.
-- All skill values are BEFORE class/favored/specialization bonuses, exactly as
-- the leveling owner's final calculator derives the selected race baseline.
function M.get(raceId,isMale,options)
    local race = nativeRace(raceId)
    if not race then return nil,'race is unavailable' end
    options = options or {}
    local localize = options.l10n or L
    local preview
    local owner = options.leveling or I.RequiemLeveling
    if owner and type(owner.previewRaceProfile)=='function' then
        local ok, values = pcall(owner.previewRaceProfile,race.id,isMale)
        if ok then preview=values end
    end
    local out = {id=race.id,name=race.name or race.id,raceDescription=race.description or '',
        isMale=isMale~=false,skills={},attributes={},abilities={},abilityText='',values=preview}
    for _,id in ipairs({'strength','intelligence','willpower','agility','speed','endurance','personality'})do
        local value=preview and preview.attributes and preview.attributes[id]
        if tonumber(value) then
            local key='Attribute'..id:sub(1,1):upper()..id:sub(2)
            out.attributes[#out.attributes+1]={id=id,name=localize(key),value=value}
        end
    end
    local base = tonumber((balance.chargen.skills or {}).base) or 0
    for _, definition in ipairs(skills.activeDefinitions(localize)) do
        local value = preview and preview.skills and preview.skills[definition.id] or nil
        out.skills[#out.skills+1] = {id=definition.id,name=definition.name,
            specialization=definition.specialization,value=value,
            racialBonus=value and value-base or nil}
    end
    out.abilities = abilitiesFor(race,localize,options)
    local paragraphs = {}
    for _, ability in ipairs(out.abilities) do
        if ability.description~='' then paragraphs[#paragraphs+1]=ability.description end
    end
    out.abilityText = table.concat(paragraphs,'\n\n')
    return out
end

return M
