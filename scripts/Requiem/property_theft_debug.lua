-- Diagnostic correlation of normal loose-item activation and actual pickup.
-- Never handles the activation, transfers items, changes ownership or commits crime.
local core=require('openmw.core')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local cfg=require('scripts.Requiem.balance_config').stealthPrototype or {}
local debugLog=require('scripts.Requiem.debug_log')
local M={}
local pending,installed={},false
local function enabled() return cfg.theftDebugLogging==true and debugLog.enabled() end
local function valid(o) return o and o.isValid and o:isValid() end
local function bounty(actor)
    local ok,value=pcall(types.Player.getCrimeLevel,actor)
    return ok and value or 'unavailable'
end
local function onActivate(item,actor)
    if not enabled() or not valid(item) or not valid(actor) or not types.Player.objectIsInstance(actor)
        or item.parentContainer then return end
    local owner=item.owner
    local stat=types.NPC.stats.skills.sneak(actor)
    local row={item=item,player=actor,record=tostring(item.recordId),count=item.count,
        owner=tostring(owner.recordId or ''),faction=tostring(owner.factionId or ''),
        native=stat.modified,base=stat.base,bounty=bounty(actor),time=core.getSimulationTime()}
    pending[tostring(item.id)]=row
    debugLog.print(string.format('[Requiem:PropertyTheft] ACTIVATE | record=%s | count=%d | owner=%s | faction=%s | baseSneak=%.1f | nativeSneak=%.1f | bounty=%s',
        row.record,row.count,row.owner,row.faction,row.base,row.native,tostring(row.bounty)))
    -- nil: continue all handlers and the one standard activation/crime action.
end
function M.install()
    if installed or not I.Activation or not I.Activation.addHandlerForType then return end
    for _,name in ipairs({'Weapon','Armor','Clothing','Potion','Ingredient','Miscellaneous','Book','Apparatus','Lockpick','Probe','Repair','Light'}) do
        if types[name] then I.Activation.addHandlerForType(types[name],onActivate) end
    end
    installed=true
end
function M.confirm(data)
    if not enabled() or type(data)~='table' or not valid(data.player) or not types.Player.objectIsInstance(data.player)
        or not valid(data.item) or data.item.count~=0 then return end
    local key=tostring(data.item.id)
    local row=pending[key]
    pending[key]=nil
    if row and row.player~=data.player then return end
    local now=core.getSimulationTime()
    if row and now-row.time>cfg.theftDebugPendingSeconds then row=nil end
    debugLog.print(string.format('[Requiem:PropertyTheft] PICKUP | record=%s | count=%s | owner=%s | faction=%s | nativeSneak=%s | bountyBefore=%s | bountyAfter=%s | paired=%s',
        tostring(data.item.recordId),row and tostring(row.count) or 'unavailable',row and row.owner or 'unavailable',
        row and row.faction or 'unavailable',row and tostring(row.native) or 'unavailable',
        row and tostring(row.bounty) or 'unavailable',tostring(bounty(data.player)),tostring(row~=nil)))
end
function M.update()
    if not installed then M.install() end
    local now=core.getSimulationTime()
    for key,row in pairs(pending) do
        if not enabled() or now-row.time>cfg.theftDebugPendingSeconds then pending[key]=nil end
    end
end
function M.reset() pending={} end
return M
