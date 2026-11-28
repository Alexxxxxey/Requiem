-- Save-serializable Mark state and selection rules. No engine objects or UI.
-- Old-save migration is intentionally unsupported; current-state persistence remains required.
local M = {}
local LIMIT = 3 -- fixed design invariant, not a magnitude/balance parameter
local function finite(v)return type(v)=='number' and v==v and math.abs(v)<math.huge end
local function copyPoint(p)
    if type(p)~='table' or type(p.cellId)~='string' or p.cellId=='' then return nil end
    if not finite(p.x) or not finite(p.y) or not finite(p.z) or not finite(p.yaw) then return nil end
    return {cellId=p.cellId,x=p.x,y=p.y,z=p.z,yaw=p.yaw,
        name=type(p.name)=='string' and p.name or '',exterior=p.exterior==true}
end
function M.restore(saved)
    local result={version=1,slots={},active=nil}
    if type(saved)~='table' then return result end
    for i=1,LIMIT do result.slots[i]=copyPoint(type(saved.slots)=='table' and saved.slots[i]) end
    local active=saved.active
    if type(active)=='number' and active%1==0 and result.slots[active] then result.active=active end
    if not result.active then for i=1,LIMIT do if result.slots[i] then result.active=i;break end end end
    return result
end
function M.occupied(state)
    local result={}
    for i=1,LIMIT do if state.slots[i] then result[#result+1]=i end end
    return result
end
function M.markChoices(state,empowered)
    if empowered then return {1,2,3},true end
    local occupied=M.occupied(state)
    if #occupied==0 then return {1},false end
    return occupied,#occupied>1
end
function M.recallChoices(state,empowered)
    if not empowered then return state.active and {state.active} or {},false end
    local occupied=M.occupied(state)
    return occupied,#occupied>1
end
function M.set(state,slot,point,empowered)
    local allowed=M.markChoices(state,empowered)
    local valid=false
    for _,i in ipairs(allowed)do if i==slot then valid=true;break end end
    local copy=copyPoint(point)
    if not valid or not copy then return false end
    state.slots[slot]=copy;state.active=slot;return true
end
-- Call only after successful destination resolution/teleport, never on menu open.
function M.activate(state,slot)
    if not state.slots[slot] then return false end
    state.active=slot;return true
end
return M
