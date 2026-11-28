---@omw-context local
-- Attached only to the five named actors from the gated weapon poison fixture.
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local cfg = require('scripts.Requiem.balance_config').alchemyPoison.testFixture
local Actor = types.Actor
local current, pending, fighting
local owned = {resistpoison=0, weaknesstopoison=0}
local function definition(id)
    for _, def in ipairs(cfg.scenarios) do if def.id==id then return def end end
end
local function magnitude(effects, id)
    local effect = effects:getEffect(id)
    return effect and (tonumber(effect.magnitude) or 0) or 0
end
local function removeCombat()
    I.AI.removePackages('Combat'); I.AI.removePackages('Pursue')
end
local function reset()
    for _, key in ipairs({'health','fatigue','magicka'}) do
        local stat = Actor.stats.dynamic[key](self)
        stat.base=cfg[key]; stat.current=cfg[key] + (tonumber(stat.modifier) or 0)
    end
    local active = Actor.activeSpells(self)
    local ids = {}
    for _, spell in pairs(active) do
        if spell.temporary == true and spell.activeSpellId then ids[#ids+1]=spell.activeSpellId end
    end
    for _, id in ipairs(ids) do active:remove(id) end
end
local function configure(data)
    if cfg.enabled ~= true then return end
    local def = definition(data and data.scenario)
    if not def then return end
    if current ~= def.id then
        current=def.id; fighting=false; reset(); removeCombat()
        for _, id in ipairs({'shortblade','marksman'}) do types.NPC.stats.skills[id](self).base=cfg.combatSkill end
    end
    pending=true
end
local function reconcileResistance(def)
    local effects = Actor.activeEffects(self)
    -- Normalize two independent sources, including later racial/END updates.
    -- Never refill Health while measuring poison damage.
    for _, id in ipairs({'weaknesstopoison','resistpoison'}) do
        local desired = id=='resistpoison' and def.resistance or 0
        local delta=desired-magnitude(effects,id)
        if math.abs(delta)>0.000001 then effects:modify(delta,id); owned[id]=owned[id]+delta end
    end
    return magnitude(effects,'resistpoison')-magnitude(effects,'weaknesstopoison')
end
local function onUpdate()
    local def = definition(current)
    if cfg.enabled ~= true then
        if current then
            local effects=Actor.activeEffects(self)
            for id, delta in pairs(owned) do if delta~=0 then effects:modify(-delta,id); owned[id]=0 end end
            removeCombat(); current=nil
        end
        return
    end
    if not def then return end
    local resistance=reconcileResistance(def)
    Actor.stats.ai.fight(self).base=cfg.fight
    Actor.stats.ai.flee(self).base=cfg.flee
    Actor.stats.ai.alarm(self).base=cfg.alarm
    if not fighting then removeCombat() end
    if not pending then return end
    local equipment=Actor.getEquipment(self)
    local slot=Actor.EQUIPMENT_SLOT
    local inv=Actor.inventory(self)
    if def.weaponId and (not equipment[slot.CarriedRight] or equipment[slot.CarriedRight].recordId~=def.weaponId) then
        equipment[slot.CarriedRight]=inv:find(def.weaponId)
        if not equipment[slot.CarriedRight] then return end
        if def.ammoId then equipment[slot.Ammunition]=inv:find(def.ammoId) end
        Actor.setEquipment(self,equipment)
        return -- wait for native equipment confirmation in the next frame
    end
    if def.ammoId and (not equipment[slot.Ammunition] or equipment[slot.Ammunition].recordId~=def.ammoId) then
        equipment[slot.Ammunition]=inv:find(def.ammoId)
        if not equipment[slot.Ammunition] then return end
        Actor.setEquipment(self,equipment); return
    end
    if math.abs(resistance-def.resistance)>0.000001 then return end
    pending=nil
    core.sendGlobalEvent('RequiemWeaponPoisonTestActorReady',{actor=self.object,resistance=resistance})
end
return {
    interfaceName='RequiemWeaponPoisonTestActor',
    interface={
        -- Only the configured test fixture owns this combat restriction.
        isPassive=function()
            return cfg.enabled == true and definition(current) ~= nil and fighting ~= true
        end,
    },
    eventHandlers={
        RequiemWeaponPoisonTestConfigure=configure,
        RequiemWeaponPoisonTestReset=function() if current then reset() end end,
        RequiemWeaponPoisonTestCombat=function(data)
            if cfg.enabled~=true or not definition(current) or not definition(current).weaponId then return end
            fighting=data.start==true
            if fighting then I.AI.startPackage({type='Combat',target=data.target,cancelOther=true}) else removeCombat() end
        end,
    },
    engineHandlers={
        onUpdate=onUpdate,
        onSave=function() return {scenario=current,owned=owned,fighting=fighting,pending=pending} end,
        onLoad=function(data)
            data=data or {}; current=data.scenario; owned=data.owned or {resistpoison=0,weaknesstopoison=0}
            fighting=data.fighting; pending=data.pending
        end,
    },
}
