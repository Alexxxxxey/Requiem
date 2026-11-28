-- Rules shared by the visible stock and the GLOBAL commit recheck.
local core = require('openmw.core')
local types = require('openmw.types')
local cursed = require('scripts.Requiem.daedra_equipment_rules')
local fences = require('scripts.Requiem.guild_fence_rules')
local M = {}
local category = {
    [types.Weapon]='Weapon', [types.Armor]='Armor', [types.Clothing]='Clothing',
    [types.Book]='Books', [types.Potion]='Potions', [types.Ingredient]='Ingredients',
    [types.Lockpick]='Picks', [types.Probe]='Probes', [types.Light]='Lights',
    [types.Apparatus]='Apparatus', [types.Repair]='RepairItem', [types.Miscellaneous]='Misc',
}
local bound = {}
for _, part in ipairs({'BattleAxe','Boots','Cuirass','Dagger','Helm','Longbow',
        'Longsword','Mace','Shield','Spear','LeftGauntlet','RightGauntlet'}) do
    local id = core.getGMST('sMagicBound'..part..'ID')
    if type(id)=='string' and id~='' then bound[id:lower()]=true end
end

function M.valid(object)
    return object and object:isValid()
end

function M.shopClosed(merchant, api)
    return merchant and require('scripts.Requiem.settlement_schedule').shopClosed(merchant,api,core)
end

function M.merchant(player, merchant, api)
    if not M.valid(player) or not M.valid(merchant) or not merchant.cell or not player.cell
        or not (types.NPC.objectIsInstance(merchant) or types.Creature.objectIsInstance(merchant))
        or types.Actor.isDead(merchant) or not merchant.cell:isInSameSpace(player) then return false end
    if api and M.shopClosed(merchant,api) then return false end
    if fences.profile(merchant) then return fences.authorized(player,merchant) end
    return merchant.type.record(merchant).servicesOffered.Barter == true
end

function M.quantity(value)
    return type(value)=='number' and value==math.floor(value) and value>=1 and value<=2147483647
end

function M.boundRecord(id)
    return bound[id] or id:match('^requiem_bound_') ~= nil
end

function M.same(a,b)
    return a and b and a.id==b.id
end

function M.normalGoods(item, merchant)
    if fences.profile(merchant) then return true end
    local rec=item.type.record(item)
    local services=merchant.type.record(merchant).servicesOffered
    return services[category[item.type]]==true
        or (rec.enchant~=nil and rec.enchant~='' and services.MagicItems==true)
end

function M.allowed(item, merchant, buying, perks, stolen, acquired, player)
    if not M.valid(item) or item.count<=0 or not types.Item.isCarriable(item) then return false end
    local key, id = category[item.type], item.recordId
    if not key or id:match('^gold_%d+$') or M.boundRecord(id) then return false end
    local rec = item.type.record(item)
    if rec.isKey then return false end
    if buying and M.same(item.parentContainer,merchant) and types.Actor.hasEquipped(merchant,item) then return false end
    if not buying and cursed.isCursed(item) then return false end
    local npc = types.NPC.objectIsInstance(merchant)
    local fence = fences.profile(merchant)~=nil
    if fence and not fences.authorized(player,merchant) then return false end
    local victims = stolen[id]
    if not buying and npc and not perks.fencing and not fence then
        for _,count in pairs(victims or {}) do if count>0 then return false end end
    end
    return M.normalGoods(item,merchant)
        or (npc and perks.merchant==true and (not buying or (acquired or 0)>0))
end

function M.ownedSource(source, merchant)
    return M.valid(source) and source.enabled and source.cell and source.cell:isInSameSpace(merchant)
        and source.owner.recordId==merchant.recordId
end

return M
