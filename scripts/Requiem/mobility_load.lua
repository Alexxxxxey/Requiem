-- Read-only movement view. Never changes armor_weight, physical mass or carry.
local Actor = require('openmw.types').Actor
local cfg = require('scripts.Requiem.balance_config').mobilityMagic
local M = {}
function M.kind(id)
    if id=='requiem_alt_feather' then return 'feather' end
    if id=='requiem_alt_burden' then return 'burden' end
end
local function visitEffects(actor, kind, visit)
    if not Actor.activeSpells then return end
    for _,spell in pairs(Actor.activeSpells(actor)) do
        local family=M.kind(spell.id)
        if family and (not kind or kind==family) then
            for _,effect in pairs(spell.effects) do
                if effect.id==spell.id..'_mobility' and effect.durationLeft>0 then
                    visit(family, spell.activeSpellId, math.max(0,effect.magnitudeThisFrame or 0), effect.durationLeft)
                end
            end
        end
    end
end
function M.instances(actor, kind)
    local rows={}
    visitEffects(actor,kind,function(_,id,magnitude,remaining)
        rows[#rows+1]={id=id,magnitude=magnitude,remaining=remaining}
    end)
    return rows
end
local function strongest(previous,time,magnitude,remaining)
    if magnitude>previous or magnitude==previous and remaining>time then return magnitude,remaining end
    return previous,time
end
local function resistedBurden(actor,magnitude)
    if magnitude>0 then return magnitude*require('scripts.Requiem.elemental_hit_resolver').magicMultiplier(actor) end
    return magnitude
end
function M.strength(actor, kind, raw)
    local magnitude,remaining=0,0
    visitEffects(actor,kind,function(_,id,value,time)
        magnitude,remaining=strongest(magnitude,remaining,value,time)
    end)
    -- Custom native IDs have no engine MR mapping. Scale their gameplay view;
    -- native lifetime/absorption/dispel/save remain authoritative. Raw strength
    -- is used only for same-family replacement, never for movement penalties.
    if kind=='burden' and not raw then magnitude=resistedBurden(actor,magnitude) end
    return magnitude,remaining
end
-- Native partial resistance, if present, weakens all components coherently.
local function component(magnitude, def, key)
    if magnitude<=def.normal then return 1+(def[key..'Normal']-1)*magnitude/def.normal end
    local t=math.min(1,(magnitude-def.normal)/(def.empowered-def.normal))
    return def[key..'Normal']+(def[key..'Empowered']-def[key..'Normal'])*t
end
function M.resolve(eaw, feather, burden)
    feather=math.max(0,math.min(cfg.feather.empowered,feather or 0))
    burden=math.max(0,math.min(cfg.burden.empowered,burden or 0))
    return { eaw=eaw, featherReduction=feather/100, burdenAmount=burden,
        load=math.max(0,eaw*(1-feather/100)+burden),
        jumpMultiplier=component(feather,cfg.feather,'jump')*component(burden,cfg.burden,'jump'),
        fallMultiplier=component(feather,cfg.feather,'fall') }
end
function M.get(actor,eaw)
    local feather,ft,burden,bt=0,0,0,0
    visitEffects(actor,nil,function(family,id,magnitude,remaining)
        if family=='feather' then feather,ft=strongest(feather,ft,magnitude,remaining)
        else burden,bt=strongest(burden,bt,magnitude,remaining) end
    end)
    local result=M.resolve(eaw or 0,feather,resistedBurden(actor,burden))
    result.featherRemaining=ft; result.burdenRemaining=bt
    return result
end
return M
