---@omw-context player
-- Optional manual refresh: `lua rqproperty` in the OpenMW console.
local core=require('openmw.core')
local ui=require('openmw.ui')
local L=core.l10n('Requiem')

local function onConsoleCommand(_,command)
    local value=tostring(command or ''):lower():gsub('^%s+',''):gsub('%s+$','')
        :gsub('^lua%s+','')
    if value~='rqproperty' then return end
    core.sendGlobalEvent('RequiemPropertyDebugReport',{})
    pcall(ui.printToConsole,L('PropertyDebugReportRequested'),ui.CONSOLE_COLOR.Info)
end

return {engineHandlers={onConsoleCommand=onConsoleCommand}}
