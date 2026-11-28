---@omw-context global
-- Helper of the cumulative starter. A saved grant is never replenished.
local world = require('openmw.world')
local types = require('openmw.types')
local cfg = require('scripts.Requiem.balance_config').channelScrolls
local rules = require('scripts.Requiem.channel_scroll_rules')
local provisioned = {}
local M = {}

function M.setup(player)
    local test = cfg.testBootstrap or {}
    if cfg.enabled ~= true or test.enabled ~= true then return end
    if not player or not player:isValid() then return end
    local inventory = types.Actor.inventory(player)
    local function grant(id, desiredCount)
        local count = math.max(0, math.floor(tonumber(desiredCount) or 0))
        if not provisioned[id] then
            local missing = count - inventory:countOf(id)
            if missing > 0 then world.createObject(id, missing):moveInto(inventory) end
            provisioned[id] = true
        end
    end
    for _, def in ipairs(rules.definitions()) do grant(def.recordId, test.count) end
    local originals = cfg.originalReplacements or {}
    local originalTest = originals.testBootstrap or {}
    if originals.enabled == true and originalTest.enabled == true then
        for _, def in ipairs(rules.recordDefinitions()) do
            -- Respect school gates; Icarian is already a canonical entry.
            if def.originalRecordId then grant(def.recordId, originalTest.count) end
        end
        for _, id in ipairs(originalTest.nativeRecordIds or {}) do grant(id, originalTest.count) end
    end
end
function M.save()
    local grants = {}
    for id, granted in pairs(provisioned) do grants[id] = granted end
    return {provisioned = grants}
end
function M.load(data)
    provisioned = {}
    local grants = type(data) == 'table' and data.provisioned
    if type(grants) == 'table' then
        for id, granted in pairs(grants) do
            if granted == true then provisioned[id] = true end
        end
    end
end
function M.newGame() provisioned = {} end
return M
