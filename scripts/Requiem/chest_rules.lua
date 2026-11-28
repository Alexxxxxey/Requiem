local types = require('openmw.types')
local core = require('openmw.core')
local M = {}
local function nonempty(value) return value ~= nil and value ~= '' end
local function scripted(object)
    return nonempty(object.globalVariable) or nonempty(object.type.record(object).mwscript)
end

function M.isCorpse(target)
    return types.Actor.objectIsInstance(target) and types.Actor.isDead(target)
end

-- An MWScript may intercept activation. During the death animation OpenMW
-- also decides whether this profile permits looting yet.
function M.simpleCorpse(target)
    if not M.isCorpse(target) or not types.Actor.isDeathFinished(target) then return false end
    local id=target.type.record(target).mwscript
    if not nonempty(id) then return true end
    -- Many NPC scripts only store dialogue state (e.g. localState). They do
    -- not intercept activation. Unavailable source must stay engine-owned.
    local script=core.mwscripts.records[id]
    return script~=nil and nonempty(script.text) and not script.text:lower():find('onactivate',1,true)
end

function M.canInspect(target, mode)
    if mode == 'Companion' then return types.Actor.objectIsInstance(target) and not types.Actor.isDead(target) end
    return types.Container.objectIsInstance(target) or M.isCorpse(target)
end

function M.isAccessible(target, mode)
    if mode == 'Companion' then return M.canInspect(target, mode) end
    if types.Container.objectIsInstance(target) then
        return not types.Container.isLocked(target) and not types.Container.getTrapSpell(target)
    end
    return M.isCorpse(target)
end

function M.inventory(target)
    if types.Container.objectIsInstance(target) then return types.Container.inventory(target) end
    return types.Actor.inventory(target)
end

-- Matches OpenMW's itemTaken permission on the source object. Only GLOBAL
-- can read a quest's current MWScript variable; both contexts can check rank.
function M.needsTheftPermission(source)
    return nonempty(source.globalVariable) and not M.isCorpse(source) and source.recordId ~= 'stolen_goods'
        and (nonempty(source.owner.recordId) or nonempty(source.owner.factionId))
end

function M.takingIsTheft(player, source, released)
    if M.isCorpse(source) then return false end
    if source.recordId == 'stolen_goods' then return true end
    if released then return false end
    local owner = source.owner.recordId
    if nonempty(owner) and owner ~= player.recordId then return true end
    local faction = source.owner.factionId
    if not nonempty(faction) then return false end
    local ok, rank = pcall(types.NPC.getFactionRank, player, faction)
    return not ok or rank < (source.owner.factionRank or 1)
end

-- Only these containers can take the ordinary, immediate open route. Organic
-- meshes may harvest, a key may unlock/disarm, and scripts own their activation.
function M.simpleOpening(chest)
    return chest.recordId ~= 'stolen_goods' and not chest.type.record(chest).isOrganic
        and not scripted(chest) and not types.Container.isLocked(chest)
        and not types.Container.getTrapSpell(chest)
end

-- The real activation already admits exceptionally large or distant
-- containers (including Telekinesis). Don't extend that reach after opening.
function M.reach(player, chest)
    return math.max(core.getGMST('iMaxActivateDist'), (player.position-chest.position):length())
end

return M
