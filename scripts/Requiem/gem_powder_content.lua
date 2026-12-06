---@omw-context load
-- Stable Requiem ingredient IDs; forge outputs survive ordinary save/load.
-- Requiem-owned coloured visuals retain the TD flour geometry.
-- Original installed third-party assets are not modified.
print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local content = require('openmw.content')
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.crafting.gemPowders
local catalog = require('scripts.Requiem.gem_powder_catalog')
local L = core.l10n('Requiem')
local TAG = '[Requiem:GemPowders] '

local function onContentFilesLoaded()
    -- Bonemeal has no script and retains normal Ingredient Use routing until
    -- the later ingredient authority replaces its native array with an inert
    -- marker. Appearance uses packaged Requiem assets, independent of source
    -- records' appearance. See THIRD_PARTY_LICENSES/GemPowderVisuals.txt.
    local template = content.ingredients.records['ingred_bonemeal_01']
    if cfg.enabled and not template then error(TAG .. 'missing base-game bonemeal template') end
    local count = math.max(1, math.floor(tonumber(cfg.yield) or 1))
    local weight = math.max(0, tonumber(cfg.portionWeight) or 0)
    local created, missing = 0, 0
    for _, row in ipairs(catalog.powders) do
        local input = content.ingredients.records[row.inputId]
        if input then
            local stem = 'Requiem/gems/' .. row.key
            local value = math.max(0, tonumber(input.value) or 0)
            content.ingredients.records[row.flawlessId] = {
                template = input, name = L(row.flawlessNameKey),
                model = 'meshes/' .. stem .. '_flawless.nif',
                icon = 'icons/' .. stem .. '_flawless.png',
                value = math.floor(value * balance.crafting.gemstoneQuality.flawlessValueMultiplier),
            }
            content.ingredients.records[row.inputId] = {
                template = input, name = L(row.inputNameKey),
                model = 'meshes/' .. stem .. '_regular.nif',
                icon = 'icons/' .. stem .. '_regular.png',
            }
            if cfg.enabled then
                content.ingredients.records[row.resultId] = {
                    template = template,
                    name = L(row.nameKey),
                    model = 'meshes/Requiem/gem_powder_' .. row.key .. '.nif',
                    icon = 'icons/Requiem/gem_powder_' .. row.key .. '.png',
                    weight = weight,
                    value = math.floor(value / count),
                }
            end
            created = created + 1
        else
            missing = missing + 1
            if requiemDebugEnabled() then print(TAG .. 'SKIP | missing gem=' .. row.inputId) end
        end
    end
    if requiemDebugEnabled() then
        print(string.format('%sREADY | gemstonePairs=%d | unavailableGems=%d | yield=%d | visual=Requiem gemstone colours',
            TAG, created, missing, count))
    end
end

return {engineHandlers = {onContentFilesLoaded = onContentFilesLoaded}}
