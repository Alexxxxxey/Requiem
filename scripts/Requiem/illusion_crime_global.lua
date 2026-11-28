---@omw-context global
-- Stock Assault always counts its victim. Gate it with independent evidence,
-- then leave bounty, disposition, faction and crime-ID consequences to Crimes.
local core=require('openmw.core')
local types=require('openmw.types')
local world=require('openmw.world')
local I=require('openmw.interfaces')
local balance=require('scripts.Requiem.balance_config')
local log=require('scripts.Requiem.debug_log')
local pending={}
local M={}
local function debug(message)
    if log.enabled() then log.print('[Requiem:IllusionCrime] '..message) end
end
local function valid(actor)
    if not actor or type(actor.isValid)~='function' then return false end
    local ok,value=pcall(actor.isValid,actor);return ok and value==true
end
local function live(actor,player)
    return valid(actor) and actor.enabled~=false and actor.cell and player.cell and player.cell:isInSameSpace(actor)
        and types.Actor.isInActorsProcessingRange(actor) and not types.Actor.isDead(actor)
end
local function radius()return math.max(0,tonumber(core.getGMST('fAlarmRadius')) or 0)end
local function timeout()return math.max(0,tonumber(balance.illusion.controlCrimeWitnessTimeoutSeconds) or 0)end
local followsPlayer=require('scripts.Requiem.crime_visual_evidence').followsPlayer
local function findWitness(p)
    for _,row in pairs(p.actors) do
        if row.inRadius and row.actor~=p.player and row.actor~=p.victim
            and row.reply and row.reply.candidate==true and live(row.actor,p.player)
            and types.NPC.objectIsInstance(row.actor)
            and (row.actor.position-p.player.position):length()<=radius()
            and followsPlayer(p,row.actor,{})==false then return row.actor end
    end
end
local function finish(sourceId,p)
    -- Consume before the native call, including failures: retrying an exception
    -- after partial engine work could register a second crime.
    pending[sourceId]=nil
    if not p.confirmed or not p.eligible or not valid(p.player) or not live(p.victim,p.player) then
        debug('END | source='..sourceId..' | result='..(not p.confirmed and 'unconfirmed'
            or not p.eligible and 'ineligible' or 'invalid')
            ..' | replies='..p.received..'/'..p.expected)
        return
    end
    local witness=findWitness(p)
    if not witness then
        debug('END | source='..sourceId..' | result=no-independent-witness'
            ..' | replies='..p.received..'/'..p.expected)
        return
    end
    local api=I.Crimes
    local offense=types.Player.OFFENSE_TYPE and types.Player.OFFENSE_TYPE.Assault
    if not api or type(api.commitCrime)~='function' or offense==nil then
        log.print('[Requiem:IllusionCrime] UNAVAILABLE | source='..sourceId);return
    end
    local ok,result=pcall(api.commitCrime,p.player,{victim=p.victim,type=offense})
    if not ok or log.enabled() then
        log.print('[Requiem:IllusionCrime] ASSAULT | source='..sourceId
            ..' | witness='..tostring(witness.recordId)..' | ok='..tostring(ok)
            ..' | seen='..tostring(ok and result and result.wasCrimeSeen)..' | error='..tostring(not ok and result or '-'))
    end
end
local function ready(sourceId,p)
    -- Initial negative replies do not close the observation window. A positive
    -- independent witness can finish early once all frozen Follow nodes replied.
    if p.confirmed and (not p.eligible or p.remaining<=0
        or (p.received>=p.expected and findWitness(p))) then finish(sourceId,p) end
