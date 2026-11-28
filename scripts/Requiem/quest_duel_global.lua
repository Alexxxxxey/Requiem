---@omw-context global
-- Opt-in quest adapter and one authoritative session, never a world-wide AI
-- controller. Native dialogue requests admission; native bridge owns journal.
local core=require('openmw.core')
local world=require('openmw.world')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local storage=require('openmw.storage')
local rules=require('scripts.Requiem.quest_duel_rules')
local cfg=require('scripts.Requiem.balance_config').questDuels
local Actor,Player,NPC=types.Actor,types.Player,types.NPC
local section=storage.globalSection('RequiemQuestDuels')
local session,serial,elapsed=nil,0,0
local pendingResets={}
local ceasefire=nil
local ceasefireRemaining=0
local function valid(actor)
    local ok,result=pcall(function()return actor and actor:isValid() and Actor.stats.dynamic.health(actor).current>0 end)
    return ok and result==true
end
local function cell(actor)return string.lower(tostring(actor.cell and actor.cell.name or ''))end
local function globals(player)return world.mwscript.getGlobalVariables(player)end
local function stage(player,p)
    local quest=Player.quests(player)[p.questId]
    return quest and quest.stage
end
local function publish()
    section:set('active',session and {profileId=session.profileId,token=session.token,
        playerId=rules.id(session.player),opponentId=rules.id(session.opponent),status=session.status,
        suspended=session.playerAvailable~=true,combatStarting=session.combatStarting==true} or nil)
    section:set('ceasefire',ceasefire and {profileId=ceasefire.profileId,token=ceasefire.token,
        playerId=rules.id(ceasefire.player),opponentId=rules.id(ceasefire.opponent)} or nil)
    local resets={}
    for id,reset in pairs(pendingResets) do resets[id]={token=reset.token,health=reset.health} end
    section:set('resets',resets)
end
local function message(player,key)
    if player and player.sendEvent then player:sendEvent('RequiemQuestDuelNotice',{key=key}) end
end
local function participant(actor)return session and (actor==session.player or actor==session.opponent)end
local function matching(data)
    return session and type(data)=='table' and data.token==session.token and participant(data.actor)
end
local function locationValid(s)
    local p=rules.profile(s.profileId)
    return p and valid(s.player) and valid(s.opponent) and stage(s.player,p)==p.questStage
        and cell(s.player)==p.cellName:lower() and cell(s.opponent)==p.cellName:lower()
end
local function clear()
    session=nil;publish()
end
local function finish(outcome)
    if not session or session.status=='ending' then return end
    local p=rules.profile(session.profileId)
    session.status,session.outcome,session.wait='ending',outcome,0
    -- Native StopCombat and an already released punch may complete in different
    -- updates. Keep this exact pair peaceful after the active session is gone.
    ceasefire={profileId=session.profileId,token=session.token,player=session.player,opponent=session.opponent}
    ceasefireRemaining=cfg.postDuelGraceSeconds
    if outcome~='win' then
        pendingResets[rules.id(session.opponent)]={actor=session.opponent,token=session.token,
            health=session.opponentStartHealth}
    end
    publish()
    local g=globals(session.player)
    g[p.requestGlobal]=0
    g[p.resultGlobal]=outcome=='win' and 1 or outcome=='loss' and 2 or 3
    if p.duelActiveGlobal then g[p.duelActiveGlobal]=0 end
    message(session.player,outcome=='win' and 'QuestDuelWon' or outcome=='loss' and 'QuestDuelLost' or 'QuestDuelViolated')
end
local function healthy(actor,p)
    local h=Actor.stats.dynamic.health(actor)
    return h.current>math.max(p.minimumHealth or cfg.minimumHealth,
        ((h.base or 0)+(h.modifier or 0))*(p.surrenderHealthRatio or cfg.surrenderHealthRatio))
end
local function findOpponent(p)
    local found
    for _,actor in ipairs(world.activeActors or {}) do
        if NPC.objectIsInstance(actor) and tostring(actor.recordId):lower()==p.opponentRecordId
            and cell(actor)==p.cellName:lower() and valid(actor) then
            if found then return nil end
            found=actor
        end
    end
    return found
