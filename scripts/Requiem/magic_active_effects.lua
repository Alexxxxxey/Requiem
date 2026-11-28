---@omw-context player
local magicIcons=require('scripts.Requiem.magic_icons')
local displayEffects=require('scripts.Requiem.equipment_display_effects')
local effectPresentation=require('scripts.Requiem.magic_effect_presentation')
local core = require('openmw.core')
local types = require('openmw.types')
local self = require('openmw.self')
local I = require('openmw.interfaces')
local effectText = require('scripts.Requiem.inventory_enchantment_presentation').effectText
local L = core.l10n('RequiemMagic')
local R = core.l10n('Requiem')

local function sourceLabel(spell, sign)
    local kind,name=require('scripts.Requiem.magic_effect_source').describe(spell,
        {sign=sign,types=types,core=core,interfaces=I})
    return L(kind),name
end

local function clockText(seconds)
    return string.format('%d:%02d', math.floor(seconds/60), seconds%60)
end

local function rowFor(e, record, magnitude, id, source, sourceName, seconds, permanent,spell)
    if displayEffects.isDisplayId(e.id) then return end
    local name = record.name
    local target = e.affectedAttribute or e.affectedSkill
    if target then
        local stats = e.affectedAttribute and core.stats.Attribute or core.stats.Skill
        local stat = stats.records[target]
        if stat then name = name..' ('..stat.name..')' end
    end
    local summary = effectText({id=e.id, affectedAttribute=e.affectedAttribute, affectedSkill=e.affectedSkill,
        magnitudeMin=magnitude, magnitudeMax=magnitude}, true)
    if not summary then return end
    local cloakDetails
    local cloak=I.RequiemElementalCloak
    if spell and spell.id and e.id==spell.id..'_selector' and cloak and cloak.getActiveDetails then
        cloakDetails=cloak.getActiveDetails(spell.id,spell.activeSpellId)
    end
    summary=effectPresentation.effectDetail(e.id,summary,R,cloakDetails,{magnitude=magnitude,name=name})
    if seconds and spell and spell.id and spell.id:match('^rq_itx_') and I.RequiemAlcohol then
        seconds = I.RequiemAlcohol.getState().remainingSeconds
    end
    local remaining
    if seconds then
        seconds = math.ceil(seconds)
        remaining = clockText(seconds)
    elseif permanent then remaining = L('Permanent') end
    local detail = L('SourceLine', {source=source})
    if sourceName and sourceName~='' then detail = detail..'\n'..sourceName end
    return {id=id, name=name, kind='effects', icon=magicIcons.activeEffect(record), detail=detail..'\n'..summary,
        tint=effectPresentation.isHarmful(e.id) and effectPresentation.adverseColor or nil,
        cells={source=source, remaining=seconds or (permanent and math.huge or nil)},
        cellText={remaining=remaining}}
end

local function collect(rows)
    local scripted,replaced=require('scripts.Requiem.scripted_magic_effects').collect()
    local seen = {}
    local signId = types.Player.getBirthSign(self)
    local sign = signId and signId~='' and types.Player.birthSigns.records[signId]
    for _,spell in pairs(types.Actor.activeSpells(self)) do
        local source, sourceName
        for _,e in ipairs(spell.effects) do
            local record = core.magic.effects.records[e.id]
            if replaced[spell.activeSpellId] or replaced['effect:'..e.id] then
                seen[e.id..':'..(e.affectedAttribute or e.affectedSkill or '')]=true
            elseif record and (not e.durationLeft or e.durationLeft>0) and e.id~='requiem_food_marker' then
                if not source then source, sourceName = sourceLabel(spell, sign) end
                local row = rowFor(e, record, e.magnitudeThisFrame, 'effect:'..spell.activeSpellId..':'..e.index,
                    source, sourceName, e.durationLeft, not spell.temporary,spell)
                if row then
                    if not rows then return true end
                    rows[#rows+1] = row
                    seen[e.id..':'..(e.affectedAttribute or e.affectedSkill or '')] = true
                end
            end
        end
    end
    for _,effect in ipairs(scripted) do
        if not rows then return true end
        local seconds=math.ceil(effect.remaining)
        local spell=effect.spellId and core.magic.spells.records[effect.spellId]
        local source=L(effect.sourceKey or 'Spell')
        local name=R(effect.nameKey)
        local detail=L('SourceLine',{source=source})..'\n'..(effect.sourceName or spell and spell.name or name)
        local description=effectPresentation.statusDescription(effect.kind,R,effect)
        if description then detail=detail..'\n'..description end
        rows[#rows+1]={id='scripted:'..effect.key,kind='effects',name=name,icon=effect.icon,
            tint=effectPresentation.isHarmfulStatus(effect.kind) and effectPresentation.adverseColor or nil,
            cells={source=source,remaining=seconds},cellText={remaining=clockText(seconds)},
            detail=detail}
    end
    -- Direct activeEffects modifiers have no source instance or exposed timer.
    local accuracy = I.RequiemCombatAccuracy and I.RequiemCombatAccuracy.getBreakdown()
    local derived = I.RequiemDerivedAttributes
    local offsets = derived and derived.getPresentationOffsets() or {}
    for _,e in pairs(types.Actor.activeEffects(self)) do
        local key = e.id..':'..(e.affectedAttribute or e.affectedSkill or '')
        local record = core.magic.effects.records[e.id]
        if record and e.id~='requiem_food_marker' and not replaced['effect:'..e.id] then
            -- OpenMW keeps direct changes in base and sourced spells in modifier.
            local correction = offsets[e.id] or 0
            if accuracy and e.id=='fortifyattack' then
                correction = accuracy.appliedFortifyAttack
            elseif accuracy and e.id=='sanctuary' then
                correction = accuracy.appliedSanctuary + accuracy.appliedDodgeSanctuary
            end
            -- The public total can be clamped. Subtract from the raw components.
            local magnitude = e.magnitudeBase - correction
            if not seen[key] then magnitude = magnitude + e.magnitudeModifier end
            if math.abs(magnitude)>0.0001 and (record.hasMagnitude or not seen[key]) then
                local row = rowFor(e, record, magnitude, 'aggregate:'..key, L('UnknownSource'))
                if row then
                    if not rows then return true end
                    rows[#rows+1] = row
                end
            end
        end
    end
end

return { collect=collect }
