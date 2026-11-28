-- Native Hello starts a body turn even when the player approaches from behind.
-- Incidental Hello is gated separately from explicit conversation facing.
-- Dialogue uses bounded controls only while the PLAYER relay renews its lease;
-- packages, AI enable state, perception and dialogue activation stay native.
local M = {}

function M.new(actor, Actor, core, cfg, AI)
    local applied = 0
    local conversation, expiresAt, ownsControls, lastYaw = nil, 0, false, nil
    local function releaseControls()
        if ownsControls and actor.controls.yawChange == lastYaw then actor.controls.yawChange = 0 end
        ownsControls, lastYaw = false, nil
    end
    local function clearDialogue()
        conversation, expiresAt = nil, 0
        releaseControls()
    end
    local function dialogue(data)
        if data.active ~= true then
            if conversation == data.player then clearDialogue() end
            return
        end
        local now = core.getSimulationTime()
        if not cfg.dialogue.enabled or type(data.expiresAt) ~= 'number' or data.expiresAt <= now then return end
        conversation = data.player
        expiresAt = math.min(data.expiresAt, now + cfg.dialogue.leaseSeconds)
    end
    local function faceDialogue(dt, blocked)
        if not conversation then releaseControls(); return end
        local player = conversation
        if not cfg.dialogue.enabled or core.getSimulationTime() >= expiresAt
            or not player:isValid() or not player.enabled or not actor.enabled
            or Actor.isDead(player) or Actor.isDead(actor)
            or not actor.cell or not player.cell or not actor.cell:isInSameSpace(player) then
            clearDialogue()
            return
        end
        -- Real threats and existing observer control owners keep priority.
        if blocked or not Actor.canMove(actor) or AI.isFleeing()
            or #AI.getTargets('Combat') > 0 or #AI.getTargets('Pursue') > 0 then
            releaseControls()
            return
        end
        local p, a = player.position, actor.position
        local dx, dy = p.x - a.x, p.y - a.y
        if dx == 0 and dy == 0 then releaseControls(); return end
        local angle = (math.atan2(dx, dy) - actor.rotation:getYaw() + math.pi) % (2 * math.pi) - math.pi
        local step = math.rad(cfg.dialogue.turnDegreesPerSecond) * dt
        lastYaw = math.abs(angle) <= math.rad(cfg.dialogue.finishAngleDegrees)
            and 0 or math.max(-step, math.min(step, angle))
        actor.controls.movement = 0
        actor.controls.sideMovement = 0
        actor.controls.yawChange = lastYaw
        ownsControls = true
    end
    local function setOffset(stat, offset)
        if offset == applied then return end
        stat.modifier = stat.modifier - applied + offset
        applied = offset
    end
    local function release()
        if applied ~= 0 then setOffset(Actor.stats.ai.hello(actor), 0) end
    end
    local function update(player)
        if not cfg.enabled or not player or not player:isValid() or not player.enabled
            or not actor.enabled or Actor.isDead(actor) or Actor.isDead(player)
            or not actor.cell or not player.cell or not actor.cell:isInSameSpace(player) then
            release()
            return
        end

        local stat = Actor.stats.ai.hello(actor)
        -- Undo only our modifier when reading the source, including quest changes
        -- to base Hello and additive modifiers from other owners during the gate.
        local source = stat.base + stat.modifier - applied
        local reach = math.max(0, source) * core.getGMST('iGreetDistanceMultiplier')
        local p, a = player.position, actor.position
        local dx, dy, dz = p.x - a.x, p.y - a.y, p.z - a.z
        local horizontal = math.sqrt(dx * dx + dy * dy)
        if source <= 0 or dx * dx + dy * dy + dz * dz > reach * reach or horizontal == 0 then
            release()
            return
        end
        local yaw = actor.rotation:getYaw()
        local forward = (dx * math.sin(yaw) + dy * math.cos(yaw)) / horizontal
        local front = forward > math.cos(math.rad(cfg.frontHalfAngleDegrees))
        setOffset(stat, front and 0 or -source)
    end
    return {
        update = update,
        silence = function()
            clearDialogue()
            local stat=Actor.stats.ai.hello(actor)
            setOffset(stat,-math.max(0,stat.base+stat.modifier-applied))
        end,
        release = release,
        dialogue = dialogue,
        faceDialogue = faceDialogue,
        clearDialogue = clearDialogue,
        ownsDialogueControls = function() return ownsControls end,
        save = function() return applied end,
        -- The stat modifier is already in the current-version engine save.
        -- Reconcile on the next update; do not apply the saved offset twice.
        recover = function(value) clearDialogue(); applied = tonumber(value) or 0 end,
    }
end

return M