end
function M.begin(sourceId,player,victim,spellId)
    if pending[sourceId] or not valid(player) or not types.Player.objectIsInstance(player)
        or not types.NPC.objectIsInstance(victim) or types.Player.objectIsInstance(victim) then return end
    local p={player=player,victim=victim,spellId=spellId,actors={},received=0,expected=0,
        remaining=timeout(),applicationRemaining=balance.magicCasting.targeted.resultTimeout,
        confirmed=false,eligible=false}
    pending[sourceId]=p
    -- All same-space actors contribute Follow graph nodes, including summons;
    -- only third-party NPCs in alarm radius can supply visual testimony.
    for _,actor in ipairs(world.activeActors or {}) do
        if actor~=player and live(actor,player) then
            p.actors[actor.id]={actor=actor,inRadius=(actor.position-player.position):length()<=radius()}
            p.expected=p.expected+1
        end
    end
    debug('BEGIN | source='..sourceId..' | victim='..tostring(victim.recordId)
        ..' | expected='..p.expected)
    for _,row in pairs(p.actors) do
        local ok,err=pcall(row.actor.sendEvent,row.actor,'RequiemIllusionCrimeWitnessCheck',
            {sourceId=sourceId,player=player,victim=victim,remaining=p.remaining,
                observe=row.inRadius and row.actor~=victim and types.NPC.objectIsInstance(row.actor)})
        if not ok then debug('QUERY_FAILED | source='..sourceId..' | actor='..tostring(row.actor.id)
            ..' | error='..tostring(err)) end
    end
end
function M.witness(data)
    if type(data)~='table' then return end
    local p=pending[data.sourceId]
    if not p or p.remaining<=0 or data.player~=p.player or data.victim~=p.victim
        or not valid(data.actor) then return end
    local row=p.actors[data.actor.id]
    if not row or row.actor~=data.actor or not live(data.actor,p.player)
        or type(data.follow)~='table' then return end
    -- A reply may cross a frame boundary after the actor moves. Sight acquired
    -- outside native alarm range cannot become stored testimony on returning.
    local candidate=data.candidate==true and row.inRadius
        and (data.actor.position-p.player.position):length()<=radius()
    if row.reply then
        if row.reply.candidate or not candidate then return end
        -- Preserve the initial Follow graph and reply count on sight upgrades.
        row.reply.candidate=true
    else
        local follow={}
        for _,leader in ipairs(data.follow) do follow[#follow+1]=leader end
        row.reply={candidate=candidate,follow=follow}
        p.received=p.received+1
    end
    ready(data.sourceId,p)
end
function M.confirm(data)
    if type(data)~='table' then return end
    local p=pending[data.sourceId]
    if not p or p.confirmed or data.player~=p.player or data.victim~=p.victim
        or data.spellId~=p.spellId then return end
    p.confirmed=true;p.eligible=data.eligible==true
    debug('CONFIRMED | source='..data.sourceId..' | eligible='..tostring(p.eligible))
    ready(data.sourceId,p)
end
function M.update(dt)
    if core.isWorldPaused() then return end
    dt=math.max(0,tonumber(dt) or 0)
    for sourceId,p in pairs(pending) do
        p.remaining=math.max(0,p.remaining-dt)
        p.applicationRemaining=math.max(0,p.applicationRemaining-dt)
        if not valid(p.player) or not live(p.victim,p.player) then pending[sourceId]=nil
        elseif p.confirmed then ready(sourceId,p)
        elseif p.applicationRemaining<=0 then finish(sourceId,p) end
    end
end
function M.save()return pending end
function M.load(data)
    pending={}
    -- Preserve only already gathered evidence and the original remaining time.
    -- Never query new witnesses after load or replay a consumed crime.
    if type(data)~='table' then return end
    for sourceId,p in pairs(data) do
        if type(sourceId)=='string' and type(p)=='table' and valid(p.player) and valid(p.victim)
            and type(p.actors)=='table' and type(p.remaining)=='number' and p.remaining>=0
            and type(p.applicationRemaining)=='number' and p.applicationRemaining>0
            and type(p.expected)=='number' and type(p.received)=='number' then
            pending[sourceId]=p
        end
    end
end
return M
