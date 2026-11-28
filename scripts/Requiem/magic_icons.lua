-- Presentation paths only. The engine records remain authoritative for all
-- spell and effect data (including school, cost and progression).
local art=require('scripts.Requiem.magic_icon_catalog')
local M={}

function M.effect(record)
    if not record then return nil end
    local path=record.icon
    if path=='icons/requiem/blank_effect.dds' or record.id=='requiem_food_marker' then return path end
    return art.effects[record.id] or path
end

local blank='icons/requiem/blank_effect.dds'

-- These gameplay owners use different records for the same visible result.
local activeAliases={
    requiem_alt_light_glow='light',
    invisibility='requiem_illusion_invisibility_selector',
    requiem_potion_invisibility='requiem_illusion_invisibility_selector',
    requiem_shadow_bow_selector='requiem_illusion_invisibility_selector',
    requiem_shadow_bow_concealment_active='requiem_illusion_invisibility_selector',
    requiem_sc_invisibility_marker='requiem_illusion_invisibility_selector',
    requiem_sc_windform_marker='requiem_illusion_invisibility_selector',
    requiem_sc_golnaraseyemaze_marker='requiem_illusion_invisibility_selector',
    requiem_sc_brevasavertedeyes_marker='requiem_illusion_invisibility_selector',
    fortifyhealth='requiem_fortify_max_health',
    requiem_illusion_blind_penalty='blind',
}

local function neutral(path)
    if not path or path=='' then return path end
    return art.activeByIcon[path] or art.activeByIcon[art.schools.neutral]
end

function M.activeEffectId(id)
    return activeAliases[id] or id
end

function M.activeEffect(record)
    if not record or record.id=='requiem_food_marker' then return nil end
    local supplied=record.icon and record.icon:lower():gsub('\\','/')
    if supplied==blank then return blank end
    return neutral(art.effects[M.activeEffectId(record.id)] or supplied)
end

-- Held self channels have no timed effect entry. Use the unranked active
-- version of their selected glyph for the lifetime of the channel.
function M.activeChannel(record)
    if not record then return nil end
    if art.spells[record.id] then return neutral(art.spells[record.id]) end
    for _,entry in ipairs(record.effects or {}) do
        local icon=M.activeEffect(entry.effect)
        if icon and icon~='' then return icon end
    end
end

function M.spell(record,spellId)
    if not record then return nil end
    local picture=art.spells[spellId or record.id]
    local school
    for _,param in ipairs(record.effects or {}) do
        local effect=param.effect
        if effect then
            school=school or effect.school
            local icon=picture or M.effect(effect)
            if icon and icon~='' then return icon,school end
        end
    end
    return picture or art.schools[school],school
end

function M.school(school)
    return art.schools[school]
end
return M
