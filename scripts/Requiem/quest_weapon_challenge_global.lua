---@omw-context global
-- Quest journal authority only. Original shrine script retains item/reward flow.
local core=require('openmw.core')
local world=require('openmw.world')
local types=require('openmw.types')
local cfg=require('scripts.Requiem.balance_config').questWeaponChallenges
local pending={}
local function validTarget(target,p)
    return target and target:isValid() and types.Actor.objectIsInstance(target)
        and tostring(target.recordId):lower()==p.targetRecordId
        and types.Actor.stats.dynamic.health(target).current<=0
end
local function acknowledge(target,id,stage)
    target:sendEvent('RequiemQuestWeaponAcknowledged',{profileId=id,stage=stage})
end
local function outcome(data)
    if not cfg.enabled or type(data)~='table' then return end
    local p=cfg.profiles[data.profileId]
    local player=world.players[1]
    if not p or not player or not validTarget(data.target,p) then return end
    local quest=types.Player.quests(player)[p.questId]
    if quest.stage<p.minimumStage then return end
    if quest.stage>=p.resultStage then acknowledge(data.target,data.profileId,quest.stage);return end
    local key=tostring(data.target.id)
    if pending[key] then return end
    local stage=data.valid==true and type(data.forkHits)=='number' and data.forkHits>0
        and p.successStage or p.failureStage
    pending[key]={target=data.target,profileId=data.profileId,stage=stage,wait=0}
    quest:addJournalEntry(stage)
end
return {eventHandlers={RequiemQuestWeaponOutcome=outcome},engineHandlers={
    onUpdate=function(dt)
        if not next(pending) or core.isWorldPaused() then return end
        local player=world.players[1];if not player then return end
        for key,row in pairs(pending)do
            local p=cfg.profiles[row.profileId]
            if not p or not validTarget(row.target,p) then pending[key]=nil
            else
                local quest=types.Player.quests(player)[p.questId]
                if quest.stage>=p.resultStage then
                    acknowledge(row.target,row.profileId,quest.stage);pending[key]=nil
                else
                    row.wait=row.wait+dt
                    if row.wait>=cfg.journalConfirmationSeconds then
                        row.wait=0;quest:addJournalEntry(row.stage)
                    end
                end
            end
        end
    end,
    onSave=function()return {pending=pending}end,
    onLoad=function(data)pending=data and data.pending or {}end}}
