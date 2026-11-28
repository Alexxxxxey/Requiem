-- Read-only movement view. Never changes armor_weight, physical mass or carry.
local Actor = require('openmw.types').Actor
local cfg = require('scripts.Requiem.balance_config').mobilityMagic
local M = {}
function M.kind(id)
    if id=='requiem_alt_feather' then return 'feather' end
    if id=='requiem_alt_burden' then return 'burden' end
end
function M.instances(actor, kind)
    local rows={}
    if not Actor.activeSpells then return rows end
    for _,spell in pairs(Actor.activeSpells(actor)) do
        if spell.id=='requiem_alt_'..kind then
            for _,effect in pairs(spell.effects) do
                if effect.id==spell.id..'_mobility' and effect.durationLeft>0 then
                    rows[#rows+1]={id=spell.activeSpellId, magnitude=math.max(0,effect.magnitudeThisFrame or 0),
                        remaining=effect.durationLeft}
                end
            end
        end
    end
    return rows
end
function M.strength(actor, kind, raw)
    local magnitude,remaining=0,0
    for _,row in ipairs(M.instances(actor,kind)) do
        if row.magnitude>magnitude or (row.magnitude==magnitude and row.remaining>remaining) then
            magnitude,remaining=row.magnitude,row.remaining
        end
    end
    -- Custom native IDs have no engine MR mapping. Scale their gameplay view;
    -- native lifetime/absorption/dispel/save remain authoritative. Raw strength
    -- is used only for same-family replacement, never for movement penalties.
    if kind=='burden' and not raw and magnitude>0 then
        magnitude=magnitude*require('scripts.Requiem.elemental_hit_resolver').magicMultiplier(actor)
    end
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
    local feather,ft=M.strength(actor,'feather')
    local burden,bt=M.strength(actor,'burden')
    local result=M.resolve(eaw or 0,feather,burden)
    result.featherRemaining=ft; result.burdenRemaining=bt
    return result
end
return M
