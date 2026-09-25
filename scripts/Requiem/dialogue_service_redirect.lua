---@omw-context player
-- Morrowind Requiem v0.96z81cn
-- Reuses engine-owned dialogue service rows while replacing their native windows:
--   MerchantRepair -> Requiem Smithing service hub
--   Enchanting     -> Requiem Enchanting service menu
-- The underlying Dialogue mode stays on the stack so closing the custom service
-- returns directly to the conversation.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local I = require('openmw.interfaces')

local TAG='[Requiem:DialogueServiceRedirect]'
local pending=nil

local ROUTES={
    MerchantRepair='smithing',
    Enchanting='enchanting',
}

local function onUiModeChanged(data)
    if type(data)~='table' then return end
    local newMode=tostring(data.newMode or '')
    local route=ROUTES[newMode]
    if not route then return end
    if tostring(data.oldMode or '')~='Dialogue' then return end
    pending={mode=newMode,route=route,actor=data.arg}
    if requiemDebugEnabled() then print(string.format('%s QUEUE | %s -> %s | actor=%s',TAG,newMode,route,tostring(data.arg))) end
end

local function onUpdate()
    if not pending then return end
    local p=pending
    pending=nil
    local current=I.UI and I.UI.getMode and I.UI.getMode() or nil
    if current~=p.mode then
        if requiemDebugEnabled() then print(string.format('%s CANCEL | expected=%s current=%s',TAG,p.mode,tostring(current))) end
        return
    end
    local removed=false
    if I.UI and type(I.UI.removeMode)=='function' then removed=pcall(I.UI.removeMode,p.mode) end
    if not removed then
        if requiemDebugEnabled() then print(string.format('%s FAIL_REMOVE | mode=%s',TAG,p.mode)) end
        return
    end

    if p.route=='smithing' then
        local api=I.RequiemSmithingUpgrade
        if api and type(api.openServiceHub)=='function' then
            local ok,res=pcall(api.openServiceHub,{serviceActor=p.actor,source='dialogue-repair'})
            if requiemDebugEnabled() then print(string.format('%s OPEN | smithing | ok=%s result=%s actor=%s',TAG,tostring(ok),tostring(res),tostring(p.actor))) end
        else
            if requiemDebugEnabled() then print(TAG..' MISSING | RequiemSmithingUpgrade.openServiceHub') end
        end
    elseif p.route=='enchanting' then
        local api=I.RequiemEnchanting
        if api and type(api.openService)=='function' then
            local ok,res=pcall(api.openService,{serviceActor=p.actor,source='dialogue-enchanting'})
            if requiemDebugEnabled() then print(string.format('%s OPEN | enchanting | ok=%s result=%s actor=%s',TAG,tostring(ok),tostring(res),tostring(p.actor))) end
        else
            if requiemDebugEnabled() then print(TAG..' MISSING | RequiemEnchanting.openService') end
        end
    end
end

local function reset() pending=nil end

return {
    engineHandlers={onInit=reset,onLoad=reset,onUpdate=onUpdate},
    eventHandlers={UiModeChanged=onUiModeChanged},
}
