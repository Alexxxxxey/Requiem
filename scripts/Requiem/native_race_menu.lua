-- Native-only race entry for ordinary OpenMW and an unpatched Engine UI install.
-- The existing dock bridge offers state41 before any RaceDialog exists. Release
-- it only after observing the native mode; its own pause then owns the delay.
local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')

local NATIVE = 'ChargenRace'
local phase, readySent, queued = 'idle', false, false
local function mode() return I.UI.getMode() end
local function finished() return types.Player.isCharGenFinished(self) end
local function frame()
    if finished() then phase='complete';return end
    if not readySent then
        readySent=true
        core.sendGlobalEvent('Requiem_RacePreviewReady',{})
    end
    local current=mode()
    if phase=='opening' then
        if current==NATIVE then
            phase='native';queued=false
            core.sendGlobalEvent('Requiem_RacePreviewNative',{})
        elseif current==nil and not queued then
            queued=true
            I.UI.setMode(NATIVE)
        end
    elseif phase=='native' and (current==nil
        or current~=NATIVE and current:match('^Chargen')) then
        -- Native Back/OK owns subsequent stages. Never reopen Race after its
        -- real confirmation or replace a genuine ClassChoice with a Lua host.
        phase='complete'
    end
end
return {
    interfaceName='RequiemRacePreview',
    interface={version=1,isActive=function()return phase=='opening' or mode()==NATIVE end,
        isOpen=function()return false end},
    eventHandlers={Requiem_RacePreviewOpen=function()
        if phase~='idle' or finished() then return end
        phase='opening'
    end},
    engineHandlers={onFrame=frame,onLoad=function(data)
        readySent=false;queued=false
        phase=type(data)=='table' and data.phase or 'idle'
        -- Current native dialogs are recreated only when their saved session
        -- had not yet been confirmed. Foreign focus keeps priority on load.
        if phase=='native' then phase='opening' end
        if phase~='opening' and phase~='complete' then phase='idle' end
        if phase=='complete' then
            -- The native-open ACK may have been queued at save time. Replay
            -- its receipt without reopening an already confirmed dialog.
            core.sendGlobalEvent('Requiem_RacePreviewNative',{})
        end
    end,onSave=function()return {phase=phase}end},
}