end
local function request(player,id,p)
    if session or stage(player,p)~=p.questStage or cell(player)~=p.cellName:lower() then return end
    local opponent=findOpponent(p)
    if not opponent then message(player,'QuestDuelUnavailable');return end
    if pendingResets[rules.id(opponent)] then message(player,'QuestDuelUnavailable');return end
    if p.duelActiveGlobal and (tonumber(globals(player)[p.duelActiveGlobal]) or 0)~=0 then
        message(player,'QuestDuelUnavailable');return
    end
    if rules.admissionReason(player) or rules.admissionReason(opponent) then
        message(player,'QuestDuelPrepare');return
    end
    if not healthy(player,p) or not healthy(opponent,p) then message(player,'QuestDuelRest');return end
    serial=serial+1
    session={profileId=id,token=id..':'..serial,player=player,opponent=opponent,
        status='preparing',wait=0,ready={},
        opponentStartHealth=Actor.stats.dynamic.health(opponent).current}
    ceasefire=nil
    ceasefireRemaining=0
    globals(player)[p.resultGlobal]=0
    publish()
end
local function update(dt)
    if cfg.enabled~=true or core.isWorldPaused() then return end
    elapsed=elapsed+math.max(0,tonumber(dt) or 0)
    if elapsed<cfg.checkIntervalSeconds then return end
    local step=elapsed;elapsed=0
    if session then
        local p=rules.profile(session.profileId)
        session.wait=(session.wait or 0)+step
        if session.status=='ending' then
            local g=globals(session.player)
            if (tonumber(g[p.resultGlobal]) or 0)==0 then
                -- Health restoration is actor-local; the saved pending reset
                -- still blocks retries until its exact acknowledgment arrives.
                clear()
            elseif session.wait>=cfg.endingTimeoutSeconds then
                -- Missing/inactive native bridge cannot leave the player
                -- permanently locked. Do not award anything on timeout; retain
                -- a saved reset before allowing another request.
                pendingResets[rules.id(session.opponent)]={actor=session.opponent,
                    token=session.token,health=session.opponentStartHealth}
                g[p.resultGlobal]=0
                if p.duelActiveGlobal then g[p.duelActiveGlobal]=0 end
                message(session.player,'QuestDuelUnavailable');clear()
            end
            return
        end
        if not locationValid(session) then finish('violation');return end
        if rules.admissionReason(session.player) or rules.admissionReason(session.opponent) then finish('violation');return end
        if session.pendingOutcome then
            local target=session.pendingOutcome=='win' and session.opponent or session.player
            local h=Actor.stats.dynamic.health(target)
            local threshold=math.max(p.minimumHealth or cfg.minimumHealth,
                ((h.base or 0)+(h.modifier or 0))*(p.surrenderHealthRatio or cfg.surrenderHealthRatio))
            -- A LOCAL forecast is only a claim. Confirm the queued native
            -- Health loss before the native journal bridge can award victory.
            local slack=math.max(0,((h.base or 0)+(h.modifier or 0))*cfg.outcomeHealthToleranceRatio)
            if h.current<session.outcomeHealthBefore and h.current<=threshold+slack then
                finish(session.pendingOutcome)
            elseif session.wait>=cfg.outcomeTimeoutSeconds then finish('violation') end
            return
        end
        if session.status=='preparing' then
            if session.playerAvailable==false then session.wait=0;return end
            if session.playerAvailable==true and session.ready[rules.id(session.player)]
                and session.ready[rules.id(session.opponent)] and not session.combatStarting then
                -- A legal fistfight needs a native Combat target BEFORE a
                -- player hit can reach the engine's ordinary assault check.
                session.combatStarting=true;publish()
                session.opponent:sendEvent('RequiemQuestDuelCombat',{token=session.token,target=session.player})
            end
            if session.wait>=cfg.handshakeTimeoutSeconds then finish('violation') end
        end
        return
    end
    if ceasefire then
        local p=rules.profile(ceasefire.profileId)
        ceasefireRemaining=ceasefireRemaining-step
        if ceasefireRemaining<=0 or not p or not valid(ceasefire.player) or not valid(ceasefire.opponent)
            or cell(ceasefire.player)~=p.cellName:lower() or cell(ceasefire.opponent)~=p.cellName:lower() then
            ceasefire=nil;ceasefireRemaining=0;publish()
        end
    end
    local player=world.players[1]
    if not player or not valid(player) then return end
    local g=globals(player)
    for id,p in pairs(cfg.profiles) do
        if tonumber(g[p.requestGlobal])==1 then g[p.requestGlobal]=0;request(player,id,p);break end
    end
