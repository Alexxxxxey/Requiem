---@omw-context global
-- Watch native Container transfers only. The Requiem chest owner has explicit receipts.
-- Mirror only an observed transfer from an owned chest into this player's bags
-- for the Requiem merchant ledger. An unrelated inventory increase is not theft.
local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local candidate, active, lastPoll, overlay
local gold = {gold_001=true,gold_005=true,gold_010=true,gold_025=true,gold_100=true}

local function targetAvailable(player, chest)
    return player and chest and player:isValid() and chest:isValid()
        and types.Player.objectIsInstance(player) and types.Container.objectIsInstance(chest)
        and chest.enabled and not chest.parentContainer and player.cell and chest.cell
        and player.cell:isInSameSpace(chest)
end

local function stacks(inventory, include, previous)
    local counts = {}
    for _, item in ipairs(inventory:getAll()) do
        local id = item.recordId
        if item.count > 0 and not gold[id] and (not include or include[id] or previous[id]) then
            local data = types.Item.itemData(item)
            local group = counts[id]
            if not group then group={}; counts[id]=group end
            group[item.id] = {count=item.count, variant=table.concat({
                tostring(data.condition), tostring(data.enchantmentCharge), tostring(data.soul)}, '\t')}
        end
    end
    return counts
end

local function snapshot(player, chest, previous)
    local inventory = types.Container.content(chest)
    -- getAll enumerates the current store. Before its first native open this
    -- can contain only fixed stock. Do not resolve a leveled container here.
    local source = stacks(inventory)
    return {source=source, bags=stacks(types.Actor.inventory(player),source,previous or {})}
end

-- Only unidirectional changes for this record within each inventory: moving a
-- stack while another same-record stack changes condition/charge is ambiguous.
local function increases(before, after)
    local changes = {}
    for id, old in pairs(before or {}) do
        local current = after and after[id]
        if not current or old.variant ~= current.variant or old.count > current.count then return nil end
    end
    for id, current in pairs(after or {}) do
        local old = before and before[id]
        local added = current.count - (old and old.count or 0)
        if added > 0 then changes[current.variant] = (changes[current.variant] or 0) + added end
    end
    return changes
end

local function reconcile(row, after)
    local before = row.snapshot
    -- Advance before publishing so the same paired delta cannot be credited on
    -- both the final update and a delayed UiModeChanged/Take All notification.
    row.snapshot = after
    if not before or not after then return end
    for id, previousSource in pairs(before.source) do
        local taken = increases(after.source[id], previousSource)
        if taken and next(taken) then
            local received = increases(before.bags[id], after.bags[id])
            local quantity, match = 0, received ~= nil
            if received then
                for variant, count in pairs(taken) do
                    if received[variant] ~= count then match=false;break end
                    quantity=quantity+count
                end
                for variant in pairs(received) do if not taken[variant] then match=false;break end end
            end
            if match and quantity > 0 then I.RequiemTheft.record(row.player,id,row.victim,quantity) end
        end
    end
end

local function readSession(player, chest)
    if not targetAvailable(player,chest) then return end
    local owner = I.RequiemTheft
    local victim = owner and owner.victimFor(player,chest)
    if not victim then return end
    return {player=player,chest=chest,victim=victim,snapshot=snapshot(player,chest),time=core.getRealTime()}
end

local function observe(row)
    if not row or not targetAvailable(row.player,row.chest) then return false end
    local owner = I.RequiemTheft
    if not owner or owner.victimFor(row.player,row.chest) ~= row.victim then return false end
    reconcile(row,snapshot(row.player,row.chest,row.snapshot and row.snapshot.source))
    return true
end

local function activated(chest, player)
    -- The presence of a later native Container mode authenticates an actual
    -- opening. Lock interactions, traps and custom activators alone never count.
    candidate = nil
    local ok, row = pcall(readSession,player,chest)
    if ok then candidate=row end
    -- Returning nil preserves every other handler and standard engine activation.
end

local function finish()
    if active then pcall(observe,active) end
    active=nil
end

local function modeChanged(data)
    if not data or not data.player or not data.player:isValid() or not types.Player.objectIsInstance(data.player) then return end
    if overlay then
        if data.containerStillOpen and (not data.target or data.target == overlay.chest) then return end
        if data.newMode == 'Container' and data.target == overlay.chest then return end
        overlay = nil
    end
    -- The paired tables cover an already open native Container. Its target and
    -- pre-transfer baseline survive the overlay and the targetless pop back to
    -- it, including a native quick transfer before the next observer poll.
    if active and data.containerStillOpen and (data.newMode ~= 'Container' or not data.target) then return end
    if data.newMode ~= 'Container' then
        if active then finish() end
        if data.oldMode=='Container' then candidate=nil end
        return
    end
    local chest = data.target
    if not targetAvailable(data.player,chest) then finish();candidate=nil;return end
    if active and active.chest==chest and active.player==data.player then return end
    finish()
    local pending=candidate
    candidate=nil
    if pending and pending.chest==chest and pending.player==data.player and core.getRealTime()-pending.time<=2 then
        active=pending
        local ok, keep=pcall(observe,active)
        if not ok or not keep then active=nil end
    else
        -- A scripted direct open has no pre-activation snapshot. Establish the
        -- first baseline now; changes preceding it cannot establish provenance.
        local ok,row=pcall(readSession,data.player,chest)
        if ok then active=row end
    end
    lastPoll=core.getRealTime()
end

local function update()
    if not active and not candidate then return end
    local now=core.getRealTime()
    if candidate and now-candidate.time>2 then candidate=nil end
    if not active or now-lastPoll<0.2 then return end
    lastPoll=now
    local ok, keep=pcall(observe,active)
    if not ok or not keep then active=nil end
end

local function sampleBeforeNextAction(player)
    if active and active.player==player then
        local ok,keep=pcall(observe,active)
        if not ok or not keep then active=nil end
    end
end

local function reset() candidate,active,lastPoll,overlay=nil,nil,0,nil end
I.Activation.addHandlerForType(types.Container,activated)
return {
    interfaceName='RequiemContainerTheftObserver',
    interface={beforeReplacement=sampleBeforeNextAction},
    engineHandlers={onInit=reset,onLoad=reset,onUpdate=update},
    eventHandlers={
        RequiemTheftContainerMode=modeChanged,
        RequiemChestOpened=function(data)
            if not targetAvailable(data.player,data.chest) then return end
            finish()
            candidate=nil
            overlay={player=data.player,chest=data.chest,session=data.session}
        end,
        RequiemChestClosed=function(data)
            if not overlay or overlay.session~=data.session or overlay.player~=data.player then return end
            overlay=nil
        end,
    },
}
