local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local util = require('openmw.util')
local shelter=require('scripts.Requiem.settlement_shelter')
local registry=require('scripts.Requiem.settlement_schedule')
local plan=registry
local cfg = require('scripts.Requiem.balance_config').settlementSchedule
local script = 'scripts/Requiem/settlement_schedule_actor.lua'
local Door, Lock = types.Door, types.Lockable
local security=require('scripts.Requiem.security_rules')
local bedMotion=require('scripts.Requiem.bed_motion')
local locks, commands, indexed = {}, {}, {}
local nightRoutes={}
local guests
local bunkClaims,bunkCache={},{}
local poll, lastHours, here = 0, nil, false
local storm,stormTown=false,nil
local cursor,catchUp
local focus,streetFocus={},{}
local function id(index) return registry.formId(core,index) end
local function valid(obj) return obj and obj:isValid() and obj.enabled end
local function closeTo(point,anchors)
    if not point then return false end
    local x,y,z=point.x or point[1],point.y or point[2],point.z or point[3]
    for _,anchor in ipairs(anchors) do
        local dx,dy,dz=x-anchor[1],y-anchor[2],z-anchor[3]
        if dx*dx+dy*dy+dz*dz<=cfg.preloadDoorDistance^2 then return true end
    end
    return false
end
local function prepareFocus(player)
    focus,streetFocus={},{}
    local place=plan.place(player.cell)
    if place~='street' then focus[place]=true end
    local p=player.position
    if not p then return end
    if place=='street' then streetFocus[1]={p.x,p.y,p.z} end
    for _,edge in ipairs(plan.links[place] or {}) do
        if edge.approach and closeTo(p,{edge.approach}) then
            if edge.to=='street' then
                if edge.landing then streetFocus[#streetFocus+1]=edge.landing end
            else focus[edge.to]=true end
        end
    end
end
local function nearbyWork(actor,source,goal,target)
    return (source~='street' and focus[source]) or (goal~='street' and focus[goal])
        or (source=='street' and closeTo(actor.position,streetFocus))
        or (goal=='street' and type(target)=='table' and closeTo(target,streetFocus))
end
local function cellFor(place)
    if place == 'street' then return world.getExteriorCell(unpack(plan.grids[1])) end
    return world.getCellByName(plan.places[place].cell)
end
local function placed(index,place,kind)
    local obj=world.getObjectByFormId(id(index))
    if not obj:isValid() then
        local key=plan.name..'/'..place..':'..tostring(kind)
        if not indexed[key] then
            if place=='street' then
                for _,grid in ipairs(plan.grids) do world.getExteriorCell(unpack(grid)):getAll(kind) end
            else cellFor(place):getAll(kind) end
            indexed[key]=true
        end
    end
    if valid(obj) and kind.objectIsInstance(obj) then return obj end
end
local function checkedPair(source,destination,forward,reverse)
    local from=placed(forward,source,Door)
    local back=placed(reverse,destination,Door)
    if not from or not back or plan.place(from.cell)~=source or plan.place(back.cell)~=destination
        or not Door.isTeleport(from) or not Door.isTeleport(back)
        or plan.place(Door.destCell(from))~=destination or plan.place(Door.destCell(back))~=source then return end
    return from,back
end
local function ordinaryDoor(door)
    local record=Door.record and Door.record(door)
    return (not record or (record.mwscript or '')=='') and (door.owner.factionId or '')==''
        and (door.globalVariable or '')=='' and not Lock.getKeyRecord(door) and not Lock.getTrapSpell(door)
        and not security.isKeyOnlyLock(Lock.getLockLevel(door),door.recordId)
end
local function setLatch(place,entry,row,state,night)
    local old=locks[entry.outer]
    if old and old.state==state and old.night==night then return end
    local door=checkedPair(entry.entryFrom or 'street',place,entry.outer,entry.inner)
    if not door then return end
    local level=Lock.getLockLevel(door)
    local locked=Lock.isLocked(door)
    local owner=door.owner.recordId
    local owned=old and old.door==door and old.owned and locked and level==old.level
    -- Only audited, personally owned vanilla latches can be adopted.
    if not old and locked and entry.originalLock==level and owner==row.id then owned=true end
    local receipt={state=state,night=night,door=door}
    if ordinaryDoor(door) and (not owner or owner=='' or owner==row.id) then
        if state=='awake' then
            if owned then Lock.unlock(door) end
        elseif not locked then
            receipt.level=entry.originalLock or (level>0 and level) or cfg.newLockLevel
            Lock.lock(door,receipt.level)
            receipt.owned=true
        elseif owned then
            receipt.owned,receipt.level=true,level
        end
    end
    locks[entry.outer]=receipt
end

local function household(place,row,state,night)
    local site=plan.places[place]
    if not site or not (site.private or site.shopOwner==row.id) then return end
    setLatch(place,site,row,state,night)
    for _,entry in ipairs(site.additionalEntrances or {}) do setLatch(place,entry,row,state,night) end
end

local function canPass(door,row,edge)
    local entry=row.keyedEntrance
    if entry and edge.door==entry.door and edge.to==row.home then
        local key=Lock.getKeyRecord(door)
        local record=Door.record(door)
        return key and key.id==entry.key and door.owner.recordId==row.id
            and (door.owner.factionId or '')=='' and (door.globalVariable or '')==''
            and not Lock.getTrapSpell(door) and (record.mwscript or '')==''
    end
    if not Lock.isLocked(door) then return true end
    local destination=edge.to
    local site=plan.places[destination]
    if not site or not ((site.private and destination==(row.home or row.day)) or site.shopOwner==row.id)
        or not ordinaryDoor(door) or ((door.owner.recordId or '')~='' and door.owner.recordId~=row.id) then return false end
    local receipt=locks[edge.door]
    return receipt and receipt.owned and receipt.door==door and receipt.level==Lock.getLockLevel(door)
end

local function questState(row,player,actor)
    local scene=row.nativeScene
    if scene then
        local stage=scene.quest and types.Player.quests(player)[scene.quest].stage
        if scene.untilStage and stage<scene.untilStage then return true end
        if scene.script and (not scene.fromStage or stage>=scene.fromStage) then
            local script=world.mwscript.getLocalScript(actor)
            if not script then return scene.untilLocal~=nil end
            if script.recordId:lower()==scene.script then
                if scene.untilLocal then
                    local value=script.variables[scene.untilLocal]
                    if value and value<scene.localValue then return true end
                end
                if scene.activeLocal then
                    local value=script.variables[scene.activeLocal]
                    if value and value~=0 then return true end
                end
            end
        end
    end
    if row.questResidence then
        local q=row.questResidence
        local stage=types.Player.quests(player)[q.quest].stage
        if stage==q.absentStage then return true end
        if stage>=q.moveStage then return false,true end
    end
    if row.departureQuest then
        return types.Player.quests(player)[row.departureQuest].stage>=row.departureStage
    end
    return row.waitForCharGen and not types.Player.isCharGenFinished(player)
end
local function reserved(row,player)
    if not row.lookoutScript then return false end
    local quest=world.mwscript.getGlobalScript(row.lookoutScript,player)
    if not quest or not quest.isRunning then return false end
    local globals=world.mwscript.getGlobalVariables(player)
    return plan.lookoutReserved(quest,globals.dayspassed*24+globals.gamehour)
end
local function shelterPassable(source,edge)
    local from,back=checkedPair(source,edge.to,edge.door,edge.back)
    return from and not Lock.isLocked(from) and not Lock.getTrapSpell(from) and not Lock.getTrapSpell(back)
end

local function factionAccess(row,actor,bed)
    local faction=row.bedFaction
    if not faction or (bed.owner.recordId or '')~='' or bed.owner.factionId~=faction
        or (bed.globalVariable or '')~='' or types.NPC.isExpelled(actor,faction) then return false end
    -- The OpenMW owner and NPC APIs both expose one-based faction ranks.
    local rank=types.NPC.getFactionRank(actor,faction)
    return rank>0 and rank>=(bed.owner.factionRank or 1)
end

local function findQuarters(index,row,actor,source,night)
    if not source then return end
    local now=core.getSimulationTime()
    local cached=bunkCache[index]
    if cached and cached.night==night and cached.source==source and now<cached.untilTime then
        return cached.bed,cached.edge
    end
    local previous
    local function claimKey(candidate)
        return candidate[3] and tostring(candidate[2])..'/upper' or candidate[2]
    end
    for _,candidate in ipairs(row.factionBeds) do
        local key=claimKey(candidate)
        local claim=bunkClaims[key]
        if claim and claim.index==index then
            if claim.night==night then previous=candidate end
            bunkClaims[key]=nil
        end
    end
    local function try(candidate)
        if not candidate then return end
        local place,number=candidate[1],candidate[2]
        local key=claimKey(candidate)
        local claim=bunkClaims[key]
        if claim and claim.night==night then
            local other=world.getObjectByFormId(id(claim.index))
            if valid(other) and plan.place(other.cell) and not types.Actor.isDead(other) then return end
        end
        local bed=placed(number,place,types.Activator)
        if not bed or plan.place(bed.cell)~=place or not factionAccess(row,actor,bed) then return end
        local reservations=require('openmw.interfaces').RequiemBedReservations
        if not reservations or not reservations.available(bed,actor,candidate[3]) then return end
        local edge
        if source~=place then
            edge=registry.nextHop(plan,source,place,shelterPassable)
            if not edge then return end
        end
        bunkClaims[key]={index=index,night=night}
        return candidate,edge
    end
    local bed,edge=try(previous)
    if not bed then bed,edge=try(row.preferredBunk) end
    if not bed then
        for _,candidate in ipairs(row.factionBeds) do
            bed,edge=try(candidate)
            if bed then break end
        end
    end
    bunkCache[index]={source=source,night=night,untilTime=now+cfg.heartbeatSeconds,bed=bed,edge=edge}
    return bed,edge
end

local function clearShelter(index)
    if not nightRoutes[index] then return end
    if guests then guests.set(index,nil) else nightRoutes[index]=nil end
end

local function desired(index,row,actor,source,player,period,hours)
    local function findShelter()
        local _,day=plan.period(hours)
        if not guests or guests.town~=plan or guests.night~=day then
            guests=shelter.guestBook(plan,day,nightRoutes)
        end
        local cached=nightRoutes[index]
        local now=core.getSimulationTime()
        if cached and cached.source==source and cached.day==day then
            if now<cached.retry or (cached.route and not cached.route.edge) then return cached.route end
            if cached.route and shelterPassable(source,cached.route.edge) then
                cached.retry=now+cfg.heartbeatSeconds
                return cached.route
            end
        end
        local pos=actor.position
        local route=guests.find(index,source,{pos.x,pos.y,pos.z},shelterPassable)
        guests.set(index,{source=source,day=day,route=route,retry=now+cfg.heartbeatSeconds})
        return route
    end
    local function findBunk()
        local _,night=plan.period(hours)
        return findQuarters(index,row,actor,source,night)
    end
    local exempt,relocated=questState(row,player,actor)
    local goal,action,target,age,packageName,edge=plan.goal(row,period,reserved(row,player),storm,hours,exempt,findShelter,findBunk,relocated)
    local cached=nightRoutes[index]
    if cached and (period~='night' or (cached.route and packageName~='nightShelter')) then clearShelter(index) end
    return goal,action,target,age,packageName,edge
end

local function makeStep(row,actor,goal,action,target,source,shelterEdge)
    if not source or (action=='native' and not row.bedBerth) then return {kind='native'} end
    if source~=goal then
        local edge=shelterEdge or registry.nextHop(plan,source,goal,nil,row.homePassages)
        if not edge then return end
        local site=plan.places[edge.to]
        if site and site.private and edge.to~=(row.home or row.day) then return end
        local from,back=checkedPair(source,edge.to,edge.door,edge.back)
        if not from or not canPass(from,row,edge) then return end
        local point=Door.destPosition(back)
        if row.keyedEntrance and edge.door==row.keyedEntrance.door then
            point=util.vector3(unpack(row.keyedEntrance.approach))
        end
        return {kind='door',door=from,point=point,nextPlace=edge.to}
    end
    if action=='native' then return {kind='native'} end
    if action=='post' or action=='shop' then
        local vendor=action=='shop' and placed(plan.places[goal].vendor,goal,types.NPC) or nil
        if action=='shop' and (not vendor or vendor.cell~=actor.cell or types.Actor.isDead(vendor)) then
            return {kind='shelter'}
        end
        return {kind=action,point=util.vector3(target[1],target[2],target[3]),vendor=vendor,
            duty=action=='shop' or row.role=='watch' or row.role=='caravaner' or row.role=='merchant' or row.role=='townMerchant' or row.role=='transport'}
    end
    if action=='chair' then
        local site=plan.places[goal]
        local options=plan.seatOptions(site,target)
        if options then
            local p=site.commonRoom
            return {kind='tavernSeat',seats=options,landing=util.vector3(p[1],p[2],p[3])}
        end
    end
    if action=='bed' or action=='pilot' or action=='chair' then
        local isBed=action~='chair'
        local index=type(target)=='table' and target[1] or target or plan.places[goal].bed
        local obj=placed(index,goal,isBed and types.Activator or types.Static)
        if not obj or obj.cell~=actor.cell then return end
        if isBed and obj.owner.recordId~=actor.recordId then
            local homeBed=row.unownedHomeBed and source==row.home and index==row.bed
                and (obj.owner.recordId or '')=='' and (obj.owner.factionId or '')=='' and (obj.globalVariable or '')==''
            local sharedBed=row.bedBerth and index==row.bed and bedMotion.sharing(obj)
                and bedMotion.accepts(obj,actor,row.bedBerth)
            if not homeBed and not sharedBed and not factionAccess(row,actor,obj) then return end
        end
        return {kind=action,furniture=obj,berth=isBed and type(target)=='table' and target[2] or nil}
    end
    return {kind=action}
end

local function taskKey(day,goal,action,target)
    local binding=type(target)=='table' and table.concat(target,',') or tostring(target)
    return table.concat({day,goal,action,binding},'/')
end

local function remainingDoorWalk(actor,point,sim,hours)
    local speed=types.Actor.getWalkSpeed(actor)
    if speed<=0 then return false end -- Keep the ordinary timeout and movement checks.
    local distance=math.max(0,(actor.position-point):length()-cfg.doorDistance)
    local seconds=distance/speed
    local scale=core.getGameTimeScale()
    -- Natural walking runs on simulation time. Wait can advance the game clock separately.
    return sim+seconds,hours+(scale>0 and seconds*scale/3600 or cfg.unseenTravelHours)
end

local function dispatch(index,row,player,hours,active)
    local period,day,age=plan.period(hours)
    local home=row.home or row.day
    local private=plan.places[home] and plan.places[home].private
    local work=plan.places[row.day]
    local old=commands[index]
    local actor=world.getObjectByFormId(id(index))
    if not actor:isValid() then
        -- Do not materialise remote bedroom/guild residents merely to give
        -- them a task. Their calendar catches up when their building matters.
        -- Dynamic bunk/guest allocation may select a different focused room
        -- than the pure preview; resolve it before deciding to defer delivery.
        local dynamicNight=period=='night' and (row.factionBeds or (not row.home and not row.bed))
        if (not old or old.deferred) and not private and not (work and work.shopOwner==row.id) and not dynamicNight then
            local goal,action,target=plan.goal(row,period,false,storm,hours)
            local source=row.day
            if source~='street' and not focus[source] and goal~='street' and not focus[goal] then
                commands[index]={key=taskKey(day,goal,action,target),source=source,deferred=true}
                return
            end
        end
        -- An undiscovered shop assistant or guard who stays at their post
        -- needs no cell scan. A route, bed or managed door can require one.
        if not old and not row.overrides and not (period=='night' and row.factionBeds) and not private and not (work and work.shopOwner==row.id) then
            local goal,action=plan.goal(row,period,false,storm,hours)
            if goal==row.day and action~='bed' and action~='pilot' then return end
        end
        actor=placed(index,row.day,types.NPC)
    end
    if not valid(actor) or not types.NPC.objectIsInstance(actor) or actor.recordId~=row.id or types.Actor.isDead(actor) then
        clearShelter(index)
        return
    end
    local source=plan.place(actor.cell)
    local goal,action,target,visitAge,packageName,shelterEdge=desired(index,row,actor,source,player,period,hours)
    if not old and action=='native' and (not row.bedBerth or source==goal) then return end
    if work and work.shopOwner==row.id and action~='native' then
        household(row.day,row,period=='night' and 'closed' or 'awake',period=='night' and day or nil)
    end
    if private and action~='native' then
        if source~=home then household(home,row,'away')
        else
            local receipt=locks[plan.places[home].outer]
            if not receipt or receipt.state=='away' then household(home,row,'awake') end
        end
    end
    local key=taskKey(day,goal,action,target)
    local continuing=old and old.key==key and old.step and old.step.kind=='door'
    if not active[actor.id] and not private and not (work and work.shopOwner==row.id)
        and not continuing and not nearbyWork(actor,source,goal,target) then
        if not old or old.key~=key then commands[index]={key=key,source=source,deferred=true} end
        return
    end
    if not source and not old then return end
    local sim=core.getSimulationTime()
    if old and old.crossed and old.source==source and sim-old.crossed<cfg.pollSeconds then return end
    local same=old and old.key==key
    local current=same and old.source==source and old.step and old.step.period==period
    local homeLeg=row.questResidence and goal==row.home and source~=goal
    local offscreen=homeLeg and not active[actor.id]
    local activityChanged=current and homeLeg and old.step.kind=='door' and (old.walkUntil~=nil)~=offscreen
    local walkDue=current and old.walkUntil and old.checked<old.walkUntil and sim>=old.walkUntil
    if current and not catchUp and not activityChanged and not walkDue and sim-old.checked<cfg.heartbeatSeconds then return end
    local step=makeStep(row,actor,goal,action,target,source,shelterEdge) or {kind='native'}
    local advance=(catchUp or (same and old.deferred)) and (visitAge or age)>=cfg.unseenTravelHours
    local sameLeg=same
    local walkUntil,walkAfterHours
    if step.kind=='door' and homeLeg then
        sameLeg=same and old.source==source
        advance=false
        if offscreen then
            if sameLeg then walkUntil=old.walkUntil end
            if walkUntil==nil then
                walkUntil,walkAfterHours=remainingDoorWalk(actor,step.point,sim,hours)
            end
        end
    end
    local needsBed=step.kind=='bed' or step.kind=='pilot'
    if current and old.step.kind==step.kind and old.step.door==step.door and not old.crossed then
        old.checked=sim
        -- Active residents run the stored task themselves. Waking an unloaded
        -- resident restores every local script, including combat and equipment.
        local due=advance or step.kind=='pilot' or hours>=old.after or (walkUntil and sim>=walkUntil)
        local pending=step.kind=='door' or (needsBed and not old.bedFinished)
        if not activityChanged and (not pending or not due or (active[actor.id] and not advance)) then return end
    end
    -- A first post, seat or shelter in an unloaded room can wait until the
    -- actor is active. Existing tasks still get their change/cancellation.
    if not old and not active[actor.id] and source==goal and not needsBed then return end
    if not actor:hasScript(script) then actor:addScript(script) end
    step.town=plan.name
    step.package=packageName
    step.key=key
    step.source=source
    step.index=index
    step.period=period
    step.day=day
    step.settled=advance or (same and old.settled) or false
    step.after=walkAfterHours or (advance and hours) or (sameLeg and old.after) or hours+cfg.unseenTravelHours
    if walkUntil and sim>=walkUntil then step.after=hours end
    step.home=private and source==home and action~='native' or false
    step.roomDoors=source==home and row.bedroomDoors or nil
    step.homeExitDoor=source==home and step.kind=='door' and row.homeExitDoor or nil
    step.fast=advance
    commands[index]={key=key,source=source,after=step.after,walkUntil=walkUntil,settled=step.settled,checked=sim,step=step,
        bedFinished=same and old.source==source and old.bedFinished}
    actor:sendEvent('RequiemSettlementTask',step)
    return not active[actor.id]
end
local function update(dt)
    poll=poll-dt
    if not cursor and poll>0 then return end
    local p=world.players[1]
    local town=p and registry.townOf(p.cell)
    if not town then
        here,cursor,poll=false,nil,cfg.pollSeconds
        return
    end
    if plan.name~=town then
        plan=registry.get(town)
        cursor,indexed=nil,{}
    end
    prepareFocus(p)
    if stormTown~=town then storm,stormTown=false,town end
    if #plan.roster==0 then here,cursor,poll=town,nil,cfg.pollSeconds;return end
    local hours=core.getGameTime()/3600
    if not cursor then
        cursor,poll=1,cfg.pollSeconds
        catchUp=here~=town or (lastHours and hours-lastHours>=cfg.unseenTravelHours)
        here,lastHours=town,hours
        local weather=core.weather.getCurrent(p.cell.isExterior and p.cell or cellFor('street'))
        if weather then storm=cfg.shelterWeather[weather.name]==true end
    end
    -- Spread genuine package changes (especially at dusk or after Wait)
    -- over updates instead of rebuilding an entire town in a single frame.
    local active={}
    for _,actor in ipairs(world.activeActors) do active[actor.id]=true end
    local checked=0
    repeat
        checked=checked+1
        local index=plan.roster[cursor]
        cursor=cursor<#plan.roster and cursor+1 or nil
        local wokeResident=dispatch(index,plan.residents[index],p,hours,active)
    until wokeResident or not cursor or checked>=cfg.residentsPerFrame
end

local function arrived(data)
    local row=plan.residents[data.index]
    local cmd=commands[data.index]
    local actor=data.actor
    if not row or not cmd or not cmd.step or data.key~=cmd.key or not valid(actor) or actor~=world.getObjectByFormId(id(data.index))
        or types.Actor.isDead(actor) or plan.place(actor.cell)~=cmd.source then return end
    local hours=core.getGameTime()/3600
    local period,day=plan.period(hours)
    local step=cmd.step
    if day~=step.day or period~=step.period then return end
    local player=world.players[1]
    if not player or step.town~=registry.townOf(player.cell) then return end
    local goal,action,target,_,packageName,shelterEdge=desired(data.index,row,actor,cmd.source,player,period,hours)
    if cmd.key~=taskKey(day,goal,action,target) then return end
    if action=='native' and not (row.bedBerth and step.kind=='door') then return end
    if data.resting~=nil then
        local home=row.home or row.day
        if (data.resting or data.bedEnded) and (step.kind=='bed' or step.kind=='pilot') then cmd.bedFinished=true end
        if step.home and cmd.source==home then household(home,row,data.resting and 'sleeping' or 'awake') end
        return
    end
    if step.kind~='door' or step.door~=data.door or not valid(step.door) then return end
    if cmd.crossed then return end
    local edge=shelterEdge or registry.nextHop(plan,cmd.source,goal,nil,row.homePassages)
    if not edge or cmd.source==goal or step.nextPlace~=edge.to then return end
    local nextPlace=edge.to
    if checkedPair(cmd.source,nextPlace,edge.door,edge.back)~=step.door then return end
    if (actor.position-step.point):length()>cfg.doorDistance then
        if not data.unseen or hours<step.after then return end
        -- The player may have loaded this cell after the local arrival event was sent.
        if row.questResidence and goal==row.home then
            for _,visible in ipairs(world.activeActors) do
                if visible==actor then return end
            end
        end
    end
    if (packageName=='nightShelter' or packageName=='factionQuarters') and not shelterPassable(cmd.source,edge) then
        clearShelter(data.index)
        bunkCache[data.index]=nil
        cmd.checked=-math.huge
        return
    end
    if not canPass(step.door,row,edge) then return end
    actor:teleport(Door.destCell(step.door),Door.destPosition(step.door),{rotation=Door.destRotation(step.door),onGround=true})
    cmd.crossed=core.getSimulationTime()
    cmd.checked=-math.huge
end

local function roomDoor(data)
    local actor,door=data.actor,data.door
    local player=world.players[1]
    if not valid(actor) or not types.NPC.objectIsInstance(actor) or types.Actor.isDead(actor)
        or not player or registry.townOf(actor.cell)~=plan.name or registry.townOf(player.cell)~=plan.name
        or not valid(door) or not Door.objectIsInstance(door) or door.cell~=actor.cell
        or Door.isTeleport(door) or not Door.isClosed(door) or not ordinaryDoor(door) then return end
    local row,index
    for _,i in ipairs(plan.byRecord[actor.recordId] or {}) do
        if actor==world.getObjectByFormId(id(i)) then row,index=plan.residents[i],i;break end
    end
    local cmd=index and commands[index]
    local step=cmd and cmd.step
    local hours=core.getGameTime()/3600
    local period,day=plan.period(hours)
    if not row or not row.bed or not step or data.key~=cmd.key
        or step.period~=period or step.day~=day or plan.place(actor.cell)~=cmd.source
        or cmd.source~=(row.home or row.day) then return end
    local bed=placed(row.bed,cmd.source,types.Activator)
    if not bed or bed.cell~=actor.cell or bed.owner.recordId~=row.id or (data.bed and data.bed~=bed) then return end
    local goal,action,target=desired(index,row,actor,cmd.source,player,period,hours)
    if action=='native' or action=='quest' or cmd.key~=taskKey(day,goal,action,target) then return end
    local owner=door.owner.recordId or ''
    if owner~='' and owner~=row.id then return end
    if (actor.position-door.position):length()>require('scripts.Requiem.balance_config').propertyWatch.doorReachDistance then return end
    for _,binding in ipairs(row.bedroomDoors or {}) do
        if door==world.getObjectByFormId(id(binding[1])) and Lock.getLockLevel(door)==binding[2] then
            -- Reviewed access to this resident's bedroom, independent of the
            -- public shop entrance. Normal activation opens the physical door.
            if Lock.isLocked(door) then Lock.unlock(door) end
            door:activateBy(actor)
            return
        end
    end
end

local function save()
    local journeys={}
    for index,cmd in pairs(commands) do
        journeys[index]={key=cmd.key,source=cmd.source,after=cmd.after,walkUntil=cmd.walkUntil,settled=cmd.settled,bedFinished=cmd.bedFinished,deferred=cmd.deferred}
    end
    -- Finish a partially dispatched time skip even if the player saves mid-sweep.
    return {locks=locks,bunkClaims=bunkClaims,nightRoutes=nightRoutes,here=not (cursor and catchUp) and here,lastHours=lastHours,storm=storm,stormTown=stormTown,journeys=journeys}
end

return {engineHandlers={onUpdate=update,onSave=save,
    onLoad=function(data)
        bunkCache={}
        guests=nil
        bunkClaims=data and data.bunkClaims or {}
        nightRoutes=data and data.nightRoutes or {}
        for _,cached in pairs(nightRoutes) do cached.retry=0 end
        locks=data and data.locks or {};here=data and data.here or false
        lastHours=data and data.lastHours;storm=data and data.storm or false;stormTown=data and data.stormTown
        commands=data and data.journeys or {};indexed={};poll=0;cursor=nil
    end},eventHandlers={RequiemSettlementArrival=arrived,RequiemSettlementRoomDoor=roomDoor}}
