-- Identity and clock of the one scheduled resident. Furniture geometry lives in bed_motion.
local core = require('openmw.core')
local util = require('openmw.util')
local cfg = require('scripts.Requiem.balance_config').nightRest
local M = {}
function M.isResident(api, actor)
    if actor.recordId ~= cfg.resident then return false end
    local placed = api.getObjectByFormId(core.getFormId('Morrowind.esm', cfg.residentIndex))
    return placed and placed.id == actor.id
end
function M.atHome(actor)
    return actor.cell and actor.cell.name:lower() == cfg.cell
end
function M.night()
    local hours = core.getGameTime() / 3600
    local hour = hours % 24
    if hour >= cfg.bedtimeHour then return math.floor(hours / 24) end
    if hour < cfg.wakeHour then return math.floor(hours / 24) - 1 end
end
function M.findBed(api, actor)
    if not M.atHome(actor) then return end
    local bed = api.getObjectByFormId(core.getFormId('Morrowind.esm', cfg.bedIndex))
    if bed and bed:isValid() and bed.enabled and bed.recordId == cfg.bed and M.atHome(bed)
        and bed.owner.recordId == cfg.resident then return bed end
end
function M.point(bed, offset)
    return bed.position + bed.rotation * util.vector3(offset[1], offset[2], offset[3])
end
return M
