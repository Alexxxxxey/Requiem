-- Character-owned keyboard chords. No engine input or favorite state is stored here.
local M = {}

function M.chord(event)
    -- Native onKeyPress supplies read-only KeyEvent userdata, not a Lua table.
    -- Copy its public fields; never retain the event in current-save bindings.
    local kind = type(event)
    if kind ~= 'table' and kind ~= 'userdata' then return nil end
    local ok, code, ctrl, shift, alt, super = pcall(function()
        return event.code, event.withCtrl, event.withShift, event.withAlt, event.withSuper
    end)
    if not ok then return nil end
    if type(code) ~= 'number' or code ~= code or code <= 0 or code == math.huge
        or code ~= math.floor(code) or super == true then return nil end
    return {code=code, ctrl=ctrl == true, shift=shift == true, alt=alt == true}
end

local function stored(value)
    if type(value) ~= 'table' then return nil end
    return M.chord({code=value.code, withCtrl=value.ctrl, withShift=value.shift, withAlt=value.alt,
        withSuper=value.super})
end
local function identity(value)
    return value and string.format('%d:%s:%s:%s', value.code,
        tostring(value.ctrl), tostring(value.shift), tostring(value.alt))
end
local function validId(id)
    return type(id) == 'string' and (id:match('^item:.+') or id:match('^spell:.+')) ~= nil
end

function M.label(chord, keyName)
    if not chord then return nil end
    local parts = {}
    if chord.ctrl then parts[#parts+1] = 'Ctrl' end
    if chord.alt then parts[#parts+1] = 'Alt' end
    if chord.shift then parts[#parts+1] = 'Shift' end
    parts[#parts+1] = keyName(chord.code)
    return table.concat(parts, '+')
end

function M.new()
    local values, api = {}, {}
    function api.get(id) return stored(values[id]) end
    function api.find(event)
        local key = identity(M.chord(event))
        if not key then return nil end
        for id, chord in pairs(values) do if identity(chord) == key then return id end end
    end
    function api.assign(id, event)
        local chord = M.chord(event)
        if not validId(id) or not chord then return false, 'invalid' end
        local owner = api.find(event)
        if owner then values[owner] = nil end
        if owner ~= id then values[id] = chord end
        return true
    end
    function api.clear(id) values[id] = nil end
    function api.save()
        local out = {}
        for id, value in pairs(values) do out[id] = stored(value) end
        return out
    end
    function api.load(data, reserved)
        values = {}
        if type(data) ~= 'table' then return end
        local ids, used = {}, {}
        for id in pairs(data) do if validId(id) then ids[#ids+1] = id end end
        table.sort(ids)
        for _, id in ipairs(ids) do
            local chord = stored(data[id])
            local key = identity(chord)
            if key and not used[key] and not (reserved and reserved[chord.code]) then
                values[id], used[key] = chord, true
            end
        end
    end
    return api
end

return M
