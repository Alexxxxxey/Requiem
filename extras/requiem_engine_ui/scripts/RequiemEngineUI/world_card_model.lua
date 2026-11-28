-- Read-only world information; mechanical owners decide damage, AP and context.
local core=require('openmw.core')
local I=require('openmw.interfaces')
local types=require('openmw.types')
local picker=require('scripts.Requiem.item_picker_ui')
local bookReadRules=require('scripts.Requiem.book_read_rules')
local L=core.l10n('Requiem')
local T=core.l10n('RequiemEngineUI')
local M={}
local function lockAction(object,unlocked)
    local state=require('scripts.Requiem.security_rules').resolveLock(object)
    if state.result=='LOCKED' then return T('WorldPickLock')end
    if state.result=='KEY_ONLY' then return T('WorldRequiresKey')end
    return T(unlocked)
end
local function is(kind,object)return types[kind] and types[kind].objectIsInstance(object)end
local function safe(fn,...)
    if not fn then return nil end
    local ok,value=pcall(fn,...);if ok then return value end
end
function M.isHiddenActor(object,inCombat)
    return object and object:isValid() and is('Actor',object)
        and not types.Actor.isDead(object) and inCombat~=false
end
-- One admission boundary for the whole card. A native verb requires native
-- focus; an otherwise eligible extra action requires its own actual reach too.
function M.isRangeBlocked(object,context,contextOnly)
    if context and context.activationInRange==false then return true end
    if context and context.action and context.outOfRange then return true end
    if not object or not contextOnly then return false end
    return is('Actor',object) or is('Door',object) or is('Container',object)
        or (is('Item',object) and types.Item.isCarriable(object))
end
function M.build(object,context,identity,contextOnly,inCombat)
    if not object or not object:isValid() or object.enabled==false then return end
    if M.isHiddenActor(object,inCombat) or M.isRangeBlocked(object,context,contextOnly) then return end
    local actor=is('Actor',object)
    local item=is('Item',object)
    if is('Book',object) and (object.parentContainer or (object.count and object.count<=0)) then return end
    local door=is('Door',object)
    local container=is('Container',object)
    if item and not types.Item.isCarriable(object) then
        if not context then return end
        item=false
    end
    if not actor and not item and not door and not container and not is('Activator',object) and not context then return end
    local record=object.type.record(object)
    local title=actor and identity.name(object) or record.name
    if item then
        local p=I.RequiemInventoryPresentation
        title=safe(p and p.getTemperedName,object) or title
    end
    if door and types.Door.isTeleport(object) then
        local cell=types.Door.destCell(object)
        -- Cell.name is the stable content ID, not its localized UI name.
        if cell then
            if cell.displayName and cell.displayName~='' then title=cell.displayName
            elseif cell.name and cell.name~='' then title=cell.name end
        end
    end
    if not title or title=='' then
        local kind=context and context.kind
        local station=kind=='smithing' and (context.stationKind=='forge' and 'WorldForge' or 'WorldAnvil')
            or kind=='enchanting' and 'WorldEnchantingStation'
            or kind=='cooking' and 'WorldCookingStation'
        title=station and T(station) or context and (context.title or context.action)
    end
    if not title or title=='' then return end
    local action
    do
        if actor then
            if types.Actor.isDead(object) then action=T('WorldSearch')
            elseif is('NPC',object) and inCombat==false then action=T('WorldTalk')
            elseif I.RequiemPackGuar then action=I.RequiemPackGuar.describe(object) end
        elseif door then action=types.Door.isOpen(object) and T('WorldClose') or lockAction(object,'WorldOpen')
        elseif container then action=lockAction(object,record.isOrganic and 'WorldGather' or 'WorldOpen')
        elseif is('Book',object) and bookReadRules.hasSpecialActivation(object,record) then action=T('WorldRead')
        elseif item then
            local ownership=I.RequiemContextActions
            action=T(safe(ownership and ownership.isOwnershipCrime,object)==true and 'WorldSteal' or 'WorldTake')
        end
        -- ACTI is also used by signs/decorations. Only a real context provider
        -- may advertise a scripted interaction, never the record class alone.
    end
    local result={title=title,action=action,rows={},details={},context=context}
    if context and context.binding=='Activate' then
        result.context=nil
        result.primary=context.action and context or nil
        result.action=nil
    end
    if item then
        if (tonumber(object.count) or 1)>1 then result.title=title..' ('..tostring(object.count)..')'end
        local spec=picker.itemTooltipSpec(object,{weaponSummary=is('Weapon',object)})
        local rows={}
        for _,row in ipairs(spec.rows or {})do rows[row.label]=rows[row.label] or row end
        for _,key in ipairs({'requiemDamage','requiemArmorRating','requiemWeight','ItemPickerValue'})do
            local row=rows[L(key)]
            if row then result.rows[#result.rows+1]=row end
        end
    end
    if door or container then
        -- Never read the hidden native trap payload or reveal its name/level.
        local traps=I.RequiemHiddenTraps
        if traps and traps.isDetected(object) then result.details[#result.details+1]=T('WorldDetectedTrap')end
    end
    return result
end
return M
