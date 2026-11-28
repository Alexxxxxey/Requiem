-- Morrowind Requiem v0.96z81hk
-- Shared Skyrim-Requiem-style Turn Undead / Banish Daedra weapon behavior.
-- Runs victim-side from Combat.onHit. Ordinary enchanted weapons and bound
-- weapons with Mystic Banishment share this exact resolver.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')

local Actor, Weapon, NPC, Creature = types.Actor, types.Weapon, types.NPC, types.Creature
local cfg = ((((balance.perks or {}).conjuration or {}).mysticBanishment) or {})
local DEBUG = ((balance.magic or {}).debugLogging) == true

local M = {}
-- Victim-local native contact receipts. The engine debits strike charge before
-- Combat.onHit, including a final paid hit that leaves exactly zero charge.
-- Persist IDs while their marker remains active; never infer payment from the
-- item's remaining charge or remove an entire mixed native enchantment.
local consumedMarkers = {}

local BOUND = {
    bound_battle_axe=true, bound_dagger=true, bound_longbow=true,
    bound_longsword=true, bound_mace=true, bound_spear=true,
    t_com_bound_claymore_01=true, t_com_bound_greatsword_01=true,
    t_com_bound_throwingknife_01=true, t_com_bound_waraxe_01=true,
    t_com_bound_warhammer_01=true,
    requiem_bound_dagger=true, requiem_bound_shortsword=true,
    requiem_bound_longsword=true, requiem_bound_greatsword=true,
    requiem_bound_waraxe=true, requiem_bound_battleaxe=true,
    requiem_bound_mace=true, requiem_bound_warhammer=true,
    requiem_bound_staff=true, requiem_bound_spear=true,
    requiem_bound_heavy_bow=true, requiem_bound_heavy_crossbow=true,
}

local function lower(v) return string.lower(tostring(v or '')) end
local function num(v,d) v=tonumber(v); if v==nil then return d or 0 end; return v end
local function valid(o) if not o then return false end local ok,v=pcall(function() return o:isValid() end); return ok and v==true end

local function hasTag(tag)
    local tags = I.RequiemActorTags
    if tags and type(tags.has)=='function' then
        local ok,v=pcall(tags.has, tag)
        return ok and v==true
    end
    return false
end

local function actorLevel(actor)
    if not valid(actor) then return 1 end
    if NPC.objectIsInstance(actor) then
        local ok,s=pcall(Actor.stats.level, actor); if ok and s then return num(s.current or s.base,1) end
        local okr,r=pcall(NPC.record, actor); if okr and r then return num(r.level,1) end
    elseif Creature.objectIsInstance(actor) then
        local okr,r=pcall(Creature.record, actor); if okr and r then return num(r.level,1) end
    end
    return 1
end

local function hasSpell(actor, id)
    local ok, spells = pcall(Actor.spells, actor)
    if not ok or not spells then return false end
    local okc, c = pcall(function() return spells:contains(id) end)
    if okc then return c==true end
    local found=false
    pcall(function() for _, sid in pairs(spells) do if lower(sid)==lower(id) then found=true; break end end end)
    return found
end

local function effectMagnitude(e)
    local lo,hi=0,0
    pcall(function() lo=num(e.magnitudeMin,0) end)
    pcall(function() hi=num(e.magnitudeMax,lo) end)
    return math.max(lo,hi)
end

local function authoredPowers(weapon)
    local turn,banish=0,0
    if not weapon or not Weapon.objectIsInstance(weapon) then return turn,banish end
    local ok,rec=pcall(Weapon.record,weapon); if not ok or not rec then return turn,banish end
    local eid=tostring(rec.enchant or '')
    if eid=='' then return turn,banish end
    local oke,ench=pcall(function() return core.magic.enchantments.records[eid] end)
    if not oke or not ench then return turn,banish end
    if ench.type==(core.magic.ENCHANTMENT_TYPE or {}).CastOnUse
        and #require('scripts.Requiem.equipment_display_effects').strip(ench.effects)==0 then
        -- Held summaries are inert. Only the authenticated logical payload
        -- declares contact powers; its applied marker still binds this exact
        -- item/caster receipt, independently of descriptive row count.
        local _,payload=require('scripts.Requiem.bow_enchantments').meleeSource(weapon)
        if payload then ench=payload end
    end
    for _,e in ipairs(ench.effects or {}) do
        local id=''; pcall(function() id=lower(e.id) end)
        local m=effectMagnitude(e)
        if id=='requiem_turn_undead_weapon' then turn=math.max(turn,m) end
        if id=='requiem_banish_daedra_weapon' then banish=math.max(banish,m) end
    end
    return turn,banish,ench.type
end

local function nativePowers(target, attack)
    local ok,spells=pcall(Actor.activeSpells,target)
    if not ok or not spells then return 0,0 end
    local present,chosen,turn,banish={},nil,0,0
    -- OpenMW refreshes a nonstackable source with a new activeSpellId when an
    -- existing effect index is recast. Consume one receipt per contact, in the
    -- engine's insertion order, including contacts queued in the same frame.
    for _,spell in pairs(spells) do
        local id=tostring(spell.activeSpellId or '')
        local st,sb,hasMarker=0,0,false
        for _,effect in ipairs(spell.effects or {}) do
            local effectId=lower(effect.id)
            local magnitude=math.max(0,num(effect.magnitudeThisFrame,0))
            if effectId=='requiem_turn_undead_weapon' then st=math.max(st,magnitude);hasMarker=true end
            if effectId=='requiem_banish_daedra_weapon' then sb=math.max(sb,magnitude);hasMarker=true end
        end
        if id~='' and hasMarker then
            present[id]=true
            if not chosen and not consumedMarkers[id] and spell.item==attack.weapon
                and spell.caster==attack.attacker and spell.fromEquipment~=true then
                chosen=id;turn=st;banish=sb
            end
        end
    end
    for id in pairs(consumedMarkers) do
        if not present[id] then consumedMarkers[id]=nil end
    end
    if chosen then consumedMarkers[chosen]=true end
    return turn,banish
