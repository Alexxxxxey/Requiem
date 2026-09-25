-- Morrowind Requiem v0.96z81h
-- Per-record disenchant policy overrides.
-- Add explicit exceptions here as vanilla/TD/OAAB enchanted equipment is audited.

local M = {}

-- Schema:
-- [recordId] = {
--   disenchantable = true/false,
--   teaches = 'archetype_key' or {'key1','key2'},
--   reason = 'optional-debug-reason',
-- }
local overrides = {
    -- Intentionally starts sparse. Generic safety rules below protect obvious
    -- artifacts/quest/script items until they are explicitly audited.
}

local function lower(v) return string.lower(tostring(v or '')) end

function M.get(recordId)
    return overrides[lower(recordId)]
end

function M.looksUnique(recordId)
    local id = lower(recordId)
    if id == '' then return false end
    if id:find('_unique', 1, true) then return true end
    if id:find('[unique]', 1, true) then return true end
    if id:find('artifact', 1, true) then return true end
    return false
end

function M.defaultPolicy(recordId, record)
    local explicit = M.get(recordId)
    if explicit then return explicit end

    local script = record and tostring(record.mwscript or '') or ''
    if script ~= '' then
        return { disenchantable=false, reason='script-sensitive' }
    end
    if M.looksUnique(recordId) then
        return { disenchantable=false, reason='unique-or-quest-id' }
    end
    return { disenchantable=true, reason='generic-safe' }
end

M.overrides = overrides
return M
