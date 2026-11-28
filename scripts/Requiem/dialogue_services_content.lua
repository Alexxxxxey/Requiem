---@omw-context load
-- Native dialogue treats an empty service label as a mouse-inert separator.
-- Keep the service flags intact; the PLAYER menu owner blocks SpellCreation.
local content = require('openmw.content')

local function onContentFilesLoaded()
    content.gameSettings.records.sSpellmakingMenuTitle = ''
end

return {
    engineHandlers = {
        onContentFilesLoaded = onContentFilesLoaded,
    },
}
