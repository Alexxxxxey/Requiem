-- Bounded, immutable Hit-time evidence. No actor references or gameplay writes.
-- The emitter is used only for a report explicitly requested by the player.
local M = {}

local function copy(value)
    if type(value) ~= 'table' then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = copy(item) end
    return result
end
local function quote(value)
    return '"' .. value:gsub('[%z\1-\31\\"]', function(char)
        if char == '"' or char == '\\' then return '\\' .. char end
        return string.format('\\u%04x', char:byte())
    end) .. '"'
end
local function encode(value)
    local kind = type(value)
    if kind == 'string' then return quote(value) end
    if kind == 'boolean' then return tostring(value) end
    if kind == 'number' then
        if value ~= value or math.abs(value) == math.huge then return 'null' end
        return string.format('%.6f', value)
    end
    if kind ~= 'table' then return 'null' end
    local parts = {}
    if #value > 0 then
        for _, item in ipairs(value) do parts[#parts + 1] = encode(item) end
        return '[' .. table.concat(parts, ',') .. ']'
    end
    local keys = {}
    for key in pairs(value) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do parts[#parts + 1] = quote(key) .. ':' .. encode(value[key]) end
    return '{' .. table.concat(parts, ',') .. '}'
end

function M.new(cfg, clock, emit)
    local history, markSerial, lastMark, pending, awaiting = {}, 0, -math.huge, nil, {}
    local function remove(index)
        local removed = table.remove(history, index)
        if removed.contactId then awaiting[removed.contactId] = nil end
    end
    local function prune(now)
        for index = #history, 1, -1 do
            local age = now - history[index].time
            if age < 0 or age > cfg.historySeconds then remove(index) end
        end
        while #history > cfg.historyLimit do remove(1) end
        if pending and now > pending.untilTime then pending = nil end
    end
    local function dump(id, snapshot, now, afterMark)
        local header = copy(snapshot)
        header.candidates = nil
        header.mark, header.age, header.afterMark = id, now - snapshot.time, afterMark == true
        emit('[Requiem:MeleeMark] SWING ' .. encode(header))
        if snapshot.contactId and (not snapshot.result or snapshot.result.stage == 'pending-enchantment') then
            awaiting[snapshot.contactId] = id
        end
        for index, detail in ipairs(snapshot.candidates or {}) do
            emit('[Requiem:MeleeMark] CANDIDATE ' .. encode({
                mark = id, serial = snapshot.serial, index = index, evidence = detail,
            }))
        end
    end
    local api = {}
    function api.record(snapshot)
        if cfg.enabled ~= true then return end
        local now = clock()
        prune(now)
        snapshot = copy(snapshot)
        snapshot.time = now
        history[#history + 1] = snapshot
        prune(now)
        if pending and pending.serial == snapshot.serial then
            dump(pending.id, snapshot, now, true)
            pending = nil
        end
    end
    function api.mark(context)
        if cfg.enabled ~= true then return nil, 'disabled' end
        local now = clock()
        if now - lastMark < cfg.markCooldownSeconds then return nil, 'cooldown' end
        prune(now)
        local activeSerial = context and context.activeSerial
        for _, snapshot in ipairs(history) do
            if snapshot.serial == activeSerial then activeSerial = nil; break end
        end
        if #history == 0 and not activeSerial then return nil, 'empty' end
        markSerial, lastMark = markSerial + 1, now
        pending = activeSerial and {id = markSerial, serial = activeSerial,
            untilTime = now + cfg.followupSeconds} or nil
        emit('[Requiem:MeleeMark] MARK ' .. encode({mark = markSerial, time = now,
            count = #history, latestSerial = history[#history] and history[#history].serial,
            pendingSerial = activeSerial, context = context}))
        for _, snapshot in ipairs(history) do dump(markSerial, snapshot, now, false) end
        return {id = markSerial, count = #history, pendingSerial = activeSerial}
    end
    function api.resolve(result)
        if cfg.enabled ~= true or type(result) ~= 'table' or type(result.contactId) ~= 'string' then return end
        local now = clock()
        prune(now)
        for _, snapshot in ipairs(history) do
            if snapshot.contactId == result.contactId then
                if snapshot.result and snapshot.result.stage ~= 'pending-enchantment' then return end
                snapshot.result = copy(result)
                local id = awaiting[result.contactId]
                if id then
                    emit('[Requiem:MeleeMark] RESULT ' .. encode({mark = id, serial = snapshot.serial,
                        result = result}))
                    if result.stage ~= 'pending-enchantment' then awaiting[result.contactId] = nil end
                end
                return
            end
        end
    end
    function api.save() return markSerial end
    function api.load(value)
        history, pending, lastMark, awaiting = {}, nil, -math.huge, {}
        markSerial = math.max(0, math.floor(tonumber(value) or 0))
    end
    return api
end

return M
