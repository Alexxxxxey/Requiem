---@omw-context player npc
-- Shared native jump adapter: ordinary mobility effects + one pending player charge.
-- The engine performs the jump and confirms its execution
-- through Acrobatics_Jump; we neither set jump input nor move the actor.
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local debug = require('scripts.Requiem.debug_log')
local balance = require('scripts.Requiem.balance_config')
local rules = require('scripts.Requiem.jump_charge_rules')
local mobility = require('scripts.Requiem.mobility_load')
local scrollRules = require('scripts.Requiem.channel_scroll_rules')
local pure = require('scripts.Requiem.pure_bonuses')
local Actor, NPC, Player = types.Actor, types.NPC, types.Player
local cfg = balance.jumpCharge
local spellId = 'requiem_alt_jump'
local charge, applied = nil, 0
local sprintApproach=0
local function log(text)
    if debug.enabled() then debug.print('[Requiem:Jump] '..text) end
end
local function effect(id)
    local e = Actor.activeEffects(self):getEffect(id)
    return e and e.magnitude or 0
end
local function setMagnitude(value)
    if value == applied then return true end
    local ok = pcall(function() Actor.activeEffects(self):modify(value-applied, 'jump') end)
    if ok then applied=value end
    return ok
end
local function clear(reason)
    if charge then log(reason..' | multiplier='..string.format('%.3f',charge.multiplier)) end
    charge=nil
    sprintApproach=0
    setMagnitude(0) -- retain applied on failure so subsequent updates retry
end
local function refresh()
    local passiveMultiplier=1+math.max(0,pure.effectMagnitude(self,'jumpHeight'))/100
    local jumpMultiplier=(charge and charge.multiplier or 1)*mobility.get(self).jumpMultiplier*passiveMultiplier
    local sprintSpeed=0
    if self.type==Player and I.RequiemMovement and not charge and jumpMultiplier==1
        and balance.movement.sprintJump.enabled then
        local speed=I.RequiemMovement.getSprintJumpSpeed()
        -- On the launch frame the native speed getter can already describe
        -- Jump while physics still reports grounded. Keep the approach speed.
        if speed<=0 or not self.controls.jump then sprintApproach=speed end
        sprintSpeed=sprintApproach
    else
        sprintApproach=0
    end
    if jumpMultiplier==1 and sprintSpeed<=0 then setMagnitude(0); return end
    -- Only expose native Jump while an ordinary ground jump is possible.
    -- Airborne/disabled movement never spends the pending charge.
    if not Actor.canMove(self) or not Actor.isOnGround(self) or Actor.isSwimming(self)
        or effect('levitate') > 0
        or (self.type==Player and (not Player.getControlSwitch(self, Player.CONTROL_SWITCH.Jumping)
        or not Player.getControlSwitch(self, Player.CONTROL_SWITCH.Controls))) then
        sprintApproach=0
        setMagnitude(0); return
    end
    local capacity = Actor.getCapacity(self)
    local enc = capacity > 0 and Actor.getEncumbrance(self)/capacity or 1
    if enc > 1 then setMagnitude(0); return end
    local acro = math.max(0,NPC.stats.skills.acrobatics(self).modified)
    local a,b = math.min(50,acro),math.max(0,acro-50)
    local exponent=core.getGMST('fJumpAcroMultiplier')
    local base=core.getGMST('fJumpAcrobaticsBase')+(a/15)^exponent+3*b*exponent
    local otherJump=math.max(0,effect('jump')-applied)
    base=base+otherJump*64
    local factor=core.getGMST('fJumpEncumbranceBase')+core.getGMST('fJumpEncumbranceMultiplier')*(1-enc)
    if self.controls.run then factor=factor*core.getGMST('fJumpRunMultiplier') end
    local fatigue=Actor.stats.dynamic.fatigue(self)
    local maximum=fatigue.base+fatigue.modifier
    local normalized=math.floor(maximum)==0 and 1 or math.max(0,fatigue.current/maximum)
    factor=factor*(core.getGMST('fFatigueBase')-core.getGMST('fFatigueMult')*(1-normalized))
    local magnitude=rules.magnitude(jumpMultiplier,base,factor)
    if sprintSpeed>0 and otherJump==0 then magnitude=rules.sprintMagnitude(sprintSpeed,base,factor) end
    if setMagnitude(magnitude) and charge then charge.armed=true end
