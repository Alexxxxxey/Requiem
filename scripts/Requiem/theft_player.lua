---@omw-context player
local core = require('openmw.core')
local self = require('openmw.self')
local I = require('openmw.interfaces')
local types = require('openmw.types')
local entries = {}
local function refresh()
    entries = {}
    core.sendGlobalEvent('RequiemTheftRefresh',{player=self.object})
end
local function snapshot()
    local result={}
    for id,victims in pairs(entries) do
        result[id]={}
        for owner,n in pairs(victims) do result[id][owner]=n end
    end
    return result
end
local function stolenCount(id)
    local total = 0
    for _, number in pairs(entries[id:lower()] or {}) do total = total + number end
    return total
end
return {
    interfaceName='RequiemTheft',
    interface={getStolenItems=snapshot,getStolenCount=stolenCount},
    engineHandlers={onLoad=refresh,onInit=refresh},
    eventHandlers={
        RequiemTheftProfileRequest=function(data)
            local profile=I.RequiemStealth and I.RequiemStealth.getProfile()
            core.sendGlobalEvent('RequiemTheftProfile',{id=data.id,player=self.object,profile=profile})
        end,
        RequiemTheftWitnessBarrier=function(data)
            core.sendGlobalEvent('RequiemTheftWitnessBarrier',{id=data.id,player=self.object})
        end,
        RequiemTheftPickupResult=function(data)
            if data.reason=='Done' then require('scripts.Requiem.inventory_sounds').play(data.id)
            else require('openmw.ui').showMessage(core.l10n('RequiemChest')(data.reason)) end
        end,
        RequiemTheftNoticed=function(data)
            require('openmw.ui').showMessage(core.l10n('RequiemChest')(data.reported and 'TheftReported' or 'TheftNoticed'))
        end,
        RequiemTheftSnapshot=function(value) entries=value end,
        DialogueResponse=function(data)
            core.sendGlobalEvent('RequiemTheftDialogueResponse',{player=self.object,actor=data.actor,
                type=data.type,recordId=data.recordId,infoId=data.infoId})
        end,
        UiModeChanged=function(data)
            if (data.newMode=='Book' or data.newMode=='Scroll') and data.arg
                and data.arg:isValid() and types.Book.objectIsInstance(data.arg) then
                -- Native read admission, not a world Activate/pickup attempt.
                data.arg:sendEvent('RequiemSmithingBookOpened',{actor=self.object})
            end
            local containerStillOpen,readingStillOpen,companionStillOpen = false,false,false
            for _, mode in ipairs(I.UI and I.UI.modes or {}) do
                if mode == 'Companion' then companionStillOpen=true end
                if mode == 'Container' then containerStillOpen = true end
                if mode == 'Book' or mode == 'Scroll' then readingStillOpen=true end
            end
            core.sendGlobalEvent('RequiemTheftContainerMode',{
                player=self.object, oldMode=data.oldMode, newMode=data.newMode, target=data.arg,
                containerStillOpen=containerStillOpen,readingStillOpen=readingStillOpen,companionStillOpen=companionStillOpen})
        end,
    },
}
