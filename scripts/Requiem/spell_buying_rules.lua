-- Shared player/global rules for the Requiem spell-buying window.
local catalog=require('scripts.Requiem.spell_catalog')
local balance=require('scripts.Requiem.balance_config')
local stock=require('scripts.Requiem.spell_merchant_stock')
local M={}

local schoolOrder={alteration=1,conjuration=2,destruction=3,illusion=4,mysticism=5,restoration=6}

function M.publicSpell(id)
    id=type(id)=='string' and id:lower() or ''
    local meta=catalog.get(id)
    return (id:match('^requiem_') or balance.mysticismTeleport.spells[id]) and not id:match('^requiem_test_')
        and meta and meta.implemented~=false and meta or nil
end

function M.merchantKnown(merchantSpells,merchantId)
    local result={}
    if not merchantSpells then return result end
    local listed=stock[merchantId]
    if listed then
        for _,id in ipairs(listed) do
            if merchantSpells[id] then result[id]=true end
        end
        return result
    end
    for key,spell in pairs(merchantSpells) do
        local id=type(spell)=='string' and spell
            or (spell and (type(spell)=='table' or type(spell)=='userdata') and spell.id)
            or (type(key)=='string' and key)
        if type(id)=='string' then result[id:lower()]=true end
    end
    return result
end

function M.canOffer(id, records, spellType, merchantKnown)
    local meta=M.publicSpell(id)
    if not meta then return nil end
    local record=records and records[id]
    if not record or record.type~=spellType then return nil end
    if not (merchantKnown and merchantKnown[id]) then return nil end
    return meta,record
end

function M.available(records, spellType, merchantSpells, playerSpells, merchantId)
    local known=M.merchantKnown(merchantSpells,merchantId)
    local result={}
    for id in pairs(known) do
        local meta,record=M.canOffer(id,records,spellType,known)
        if meta then
            result[#result+1]={id=id,meta=meta,record=record,
                known=playerSpells and playerSpells[id]~=nil or false}
        end
    end
    table.sort(result,function(a,b)
        local left,right=schoolOrder[a.meta.school] or 99,schoolOrder[b.meta.school] or 99
        if left~=right then return left<right end
        left,right=catalog.rankOrder[a.meta.rank] or 999,catalog.rankOrder[b.meta.rank] or 999
        if left~=right then return left<right end
        return tostring(a.record.name):lower()<tostring(b.record.name):lower()
    end)
    return result
end

function M.basePrice(meta)
    return balance.spellBuying.neutralPriceByRank[meta.rank]/balance.economy.trade.maxFactor
end

return M
