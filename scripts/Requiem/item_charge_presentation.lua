-- Read-only charge quotes for inventory cards and projected enchanting results.
-- Gameplay owners supply payment amounts; an unknown native payment keeps its
-- current/maximum bar without inventing a cost from raw ENCH metadata.
local core=require('openmw.core')
local rules=require('scripts.Requiem.enchanting_rules')
local apparel=require('scripts.Requiem.channel_item_profiles')
local staffs=require('scripts.Requiem.staff_profiles')
local bows=require('scripts.Requiem.bow_enchantments')
local costs=require('scripts.Requiem.weapon_charge_cost')
local preview=require('scripts.Requiem.inventory_charge_preview')
local L=core.l10n('Requiem')
local M={}

local function finite(value)
    value=tonumber(value)
    return value and value==value and math.abs(value)~=math.huge and value or nil
end

local function quote(current,maximum,cost,channel)
    cost=finite(cost)
    if cost and cost<0 then cost=nil end
    -- Reuse the established clamping and payment geometry without rounding.
    local fractions=preview.fractions(current,maximum,cost or 0)
    if not fractions then return nil end
    local result={current=fractions.current,maximum=fractions.maximum,cost=cost}
    result.text=preview.formatCharge(result.current)..' / '..preview.formatCharge(result.maximum)
    if channel and cost then
        result.text=result.text..' · '..L('StaffChannelChargeShort',{cost=preview.formatCharge(cost)})
    end
    return result
end

local function weaponCost(value,actor)
    value=finite(value)
    if not value or value<0 then return nil end
    return costs.cost(value,actor,nil,0)
end

function M.forItem(item)
    local info=rules.rechargeInfo(item)
    if not info then return nil end
    local active=apparel.forItem(item)
    if active then
        local params=apparel.descriptionParams(active,item)
        if not params then return nil end
        return quote(params.charge,params.maxCharge,params.rate or params.cost,active.castType=='channel')
    end
    local actor=costs.localActor()
    local _,strike,melee=bows.meleeProfile(item)
    if not strike then _,strike=bows.source(item) end
    if strike then
        return quote(info.currentCharge,info.maxCharge,bows.shotCost(strike,nil,melee,actor))
    end
    local staff=staffs.forItem(item)
    if staff then
        local channel=staff.kind=='channel'
        local cost=weaponCost(channel and staff.chargePerSecond or staff.chargeCost,actor)
        return quote(info.currentCharge,info.maxCharge,cost,channel)
    end
    return quote(info.currentCharge,info.maxCharge)
end

function M.forPlan(plan,actor)
    if not plan then return nil end
    actor=actor or costs.localActor()
    if plan.activeItem then
        -- Crafted apparel copies the authenticated template's channel cadence.
        -- Unlike weapons, it keeps its fixed payment even with Enchanting perks.
        local forms=require('scripts.Requiem.balance_config').channelItems.creation.forms
        local form=forms[plan.effectKey]
        local profile=form and apparel.declaredByRecord(form.templateId)
        local channel=profile and profile.castType=='channel'
        return quote(plan.charge,plan.charge,channel and profile.chargePerSecond or plan.cost,channel)
    end
    if plan.kind=='staff' then
        local profile=plan.staffProfile
        local channel=profile and profile.kind=='channel'
        local cost=weaponCost(channel and profile.chargePerSecond or plan.cost,actor)
        return quote(plan.charge,plan.charge,cost,channel)
    end
    if plan.kind=='weapon' and plan.trigger=='strike' then
        -- Created ordinary contact weapons use this exact non-autocalc cost.
        local base=finite(plan.cost)
        local cost=base and base>=0 and costs.cost(base,actor) or nil
        return quote(plan.charge,plan.charge,cost)
    end
    return quote(plan.charge,plan.charge)
end

return M
