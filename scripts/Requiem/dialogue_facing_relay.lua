-- Called by the existing dialogue-service PLAYER host. Only an actual Dialogue
-- UI entry supplies the interlocutor; aiming/activation/pickpocket cannot do so.
local M = {}
local EVENT = 'RequiemDialogueFacing'

function M.new(player, types, core, UI, cfg)
    local target, nextRefresh = nil, 0
    local function valid(actor)
        return actor and actor:isValid() and actor.enabled and types.NPC.objectIsInstance(actor)
            and actor ~= player and not types.Actor.isDead(actor)
            and player.cell and actor.cell and actor.cell:isInSameSpace(player)
    end
    local function clear()
        if target and target:isValid() then
            target:sendEvent(EVENT, {player=player.object, active=false})
        end
        target, nextRefresh = nil, 0
    end
    local function hasDialogue()
        for _, mode in ipairs(UI.modes) do
            if mode == 'Dialogue' then return true end
        end
        return false
    end
    local function externalOwner()
        -- UiModes already runs its own NPC dialogue controls. Leave that owner
        -- alone when either supported content entry is installed.
        return core.contentFiles.has('UiModes.omwscripts')
            or core.contentFiles.has('UiModes.omwscripts.esp')
    end
    local function update()
        if not target then return end
        if not cfg.enabled or externalOwner() or not hasDialogue() or not valid(target)
            or not player.enabled or types.Actor.isDead(player) then
            clear()
            return
        end
        local now = core.getSimulationTime()
        if now >= nextRefresh then
            target:sendEvent(EVENT, {player=player.object, active=true, expiresAt=now+cfg.leaseSeconds})
            nextRefresh = now + cfg.refreshSeconds
        end
    end
    local function changed(data)
        if type(data) ~= 'table' or UI.getMode() ~= data.newMode then return end
        if not hasDialogue() then clear(); return end
        if data.newMode == 'Dialogue' and valid(data.arg) and data.arg ~= target then
            clear()
            target = data.arg
        end
        update()
    end
    return {update=update, changed=changed, clear=clear}
end

return M
