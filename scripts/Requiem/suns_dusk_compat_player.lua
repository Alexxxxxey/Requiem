---@omw-context player
-- Sun's Dusk presentation bridge. Gameplay lives in the optional patch.
local I = require('openmw.interfaces')
local debugLog = require('scripts.Requiem.debug_log')
local cfg = require('scripts.Requiem.balance_config').compatibility.sunsDusk
local worldPrompts = require('scripts.Requiem.suns_dusk_world_prompts')
local active, apiVersion, worldPromptError = false, 0, nil

local function attach()
    if active or cfg.enabled == false then return end
    local api = I.SunsDusk
    if not api or type(api.getGlobals) ~= 'function' then return end
    local ok, globals = pcall(api.getGlobals)
    if not ok or type(globals) ~= 'table' then return end
    apiVersion = tonumber(api.version) or 0
    active = worldPrompts.attach(globals, apiVersion)
end

-- Preserve the existing consumer contract without requiring the optional files.
-- isActive is the food/cooking capability, independent of world presentation.
local function gameplay(method, ...)
    local api = I.RequiemSunsDuskGameplay
    if api and type(api[method]) == 'function' then return api[method](...) end
end

return {
    interfaceName = 'RequiemSunsDuskCompat',
    interface = {
        version = 1,
        isActive = function() return gameplay('isActive') == true end,
        getApiVersion = function() return apiVersion end,
        isCookingTarget = function(object) return gameplay('isCookingTarget', object) == true end,
        getFoodData = function(id) return gameplay('getFoodData', id) end,
        getHungerRestore = function(id) return gameplay('getHungerRestore', id) end,
        getWorldPrompts = worldPrompts.getPrompts,
        setWorldPromptsActive = worldPrompts.setActive,
        hasWorldPrimaryAction = worldPrompts.hasPrimaryAction,
    },
    engineHandlers = {
        onActive = attach,
        onUpdate = attach,
        onFrame = function()
            if not active then return end
            require('scripts.Requiem.world_focus').installSharedRay()
            local ok, err = pcall(worldPrompts.update)
            if not ok then
                worldPrompts.release()
                if err ~= worldPromptError and debugLog.enabled() then
                    debugLog.print('[Requiem:SunsDuskCompat] WORLD PROMPT FALLBACK | ' .. tostring(err))
                end
                worldPromptError = err
            else worldPromptError = nil end
        end,
        onInactive = worldPrompts.release,
        onLoad = worldPrompts.reset,
    },
}