end

function M.save()
    local result={}
    for id in pairs(consumedMarkers) do result[id]=true end
    return result
end

function M.load(data)
    consumedMarkers={}
    for id,consumed in pairs(type(data)=='table' and data or {}) do
        if type(id)=='string' and consumed==true then consumedMarkers[id]=true end
    end
end

local function boundPowers(attack)
    if not attack or not attack.weapon or not Weapon.objectIsInstance(attack.weapon) then return 0,0 end
    local ok,rec=pcall(Weapon.record,attack.weapon); if not ok or not rec then return 0,0 end
    local rid=lower(attack.weapon.recordId or rec.id)
    if not BOUND[rid] then return 0,0 end
    local attacker=attack.attacker
    if not valid(attacker) or not hasSpell(attacker, cfg.markerAbilityId or 'requiem_mystic_banishment_marker_ability') then return 0,0 end
    return num(cfg.turnUndeadPower,30), num(cfg.banishDaedraPower,30)
end

local function addMagicDamage(target, power)
    local mult=math.max(0,num(cfg.bonusMagicDamagePerPower,1.0))
    local amount=math.max(0,power*mult)
    if amount<=0 then return 0 end
    local h=Actor.stats.dynamic.health(target)
    if not h then return 0 end
    h.current=num(h.current,0)-amount
    return amount
end

local function applyFear(target, power, nativeResolved)
    if power<=0 or actorLevel(target)>power then return false end
    local spellId = NPC.objectIsInstance(target) and 'requiem_turn_undead_humanoid_proc' or 'requiem_turn_undead_creature_proc'
    local ok,spells=pcall(Actor.activeSpells,target); if not ok or not spells then return false end
    local options={id=spellId,effects={0}}
    if nativeResolved then
        -- The paid marker has already passed native resistance/absorption.
        -- Its resolved power governs both damage and the fear level ceiling.
        options.ignoreResistances=true
        options.ignoreSpellAbsorption=true
        options.ignoreReflect=true
    end
    local oka=pcall(spells.add,spells,options)
    return oka
end

function M.apply(target, attack)
    if not valid(target) or not attack or not valid(attack.attacker) or not attack.weapon
        or attack.requiemSupernaturalHandled then return end
    attack.requiemSupernaturalHandled=true
    -- An avoided owned contact has no paid marker. Never consume a different
    -- pending contact's marker from this same weapon/caster. Foreign native
    -- CastOnStrike retains its early-marker retirement behavior below.
    local turn,banish=0,0
    local authoredTurn,authoredBanish,trigger=authoredPowers(attack.weapon)
    local use=(core.magic.ENCHANTMENT_TYPE or {}).CastOnUse
    if attack.successful==false and (attack.requiemOwnedMelee==true
        or use~=nil and trigger==use) then return end
    local nativeResolved=false
    if not attack.requiemBowEnchantment and (authoredTurn>0 or authoredBanish>0) then
        turn,banish=nativePowers(target,attack)
        nativeResolved=true
    elseif authoredTurn<=0 and authoredBanish<=0 then
        turn,banish=boundPowers(attack)
    end
    -- Native strike happens before Lua Avoidance. Retire its receipt even when
    -- Avoidance rejects this contact, so a later unpaid hit cannot reuse it.
    if attack.successful==false then return end
    M.applyEnchantmentPowers(target,attack.attacker,turn,banish,nativeResolved)
end

function M.applyEnchantmentPowers(target,attacker,turn,banish,nativeResolved)
    if not valid(target) or not valid(attacker) or (turn<=0 and banish<=0) then return end
    if turn>0 and hasTag('undead') then
        local dmg=addMagicDamage(target, turn)
        local feared=applyFear(target, turn, nativeResolved)
        if DEBUG then if requiemDebugEnabled() then print(string.format('[Requiem:TurnUndead] target=%s power=%.1f damage=%.1f fear=%s level=%.0f school=restoration',tostring(target.recordId),turn,dmg,tostring(feared),actorLevel(target))) end end
    end

    if banish>0 and hasTag('daedra') then
        local summoned=hasTag('summoned')
        local level=actorLevel(target)
        if summoned and level<=banish then
            core.sendGlobalEvent('RequiemBanishSummonedActor',{actor=target,power=banish,source=attacker})
            if DEBUG then if requiemDebugEnabled() then print(string.format('[Requiem:BanishDaedra] target=%s power=%.1f level=%.0f summoned=true action=despawn school=conjuration',tostring(target.recordId),banish,level)) end end
        else
            local dmg=addMagicDamage(target, banish)
            if DEBUG then if requiemDebugEnabled() then print(string.format('[Requiem:BanishDaedra] target=%s power=%.1f level=%.0f summoned=%s action=damage damage=%.1f school=conjuration',tostring(target.recordId),banish,level,tostring(summoned),dmg)) end end
        end
    end
end

return M
