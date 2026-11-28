-- OpenMW native awareness reads SkillStat.modified, while Requiem progression
-- and perk requirements read base. Own only additive non-negative damage; never
-- write a negative modifier (OpenMW converts it into cumulative damage).
local M = {}
local function n(v) return tonumber(v) or 0 end
function M.new(getStat)
    local owned = 0
    local gate = {}
    function gate.source()
        local stat = getStat()
        if not stat then return nil end
        local external = math.max(0, n(stat.damage) - owned)
        return math.max(0, n(stat.base) + n(stat.modifier) - external)
    end
    function gate.sync(blocked)
        local stat = getStat()
        if not stat then return nil end
        local external = math.max(0, n(stat.damage) - owned)
        local source = math.max(0, n(stat.base) + n(stat.modifier) - external)
        local desired = blocked and source or 0
        local total = external + desired
        if n(stat.damage) ~= total then stat.damage = total end
        owned = desired
        return {source=source, native=math.max(0, n(stat.base)+n(stat.modifier)-total), owned=owned, blocked=blocked==true}
    end
    function gate.save() return {ownedNativeSneakDamage=owned} end
    function gate.load(data)
        local stat = getStat()
        -- The engine already restored this save's damage. Remove only its
        -- recorded owned portion, then resolve the current perks/equipment.
        local saved = type(data)=='table' and math.max(0,n(data.ownedNativeSneakDamage)) or 0
        if stat and saved>0 then stat.damage=math.max(0,n(stat.damage)-saved) end
        owned=0
    end
    return gate
end
return M
