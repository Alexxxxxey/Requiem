---@omw-context local
-- Recognize an actually opened book. World activation is now pickup and must
-- not teach recipes, even while a theft preflight is still pending.

local self = require('openmw.self')
local knowledge = require('scripts.Requiem.crafting_book_index')

local knowledge = knowledge.identifyBook(self)

local function onOpened(data)
    local actor=type(data)=='table' and data.actor
    if not knowledge or not actor then return end
    actor:sendEvent('RequiemSmithingBookRead', {
        knowledge = knowledge,
        recordId = tostring(self.recordId or ''),
        source = 'reading-window',
    })
end

return {
    eventHandlers = {
        RequiemSmithingBookOpened = onOpened,
    },
}
