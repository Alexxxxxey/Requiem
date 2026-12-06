---@omw-context local
-- One PLAYER/NPC weapon-contact owner. Ordinary swings select their target at the
-- actual animation Hit key. Charge retains its conservative swept witness in
-- this same owner; neither route changes movement or replays a native attack.
local manualPrint = print -- Explicit F8 reports alone bypass automatic log gating.
print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local isPlayer=self.type==types.Player
local camera = isPlayer and require('openmw.camera')
local util = require('openmw.util')
local input = isPlayer and require('openmw.input')
local gameplayInput = isPlayer and require('scripts.Requiem.gameplay_input')
local storage = isPlayer and require('openmw.storage')
local ui = isPlayer and require('openmw.ui')
local balance = require('scripts.Requiem.balance_config')
local common = require('scripts.Requiem.guard_common')
local equipmentStats = require('scripts.Requiem.equipment_stats')
local rules = require('scripts.Requiem.bow_enchantments')
local contactGeometry = require('scripts.Requiem.melee_contact_geometry')
local cfg = (balance.combat or {}).meleeContact or {}
local diagnosticCfg = isPlayer and cfg.diagnostics or {}
local diagnostics = require('scripts.Requiem.melee_contact_diagnostics').new(
    diagnosticCfg, core.getRealTime, manualPrint)
local bindings = isPlayer and storage.playerSection('OMWInputBindings')
local function physicalMarkInput()
    return bindings:get(common.meleeContactMarkBindingSettingKey) == nil and input.isKeyPressed(input.KEY.F8) == true
end
if isPlayer then gameplayInput.registerPhysical(common.meleeContactMarkActionKey..':physical', physicalMarkInput) end
local L = core.l10n(common.l10n)
local chargeCfg = (((balance.combat or {}).powerAttackMovement or {}).chargeContactAssist or {})
local Actor, Weapon = types.Actor, types.Weapon
local serial, candidate, candidateHitPos, consumed, graceRemaining
local candidateEvidence
local contactSerial = 0
local markHeldLast = true
local firstObserved
local diagnosticFrame

local function number(value, fallback)
    return tonumber(value) or fallback or 0
end
local function valid(object)
    if not object then return false end
    local ok, result = pcall(object.isValid, object)
    return ok and result == true
end
local function clear()
    serial, candidate, candidateHitPos, consumed, graceRemaining = nil, nil, nil, false, 0
    firstObserved = nil
    candidateEvidence = nil
end
local function sameSpace(target)
    if not self.cell or not target.cell then return false end
    local ok, result = pcall(self.cell.isInSameSpace, self.cell, target)
    return ok and result == true
end
local function liveCandidate(target)
    return target ~= self.object and valid(target) and Actor.objectIsInstance(target)
        and not Actor.isDead(target) and sameSpace(target)
end
local function strikeState()
    local tempo = isPlayer and I.RequiemAttackTempo or I.RequiemNpcMelee
    if not tempo or type(tempo.getMeleeStrikeState) ~= 'function' then return nil end
    local ok, state = pcall(tempo.getMeleeStrikeState)
    return ok and type(state) == 'table' and state or nil
