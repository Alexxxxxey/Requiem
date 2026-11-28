-- Resource return for an ALREADY resolved owned absorption. Never rolls defense
-- or applies a native spell: native payloads retain their engine-owned return.
local balance=require('scripts.Requiem.balance_config')
local M={}
local function positive(value)
    value=tonumber(value)
    return value and value==value and value>0 and value<math.huge and value or 0
end

-- Snapshot at emission. Scrolls use the represented spell's base value (their
-- inert BOOK selector costs zero); staff effects use base item charge instead.
-- Channels return a rate, divided into paid intervals by the existing emitter.
function M.value(id,empowered,source,staff)
    if not staff and type(source)=='table' and source.kind=='staff' then
        staff=require('scripts.Requiem.staff_profiles').byRecord(source.recordId)
            or require('scripts.Requiem.staff_profiles').bySpell(id)
    end
    local value
    if staff then
        value=staff.kind=='channel' and staff.chargePerSecond
            or positive(staff.chargeCost)/(1+#(staff.extraSpellIds or {}))
    else
        local stream=balance.destructionStreams.spells[id]
        if stream then
            value=(stream.upkeep or balance.destructionStreams.upkeep)
                *(empowered and balance.destructionStreams.empoweredUpkeepMultiplier or 1)
        else
            local def=balance.destructionProjectiles.spells[id]
                or balance.destructionAdept.spells[id] or balance.restorationSun.spells[id]
                or balance.illusion.controls[id]
                or (id=='requiem_firenova' and balance.destructionExpert.firenova)
                or (id=='requiem_fire_storm' and balance.masterDestruction.fireStorm)
            value=def and (def.cost or def.baseCost)
            if balance.destructionCloaks.spells[id] then value=balance.destructionCloaks.baseCost end
            if value==nil then
                local core=require('openmw.core')
                local records=core.magic and core.magic.spells and core.magic.spells.records
                local record=records and records[id]
                value=record and record.cost
            end
            if empowered then
                local profiles=require('scripts.Requiem.spell_cast_profiles')
                local definition=profiles.empoweredDefinition(profiles.get(id))
                value=positive(value)*(definition and definition.magickaMultiplier or 1)
            end
        end
    end
    return positive(value)*balance.spellAbsorptionReturn.magickaPerCost
end

function M.restore(actor,amount)
    amount=positive(amount)
    if amount==0 then return 0 end
    local stat=require('openmw.types').Actor.stats.dynamic.magicka(actor)
    local current=tonumber(stat.current) or 0
    local maximum=math.max(0,(tonumber(stat.base) or 0)+(tonumber(stat.modifier) or 0))
    local gained=math.min(amount,math.max(0,maximum-current))
    if gained>0 then stat.current=current+gained end
    return gained
end
return M
