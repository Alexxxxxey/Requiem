---@omw-context player npc creature
-- Morrowind Requiem v0.96z81ho
-- Victim-side detector for Banish Daedra / Command Daedra.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local cfg = ((((balance.perks or {}).conjuration or {}).daedraControl) or {})
local DEBUG = ((balance.magic or {}).debugLogging) == true
local scanAccum = 0
local seen = {}

local function num(v,d) v=tonumber(v); if v==nil then return d or 0 end; return v end
local function hasTag(tag)
    local tags=I.RequiemActorTags
    if not tags or type(tags.has)~='function' then return false end
    local ok,v=pcall(tags.has,tag); return ok and v==true
end
local function actorLevel()
    local ok,s=pcall(Actor.stats.level,self)
    if ok and s then return num(s.current or s.base,1) end
    return 1
end
local function addMagicDamage(amount)
    local h=Actor.stats.dynamic.health(self)
    if not h then return 0 end
    amount=math.max(0,num(amount,0)); h.current=num(h.current,0)-amount; return amount
end

local function process(activeSpell)
    if not activeSpell or not activeSpell.activeSpellId then return end
    local aid=tostring(activeSpell.activeSpellId)
    if seen[aid] then return end
    local id=string.lower(tostring(activeSpell.id or ''))
    if id~='requiem_conj_banish_daedra' and id~='requiem_conj_command_daedra' then return end
    seen[aid]=true

    if not hasTag('daedra') then
        if DEBUG then if requiemDebugEnabled() then print('[Requiem:DaedraControl] REJECT | target='..tostring(self.recordId)..' | spell='..id..' | reason=not-daedra') end end
        return
    end
    local caster=activeSpell.caster
    if not caster then return end
    local level=actorLevel()

    if id=='requiem_conj_banish_daedra' then
        local power=num(cfg.banishPower,30)
        if level<=power then
            core.sendGlobalEvent('RequiemBanishSummonedActor',{
                actor=self,power=power,source=caster,allowWorldDaedra=true,
            })
            if DEBUG then if requiemDebugEnabled() then print(string.format('[Requiem:DaedraControl] BANISH | target=%s level=%.0f power=%.0f action=despawn',tostring(self.recordId),level,power)) end end
        else
            local damage=addMagicDamage(num(cfg.banishFallbackMagicDamage,power))
            if DEBUG then if requiemDebugEnabled() then print(string.format('[Requiem:DaedraControl] BANISH | target=%s level=%.0f power=%.0f summoned=%s action=magic-damage damage=%.1f',tostring(self.recordId),level,power,tostring(hasTag('summoned')),damage)) end end
        end
    else
        local power=num(cfg.commandPower,30)
        if level<=power then
            core.sendGlobalEvent('RequiemCommandDaedra',{actor=self,owner=caster,duration=num(cfg.commandDurationSeconds,60),power=power})
            if DEBUG then if requiemDebugEnabled() then print(string.format('[Requiem:DaedraControl] COMMAND | target=%s level=%.0f power=%.0f duration=%.1f',tostring(self.recordId),level,power,num(cfg.commandDurationSeconds,60))) end end
        elseif DEBUG then
            if requiemDebugEnabled() then print(string.format('[Requiem:DaedraControl] COMMAND RESIST | target=%s level=%.0f power=%.0f',tostring(self.recordId),level,power)) end
        end
    end
end

local function onUpdate(dt)
    scanAccum=scanAccum+math.max(0,num(dt,0))
    if scanAccum<0.05 then return end
    scanAccum=0
    local ok,active=pcall(Actor.activeSpells,self)
    if not ok or not active then return end
    for _,sp in pairs(active) do process(sp) end
end
local function onInit() scanAccum=0; seen={} end
return { engineHandlers={onInit=onInit,onUpdate=onUpdate} }
