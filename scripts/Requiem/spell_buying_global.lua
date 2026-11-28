-- Requiem-owned spell purchase transaction. The native SpellBuying window is
-- replaced on the player side; only this global handler mutates gold/spells.
local core=require('openmw.core')
local world=require('openmw.world')
local types=require('openmw.types')
local balance=require('scripts.Requiem.balance_config')
local rules=require('scripts.Requiem.spell_buying_rules')
local stock=require('scripts.Requiem.spell_merchant_stock')
local debug=require('scripts.Requiem.debug_log')
local Actor,NPC=types.Actor,types.NPC
local TAG='[Requiem:SpellBuying] '
-- A new spell service from another load order gets one introductory spell
-- in the most represented school of its original repertoire.
local introductions={
    alteration='requiem_alt_mage_armor_1',conjuration='requiem_conj_bound_dagger',
    destruction='requiem_firesparks',illusion='requiem_illusion_calm_touch',
    mysticism='requiem_detect_key_spell',restoration='requiem_rest_heal_self_1',
}

local function introductorySpell(spells)
    local counts={}
    for id in pairs(rules.merchantKnown(spells)) do
        local record=not id:match('^requiem_') and core.magic.spells.records[id]
        if record and record.type==core.magic.SPELL_TYPE.Spell then
            local first=record.effects and record.effects[1]
            local school=first and first.effect and first.effect.school
            if introductions[school] then counts[school]=(counts[school] or 0)+1 end
        end
    end
    local best,count='restoration',0
    for school,number in pairs(counts) do
        if number>count or (number==count and school<best) then best,count=school,number end
    end
    return introductions[best]
end

local function stockMerchant(actor)
    if not NPC.objectIsInstance(actor) then return end
    local service=NPC.record(actor).servicesOffered
    if not service or not service.Spells then return end
    local spells=Actor.spells(actor)
    local curriculum=stock[actor.recordId:lower()] or {introductorySpell(spells)}
    for _,id in ipairs(curriculum) do
        local record=core.magic.spells.records[id]
        if record and record.type==core.magic.SPELL_TYPE.Spell and not spells[id] and rules.publicSpell(id) then
            local ok,err=pcall(function() spells:add(id) end)
            if not ok then debug.print(TAG..'STOCK_FAILED | merchant='..actor.recordId..' | spell='..id..' | '..tostring(err)) end
        end
    end
end

local function reply(player,token,success,reason,id,price)
    if player and player:isValid() then
        player:sendEvent('RequiemSpellBuyingResult',{
            token=token,success=success==true,reason=reason,spellId=id,price=price})
    end
end

local function refund(inv,amount)
    if amount>0 then pcall(function() world.createObject('gold_001',amount):moveInto(inv) end) end
end

local function takeGold(inv,amount)
    if not inv or amount<1 or inv:countOf('gold_001')<amount then return false end
    local remaining,removed=amount,0
    local stacks={}
    for _,item in ipairs(inv:findAll('gold_001')) do stacks[#stacks+1]=item end
    for _,item in ipairs(stacks) do
        if remaining<=0 then break end
        local take=math.min(remaining,math.max(0,math.floor(tonumber(item.count) or 0)))
        if take>0 then
            local ok=pcall(function() item:remove(take) end)
            if not ok then refund(inv,removed);return false end
            removed=removed+take;remaining=remaining-take
        end
    end
    if remaining>0 then refund(inv,removed);return false end
    return true
end

local function purchase(data)
    if type(data)~='table' then return end
    local player,merchant=data.player,data.merchant
    local token,id=data.token,tostring(data.spellId or ''):lower()
    if not player or not player:isValid() or player~=world.players[1] then return end
    if not merchant or not merchant:isValid() or not NPC.objectIsInstance(merchant)
        or Actor.isDead(merchant) then
        return reply(player,token,false,'merchant',id)
    end
    local record=NPC.record(merchant)
    if not record or not record.servicesOffered or record.servicesOffered.Spells~=true then
        return reply(player,token,false,'merchant',id)
    end
    local merchantSpells=Actor.spells(merchant)
    local known=rules.merchantKnown(merchantSpells,merchant.recordId:lower())
    local meta=rules.canOffer(id,core.magic.spells.records,core.magic.SPELL_TYPE.Spell,
        known)
    if not meta then return reply(player,token,false,'unavailable',id) end
    local playerSpells=Actor.spells(player)
    if playerSpells[id] then return reply(player,token,false,'known',id) end
    local proposed=tonumber(data.price)
    if not proposed or proposed~=proposed or proposed==math.huge or proposed==-math.huge then
        return reply(player,token,false,'price',id)
    end
    local price=math.floor(proposed)
    local base=rules.basePrice(meta)
    local minimum=math.max(1,math.floor(base*(((balance.economy or {}).trade or {}).fortifyBarterBuyFloorMultiplier or 1.05)))
    if price<minimum or price>base*10 then
        return reply(player,token,false,'price',id)
    end
    local inv=Actor.inventory(player)
    if not takeGold(inv,price) then return reply(player,token,false,'gold',id,price) end
    local ok,err=pcall(function() playerSpells:add(id) end)
    if not ok or not playerSpells[id] then
        refund(inv,price)
        debug.print(TAG..'GRANT_FAILED | spell='..id..' | '..tostring(err))
        return reply(player,token,false,'grant',id,price)
    end
    local poolOK,poolError=pcall(function()
        Actor.setBarterGold(merchant,Actor.getBarterGold(merchant)+price)
    end)
    if not poolOK then debug.print(TAG..'MERCHANT_GOLD_FAILED | '..tostring(poolError)) end
    debug.print(TAG..'PURCHASE | spell='..id..' | price='..price..' | merchant='..tostring(merchant.recordId))
    reply(player,token,true,nil,id,price)
end

return {
    engineHandlers={onObjectActive=stockMerchant},
    eventHandlers={RequiemSpellBuyingPurchase=purchase},
}
