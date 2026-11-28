-- State belongs to the existing race-preview PLAYER owner. Engine sessions
-- and queued actions are transient; only the current desired selection saves.
local ui=require('openmw.ui')
local self=require('openmw.self')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local selection=require('scripts.RequiemEngineUI.appearance_selection')
local M={}

function M.api()
    local ok,api=pcall(function()return ui._requiemChargenAppearance end)
    if not ok or not api or api.version~=1 then return nil end
    for _,name in ipairs({'begin','get','races','choices','apply','finish'})do
        if type(api[name])~='function' then return nil end
    end
    return api
end

local function tuple(value)
    return value and {race=value.race,isMale=value.male==true,head=value.head or '',hair=value.hair or ''}
end
local function rows(values)
    local result={}
    for _,id in ipairs(values or {})do result[#result+1]={id=id}end
    return result
end
local function code(value)
    value=tostring(value or '')
    return value:match('(appearance%-[%w_%-]+)')or (value:match('^[%w_%-]+$') and value)or 'apply_failed'
end

function M.new(allowed)
    local state={status='idle',revision=0,races={},options={heads={},hairs={}},sequence=0}
    local session,request,verified,finishSent,pendingAppearance
    local api=M.api()
    local function changed()state.revision=state.revision+1 end
    local function fail(reason)
        state.status='error';state.errorCode=code(reason);verified=false;finishSent=false;pendingAppearance=nil;changed()
        if state.errorCode=='appearance-session-closed' then session=nil end
    end
    local function invoke(fn,...)
        local ok,value=pcall(fn,...)
        if not ok then fail(value);return false end
        return true,value
    end
    local function options(value)
        local ok,valueOptions=invoke(api.choices,self,session,value.race,value.isMale)
        if not ok then return nil end
        return {heads=rows(valueOptions.heads),hairs=rows(valueOptions.hairs)}
    end
    local function applyPending()
        local value=pendingAppearance
        if not value then return true end
        local race=types.NPC.races.records[value.race]
        if race and race.isBeast then
            local boots=types.Actor.getEquipment(self,types.Actor.EQUIPMENT_SLOT.Boots)
            if boots then
                -- The shared equipment owner composes this removal with every
                -- other queued slot change, including paused chargen updates.
                local owner=I.RequiemEquipmentCompatibility
                local ok,accepted=pcall(function()return owner.requestUnequip(boots)end)
                if not ok or accepted~=true then fail('appearance-footwear-removal-failed');return false end
                return true -- Wait for actual removal before rebuilding the beast body.
            end
        end
        pendingAppearance=nil
        return invoke(api.apply,self,session,value)
    end
    local function submit(value)
        if not allowed() or not session then return false end
        local available=options(value)
        local normalized=selection.normalize(value,available)
        if not normalized then fail('invalid_options');return false end
        state.draft=normalized;state.options=available;state.sequence=state.sequence+1
        request='appearance:'..tostring(state.sequence)
        state.requestId=request;state.status='pending';state.errorCode=nil;verified=false;finishSent=false
        changed()
        pendingAppearance={id=request,race=normalized.race,male=normalized.isMale,
            head=normalized.head,hair=normalized.hair}
        return applyPending()
    end
    local function begin()
        local ok,newSession=invoke(api.begin,self)
        if not ok then return false end
        session=newSession
        local got,snapshot=invoke(api.get,self,session)
        if not got then return false end
        state.actual=tuple(snapshot.actual)
        local listed,races=invoke(api.races,self,session)
        if not listed then return false end
        state.races=races
        local desired=state.draft or tuple(snapshot.actual)
        if not selection.index(races,desired.race)then
            if not races[1]then fail('no_playable_races');return false end
            desired.race=races[1].id
        end
        -- Even the default tuple must reach native apply/finish once.
        return submit(desired)
    end
    local function matches(snapshot)
        if snapshot.session~=session or snapshot.requestId~=request then return false end
        if not selection.equal(state.draft,tuple(snapshot.actual)) then return false end
        local actual=types.NPC.record(self)
        return selection.equal(state.draft,{race=actual.race,isMale=actual.isMale==true,
            head=actual.head or '',hair=actual.hair or ''})
    end
    local object={state=state}
    function object.poll()
        if not allowed() then return end
        if not session then
            if state.status~='error' then begin()end
            return
        end
        if state.status=='error' then return end
        if pendingAppearance then applyPending();return end
        local ok,snapshot=invoke(api.get,self,session)
        if not ok then session=nil;return end
        if snapshot.requestId~=request then return end -- An older queue result is not this selection.
        if snapshot.status=='error' then fail(snapshot.errorCode or snapshot.error);return end
        if (snapshot.status=='applied' or snapshot.status=='finished') and matches(snapshot)then
            local nextStatus=state.finishRequested and finishSent and snapshot.status=='applied' and 'finishing' or snapshot.status
            if state.status~=nextStatus or not verified then
                state.status=nextStatus;verified=true;state.errorCode=nil
                state.actual=selection.copy(state.draft);changed()
            end
            if state.finishRequested and snapshot.status=='applied' and not finishSent then
                finishSent=true;state.status='finishing';changed()
                invoke(api.finish,self,session,request)
            end
        end
    end
    function object.ready()return verified and state.status=='applied' and not state.finishRequested end
    function object.finished()return verified and state.status=='finished' and state.finishRequested==true end
    function object.canEdit()
        return allowed() and session~=nil and state.draft~=nil and not state.finishRequested
    end
    function object.choose(field,value)
        if not object.canEdit() then return false end
        local draft=selection.copy(state.draft)
        if field=='race' and not selection.index(state.races,value)then return false end
        if field~='race' and field~='isMale' then return false end
        draft[field]=value
        return submit(draft)
    end
    function object.cycle(field,direction)
        if not object.canEdit() then return false end
        local values=field=='head' and state.options.heads or field=='hair' and state.options.hairs
        if not values or #values==0 then return false end
        local draft=selection.copy(state.draft)
        draft[field]=selection.cycle(values,draft[field],direction)
        return submit(draft)
    end
    function object.continue()
        if not allowed() or not object.ready()then return false end
        state.finishRequested=true;state.status='finishing';finishSent=true;changed()
        return invoke(api.finish,self,session,request)
    end
    function object.retry()
        if not allowed() or state.status~='error' then return false end
        if not session then state.status='idle';begin()else submit(state.draft)end
        return true
    end
    function object.save()
        return {draft=selection.copy(state.draft),sequence=state.sequence,
            requestId=state.requestId,finishRequested=state.finishRequested==true}
    end
    function object.load(data)
        session,request,verified,finishSent,pendingAppearance=nil,nil,false,false,nil
        state.status='idle';state.errorCode=nil
        state.draft=type(data)=='table' and selection.copy(data.draft)or nil
        state.sequence=type(data)=='table' and tonumber(data.sequence)or 0
        state.finishRequested=type(data)=='table' and data.finishRequested==true
        changed()
    end
    function object.reset()
        object.load(nil)
    end
    return object
end

return M
