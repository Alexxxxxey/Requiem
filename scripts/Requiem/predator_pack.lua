-- Tactical slots for already engaged, visually confirmed predators. No detector
-- or Combat dispatch: the existing observer remains the hostility authority.
local M={}
function M.new(core,world,types,balance,valid,sameSpace)
    local members={}
    local cfg=balance.creatures.predatorTactics
    local function eligible(actor)
        if not valid(actor) or actor.enabled==false or not types.Creature.objectIsInstance(actor)
            or types.Actor.isDead(actor) then return false end
        local profile=balance.creatures.byRecordId[string.lower(tostring(actor.recordId or ''))]
        return profile and profile.tacticsProfile=='pack_predator'
    end
    local function refresh()
        local now=core.getSimulationTime()
        local list={}
        for id,entry in pairs(members) do
            if cfg.enabled~=true or entry.expiresAt<=now or not eligible(entry.actor)
                or not valid(entry.target) or types.Actor.isDead(entry.target)
                or not sameSpace(entry.actor,entry.target) then members[id]=nil
            else list[#list+1]=entry end
        end
        table.sort(list,function(a,b) return tostring(a.actor.id)<tostring(b.actor.id) end)
        local assigned={}
        for _,seed in ipairs(list) do
            if not assigned[seed.actor.id] then
                local group={}
                for _,entry in ipairs(list) do
                    if not assigned[entry.actor.id] and entry.target==seed.target
                        and sameSpace(seed.actor,entry.actor)
                        and (entry.actor.position-seed.actor.position):length()<=cfg.packRadius then
                        assigned[entry.actor.id]=true;group[#group+1]=entry
                    end
                end
                for slot,entry in ipairs(group) do
                    entry.actor:sendEvent('Requiem_PredatorSlot',{target=entry.target,
                        slot=slot,count=#group,angleDegrees=(slot-1)*360/#group,
                        expiresAt=entry.expiresAt})
                end
            end
        end
    end
    return {
        intent=function(data)
            if type(data)~='table' or not valid(data.source) then return end
            if data.active~=true then members[data.source.id]=nil
            elseif eligible(data.source) and data.target==world.players[1]
                and valid(data.target) and sameSpace(data.source,data.target) then
                members[data.source.id]={actor=data.source,target=data.target,
                    expiresAt=core.getSimulationTime()+cfg.intentTtl}
            end
            refresh()
        end,
        clear=function() members={} end,
    }
end
return M
