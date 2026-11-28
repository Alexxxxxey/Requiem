-- Shared native-charge reader. reserve/rollback require GLOBAL (or the item's
-- own script): a PLAYER inventory handle is a read-only LocalObject.
local types=require('openmw.types')
local profiles=require('scripts.Requiem.staff_profiles')
local enchanting=require('scripts.Requiem.enchanting_rules')
local M={}
function M.isStaff(item)
    return profiles.forItem(item)~=nil
end
function M.inspect(item,actor,perkReduction)
    local profile=profiles.forItem(item)
    local channelItem=false
    if not profile and item and item:isValid() then
        profile=require('scripts.Requiem.channel_item_profiles').forItem(item)
        channelItem=profile~=nil
    end
    if not profile then return nil,'invalid-enchantment' end
    local info=enchanting.rechargeInfo(item)
    if not info then return nil,'invalid-enchantment' end
    -- A hybrid's logical payload quotes contact cost. The held channel/use
    -- reserves its own fixed activation packet from that same native pool.
    local cost=tonumber((channelItem or profile.hybridActivation) and profile.chargeCost or info.enchantment.cost)
    if not cost or cost<=0 or cost~=cost or cost==math.huge then return nil,'invalid-cost' end
    -- Selected clothing uses its authored packet price. Weapon discounts stay
    -- confined to the existing weapon sources, even when callers supply perks.
    if not channelItem then
        cost=require('scripts.Requiem.weapon_charge_cost').cost(cost,actor,perkReduction,0)
    end
    info.sourceKind=channelItem and 'enchantedItem' or nil
    info.cost=cost
    info.profile=profile
    if info.currentCharge<cost then return nil,'empty' end
    return info
end
function M.reserve(item,actor,perkReduction)
    local info,reason=M.inspect(item,actor,perkReduction)
    if not info then return nil,reason end
    local data=types.Item.itemData(item)
    local before=data.enchantmentCharge -- nil is the engine's full-charge state.
    local ok=pcall(function()data.enchantmentCharge=info.currentCharge-info.cost end)
    if not ok then return nil,'write-failed' end
    local incremental=info.sourceKind=='enchantedItem' or info.profile.hybridActivation
    return {data=data,before=before,sourceKind=info.sourceKind,
        refundCost=incremental and info.cost or nil,
        maxCharge=incremental and info.maxCharge or nil}
end
function M.rollback(receipt)
    if receipt.sourceKind=='enchantedItem' then
        local current=tonumber(receipt.data.enchantmentCharge) or receipt.maxCharge
        local restored=math.min(receipt.maxCharge,math.max(0,current)+receipt.refundCost)
        if receipt.before==nil and restored==receipt.maxCharge then
            receipt.data.enchantmentCharge=nil
        else receipt.data.enchantmentCharge=restored end
    else receipt.data.enchantmentCharge=receipt.before end
end
return M