end
local function ownedState(state)
    state = state or strikeState()
    if not state or state.cancelled == true or not valid(state.weapon)
        or type(state.serial) ~= 'number' or state.serial < 1 or state.serial % 1 ~= 0 then return nil end
    local okEquip, weapon = pcall(Actor.getEquipment, self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not okEquip or weapon ~= state.weapon then return nil end
    if isPlayer then
        local ok, owned = pcall(rules.ownsPhysicalContact, state.weapon)
        if not ok or not owned then return nil end
    elseif not rules.ownsNpcContact(self,state.weapon) then return nil end
    if state.mode ~= 'NORMAL' and state.mode ~= 'POWER' then return nil end
    if state.attackType ~= 'Chop' and state.attackType ~= 'Slash' and state.attackType ~= 'Thrust' then return nil end
    return state
end
local function sync(state)
    if serial ~= state.serial then
        clear(); serial = state.serial
        if diagnosticFrame and diagnosticCfg.enabled == true then
            firstObserved = diagnosticFrame(state)
        end
    end
end
local function length(vector)
    return math.sqrt(vector.x * vector.x + vector.y * vector.y + vector.z * vector.z)
end
local function clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end
local function pointData(value)
    return value and {x = value.x, y = value.y, z = value.z} or nil
end
local function actorData(actor, position)
    local result = {object = tostring(actor)}
    pcall(function()
        result.recordId = actor.recordId
        result.position = pointData(position or actor.position)
        if actor.rotation then
            result.yaw, result.pitch = actor.rotation:getYaw(), actor.rotation:getPitch()
        end
        result.cell = tostring(actor.cell)
    end)
    return result
end
diagnosticFrame = function(state, hitCandidates)
    local sourcePosition = self.position
    local frame = {serial = state.serial, weapon = state.weaponId,
        weaponObject = tostring(state.weapon), attack = state.attackType,
        mode = state.mode, charge = state.rawCharge, chargeActive = state.chargeActive == true,
        observedAt = core.getRealTime(), simulationTime = core.getSimulationTime(),
        source = actorData(self, sourcePosition), candidates = {}}
    -- Keep only bounded nearest actor snapshots, independently of nearby order.
    -- No physics query is made here or when the player presses the mark key.
    for _, target in ipairs(nearby.actors) do
        if liveCandidate(target) then
            local position = target.position
            local distance = length(position - sourcePosition)
            local row
            if hitCandidates then
                -- Keep every eligible object in engine order for the concurrent Hit,
                -- including objects outside the bounded diagnostic report.
                row = {target = target, position = position, centerDistance = distance}
                hitCandidates[#hitCandidates + 1] = row
            end
            local candidates = frame.candidates
            if distance <= diagnosticCfg.probeDistance and (#candidates < diagnosticCfg.candidateLimit
                or #candidates > 0 and distance < candidates[#candidates].centerDistance) then
                local index = #candidates + 1
                while index > 1 and candidates[index - 1].centerDistance > distance do index = index - 1 end
                table.insert(candidates, index, row or {target = target, position = position, centerDistance = distance})
                if #candidates > diagnosticCfg.candidateLimit then table.remove(candidates) end
            end
        end
    end
    for index, row in ipairs(frame.candidates) do
        local detail = actorData(row.target, row.position)
        detail.centerDistance = row.centerDistance
        if hitCandidates then row.detail = detail end
        frame.candidates[index] = detail
    end
    return frame
end
local function bodyBounds(actor)
    local ok, bounds = pcall(function()
        local box = actor:getBoundingBox()
        local bottom, top = box.center.z - box.halfSize.z, box.center.z + box.halfSize.z
        if bottom ~= bottom or top ~= top or top <= bottom or math.abs(top) == math.huge
            or math.abs(bottom) == math.huge then return nil end
        return { bottom = bottom, top = top, middle = (bottom + top) * .5,
            minX = box.center.x - box.halfSize.x, maxX = box.center.x + box.halfSize.x,
            minY = box.center.y - box.halfSize.y, maxY = box.center.y + box.halfSize.y }
    end)
    return ok and bounds or nil
end
local function playerBounds()
    local ok, bounds = pcall(function()
        -- In first person getBoundingBox() contains arms/weapon, not the player
        -- body. The tracked head stays actor-relative in third person as well.
        local bottom, top = self.position.z, camera.getTrackedPosition().z
        local height = top - bottom
        if height <= 0 or height ~= height or height == math.huge then return nil end
        return { bottom = bottom, top = top, middle = (bottom + top) * .5,
            -- This envelope is diagnostic only. Rendering bounds can be offset
            -- from the actual physical body and cannot reject a surface contact.
            minX = self.position.x - height, maxX = self.position.x + height,
            minY = self.position.y - height, maxY = self.position.y + height }
    end)
    return ok and bounds or nil
end
local function reachFor(weapon)
    local ok, record = pcall(Weapon.record, weapon)
    if not ok or not record then return nil end
    local stats = equipmentStats.getWeaponStats(weapon)
    local reach = stats and stats.reach or record.reach
    return math.max(1, number(core.getGMST('fCombatDistance'), 1)) * math.max(.1, number(reach, 1)), stats
end
local function aimAtHit(frame)
    local aim = {position = self.position}
    local arc = clamp(number(cfg.frontArcDegrees, 80), 1, 179)
    local cosine = math.cos(math.rad(arc * .5))
    aim.cone = cosine * cosine
    pcall(function()
        local yaw = frame and frame.source.yaw or self.rotation:getYaw()
        aim.forwardX, aim.forwardY = math.sin(yaw), math.cos(yaw)
    end)
    if isPlayer then
        pcall(function()
            local pitch = frame and frame.source.pitch or self.rotation:getPitch()
            aim.vertical = -math.sin(pitch)
            aim.tolerance = clamp(number(core.getGMST('fCombatAngleZ')) / 90, 0, 1)
        end)
    end
    return aim
end
local function inFront(position, aim)
    local delta = position - aim.position
    local planarSq = delta.x * delta.x + delta.y * delta.y
    if planarSq <= .000001 then return true end
    if not aim.forwardX then return false end
    local forward = delta.x * aim.forwardX + delta.y * aim.forwardY
    return forward > 0 and forward * forward >= aim.cone * planarSq
end
local function eyePosition(bounds)
    return util.vector3(self.position.x, self.position.y, bounds.top)
end
local function withinPitch(position, bounds, eye, aim)
    if not aim.tolerance then return false end
    local delta = position - eye
    local planarSq = delta.x * delta.x + delta.y * delta.y
    local function verticalSine(z)
        local distance = math.sqrt(planarSq + z * z)
        return distance > 0 and z / distance or 0
    end
    local feet = verticalSine(bounds.bottom - eye.z)
    local head = verticalSine(bounds.top - eye.z)
    return aim.vertical - head <= aim.tolerance and aim.vertical - feet >= -aim.tolerance
end
local function rayData(result)
    return result and {hit = result.hit == true,
        object = result.hitObject and tostring(result.hitObject),
        hitPosition = pointData(result.hitPos)} or {unavailable = true}
end
local function visible(target, eye, point, detail)
    local ok, result = pcall(nearby.castRay, eye, point, { ignore = self.object })
    if detail then detail.lineOfSight = {from = pointData(eye), to = pointData(point),
        querySucceeded = ok, result = ok and rayData(result) or nil} end
    return ok and result ~= nil and (result.hit ~= true or result.hitObject == target)
end
local function surfaceGap(target, from, to, detail)
    local rayApi = nearby
    if detail then
        detail.from, detail.to, detail.casts = pointData(from), pointData(to), {}
        rayApi = {castRay = function(start, finish, options)
            local result = nearby.castRay(start, finish, options)
            detail.casts[#detail.casts + 1] = rayData(result)
            return result
        end}
    end
    local gap, point, failure = contactGeometry.surfaceGap(rayApi, self.object, target, from, to)
    if detail then detail.gap, detail.failure = gap, failure end
    return gap, point, failure
end
local function boundsGap(a, b)
    local x = math.max(0, a.minX - b.maxX, b.minX - a.maxX)
    local y = math.max(0, a.minY - b.maxY, b.minY - a.maxY)
    local z = math.max(0, a.bottom - b.top, b.bottom - a.top)
    return math.sqrt(x * x + y * y + z * z)
end
local function bodySamples(sourceBounds, bounds)
    local lower, upper = math.max(sourceBounds.bottom, bounds.bottom), math.min(sourceBounds.top, bounds.top)
    local sourceZ, targetZ
    if lower <= upper then
        sourceZ = clamp(bounds.middle, lower, upper)
        targetZ = sourceZ
    else
        sourceZ = clamp(bounds.middle, sourceBounds.bottom, sourceBounds.top)
        targetZ = clamp(sourceZ, bounds.bottom, bounds.top)
    end
    local samples = {{sourceZ, targetZ}}
    if sourceZ ~= sourceBounds.middle or targetZ ~= bounds.middle then
        samples[#samples + 1] = {sourceBounds.middle, bounds.middle}
    end
    return samples
end
local function eligible(target, reach, sourceBounds, eye, aim, snapshot)
    if not snapshot and not liveCandidate(target) then return false end
    local position = snapshot and snapshot.position or target.position
    local detail = snapshot and snapshot.detail
    local limit = reach * math.max(.5, math.min(1, number(cfg.reachSafetyMultiplier, 1)))
    if not isPlayer and target.type==types.Player then
        if not inFront(position, aim) then return false,nil,nil,'front-arc' end
        -- A first-person player's render box contains only arms. Reuse the
        -- existing actor surface witness, sampling source heights, never the
        -- victim camera/visual radius. Every ray must hit both physical bodies.
        local witness,reason=contactGeometry.creatureContact(nearby,self,target,position,util,cfg.npc)
        if not witness then return false,nil,nil,reason end
        if witness.gap>limit then return false,witness.gap,nil,'reach' end
        if not visible(target,eye,witness.hitPos) then return false,witness.gap,nil,'line-of-sight' end
        return true,witness.gap,witness.hitPos
    end
    local forward = inFront(position, aim)
    if not forward and not detail then return false, nil, nil, 'front-arc' end
    local bounds = bodyBounds(target)
    if detail then detail.bounds, detail.limit = bounds, limit end
    if not bounds then return false, nil, nil, 'target-bounds' end
    -- Native Cliff Racer evidence shows rendering bounds wholly above a body
    -- whose physical surfaces are already within Reach. Keep their gap only as
    -- evidence; every candidate must pass the same strict physical-surface test.
    if detail then detail.broadGap = boundsGap(sourceBounds, bounds) end
    if not forward then return false, nil, nil, 'front-arc' end
    if isPlayer and not withinPitch(position, bounds, eye, aim) then return false, nil, nil, 'pitch' end

    -- Rendering bounds select body heights, never an admission radius or Reach.
    -- Exterior pathfinding bounds are generic navmesh defaults, not bodies.
    local samples = bodySamples(sourceBounds, bounds)
    if detail then detail.samples = {} end
    local closest, reason = nil, 'target-surface'
    for _, sample in ipairs(samples) do
        local from = util.vector3(aim.position.x, aim.position.y, sample[1])
        local to = util.vector3(position.x, position.y, sample[2])
        local evidence = detail and {} or nil
        if detail then detail.samples[#detail.samples + 1] = evidence end
        local gap, point, failure = surfaceGap(target, from, to, evidence)
        if gap then
            closest = closest and math.min(closest, gap) or gap
            if gap <= limit then
                if not visible(target, eye, point, evidence) then return false, gap, nil, 'line-of-sight' end
                return true, gap, point
            end
            reason = 'reach'
        elseif not closest then reason = failure end
    end
    return false, closest, nil, reason
end
local function selectTarget(state)
    local reach, weaponStats = reachFor(state.weapon)
    if not reach then return nil end
    local hitCandidates = diagnosticCfg.enabled == true and {} or nil
    local frame = hitCandidates and diagnosticFrame(state, hitCandidates)
    if frame then frame.reach, frame.firstObserved = reach, firstObserved end
    local sourceBounds = isPlayer and playerBounds() or bodyBounds(self)
    if not sourceBounds then return nil, nil, nil, { actor = self.object, reason = 'source-bounds', reach = reach }, frame end
    local eye = eyePosition(sourceBounds)
    local aim = aimAtHit(frame)
    if frame then frame.sourceBounds, frame.eye = sourceBounds, pointData(eye) end
    local best, bestDistance, bestPoint, rejected, rejectedDistance = nil, math.huge, nil, nil, math.huge
    -- Friendly actors cannot intercept an NPC swing. Re-evaluate actual Combat
    -- targets now; the early native release victim is never delivery authority.
    local targets=hitCandidates or (isPlayer and nearby.actors) or (I.AI and I.AI.getTargets and I.AI.getTargets('Combat') or {})
    for _, entry in ipairs(targets) do
        local snapshot = hitCandidates and entry
        local target = snapshot and snapshot.target or entry
        local detail = snapshot and snapshot.detail
        local ok, distance, point, reason = eligible(target, reach, sourceBounds, eye, aim, snapshot)
        if detail then
            detail.accepted, detail.reason, detail.gap = ok, reason, distance
            -- Probe only bounded rejected candidates at the SAME Hit-time pose.
            -- These witnesses explain arc/pitch rejection; they never
            -- authorize a contact or enter the target-selection calculation.
            if diagnosticCfg.probeRejectedSurfaces == true and detail.bounds and not detail.samples then
                detail.diagnosticOnlySamples = {}
                for _, sample in ipairs(bodySamples(sourceBounds, detail.bounds)) do
                    local evidence = {}
                    detail.diagnosticOnlySamples[#detail.diagnosticOnlySamples + 1] = evidence
                    local from = util.vector3(aim.position.x, aim.position.y, sample[1])
                    local to = util.vector3(snapshot.position.x, snapshot.position.y, sample[2])
                    surfaceGap(target, from, to, evidence)
                end
            end
        end
        if ok and distance < bestDistance then best, bestDistance, bestPoint = target, distance, point end
        if reason then
            local centerDistance = snapshot and snapshot.centerDistance or length(target.position - aim.position)
            if centerDistance < rejectedDistance then
                rejectedDistance = centerDistance
                rejected = { actor = target, reason = reason, gap = distance, reach = reach }
            end
        end
    end
    return best, bestDistance, bestPoint, rejected, frame, weaponStats
end
local function dispatch(state, target, kind, hitPos, rejected, frame, weaponStats)
    consumed = true -- A miss/error also consumes this swing's only opportunity.
    if frame then
        frame.route, frame.outcome = kind, target and 'CONTACT' or 'MISS'
        frame.selected = target and tostring(target)
        frame.nearestRejected = rejected and {object = tostring(rejected.actor), reason = rejected.reason,
            gap = rejected.gap, reach = rejected.reach} or nil
    end
    if not target or not valid(target) or Actor.isDead(target) or not sameSpace(target) then
        if frame then frame.outcome = 'MISS'; diagnostics.record(frame) end
        if cfg.debugLogging ~= false and requiemDebugEnabled() then
            print(string.format('[Requiem:MeleeContact] MISS | serial=%s weapon=%s attack=%s mode=%s route=%s | nearest=%s reason=%s gap=%s reach=%s',
                tostring(serial), tostring(state.weaponId), state.attackType, state.mode, kind,
                tostring(rejected and rejected.actor or '-'), tostring(rejected and rejected.reason or 'no-eligible-actor'),
                rejected and rejected.gap and string.format('%.2f', rejected.gap) or '-',
                rejected and rejected.reach and string.format('%.2f', rejected.reach) or '-'))
        end
        return
    end
    contactSerial = contactSerial + 1
    local id = 'owned-melee:' .. tostring(self.id or self.object.id) .. ':' .. tostring(contactSerial)
    if frame then frame.contactId, frame.hitPosition = id, pointData(hitPos); diagnostics.record(frame) end
    target:sendEvent('RequiemMeleeContact', {
        attacker = self.object, weapon = state.weapon, weaponId = state.weaponId,
        weaponMetadata = isPlayer and target.type == types.Creature and weaponStats and weaponStats.entry
            and equipmentStats.meleeContactSnapshot(weaponStats, state.weaponId) or nil,
        contactId = id, serial = state.serial, attackType = state.attackType,
        mode = state.mode, rawCharge = state.rawCharge,
        hitPos = util.vector3(hitPos.x, hitPos.y, hitPos.z),
    })
    if cfg.debugLogging ~= false and requiemDebugEnabled() then
        print(string.format('[Requiem:MeleeContact] HIT | contact=%s serial=%s target=%s weapon=%s attack=%s mode=%s route=%s',
            id, tostring(serial), tostring(target), tostring(state.weaponId), state.attackType, state.mode, kind))
    end
end
local function onTextKey(group, key)
    key = tostring(key or ''):lower():gsub('^.-:%s*', '')
    if key ~= 'chop hit' and key ~= 'slash hit' and key ~= 'thrust hit' then return end
    if cfg.enabled ~= true or core.isWorldPaused() or Actor.isDead(self) then return end
    local state = ownedState()
    if not state or state.active ~= true or tostring(group or ''):lower() ~= state.group then return end
    if key ~= state.attackType:lower() .. ' hit' then return end
    sync(state)
    if consumed then return end
    local target, _, point, rejected, frame, weaponStats = selectTarget(state)
    if not target and state.chargeActive then
        target, point = candidate, candidateHitPos
        if frame and candidate then frame.chargeWitness = candidateEvidence end
    end
    dispatch(state, target, target and target == candidate and 'charge-sweep' or 'hit-key', point, rejected, frame, weaponStats)
end
local function pollMark()
    local held
    if bindings:get(common.meleeContactMarkBindingSettingKey) ~= nil then
        held = gameplayInput.booleanAction(common.meleeContactMarkActionKey)
    else held = gameplayInput.filter(common.meleeContactMarkActionKey..':physical', physicalMarkInput()) end
    local pressed = held and not markHeldLast
    markHeldLast = held -- Consume input in menus/pause as well; never defer it.
    if not pressed or not gameplayInput.allowed() then return end
    if diagnosticCfg.enabled ~= true then ui.showMessage(L('MeleeContactMarkDisabled')); return end
    local state = ownedState()
    local report, reason = diagnostics.mark({source = actorData(self),
        simulationTime = core.getSimulationTime(),
        activeSerial = state and state.active == true and (state.serial ~= serial or not consumed) and state.serial or nil})
    if report then
        ui.showMessage(L(report.pendingSerial and report.count == 0 and 'MeleeContactMarkPending'
            or 'MeleeContactMarkSaved', {id = report.id, count = report.count}))
    elseif reason == 'empty' then ui.showMessage(L('MeleeContactMarkEmpty')) end
end
local function onFrame(dt)
    if isPlayer then pollMark() else return end
    if cfg.enabled ~= true or core.isWorldPaused() then return end
    if Actor.isDead(self) then clear(); return end
    local state = strikeState()
    if not state or state.cancelled == true then clear(); return end
    sync(state)
    if consumed or state.chargeActive ~= true or chargeCfg.enabled == false then return end
    state = ownedState(state)
    if not state then clear(); return end
    if state.chargeWindowActive == true then
        graceRemaining = math.max(0, number(chargeCfg.nativeHitGraceSeconds, .08))
        if not candidate then
            local target, _, point, _, frame = selectTarget(state)
            candidate, candidateHitPos, candidateEvidence = target, point, frame
        end
        return
    end
    if not candidate then return end
    graceRemaining = graceRemaining - math.max(0, number(dt))
    if graceRemaining <= 0 then dispatch(state, candidate, 'charge-sweep', candidateHitPos, nil, candidateEvidence) end
end
local function onLoad(data)
    clear()
    diagnostics.load(type(data) == 'table' and data.diagnosticMarkSerial)
    markHeldLast = true
    contactSerial = math.max(0, math.floor(number(type(data) == 'table' and data.contactSerial, 0)))
end
if I.AnimationController and I.AnimationController.addTextKeyHandler then
    I.AnimationController.addTextKeyHandler('', onTextKey)
end
if cfg.enabled == true and requiemDebugEnabled() then
    print('[Requiem:MeleeContact] armed | Hit-time weapon selection + shared Charge sweep | one contact per released swing')
end
return {
    eventHandlers = {RequiemMeleeContactDiagnostic = diagnostics.resolve},
    engineHandlers = {
        onFrame = isPlayer and onFrame or nil, onLoad = onLoad,
        onSave = function() return { contactSerial = contactSerial, diagnosticMarkSerial = diagnostics.save() } end,
    },
}
