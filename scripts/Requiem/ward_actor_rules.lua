-- Shared actor anatomy for Ward/Mirror owners. Lifetime/activation permissions
-- belong to the owning local/global scripts, not this classification helper.
local types=require('openmw.types')
local M={}
local function instance(kind,actor)
    if not kind or not actor then return false end
    local ok,value=pcall(function()
        return actor.type==kind or (type(kind.objectIsInstance)=='function' and kind.objectIsInstance(actor))
    end)
    return ok and value==true
end
function M.isPlayer(actor)return instance(types.Player,actor)end
function M.isHumanoidCreature(actor)
    if not instance(types.Creature,actor) then return false end
    local ok,record=pcall(types.Creature.record,actor)
    -- Native category Daedra/Undead is not anatomy: armed Dremora and skeletons
    -- can be bipeds too. Generated/third-party records retain the same flag.
    return ok and record~=nil and record.isBiped==true
end
function M.isEligible(actor)
    return M.isPlayer(actor) or instance(types.NPC,actor) or M.isHumanoidCreature(actor)
end
return M
