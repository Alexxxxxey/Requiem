-- Morrowind Requiem master debug-log gate.
-- All Requiem print() calls are redirected here through each script environment. Engine/Lua errors are
-- intentionally not suppressed because they are not debug output produced by us.

local rawPrint = print
local enabled = false
local section = nil

local okStorage, storage = pcall(require, 'openmw.storage')
if okStorage and storage and storage.globalSection then
    local okSection, value = pcall(storage.globalSection, 'RequiemDebugSettings')
    if okSection then
        section = value
        local okRead, current = pcall(function() return section:get('enabled') end)
        enabled = okRead and current == true

        local okAsync, async = pcall(require, 'openmw.async')
        if okAsync and async and section.subscribe then
            pcall(function()
                section:subscribe(async:callback(function(_, key)
                    if key == nil or key == 'enabled' then
                        local ok, nextValue = pcall(function() return section:get('enabled') end)
                        enabled = ok and nextValue == true
                    end
                end))
            end)
        end
    end
end

local M = {}

function M.enabled()
    return enabled
end

function M.print(...)
    if enabled then
        rawPrint(...)
    end
end

-- Use enabled() as a cheap pre-evaluation gate around debug statements.
-- This prevents string.format/concatenation/table building when logging is disabled.

return M
