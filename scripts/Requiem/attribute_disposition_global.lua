---@omw-context global
-- The existing actor-local attribute owner applies the player's root and
-- direct magic and targeted perfume contributions. Publish on change/activation,
-- including pause; the existing additive ledger owns the combined correction.
local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local derived = require('scripts.Requiem.derived_attributes')
local balance = require('scripts.Requiem.balance_config')
local pure = require('scripts.Requiem.pure_bonuses')
local cfg = balance.derivedAttributes.personality
local musk = balance.alchemyMvp.telvanniBugMusk
local socialActors = require('scripts.Requiem.social_actor_rules')
local cached, warned

local function snapshot()
    local player = world.players[1]
    if not player then return end
    local value = types.Actor.stats.attributes.personality(player).modified
    if type(value) ~= 'number' or value ~= value or math.abs(value) == math.huge then return end
    local supported = core.getGMST('fDispPersonalityMult') == cfg.nativeDispositionMultiplier
    if not supported and not warned then
        print('[Requiem:Attributes:ERROR] fDispPersonalityMult must be 0 for the Personality disposition curve; check the Requiem addon/load order.')
        warned = true
    end
    local effect
    if core.magic.effects.records[musk.effectId] then
        effect = types.Actor.activeEffects(player):getEffect(musk.effectId)
    end
    -- Cap by presence, not summed magnitude: even queued native drinks cannot
    -- briefly stack the relationship bonus before potion priority normalizes them.
    local muskBonus = effect and effect.magnitude > 0 and musk.dispositionBonus or 0
    local directBonus = pure.get(player, 'dispositionBonus').dispositionBonus or 0
    directBonus = math.floor(directBonus + 0.5)
    local ok, record = pcall(types.NPC.record, player)
    return { version = 2, bonus = (supported and derived.personalityDispositionPoints(value) or 0) + directBonus,
        bugMuskBonus = muskBonus, player = player,
        signature = tostring(supported)..':'..tostring(value)..':'..directBonus..':'..muskBonus..':'
            ..tostring(ok and record and record.isMale) }
end

local function send(actor, data)
    if data and types.NPC.objectIsInstance(actor) and not types.Player.objectIsInstance(actor) then
        actor:sendEvent('RequiemPlayerDispositionSnapshot', {version=2,bonus=data.bonus,
            bugMuskBonus=socialActors.oppositeSex(types.NPC,data.player,actor) and data.bugMuskBonus or 0})
    end
end

local function publish(force)
    local data = snapshot()
    if not data or not force and cached == data.signature then return end
    cached = data.signature
    for _, actor in ipairs(world.activeActors) do send(actor, data) end
end

return {
    engineHandlers = {
        onLoad = function() cached = nil; warned = nil end,
        onNewGame = function() cached = nil; warned = nil end,
        onPlayerAdded = function() publish(true) end,
        onActorActive = function(actor) send(actor, snapshot()) end,
        onUpdate = function() publish(false) end,
    },
}
