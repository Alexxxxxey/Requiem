-- Victim-local physical control lifetime. Combat owns the native reaction and
-- Fatigue lease; this helper only tracks its end and subsequent immunity.
local M = {}

function M.new(cfg, isPlaying)
    local state = {kind=nil, groups={}, elapsed=0, seenPlaying=false, immunityRemaining=0}
    local api = {}
    local function finish()
        state.kind=nil
        state.groups={}
        state.elapsed=0
        state.seenPlaying=false
        state.immunityRemaining=math.max(0,tonumber(cfg.controlImmunitySeconds) or 0)
    end
    function api:canReact()
        return state.kind==nil and state.immunityRemaining<=0
    end
    function api:begin(kind)
        if not self:canReact() or (kind~='STAGGER' and kind~='KNOCKDOWN') then return false end
        state.kind=kind
        state.groups={}
        state.elapsed=0
        state.seenPlaying=false
        return true
    end
    function api:onAnimation(group)
        if not state.kind then return end
        local name=string.lower(tostring(group or ''))
        local matches=state.kind=='STAGGER'
            and (name:match('^hit%d*$') or name:match('^swimhit%d*$'))
            or state.kind=='KNOCKDOWN'
            and (name:match('^knockout') or name:match('^swimknockout')
                or name:match('^knockdown') or name:match('^swimknockdown'))
        if matches then state.groups[name]=true end
    end
    function api:update(dt, ownKnockdownActive)
        dt=math.max(0,tonumber(dt) or 0)
        if not state.kind then
            state.immunityRemaining=math.max(0,state.immunityRemaining-dt)
            return
        end
        state.elapsed=state.elapsed+dt
        local playing=false
        for group in pairs(state.groups) do
            if isPlaying(group)==true then playing=true end
        end
        if playing then state.seenPlaying=true; return end
        if state.kind=='KNOCKDOWN' and ownKnockdownActive then return end
        if not state.seenPlaying and state.elapsed < math.max(0,tonumber(cfg.nativeReactionStartGraceSeconds) or 0) then return end
        finish()
    end
    function api:onSave()
        local groups={}
        for group in pairs(state.groups) do groups[group]=true end
        return {kind=state.kind,groups=groups,elapsed=state.elapsed,
            seenPlaying=state.seenPlaying,immunityRemaining=state.immunityRemaining}
    end
    function api:onLoad(data)
        data=type(data)=='table' and data or {}
        state.kind=(data.kind=='STAGGER' or data.kind=='KNOCKDOWN') and data.kind or nil
        state.groups={}
        for group,enabled in pairs(type(data.groups)=='table' and data.groups or {}) do
            if enabled then self:onAnimation(group) end
        end
        state.elapsed=math.max(0,tonumber(data.elapsed) or 0)
        state.seenPlaying=data.seenPlaying==true
        state.immunityRemaining=math.max(0,tonumber(data.immunityRemaining) or 0)
    end
    function api:getState() return self:onSave() end
    return api
end

return M
