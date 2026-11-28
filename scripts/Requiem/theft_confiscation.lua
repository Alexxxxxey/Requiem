---@omw-context global
-- Reconcile a verified guard response with the actual evidence chest. Never
-- interpret an arbitrary bounty change (including PayFineThief) as a seizure.
local core = require('openmw.core')
local types = require('openmw.types')
local stolenStacks = require('scripts.Requiem.stolen_stacks')
local M = {}

local function evidenceChest(player)
    local prison = require('scripts.Requiem.intervention_destinations').prison(player)
    if prison then
        for _, item in ipairs(prison:getAll(types.Container)) do
            if item.recordId == 'stolen_goods' then return item end
        end
    end
end

local function isConfiscation(data)
    if data.type ~= 'greeting' and data.type ~= 'topic' then return false end
    local record = core.dialogue[data.type].records[data.recordId]
    for _, info in ipairs(record and record.infos or {}) do
        if info.id == data.infoId then
            local triggered = false
            for line in tostring(info.resultScript or ''):gmatch('[^\r\n]+') do
                local command = line:lower():gsub(';.*$', ''):match('^%s*(.-)%s*$')
                local first = command:match('^(%a+)')
                -- Branches/early returns would require evaluating MWScript.
                -- All official PayFine and GoToJail responses are straight-line.
                if first == 'if' or first == 'while' or first == 'return' then return false end
                if command == 'payfine' or command == 'gotojail' then triggered = true end
            end
            return triggered
        end
    end
    return false
end

local function total(victims)
    local result = 0
    for _, quantity in pairs(victims or {}) do result = result + quantity end
    return result
end

local function carried(player) return types.Actor.inventory(player) end
local function evidence(chest) return types.Container.inventory(chest) end
local function valid(object) return object and object:isValid() end

local function moveCopies(playerInventory, chestInventory, id, amount, victims)
    local candidates = {}
    for _, item in ipairs(playerInventory:findAll(id)) do
        if item.count > 0 then candidates[#candidates + 1] = item end
    end
    -- Prefer the physical copies whose pickpocket provenance survived native
    -- restacking. Ordinary native theft is tracked by record and quantity.
    stolenStacks.prioritize(candidates, victims)
    local submitted = 0
    for _, item in ipairs(candidates) do
        local take = math.min(item.count, amount - submitted)
        if take <= 0 then break end
        local portion = item
        if take < item.count then
            local ok, fragment = pcall(item.split, item, take)
            portion = ok and fragment or nil
        end
        if portion then
            local ok = pcall(portion.moveInto, portion, chestInventory)
            if ok then submitted = submitted + take
            elseif portion ~= item then portion:moveInto(playerInventory) end
        end
    end
    return submitted
end

function M.new(snapshot, consume)
    local armed, receipts = {}, {}
    local api = {}

    function api.begin(player, actor)
        if not valid(player) then return end
        armed[player.id] = nil
        if not valid(actor) or not types.NPC.objectIsInstance(actor)
            or types.Player.getCrimeLevel(player) <= 0 then return end
        local claims = snapshot(player)
        if not next(claims) then return end
        local chest = evidenceChest(player)
        if not valid(chest) then return end
        local bag, box, before = carried(player), evidence(chest), {}
        for id, victims in pairs(claims) do
            local quantity = bag:countOf(id)
            if quantity > 0 then
                before[id] = {bag=quantity, box=box:countOf(id), claim=total(victims)}
            end
        end
        if next(before) then armed[player.id] = {actor=actor, chest=chest, before=before} end
    end

    function api.response(data)
        local player = data and data.player
        local session = valid(player) and armed[player.id]
        if not session or not valid(data.actor) or data.actor.id ~= session.actor.id
            or not isConfiscation(data) then return end
        armed[player.id] = nil
        local chest = session.chest
        if not valid(chest) or types.Player.getCrimeLevel(player) ~= 0
            or not types.Lockable.isLocked(chest) or types.Lockable.getLockLevel(chest) ~= 50 then return end
        local bag, box, claims = carried(player), evidence(chest), snapshot(player)
        local previous = #receipts
        for id, old in pairs(session.before) do
            local inBag, inBox = bag:countOf(id), box:countOf(id)
            local took = old.bag - inBag
            -- The stock private stolen map moves its copies first. Accept
            -- only matching transfers on both sides; ambiguous data is inert.
            if took >= 0 and took == inBox - old.box and claims[id] then
                local claim = math.min(old.claim, total(claims[id]), old.bag)
                local paid = math.min(took, claim)
                if paid > 0 then consume(player, id, paid) end
                local amount = math.min(inBag, claim - paid)
                if amount > 0 then
                    local submitted = moveCopies(bag, box, id, amount, claims[id])
                    if submitted > 0 then
                        receipts[#receipts + 1] = {player=player, chest=chest, id=id,
                            bag=inBag, box=inBox, submitted=submitted, confirmed=0, checks=0}
                    end
                end
            end
        end
        if #receipts > previous then core.sendGlobalEvent('RequiemTheftConfiscationReceipt') end
    end

    function api.update()
        for i = #receipts, 1, -1 do
            local ticket = receipts[i]
            if valid(ticket.player) and valid(ticket.chest) then
                local lost = ticket.bag - carried(ticket.player):countOf(ticket.id)
                local gained = evidence(ticket.chest):countOf(ticket.id) - ticket.box
                if lost == gained and lost > ticket.confirmed and lost <= ticket.submitted then
                    consume(ticket.player, ticket.id, lost - ticket.confirmed)
                    ticket.confirmed = lost
                end
                if ticket.confirmed == ticket.submitted then
                    table.remove(receipts, i)
                else
                    ticket.checks = ticket.checks + 1
                    if ticket.checks >= 3 then table.remove(receipts, i) end
                end
            else table.remove(receipts, i) end
        end
    end

    function api.save() return {armed=armed, receipts=receipts} end
    function api.load(saved)
        armed = saved and saved.armed or {}
        receipts = saved and saved.receipts or {}
        if #receipts > 0 then core.sendGlobalEvent('RequiemTheftConfiscationReceipt') end
    end
    return api
end
return M
