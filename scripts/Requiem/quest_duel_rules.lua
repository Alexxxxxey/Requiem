-- Shared quest-duel permissions and equipment admission. Storage is read lazily:
-- importing ordinary combat/casting does not require a duel or world scan.
local M={}
local cfg=require('scripts.Requiem.balance_config').questDuels or {}
local restricted={preparing=true,active=true,ending=true}
function M.id(actor)
    if not actor then return nil end
    local ok,id=pcall(function()
        actor=actor.object or actor
        return actor.id~=nil and tostring(actor.id) or nil
    end)
    return ok and id or nil
end
function M.profile(id)return (cfg.profiles or {})[id]end
function M.ceasefire(actor)
    local id=M.id(actor);if not id then return nil end
    local ok,data=pcall(function()
        return require('openmw.storage').globalSection('RequiemQuestDuels'):getCopy('ceasefire')
    end)
    if not ok or type(data)~='table' or not M.profile(data.profileId) then return nil end
    if id==data.playerId or id==data.opponentId then return data end
end
function M.pendingReset(actor)
    local id=M.id(actor);if not id then return nil end
    local ok,data=pcall(function()
        return require('openmw.storage').globalSection('RequiemQuestDuels'):getCopy('resets')
    end)
    return ok and type(data)=='table' and data[id] or nil
end
function M.active(actor)
    if cfg.enabled~=true then return nil end
    local id=M.id(actor);if not id then return nil end
    local ok,data=pcall(function()
        return require('openmw.storage').globalSection('RequiemQuestDuels'):getCopy('active')
    end)
    if not ok or type(data)~='table' or not restricted[data.status]
        or type(data.token)~='string' or not M.profile(data.profileId) then return nil end
    if id==data.playerId or id==data.opponentId then return data end
end
function M.permission(actor,action)
    local data=M.active(actor)
    if not data then return true end
    return action=='attack' and data.status=='active' and not data.suspended
end
function M.reportViolation(actor,reason)
    local data=M.active(actor);if not data then return false end
    require('openmw.core').sendGlobalEvent('RequiemQuestDuelViolation',
        {actor=actor.object or actor,token=data.token,reason=reason})
    return true
end
function M.equipmentReason(actor,equipment)
    local types=require('openmw.types')
    equipment=equipment or types.Actor.getEquipment(actor)
    if type(equipment)~='table' then return 'equipment' end
    for slot,item in pairs(equipment) do
        if slot==types.Actor.EQUIPMENT_SLOT.CarriedRight or slot==types.Actor.EQUIPMENT_SLOT.CarriedLeft then return 'weapon' end
        if types.Armor.objectIsInstance(item) then
            if require('scripts.Requiem.clothing_categories').forId(item.recordId) ~= 'Headwear' then return 'armor' end
            local record = types.Armor.record(item)
            if record.enchant and record.enchant ~= '' then return 'enchanted' end
        end
        if types.Weapon.objectIsInstance(item) and slot~=types.Actor.EQUIPMENT_SLOT.Ammunition then return 'weapon' end
        if types.Clothing and types.Clothing.objectIsInstance(item) then
            local record=types.Clothing.record(item)
            if record and record.enchant and record.enchant~='' then return 'enchanted' end
        end
    end
end
function M.magicReason(actor)
    local types=require('openmw.types')
    if not types.Actor.activeSpells then return nil end
    for _,entry in pairs(types.Actor.activeSpells(actor)) do
        if entry.temporary then
            local allowed=false
            for _,prefix in ipairs(cfg.allowedTemporaryPrefixes or {}) do
                if tostring(entry.id):sub(1,#prefix)==prefix then allowed=true;break end
            end
            if not allowed then return 'effects' end
        end
    end
end
function M.admissionReason(actor,equipment)
    return M.equipmentReason(actor,equipment) or M.magicReason(actor)
end
function M.partnerId(data,actor)
    local id=M.id(actor)
    if id==data.playerId then return data.opponentId end
    if id==data.opponentId then return data.playerId end
end
-- Ordinary retaliation must not compete with the quest-owned Combat package
-- or turn a sanctioned punch into hostility that survives the result.
function M.managesPair(actor,other)
    local otherId=M.id(other);if not otherId then return false end
    local data=M.active(actor) or M.ceasefire(actor)
    return data~=nil and M.partnerId(data,actor)==otherId
end
return M
