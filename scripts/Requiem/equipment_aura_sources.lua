-- Exact equipped providers for the common Cloak owner; no weapon stance gate.
local types=require('openmw.types')
local core=require('openmw.core')
local profiles=require('scripts.Requiem.balance_config').equipmentAuras.profiles
local M={}
local function valid(item)
    return item and item:isValid() and (tonumber(item.count) or 0)>0
end
local function matchesRecord(profile,id)
    for _,recordId in ipairs(profile.recordIds) do
        if id==recordId then return true end
    end
    return false
end
local function markerMatches(profile,enchant)
    if not enchant or enchant.type~=core.magic.ENCHANTMENT_TYPE.ConstantEffect
        or not enchant.effects then return false end
    local count=0
    for _,effect in ipairs(enchant.effects) do
        if effect.id==profile.markerEffectId then
            if effect.range~=core.magic.RANGE.Self or effect.area~=0 or effect.duration~=0
                or effect.magnitudeMin~=profile.healthDps or effect.magnitudeMax~=profile.healthDps then
                return false
            end
            count=count+1
        end
    end
    return count==1
end
local function resolve(actor,equipment,key,profile)
    local kind=profile.sourceKind=='clothing' and types.Clothing
        or profile.sourceKind=='armor' and types.Armor
    if not kind or not kind.objectIsInstance or not kind.record then return nil end
    local slots=types.Actor.EQUIPMENT_SLOT or {}
    for _,slotName in ipairs(profile.slots) do
        local slot=slots[slotName]
        local item=slot and equipment[slot]
        if valid(item) and matchesRecord(profile,item.recordId)
            and item.parentContainer==(actor.object or actor) and kind.objectIsInstance(item) then
            local record=kind.record(item)
            local enchant=record and core.magic.enchantments.records[record.enchant]
            if record and record.type==profile.sourceType
                and record.enchant==profile.enchantmentId and markerMatches(profile,enchant) then
                return {key=key,item=item,slot=slot}
            end
        end
    end
end
function M.list(actor)
    if not types.Actor.getEquipment then return {} end
    local ok,equipment=pcall(types.Actor.getEquipment,actor)
    if not ok or type(equipment)~='table' then return {} end
    local keys,result={},{}
    for key in pairs(profiles) do keys[#keys+1]=key end
    table.sort(keys)
    for _,key in ipairs(keys) do
        local profile=profiles[key]
        local source=resolve(actor,equipment,key,profile)
        if source then result[#result+1]={source=source,profile=profile} end
    end
    return result
end
function M.find(actor)
    local first=M.list(actor)[1]
    if first then return first.source,first.profile end
end
function M.validate(actor,source)
    if not source or not profiles[source.key] then return nil end
    for _,entry in ipairs(M.list(actor)) do
        local fresh=entry.source
        if fresh.key==source.key and fresh.item==source.item and fresh.slot==source.slot then
            return fresh,entry.profile
        end
    end
end
return M
