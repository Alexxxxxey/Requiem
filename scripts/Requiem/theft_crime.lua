---@omw-context global
-- Preflight owned theft actions; confirm only verified inventory receipts.
-- Crimes.commitCrime is deliberately absent: it would roll native detection.
local core=require('openmw.core')
local types=require('openmw.types')
local world=require('openmw.world')
local cfg=require('scripts.Requiem.balance_config').stealthPrototype
local evidence=require('scripts.Requiem.crime_visual_evidence')
local consequences=require('scripts.Requiem.crime_consequences')
local pending,serial={},0
local M={}
local function valid(o)return o and o:isValid()end
local function live(a,p)
    return valid(a) and a.enabled~=false and a.cell and p.cell and p.cell:isInSameSpace(a)
        and types.Actor.isInActorsProcessingRange(a) and not types.Actor.isDead(a)
end
local function current(p)
    return valid(p.player) and valid(p.source) and p.player.cell and p.source.cell
        and p.player.cell:isInSameSpace(p.source) and not types.Actor.isDead(p.player)
        and (p.player.position-p.position):length()<=cfg.theftActionDriftDistance
        and core.getSimulationTime()-p.time<=cfg.pulseTtlSeconds
end
local function authorize(id,p,ready)
    if p.phase=='authorized' then return end
    p.phase='authorized'
    p.ready=ready and current(p)
    core.sendGlobalEvent('RequiemTheftAuthorized',{id=id,kind=p.kind,context=p.context,ready=p.ready})
end
local function finishEvidence(id,p)
    if p.received~=p.expected then return end
    for _,row in pairs(p.actors) do
        if not row.reply.ready then authorize(id,p,false);return end
        -- An unresolved ally chain cannot be classified as an unseen stranger.
        if row.observe and row.reply.eligible and evidence.followsPlayer(p,row.actor,{})==nil then
            authorize(id,p,false);return
        end
    end
    authorize(id,p,true)
end
function M.begin(player,source,kind,context)
    if not valid(player) or not types.Player.objectIsInstance(player) or not valid(source) then return end
    serial=serial+1
    local id='theft:'..serial
    pending[id]={player=player,source=source,kind=kind,context=context,
        position=player.position,time=core.getSimulationTime(),phase='profile',actors={}}
    -- A fresh player-side profile also works when the inventory pauses time.
    player:sendEvent('RequiemTheftProfileRequest',{id=id})
    return id
end
function M.profile(data)
    local p=pending[data.id]
    if not p or p.phase~='profile' or data.player~=p.player then return end
    if type(data.profile)~='table' or data.profile.version~=1 or not current(p) then
        authorize(data.id,p,false);return
    end
    p.phase='witness';p.expected=0;p.received=0
    local radius=math.max(0,core.getGMST('fAlarmRadius'))
    for _,actor in ipairs(world.activeActors) do
        if actor~=p.player and live(actor,p.player) then
            p.actors[actor.id]={actor=actor,observe=types.NPC.objectIsInstance(actor)
                and (actor.position-p.player.position):length()<=radius}
            p.expected=p.expected+1
        end
    end
    for _,row in pairs(p.actors) do
        row.actor:sendEvent('RequiemTheftWitnessCheck',{id=data.id,player=p.player,
            profile=data.profile,observe=row.observe})
    end
    -- Two context hops form a drain barrier for one-shot local replies. A
    -- missing/disabled observer rejects the action, including in paused menus.
    p.player:sendEvent('RequiemTheftWitnessBarrier',{id=data.id})
    finishEvidence(data.id,p)
end
function M.witness(data)
    local p=pending[data.id]
    if not p or p.phase~='witness' or data.player~=p.player or not valid(data.actor) then return end
    local row=p.actors[data.actor.id]
    if not row or row.actor~=data.actor or row.reply or type(data.follow)~='table' then return end
    row.reply={follow=data.follow,ready=data.ready==true,candidate=data.candidate==true,
        eligible=data.eligible==true,guard=data.guard==true,alarm=tonumber(data.alarm) or 0}
    p.received=p.received+1
    finishEvidence(data.id,p)
end
function M.barrier(data)
    core.sendGlobalEvent('RequiemTheftWitnessSeal',data)
end
function M.seal(data)
    local p=pending[data.id]
    if p and p.phase=='witness' and data.player==p.player then authorize(data.id,p,false) end
end
function M.authorized(id,player,source)
    local p=pending[id]
    return p and p.phase=='authorized' and p.ready and p.player==player and p.source==source and current(p) or false
end
function M.arm(id,player,source)
    if not M.authorized(id,player,source) then return false end
    pending[id].phase='transferring'
    return true
end
function M.cancel(id)if id then pending[id]=nil end end
function M.commit(id,value,victim,faction)
    local p=pending[id]
    if not p or p.phase~='transferring' or not p.ready then return end
    pending[id]=nil -- consume before any side effect, never replay on load
    local seen,reporter=false,false
    local responders={}
    for _,row in pairs(p.actors) do
        if row.observe and row.reply and row.reply.eligible and live(row.actor,p.player)
            and evidence.followsPlayer(p,row.actor,{})==false then
            seen=seen or row.reply.candidate
            reporter=reporter or row.reply.alarm>=100
            responders[#responders+1]=row
        end
    end
    if not seen then return end
    value=math.max(0,tonumber(value) or 0)
    if reporter then
        consequences.addBounty(p.player,math.max(1,math.floor(value*core.getGMST('fCrimeStealing'))))
        -- Faction-owned property has a public expulsion API. NPC primary
        -- faction and native crime IDs are not exposed by stock Lua.
        if faction and faction~='' and types.NPC.getFactionRank(p.player,faction)>0 then
            types.NPC.expel(p.player,faction)
        end
    end
    p.player:sendEvent('RequiemTheftNoticed',{reported=reporter})
    for _,row in ipairs(responders) do
        row.actor:sendEvent('RequiemTheftReact',{player=p.player,guard=row.reply.guard and reporter,
            victim=row.actor==victim,value=value,reported=reporter})
    end
end
function M.update()
    for id,p in pairs(pending) do
        if p.phase~='authorized' and p.phase~='transferring' and (not valid(p.player) or not valid(p.source)
            or core.getSimulationTime()-p.time>cfg.pulseTtlSeconds) then authorize(id,p,false) end
    end
end
function M.save()return {pending=pending,serial=serial}end
function M.load(data)
    pending={};serial=data and data.serial or 0
    -- Uncommitted preflights cancel on load; confirmed transfers retain their
    -- frozen evidence until the persisted receipt consumes the authorization.
    for id,p in pairs(data and data.pending or {}) do
        if p.phase=='transferring' and p.ready then pending[id]=p end
    end
end
return M
