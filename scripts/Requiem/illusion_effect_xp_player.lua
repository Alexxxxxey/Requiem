---@omw-context player
-- Cumulative victim reports survive current-save loading without cast XP or
-- replay. One latest sequence per target/owner slot ignores replaced sources
-- without discarding concurrent beneficial Courage and harmful control time.
local I=require('openmw.interfaces')
local types=require('openmw.types')
local rules=require('scripts.Requiem.illusion_control_rules')
local latest={}
local function number(v)
    v=tonumber(v)
    return v and v==v and v>=0 and v<math.huge and v or nil
end
local function receive(data)
    if type(data)~='table' then return end
    local def=rules.definition(data.spellId)
    local target=data.target
    local sequence=tonumber(tostring(data.sourceId):match('^requiem:illusion:(%d+)$'))
    local seconds=number(data.totalSeconds)
    if not def or not sequence or sequence<1 or not seconds or not target
        or not target:isValid() or not types.Actor.objectIsInstance(target)
        or seconds>rules.maxDuration(def)+1e-6 then return end
    seconds=math.min(seconds,rules.maxDuration(def))
    local key=tostring(target.id)..':'..rules.ownerSlot(def)
    local old=latest[key]
    if old and sequence<old.sequence then return end
    if not old or sequence>old.sequence then old={sequence=sequence,seconds=0};latest[key]=old end
    if seconds<=old.seconds then return end
    local delta=seconds-old.seconds
    -- Advance even if the API is unavailable; never build deferred XP debt.
    old.seconds=seconds
    local api=I.RequiemLeveling
    if api and type(api.addSkillUseXp)=='function' then
        api.addSkillUseXp('illusion',delta*def.xpPerSecond,'timed-illusion-control')
    end
end
local function save()
    local result={}
    for key,value in pairs(latest) do result[key]={sequence=value.sequence,seconds=value.seconds} end
    return {latest=result}
end
local function load(data)
    latest={}
    for key,value in pairs(type(data)=='table' and data.latest or {}) do
        local sequence=number(value.sequence)
        local seconds=number(value.seconds)
        if type(key)=='string' and sequence and sequence>=1 and seconds then
            latest[key]={sequence=sequence,seconds=seconds}
        end
    end
end
return {eventHandlers={RequiemIllusionEffectTimeXp=receive},
    engineHandlers={onSave=save,onLoad=load,onInit=function()load(nil)end}}
