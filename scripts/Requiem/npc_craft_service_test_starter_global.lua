---@omw-context global
-- Morrowind Requiem v0.96z81co
-- Complete inventory fixture for paid NPC Smithing/Enchanting services.
-- It deliberately does NOT grant player crafting perks/skills: service mode must
-- work without them. Repeated calls top stacks up to targets instead of adding
-- duplicate ordinary materials/items.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local records = require('scripts.Requiem.crafting_records')

local Actor, Item = types.Actor, types.Item
local Weapon, Clothing, Miscellaneous, Creature = types.Weapon, types.Clothing, types.Miscellaneous, types.Creature
local TAG='[Requiem:NpcCraftServiceTestGlobal]'

local GOLD_TARGET = 250000
local MATERIAL_TARGET = 30

local function ensure(inv, id, target)
    id=tostring(id or '')
    target=math.max(0,math.floor(tonumber(target) or 0))
    if id=='' or target<=0 then return 0 end
    local okHave,have=pcall(function() return inv:countOf(id) end)
    have=okHave and math.max(0,math.floor(tonumber(have) or 0)) or 0
    if have>=target then return 0 end
    local add=target-have
    local ok,obj=pcall(world.createObject,id,add)
    if not ok or not obj then
        if requiemDebugEnabled() then print(string.format('%s SKIP | id=%s | target=%d | error=%s',TAG,id,target,tostring(obj))) end
        return 0
    end
    local moved=pcall(obj.moveInto,obj,inv)
    if not moved then pcall(obj.remove,obj); return 0 end
    return add
end

local function grantSoul(inv, gemId, soulId, target)
    target=math.max(1,math.floor(tonumber(target) or 1))
    local existing=0
    local okAll,items=pcall(function() return inv:getAll(Miscellaneous) end)
    if okAll and items then
        for _,obj in ipairs(items) do
            if tostring(obj.recordId or '')==gemId then
                local okData,data=pcall(Item.itemData,obj)
                if okData and data and tostring(data.soul or '')==soulId then
                    existing=existing+math.max(1,math.floor(tonumber(obj.count) or 1))
                end
            end
        end
    end
    if existing>=target then return 0 end
    local okGem,gemRec=pcall(Miscellaneous.record,gemId)
    local okSoul,soulRec=pcall(Creature.record,soulId)
    if not okGem or not gemRec or not okSoul or not soulRec then
        if requiemDebugEnabled() then print(string.format('%s SOUL SKIP | gem=%s soul=%s',TAG,gemId,soulId)) end; return 0
    end
    local added=0
    for _=existing+1,target do
        local ok,obj=pcall(world.createObject,gemRec.id,1)
        if ok and obj then
            local moved=pcall(obj.moveInto,obj,inv)
            if moved then
                local okSet=pcall(function() Item.itemData(obj).soul=soulRec.id end)
                if okSet then added=added+1 else pcall(obj.remove,obj,1) end
            else
                pcall(obj.remove,obj)
            end
        end
    end
    return added
end

local function bestSoulInRange(minExclusive,maxInclusive)
    local best,bestPower=nil,-1
    for _,rec in ipairs(Creature.records) do
        local power=tonumber(rec.soulValue) or 0
        if power>minExclusive and power<=maxInclusive and power>bestPower then best,bestPower=rec,power end
    end
    return best
end

local function hasNamedTestWeapon(inv)
    local okAll,items=pcall(function() return inv:getAll(Weapon) end)
    if not okAll or not items then return false end
    for _,obj in ipairs(items) do
        local okRec,rec=pcall(Weapon.record,obj.recordId)
        local name=okRec and rec and tostring(rec.name or '') or ''
        if name=='[TEST] Разряженный зачарованный меч' then return true end
    end
    return false
end

