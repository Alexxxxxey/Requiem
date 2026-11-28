-- Global direct native payload application. Native ActiveSpells owns duration,
-- save/load, dispel, absorption/reflection and harmful actor reaction. Custom
-- effect IDs do not inherit vanilla magic-resistance mappings in OpenMW.
local types=require('openmw.types')
local core=require('openmw.core')
local rules=require('scripts.Requiem.mobility_load')
local cfg=require('scripts.Requiem.balance_config').mobilityMagic
local pending={}
local M={}
local function notify(data,result)
    if data.reflected~=true and data.actor:isValid() then data.actor:sendEvent('RequiemTargetedSpellResult',{token=data.token,result=result}) end
end
local function snapshots(actor,kind)
    local ids={}
    for _,row in ipairs(rules.instances(actor,kind)) do ids[row.id]=true end
    return ids
end
local function strongestOnly(actor,kind)
    local rows=rules.instances(actor,kind)
    table.sort(rows,function(a,b)
        if a.magnitude~=b.magnitude then return a.magnitude>b.magnitude end
        return a.remaining>b.remaining
    end)
    for i=2,#rows do types.Actor.activeSpells(actor):remove(rows[i].id) end
end
function M.apply(target,id,empowered,data)
    if not target or not types.Actor.objectIsInstance(target) or types.Actor.isDead(target) then
        return {result='INVALID_TARGET'}
    end
    local kind=rules.kind(id)
    local magnitude=cfg[kind][empowered and 'empowered' or 'normal']
    -- Do not replace/refresh a stronger native instance with a weak recast.
    if rules.strength(target,kind,true)>magnitude then return {result='UNCHANGED'} end
    if data.stability == true then
        local final=require('scripts.Requiem.alteration_perks').duration(id,cfg[kind].duration,function()return true end)
        require('scripts.Requiem.debug_log').print(string.format(
            '[Requiem:Alteration:Stability] DURATION | spell=%s | base=%.1f | x%.2f | final=%.1f',
            id,cfg[kind].duration,final/cfg[kind].duration,final))
    end
    local before=snapshots(target,kind)
    types.Actor.activeSpells(target):add({id=id,effects={(empowered and 1 or 0) + (data.stability == true and 2 or 0)},caster=data.actor,
        stackable=true, ignoreResistances=kind=='feather',
        ignoreReflect=kind=='feather' or data.projectileWardChecked==true, ignoreSpellAbsorption=kind=='feather'})
    pending[#pending+1]={data=data,target=target,kind=kind,before=before,elapsed=0}
    return {result='PENDING'}
end
function M.update(dt)
    if core.isWorldPaused() then return end
    for i=#pending,1,-1 do
        local p=pending[i]
        p.elapsed=p.elapsed+dt
        local applied=false
        if p.target:isValid() then
            for _,row in ipairs(rules.instances(p.target,p.kind)) do
                if not p.before[row.id] and row.magnitude>0 then applied=true end
            end
        end
        if applied or p.elapsed>=cfg.applicationTimeout or not p.target:isValid() then
            if p.target:isValid() then strongestOnly(p.target,p.kind) end
            -- Reflection may have put this same payload on its caster instead.
            if p.data.actor:isValid() then strongestOnly(p.data.actor,p.kind) end
            notify(p.data,applied and 'APPLIED' or 'NO_EFFECT')
            table.remove(pending,i)
        end
    end
end
function M.reset()pending={}end
return M
