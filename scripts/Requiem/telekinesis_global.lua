---@omw-context global
-- Missing-LuaPhysics fallback: move the original item, never clone or auto-pickup.
local types=require('openmw.types')
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.telekinesis
local debug=require('scripts.Requiem.debug_log')
local portable={types.Weapon,types.Armor,types.Clothing,types.Potion,types.Ingredient,
    types.Miscellaneous,types.Book,types.Apparatus,types.Lockpick,types.Probe,types.Repair,types.Light}
local function valid(o)return o and o:isValid() and o.cell end
local function place(data)
    if cfg.enabled==false or type(data)~='table' then return end
    local player,item,point=data.player,data.target,data.destination
    if not valid(player) or not types.Player.objectIsInstance(player) or not valid(item) or not point then return end
    if item.recordId==balance.magic.alteration.spells.requiem_alt_light.orb.recordId then return end
    if not player.cell:isInSameSpace(item) then return end
    if (item.position-player.position):length()>cfg.maxGrabDistance then return end
    local c=cfg.fallbackPlacement
    if not ((point-player.position):length()<=c.distance+c.height) then return end
    local allowed=false
    for _,t in ipairs(portable)do if t.objectIsInstance(item)then allowed=true;break end end
    if not allowed then return end
    local ok,err=pcall(item.teleport,item,player.cell,point,item.rotation)
    debug.print('[Requiem:Telekinesis] FALLBACK PLACE | ok='..tostring(ok)..' | record='..tostring(item.recordId)..' | error='..(ok and '' or tostring(err)))
end
return {eventHandlers={RequiemTelekinesisPlaceItem=place}}
