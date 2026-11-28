-- Shared component of racial_effects.lua, not an additional local stat owner.
-- Reconcile only after init/load or an explicit local tag change.
local rules=require('scripts.Requiem.actor_trait_rules')
local M={}
local function list(set)
    local out={};for id in pairs(set or {}) do out[#out+1]=id end
    table.sort(out);return out
end
local function asSet(ids)
    local out={};for _,id in ipairs(ids or {}) do out[id]=true end;return out
end
local function signature(value)
    if type(value)~='table' then return type(value)..':'..tostring(value) end
    local keys={};for k in pairs(value) do keys[#keys+1]=k end
    table.sort(keys,function(a,b) return tostring(a)<tostring(b) end)
    local parts={};for _,k in ipairs(keys) do parts[#parts+1]=signature(k)..'='..signature(value[k]) end
    return '{'..table.concat(parts,';')..'}'
end
function M.new(env)
    local actor,Actor,core,I=env.self,env.Actor,env.core,env.interfaces
    local dirty,profile,profileSignature=true,nil,nil
    local revision=0
    local removedNative,ownedSpells={},{}
    local function add(book,id)
        if book[id]~=nil then return true end
        local record=core.magic.spells.records[id]
        if not record then return false end
        return pcall(function() book:add(record) end)
    end
    local function remove(book,id)
        if book[id]==nil then return true end
        return pcall(function() book:remove(id) end)
    end
    local function reconcile()
        local tags=I.RequiemActorTags and I.RequiemActorTags.getTags() or {}
        local nextProfile=rules.resolve(actor.recordId,tags,{kind=env.kind()})
        local nextSignature=signature(nextProfile)
        if nextSignature~=profileSignature then
            profile,profileSignature=nextProfile,nextSignature
            revision=revision+1
        end
        local book=Actor.spells(actor)
        if not book then return end
        local wanted=asSet(profile.passiveAbilities)
        local removals=asSet(profile.nativeSpellRemovals)
        -- Restore only native spells actually removed by this current owner.
        -- Quest diseases and Good Beast's separate regeneration are never listed.
        for id in pairs(removedNative) do
            if not removals[id] and add(book,id) then removedNative[id]=nil end
        end
        for id in pairs(removals) do
            if book[id]~=nil and remove(book,id) then removedNative[id]=true end
        end
        for _,def in ipairs(rules.passiveDefinitions()) do
            if not wanted[def.id] then remove(book,def.id) end
        end
        for id in pairs(ownedSpells) do
            if not wanted[id] and remove(book,id) then ownedSpells[id]=nil end
        end
        for id in pairs(wanted) do if add(book,id) then ownedSpells[id]=true end end
        dirty=false
    end
    local api={}
    function api.invalidate() dirty=true end
    function api.update() if dirty then reconcile() end end
    function api.getProfile()
        if dirty then reconcile() end
        return profile
    end
    function api.getRevision()
        if dirty then reconcile() end
        return revision
    end
    function api.onInit()
        dirty=true;profile=nil;profileSignature=nil;revision=0
        removedNative={};ownedSpells={}
    end
    function api.onLoad(data)
        api.onInit()
        if type(data)=='table' then
            removedNative=asSet(data.removedNative)
            ownedSpells=asSet(data.ownedSpells)
        end
    end
    function api.onSave()
        return {removedNative=list(removedNative),ownedSpells=list(ownedSpells)}
    end
    return api
end
return M
