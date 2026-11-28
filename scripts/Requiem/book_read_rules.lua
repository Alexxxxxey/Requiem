-- The alternate world Read action must not bypass quest activation scripts.
-- Both the aim prompt and the authoritative GLOBAL request use this policy.
local types=require('openmw.types')
local scriptedPickup=require('scripts.Requiem.scripted_pickup_rules')
local M={}
-- Activation identity is content, not transient instance/read eligibility.
-- In particular, moving a book must not turn an unavailable Take into Read.
function M.hasSpecialActivation(item,record)
    if not item or not item:isValid() or not types.Book.objectIsInstance(item) then return false end
    record=record or types.Book.record(item)
    return (record and record.mwscript and record.mwscript~='' and not scriptedPickup.isReviewedPassive(item,record))
        or (item.globalVariable and item.globalVariable~='') or false
end
function M.isMagicScroll(item)
    if not item or not types.Book.objectIsInstance(item)then return false end
    local record=types.Book.record(item)
    return record.isScroll==true and record.enchant~=nil and record.enchant~=''
end
function M.isOrdinaryWorldBook(item)
    if not item or not item:isValid() or not types.Book.objectIsInstance(item)
        or item.parentContainer or not item.enabled or item.count<=0
        or not types.Item.isCarriable(item) then return false end
    local record=types.Book.record(item)
    return record~=nil and not M.hasSpecialActivation(item,record)
end
function M.canReadWorld(item,player)
    return M.isOrdinaryWorldBook(item) and not M.isMagicScroll(item)
        and not types.Actor.isDead(player) and not types.NPC.isWerewolf(player)
end
return M
