---@omw-context local
-- Morrowind Requiem v0.51: detects direct activation/reading of smithing books
-- placed in the world. The PLAYER-side knowledge state is idempotent, so an
-- inventory-use + activation duplicate is harmless.

local self = require('openmw.self')
local knowledge = require('scripts.Requiem.crafting_knowledge')

local knowledge = knowledge.identifyBook(self)

local function onActivated(actor)
    if not knowledge or not actor then return end
    actor:sendEvent('RequiemSmithingBookRead', {
        knowledge = knowledge,
        recordId = tostring(self.recordId or ''),
        source = 'world-activation',
    })
end

return {
    engineHandlers = {
        onActivated = onActivated,
    },
}
