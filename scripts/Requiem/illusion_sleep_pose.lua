---@omw-context player npc creature
-- Historical module path; Sleep now leases the actual engine knockout state.
-- OpenMW owns all falling, looping, root movement and recovery animations.
local M={}
function M.new(log)
    local core=require('openmw.core')
    local balance=require('scripts.Requiem.balance_config')
    local knockout=require('scripts.Requiem.native_knockout')
    local source
    local prefix='sleep:'
    local function key(id) return prefix..id end
    local function valid(id) return type(id)=='string' and id~='' end
    local function enabled()
        return balance.illusion.enabled~=false and balance.illusion.sleepKnockout.enabled~=false
    end
    local function note(reason,id)
        if not log then return end
        local snapshot=knockout.snapshot()
        log('SLEEP_NATIVE | reason='..reason..' | source='..tostring(id or source or '-')
            ..' | rawFatigue='..tostring(snapshot.raw)..' | virtualFatigue='..tostring(snapshot.virtual)
            ..' | offset='..tostring(snapshot.offset))
    end
    local api={}
    function api.reset()
        -- Engine stats and the Combat-owned ledger load separately. Never
        -- return an old runtime debt into the newly loaded engine resource.
        source=nil
    end
    function api.isActive(id)
        return enabled() and valid(id) and knockout.has(key(id))
    end
    function api.begin(id)
        if not enabled() or not valid(id) then return false end
        if not knockout.begin(key(id)) then note('unavailable',id);return false end
        source=id;note('started');return true
    end
    function api.finish(id,reason)
        if not valid(id) then return false end
        local released=knockout.finish(key(id))
        if released then
            note(reason or 'wake',id)
            if source==id then source=nil end
        end
        return released
    end
    function api.transfer(oldId,newId)
        if not valid(oldId) or not valid(newId) or not knockout.transfer(key(oldId),key(newId)) then return false end
        source=newId;note('transferred');return true
    end
    function api.update(_,keepId)
        if core.isWorldPaused() then return true end
        local keep=enabled() and valid(keepId) and key(keepId) or nil
        local reconciled=knockout.releaseOthers(prefix,keep)
        local maintained=knockout.update()
        if source and not knockout.has(key(source)) then source=nil end
        return reconciled and maintained
    end
    function api.abort(reason)
        if source then api.finish(source,reason or 'abort') end
        knockout.releaseOthers(prefix,nil)
    end
    function api.save()
        return source and knockout.has(key(source)) and {sourceId=source} or nil
    end
    function api.load(data,id)
        source=nil
        if not enabled() or type(data)~='table' or data.sourceId~=id
            or not valid(id) or not knockout.has(key(id)) then return false end
        -- Adopt only the existing current-save lease. No reinjection, source
        -- reapplication or scripted animation restore takes place here.
        source=id;note('restored');return true
    end
    return api
end
return M
