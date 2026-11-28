-- One target-owned Healing Aura family for Self and Touch delivery.
local core=require('openmw.core')
local types=require('openmw.types')
local healing=require('scripts.Requiem.restoration_healing')
local cfg
local function definitions()
    if not cfg then cfg=require('scripts.Requiem.balance_config').restorationHealing end
    return cfg
end
local M={}

function M.definition(spellId)
    for _,def in pairs(definitions()) do
        if type(def)=='table' and def.family=='restorationHealingAura'
            and (def.spellId==spellId or def.touchSpellId==spellId) then return def end
    end
end

function M.sources(actor)
    local result={}
    local active=types.Actor.activeSpells(actor)
    if not active then return result end
    for _,entry in pairs(active) do
        if type(entry)=='table' or type(entry)=='userdata' then
            local def=M.definition(entry.id)
            if def then result[#result+1]={entry=entry,definition=def} end
        end
    end
    return result
end

function M.source(actor,spellId)
    for _,item in ipairs(M.sources(actor)) do
        if item.entry.id==spellId then return item.entry end
    end
end

function M.strongerSource(actor,strength)
    for _,item in ipairs(M.sources(actor)) do
        if item.definition.familyStrength>strength then return item.entry end
    end
end

function M.new(actor,onChanged)
    local state
    local function changed()if onChanged then onChanged() end end
    local function stop(removeSource)
        if not state then return end
        local old=state
        state=nil
        if removeSource then
            local entry=M.source(actor,old.spellId)
            if entry and entry.activeSpellId then
                types.Actor.activeSpells(actor):remove(entry.activeSpellId)
            end
        end
        changed()
    end
    local function applied(spellId,power)
        local def=M.definition(spellId)
        if not def or not healing.canReceiveHealing(actor) or types.Actor.isDead(actor)
            or M.strongerSource(actor,def.familyStrength) then return false end
        power=power or {}
        state={spellId=spellId,strength=def.familyStrength,
            healthPerSecond=def.healthPerSecond*(tonumber(power.healingMultiplier) or 1),
            respiteEnabled=power.respiteEnabled==true,
            remaining=def.durationSeconds,sourceGrace=.5}
        changed()
        return true
    end
    local function update(dt)
        if not state or (core.isWorldPaused and core.isWorldPaused()) then return end
        if types.Actor.isDead(actor) or not healing.canReceiveHealing(actor) then
            stop(true);return
        end
        local elapsed=math.max(0,tonumber(dt) or 0)
        if not M.source(actor,state.spellId) then
            state.sourceGrace=math.max(0,(state.sourceGrace or 0)-elapsed)
            if state.sourceGrace<=0 then stop(false) end
            return
        end
        state.sourceGrace=0
        elapsed=math.min(elapsed,state.remaining)
        state.remaining=state.remaining-elapsed
        healing.apply(actor,state.healthPerSecond*elapsed,state.respiteEnabled)
        if state.remaining<=0 then stop(true) end
    end
    local function load(saved)
        state=nil
        local def=type(saved)=='table' and M.definition(saved.spellId)
        if def and (tonumber(saved.remaining) or 0)>0
            and tonumber(saved.healthPerSecond) and type(saved.respiteEnabled)=='boolean' then
            state={spellId=saved.spellId,strength=def.familyStrength,
                healthPerSecond=tonumber(saved.healthPerSecond),
                respiteEnabled=saved.respiteEnabled,
                remaining=math.min(def.durationSeconds,tonumber(saved.remaining)),sourceGrace=.5}
        end
    end
    return {applied=applied,update=update,save=function()return state end,
        load=load,stop=stop,active=function()return state and M.source(actor,state.spellId) end}
end

return M