local function grantRechargeFixture(inv)
    if hasNamedTestWeapon(inv) then return 0 end
    local okTemplate,template=pcall(Weapon.record,'steel longsword')
    if not okTemplate or not template then return 0 end
    local okEffect,effect=pcall(function() return core.magic.effects.records['firedamage'] end)
    if not okEffect or not effect then return 0 end
    local enchDraft=core.magic.enchantments.createRecordDraft({
        type=core.magic.ENCHANTMENT_TYPE.CastOnStrike,
        charge=120,cost=12,isAutocalc=false,
        effects={{id='firedamage',range=core.magic.RANGE.Touch,area=0,duration=1,magnitudeMin=8,magnitudeMax=8}},
    })
    local okEnch,ench=pcall(world.createRecord,enchDraft)
    if not okEnch or not ench then return 0 end
    local itemDraft=Weapon.createRecordDraft({
        template=template,name='[TEST] Разряженный зачарованный меч',
        enchant=ench.id,enchantCapacity=120,isMagical=true,
    })
    local okRec,rec=pcall(world.createRecord,itemDraft)
    if not okRec or not rec then return 0 end
    local okObj,obj=pcall(world.createObject,rec.id,1)
    if not okObj or not obj then return 0 end
    if not pcall(obj.moveInto,obj,inv) then pcall(obj.remove,obj); return 0 end
    pcall(function() Item.itemData(obj).enchantmentCharge=15 end)
    return 1
end

local function grantAll(player)
    if not player then return end
    local okInv,inv=pcall(Actor.inventory,player)
    if not okInv or not inv then return end

    local added=0
    added=added+ensure(inv,'gold_001',GOLD_TARGET)

    -- Every currently registered smithing material gets a generous stack.
    local materialCount=0
    local seen={}
    for key,id in pairs(records.materials or {}) do
        if not seen[id] then
            seen[id]=true
            local target=MATERIAL_TARGET
            if key=='daedraHeart' or key=='diamond' then target=12 end
            if key=='dwemerCog' then target=8 end
            added=added+ensure(inv,id,target)
            materialCount=materialCount+1
        end
    end

    -- Tempering/crafting samples across several materials plus hammers for
    -- comparison with the player's non-service crafting path.
    local testItems={
        {'iron longsword',2},{'steel longsword',3},{'steel_cuirass',1},
        {'silver longsword',1},{'glass longsword',1},{'ebony longsword',1},
        {'hammer_repair',1},{'repair_journeyman_01',1},{'repair_master_01',1},
        {'repair_grandmaster_01',1},{'repair_secretmaster_01',1},
        {'exquisite_ring_01',3},{'expensive_ring_01',2},
    }
    for _,row in ipairs(testItems) do added=added+ensure(inv,row[1],row[2]) end

    -- Filled soul gems covering all current enchanting perk/soul tiers.
    local soulAdded=0
    soulAdded=soulAdded+grantSoul(inv,'misc_soulgem_petty','mudcrab',2)
    local common=bestSoulInRange(60,120)
    if common then soulAdded=soulAdded+grantSoul(inv,'misc_soulgem_common',common.id,2) end
    local greater=bestSoulInRange(120,180)
    if greater then soulAdded=soulAdded+grantSoul(inv,'misc_soulgem_greater',greater.id,2) end
    soulAdded=soulAdded+grantSoul(inv,'misc_soulgem_grand','golden saint',2)
    added=added+soulAdded

    local recharge=grantRechargeFixture(inv)
    added=added+recharge

    if requiemDebugEnabled() then print(string.format('%s READY | v0.96z81co | goldTarget=%d | smithMaterials=%d x~%d | soulGemsAdded=%d | rechargeFixtureAdded=%d | totalObjectsAdded=%d | playerPerksSkillsChanged=false',
        TAG,GOLD_TARGET,materialCount,MATERIAL_TARGET,soulAdded,recharge,added)) end
end

local function onPlayerAdded(player) grantAll(player) end
local function onRequest(data) grantAll(data and data.actor) end

return {
    engineHandlers={onPlayerAdded=onPlayerAdded},
    eventHandlers={RequiemNpcCraftServiceTestGrant=onRequest},
}
