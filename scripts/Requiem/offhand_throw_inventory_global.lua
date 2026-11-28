-- Save-owned choice of real inventory throwing weapons. No equipment proxies.
local types=require('openmw.types')
local I=require('openmw.interfaces')
local cfg=require('scripts.Requiem.balance_config').offhandThrowTest
local Actor,Weapon=types.Actor,types.Weapon
local SLOT=Actor.EQUIPMENT_SLOT
local selections,contexts,elapsed,serial={},{},0,0
local M={}
local function valid(object)
    local ok,result=pcall(function() return object and object:isValid() end)
    return ok and result==true
end
function M.validate(actor,item)
    local ok,result=pcall(function()
        return valid(actor) and types.Player.objectIsInstance(actor) and valid(item)
            and item.parentContainer==actor and item.count>0 and Weapon.objectIsInstance(item)
            and Weapon.record(item).type==Weapon.TYPE.MarksmanThrown
    end)
    return ok and result==true
end
local function notify(actor,item,ammo,revision,reset)
    if valid(actor) then actor:sendEvent('RequiemOffhandThrowSelection',
        {item=item,clearAmmo=ammo~=nil,ammo=ammo,revision=revision,reset=reset==true}) end
end
function M.clear(actor,reason)
    if not actor then return end
    local key=tostring(actor.id)
    if not selections[key] then return end
    selections[key]=nil
    serial=serial+1
    notify(actor,nil,nil,serial)
end
local function checked(actor)
    if not valid(actor) then return nil end
    local entry=selections[tostring(actor.id)]
    if not entry then return nil end
    if not M.validate(actor,entry.item) then M.clear(actor,'source-unavailable');return nil end
    local ammo=Actor.getEquipment(actor,SLOT.Ammunition)
    if entry.pendingAmmo then
        if ammo==nil then entry.pendingAmmo=nil
        elseif ammo~=entry.pendingAmmo then M.clear(actor,'ammunition-changed');return nil end
    elseif ammo then M.clear(actor,'ammunition-equipped');return nil end
    return entry
end
function M.selected(actor)
    local entry=checked(actor)
    -- The real native ammo must be cleared before a throw can be submitted.
    return entry and not entry.pendingAmmo and entry.item or nil
end
function M.select(data)
    if not cfg.enabled or type(data)~='table' or not valid(data.actor)
        or not types.Player.objectIsInstance(data.actor) then return false end
    if data.item==nil then
        local entry=selections[tostring(data.actor.id)]
        if entry and entry.item==data.expectedItem and entry.revision==data.revision then
            M.clear(data.actor,'player-source-unavailable');return true
        end
        return false
    end
    if not M.validate(data.actor,data.item) then return false end
    local actor,item=data.actor,data.item
    local key=tostring(actor.id)
    if selections[key] and selections[key].item==item then M.clear(actor,'toggle');return true end
    local ammo=Actor.getEquipment(actor,SLOT.Ammunition)
    serial=serial+1
    selections[key]={actor=actor,item=item,pendingAmmo=ammo,revision=serial}
    -- setEquipment is a local-self API. PLAYER clears only this exact snapshot.
    notify(actor,item,ammo,serial)
    return true
end
function M.update(dt)
    elapsed=elapsed+(dt or 0)
    if dt~=0 and elapsed<cfg.selectionPollSeconds then return end
    elapsed=0
    for key,entry in pairs(selections) do
        if valid(entry.actor) then checked(entry.actor) else selections[key]=nil end
    end
end
function M.save()
    M.update(0)
    return {selections=selections,serial=serial}
end
function M.load(data)
    local previous=selections
    selections={};contexts={};elapsed=0;serial=data and data.serial or 0
    for key,entry in pairs(data and data.selections or {}) do
        if type(entry)=='table' and M.validate(entry.actor,entry.item) then
            local actor=entry.actor
            local ammo=Actor.getEquipment(actor,SLOT.Ammunition)
            -- A saved pending clear is still ours; later native ammo wins.
            if ammo==nil or (entry.pendingAmmo and ammo==entry.pendingAmmo) then
                serial=serial+1
                selections[tostring(actor.id)]={actor=actor,item=entry.item,pendingAmmo=ammo,revision=serial}
                notify(actor,entry.item,ammo,serial,true)
            end
        end
    end
    for key,entry in pairs(previous) do
        if not selections[key] then notify(entry.actor,nil,nil,serial,true) end
    end
end
-- ItemUsage is GLOBAL and has no UI API. PLAYER publishes only the UI context;
-- selection still independently validates the real inventory source above.
function M.context(data)
    if type(data)=='table' and valid(data.actor) and types.Player.objectIsInstance(data.actor) then
        contexts[tostring(data.actor.id)]=data.mode
        local entry=selections[tostring(data.actor.id)]
        if entry and entry.pendingAmmo and data.selectionRevision==entry.revision and data.ammoCleared then
            if Actor.getEquipment(data.actor,SLOT.Ammunition)==nil then entry.pendingAmmo=nil
            else M.clear(data.actor,'ammunition-changed-during-clear') end
        end
    end
end
if I.ItemUsage and type(I.ItemUsage.addHandlerForType)=='function' then
    I.ItemUsage.addHandlerForType(Weapon,function(item,actor)
        if cfg.enabled and M.validate(actor,item) and contexts[tostring(actor.id)]=='Interface' then
            M.select({actor=actor,item=item})
            return false
        end
    end)
end
return M
