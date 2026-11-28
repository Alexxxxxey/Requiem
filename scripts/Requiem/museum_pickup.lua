---@omw-context global
-- A staged replacement inside the existing theft receipt owner. The display
-- stays in the world until our distinct incoming artifact has really arrived.
local core=require('openmw.core')
local world=require('openmw.world')
local types=require('openmw.types')
local rules=require('scripts.Requiem.scripted_pickup_rules')
local profiles=require('scripts.Requiem.museum_pickup_profiles')
local M={}
local markerId
local function valid(o)return o and o:isValid()end
local function variables(actor)
    if not valid(actor)or actor.recordId~=profiles.curator.id then return end
    local script=world.mwscript.getLocalScript(actor)
    if script and script.recordId:lower()==profiles.curator.script then return script.variables end
end
local function marker()
    if markerId and types.Creature.records[markerId]then return markerId end
    local template=types.Creature.records.rat
    if not template then return end
    markerId=world.createRecord(types.Creature.createRecordDraft{template=template,
        name='Requiem museum transaction',isEssential=false,isRespawning=false}).id
    return markerId
end
function M.prepare(player,item,plan,reach)
    if not types[plan.kind].records[plan.targetId]then return end
    local c=profiles.curator
    local curator=world.getObjectByFormId(core.getFormId(c.file,c.index))
    local vars=variables(curator)
    local previous=vars and vars[plan.variable]
    if previous~=2 and previous~=3 then return end
    local id=marker()
    if not id then return end
    return {sourceId=item.recordId,targetId=plan.targetId,variable=plan.variable,
        curator=curator,previous=previous,markerId=id,reach=reach}
end
function M.queue(row)
    local r=row.replacement
    local artifact=world.createObject(r.targetId,1)
    r.incoming=artifact
    types.Item.itemData(artifact).soul=r.markerId
    artifact:moveInto(row.player)
end
local function carrier(row)
    if not valid(row.player)then return end
    for _,item in ipairs(types.Actor.inventory(row.player):findAll(row.id))do
        if valid(item)and item.count>0 and types.Item.itemData(item).soul==row.replacement.markerId then return item end
    end
end
function M.confirm(row,paid)
    local r=row.replacement
    local artifact=carrier(row)
    if paid then
        if artifact then
            -- Remove the technical marker only after the shared receipt has
            -- proved source loss + destination gain. The ordinary reinsert may
            -- merge; it must never create another artifact on load or retry.
            types.Item.itemData(artifact).soul=nil
            local record=artifact.type.record(artifact)
            -- Native MWScript items cannot stack. Reinserting one would also
            -- set OnPCAdd twice, unlike the original museum's single AddItem.
            if not record.mwscript or record.mwscript==''then artifact:moveInto(row.player)end
        end
        return true
    end
    local source,player=row.chest,row.player
    local plan=valid(source)and rules.museum(source)
    local vars=variables(r.curator)
    if not artifact or artifact.count~=1 or artifact.parentContainer~=player or not plan
        or plan.targetId~=r.targetId or plan.variable~=r.variable or source.parentContainer or not source.enabled
        or not valid(player)or types.Actor.isDead(player)or not player.cell or not source.cell
        or not player.cell:isInSameSpace(source)or (player.position-source.position):length()>r.reach
        or not vars or vars[r.variable]~=r.previous then
        if artifact then artifact:remove()
        elseif valid(r.incoming)and r.incoming.count>0 then r.incoming:remove()end
        return false
    end
    local ok=pcall(function()
        vars[r.variable]=3
        source:remove(1)
    end)
    if source.count>0 then
        vars[r.variable]=r.previous
        artifact:remove()
        return false
    end
    if not ok then print('[Requiem:Theft] Museum source removal completed with an error')end
    return source.count==0
end
function M.save()return {markerId=markerId}end
function M.load(data)markerId=data and data.markerId end
return M