end
local function release(id, empowered, castSource)
    if id ~= spellId then return false end
    local fromScroll = castSource ~= nil
    local scrolls, fixedHeightMultiplier
    if fromScroll then
        local def = type(castSource) == 'table' and scrollRules.byRecord(castSource.recordId)
        scrolls = I.RequiemChannelScrolls
        if not def or def.castType ~= 'release' or def.spellId ~= id
            or castSource.kind ~= 'scroll' or not scrolls
            or type(scrolls.isActiveSource) ~= 'function'
            or type(scrolls.consumeRelease) ~= 'function'
            or not scrolls.isActiveSource(castSource) then return false end
        -- A configured fixed potency still uses the same next-jump executor.
        -- Resolve it by exact scroll identity: different records may share Jump.
        fixedHeightMultiplier = def.jumpHeightMultiplier
        if fixedHeightMultiplier ~= nil and (type(fixedHeightMultiplier) ~= 'number'
            or fixedHeightMultiplier ~= fixedHeightMultiplier or fixedHeightMultiplier < 1
            or fixedHeightMultiplier == math.huge) then return false end
        empowered = false -- Consumables cannot use empowered spell power.
    end
    local skill=scrollRules.skillValue(id,castSource,function()
        return NPC.stats.skills.alteration(self).base
    end)
    local multiplier=fixedHeightMultiplier or rules.multiplier(skill,empowered)
    -- Commit the paid receipt only at the actual dispatch. A rejected source
    -- must leave an existing charge and native Jump contribution untouched.
    if fromScroll and not scrolls.consumeRelease(castSource,id) then return false end
    if charge then log(string.format('REPLACE | old=%.3f | new=%.3f',charge.multiplier,multiplier)) end
    charge={multiplier=multiplier,remaining=cfg.lifetime}
    refresh()
    log(string.format('CHARGE | skill=%.1f | empowered=%s | multiplier=%.3f | expires=%.1f',skill,tostring(empowered),multiplier,cfg.lifetime))
    if I.RequiemSpellNoise then I.RequiemSpellNoise.emitCast(id,empowered) end
    if not fromScroll and I.SkillProgression then I.SkillProgression.skillUsed('alteration',{
        useType=I.SkillProgression.SKILL_USE_TYPES.Spellcast_Success}) end
    return true
end
-- Registered after leveling (handlers run in reverse order). Observe only;
-- never return false or alter the existing Acrobatics/XP policy.
if self.type==Player then I.SkillProgression.addSkillUsedHandler(function(skill,params)
    if skill=='acrobatics' and params.useType==I.SkillProgression.SKILL_USE_TYPES.Acrobatics_Jump
        and charge and charge.armed and not Actor.isSwimming(self) and effect('levitate')<=0 then clear('CONSUME') end
end) end
local function update(dt)
    if core.isWorldPaused() then return end
    if Actor.isDead(self) then clear('DEATH'); return end
    if charge then
        charge.remaining=charge.remaining-math.max(0,dt)
        if charge.remaining<=0 then clear('EXPIRE') end
    end
    refresh()
end
return {
    interfaceName='RequiemJumpCharge',
    interface={release=release, getOwnedMagnitude=function()return applied end,
        getCharge=function()return charge and {multiplier=charge.multiplier,remaining=charge.remaining} end},
    engineHandlers={onUpdate=update, onInactive=function()clear('INACTIVE')end,
        onSave=function()return {applied=applied}end,
        onLoad=function(data)
            -- Engine restores the saved modifier. Drop transient charge and remove
            -- exactly that contribution, preserving external Jump sources.
            charge=nil;applied=tonumber(data and data.applied) or 0;setMagnitude(0)
        end},
}