end
local function outcome(data)
    if not matching(data) or session.status~='active' or not locationValid(session) then return end
    if session.pendingOutcome then return end
    local p=rules.profile(session.profileId)
    local h=Actor.stats.dynamic.health(data.actor)
    local threshold=math.max(p.minimumHealth or cfg.minimumHealth,
        ((h.base or 0)+(h.modifier or 0))*(p.surrenderHealthRatio or cfg.surrenderHealthRatio))
    if type(data.healthBefore)~='number' or data.healthBefore~=data.healthBefore
        or type(data.projectedHealth)~='number' or data.projectedHealth~=data.projectedHealth
        or data.projectedHealth>threshold or data.projectedHealth<cfg.minimumHealth
        or data.healthBefore<=data.projectedHealth then return end
    if data.actor==session.opponent and data.outcome=='win' then session.pendingOutcome='win'
    elseif data.actor==session.player and data.outcome=='loss' then session.pendingOutcome='loss' end
    if session.pendingOutcome then session.outcomeHealthBefore=data.healthBefore;session.wait=0 end
end
if I.ItemUsage and I.ItemUsage.addHandlerForType then
    for _,kind in ipairs({types.Weapon,types.Armor,types.Clothing,types.Potion,types.Ingredient,types.Book}) do
        I.ItemUsage.addHandlerForType(kind,function(item,actor)
            if not participant(actor) then return end
            if kind==types.Clothing then
                local record=types.Clothing.record(item)
                if not record.enchant or record.enchant=='' then return end
            end
            if kind==types.Book then
                local record=types.Book.record(item)
                if not record.enchant or record.enchant=='' then return end
            end
            finish('violation');return false
        end)
    end
end
return {engineHandlers={onUpdate=update,
    onPlayerAdded=function()publish()end,
    onSave=function()return {session=session,serial=serial,pendingResets=pendingResets,
        ceasefire=ceasefire,ceasefireRemaining=ceasefireRemaining}end,
    onLoad=function(data)
        session=data and data.session;serial=tonumber(data and data.serial) or 0;elapsed=0
        pendingResets=data and data.pendingResets or {}
        ceasefire=data and data.ceasefire
        ceasefireRemaining=tonumber(data and data.ceasefireRemaining) or 0
        if session then
            session.ready={}
            session.playerAvailable=nil
            session.combatStarting=false
            if session.status=='active' then session.status='preparing';session.wait=0;session.resuming=true end
        end
        publish()
    end,
},eventHandlers={
    RequiemQuestDuelAvailability=function(data)
        if not matching(data) or data.actor~=session.player or session.status=='ending' then return end
        session.playerAvailable=data.available==true
        if not session.playerAvailable then
            session.combatStarting=false
            if session.status=='active' then session.status='preparing';session.wait=0;session.resuming=true end
        end
        publish()
    end,
    RequiemQuestDuelEngaged=function(data)
        if not matching(data) or data.actor~=session.opponent or session.status~='preparing'
            or not session.combatStarting or session.playerAvailable~=true or not locationValid(session) then return end
        session.status,session.wait,session.combatStarting='active',0,false
        publish()
        local p=rules.profile(session.profileId)
        if p.duelActiveGlobal then globals(session.player)[p.duelActiveGlobal]=1 end
        if not session.resuming then message(session.player,'QuestDuelStarted') end
        session.resuming=nil
    end,
    RequiemQuestDuelReady=function(data)
        if matching(data) and session.status=='preparing' then session.ready[rules.id(data.actor)]=true end
    end,
    RequiemQuestDuelOutcome=outcome,
    RequiemQuestDuelResetDone=function(data)
        if type(data)~='table' then return end
        local id=rules.id(data.actor);local pending=id and pendingResets[id]
        if pending and pending.actor==data.actor and pending.token==data.token then
            local h=Actor.stats.dynamic.health(data.actor)
            local target=math.min((h.base or 0)+(h.modifier or 0),pending.health)
            -- The LOCAL setter is queued; acknowledge actual restoration,
            -- rather than reopening a bout on an early delivery of its event.
            if h.current>=target then pendingResets[id]=nil;publish() end
        end
    end,
    RequiemQuestDuelViolation=function(data)if matching(data) then finish('violation') end end,
}}
