---@omw-context global
-- Morrowind Requiem v0.96z80c lockpicking minigame authority.
--
-- Locked doors/containers are intercepted on normal activation. The player-side
-- script decides whether Requiem perks + an inventory lockpick allow a session.
-- Global context owns the real inventory item, a disposable collision-isolated DAE lock scene,
-- condition writes, and either the final Lockable.unlock call or detected-trap clear. The selected Lockpick item itself is
-- temporarily moved into the world for the pick visual, matching Skyrim-Inspired Lockpicking.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local types = require('openmw.types')
local vfs = require('openmw.vfs')
local world = require('openmw.world')
local balance = require('scripts.Requiem.balance_config')
local rules = require('scripts.Requiem.security_rules')
local pure = require('scripts.Requiem.pure_bonuses')

local Actor = types.Actor
local Item = types.Item
local LOCKABLE = types.Lockable
local Lockpick = types.Lockpick
local Player = types.Player
local NPC = types.NPC
local Activator = types.Activator
local Miscellaneous = types.Miscellaneous
local Probe = types.Probe

local cfg = (((balance or {}).security or {}).overhaul or {})
local mini = cfg.minigame or {}
local TAG = '[Requiem:LockMinigameGlobal] '

local sessions = {}
local nextToken = 1
local activationInstalled = false

-- z71 visual records are generated lazily after the game is fully initialized.
-- This lets Requiem ship its own clean COLLADA lock geometry without requiring
-- an ESP/OMWADDON record for each purely visual scene object. z71h deliberately uses Activator records, matching Skyrim-Inspired Lockpicking; unlike Static records these do not become static navmesh obstacles in exterior cells.
local visualRecords = { pairs = {}, attempted = false }
local valid
local pendingSceneRemoval = {}

-- Public item use (native inventory/quick keys included) selects an independent
-- tool slot. Actual minigame hand presentation uses its existing direct equip
-- transaction, so this does not interfere with accepted lock sessions or NPCs.
if I.ItemUsage and type(I.ItemUsage.addHandlerForType) == 'function' then
    for _, T in ipairs({Lockpick, Probe}) do
        I.ItemUsage.addHandlerForType(T, function(item, actor)
            if actor and Player.objectIsInstance(actor) and item and item:isValid()
                and item.parentContainer == actor and item.count > 0 then
                -- Spent tools are rejected by the slot owner as well; never
                -- let native UseItem put a depleted probe/pick into the hand.
                actor:sendEvent('RequiemSecurityToolSelect', {item=item})
                return false
            end
        end)
    end
end

local function tryRemove(object, count)
    if count ~= nil then
        return pcall(object.remove, object, count)
    end
    return pcall(object.remove, object)
end

local function queueSceneRemoval(object, label, count)
    if not valid(object) then return end
    -- A scene pose can still have a teleport pending on the frame the minigame
    -- closes. Hide immediately, then retry remove() from onUpdate until OpenMW
    -- accepts it. This also handles real broken Lockpick items after their drop.
    pcall(object.setScale, object, 0.001)
    local ok, err = tryRemove(object, count)
    if ok then
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sSCENE REMOVE | %s | immediate=true | count=%s',
                TAG, tostring(label or '?'), tostring(count))) end
        end
        return
    end
    pendingSceneRemoval[#pendingSceneRemoval + 1] = {
        object = object,
        label = tostring(label or '?'),
        count = count,
        tries = 0,
    }
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sSCENE REMOVE DEFERRED | %s | count=%s | error=%s',
            TAG, tostring(label or '?'), tostring(count), tostring(err))) end
    end
end

local function processPendingSceneRemoval()
    for i = #pendingSceneRemoval, 1, -1 do
        local row = pendingSceneRemoval[i]
        local object = row.object
        if not valid(object) then
            table.remove(pendingSceneRemoval, i)
        else
            row.tries = (row.tries or 0) + 1
            pcall(object.setScale, object, 0.001)
            local ok, err = tryRemove(object, row.count)
            if ok or not valid(object) then
                if cfg.debugLogging ~= false then
                    if requiemDebugEnabled() then print(string.format('%sSCENE REMOVE RETRY OK | %s | tries=%d | count=%s',
                        TAG, tostring(row.label), row.tries, tostring(row.count))) end
                end
                table.remove(pendingSceneRemoval, i)
            elseif row.tries == 60 and cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format('%sSCENE REMOVE RETRYING | %s | tries=%d | count=%s | last=%s',
                    TAG, tostring(row.label), row.tries, tostring(row.count), tostring(err))) end
            end
        end
    end
end

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function lower(v) return string.lower(tostring(v or '')) end

local function pickVisualScale(session)
    if session and session.skeletonKey then
        return number(mini.sceneSkeletonPickScale, 0.46)
    end
    local recordId = lower(session and session.record and session.record.id or session and session.pick and session.pick.recordId or '')
    if recordId == 'pick_secretmaster' then
        return number(mini.sceneSecretMasterPickScale, 0.46)
    end
    return number(mini.scenePickScale, 0.58)
end

local function playerKey(player)
    if not player then return '' end
    return tostring(player.id or player.recordId or player)
end

valid = function(object)
    if not object then return false end
    local ok, result = pcall(object.isValid, object)
    return ok and result == true
end

local function getCondition(pick, record)
    if not pick or not record then return 0.0, 0.0 end
    local maxCondition = math.max(0.0, number(record.maxCondition, 0.0))
    local condition = maxCondition
    local okData, data = pcall(Item.itemData, pick)
    if okData and data and tonumber(data.condition) ~= nil and tonumber(data.condition) >= 0 then
        condition = tonumber(data.condition)
    end
    return math.max(0.0, condition), maxCondition
end

local function removeSpentPick(pick)
    if valid(pick) and pick.count > 0 then pick:remove(1) end
end

local function discardBrokenPickVisual(session, reason)
    local broken = session.brokenPick
    if valid(broken) then
        -- Hide first so even a deferred engine removal can never leave the broken
        -- native pick hanging in front of the player.
        pcall(broken.setScale, broken, 0.001)
        queueSceneRemoval(
            broken,
            'brokenPick:' .. tostring(session.brokenPickRecordId or broken.recordId or '?'),
            1
        )
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sBROKEN PICK DISCARD QUEUED | token=%s | record=%s | reason=%s',
                TAG, tostring(session.token), tostring(session.brokenPickRecordId or broken.recordId or '?'),
                tostring(reason or '?'))) end
        end
    end
    session.brokenPick = nil
    session.brokenPickRecordId = nil
    session.brokenPickInWorld = false
end

local function discardBrokenPick(session, reason)
    removeSpentPick(session.spentPick)
    session.spentPick = nil
    discardBrokenPickVisual(session, reason)
end

local function returnPickToInventory(session, allowReEquip)
    -- z80v: the authoritative pick now stays in the player's inventory for the
    -- whole minigame. A disposable clone is used for the keyway visual, so there
    -- is nothing to move back here. Equipment restoration is handled by the
    -- player script, which remembers the right-hand slot from before the session.
    if not session then return end
    session.pickInWorld = false
end

local function removeActivePickVisual(session, reason)
    if not session then return end
    local visual = session.scenePick
    if valid(visual) then
        queueSceneRemoval(visual, 'scenePick:' .. tostring(reason or 'cleanup'), 1)
    end
    session.scenePick = nil
    session.pickInWorld = false
    session.pendingPickPos = nil
    session.pendingPickRot = nil
    session.nextPickTeleportAt = 0.0
end

local function removeScene(session)
    if not session then return end
    removeActivePickVisual(session, 'session-end')

    for _, key in ipairs({ 'sceneCase', 'sceneCylinder', 'sceneWrench' }) do
        local object = session[key]
        if valid(object) then queueSceneRemoval(object, key) end
        session[key] = nil
    end
end

local function clearSession(player, reason)
    local key = playerKey(player)
    local session = sessions[key]
    if not session then return end
    discardBrokenPick(session, 'session-end')
    returnPickToInventory(session)
    removeScene(session)
    sessions[key] = nil
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sSESSION END | player=%s | token=%s | reason=%s', TAG, key, tostring(session.token), tostring(reason or '?'))) end
    end
end

local function reply(player, eventName, data)
    if valid(player) then player:sendEvent(eventName, data or {}) end
end

local function nativeTrapId(object)
    local ok, trap = pcall(LOCKABLE.getTrapSpell, object)
    if not ok or not trap then return '' end
    return lower(trap.id or trap.recordId or '')
end

local function clearNativeTrap(object)
    local methods = {
        { name = 'nil', value = nil },
        { name = 'empty-string', value = '' },
    }
    local errors = {}
    for _, method in ipairs(methods) do
        local ok, err = pcall(LOCKABLE.setTrapSpell, object, method.value)
        if ok and nativeTrapId(object) == '' then return true, method.name end
        errors[#errors + 1] = method.name .. ':' .. tostring(err)
    end
    return false, table.concat(errors, '; ')
end

local function assignedKeyRecordId(object)
    local okKey, keyRecord = pcall(LOCKABLE.getKeyRecord, object)
    if not okKey or not keyRecord or not keyRecord.id then return '' end
    return lower(keyRecord.id)
end

local function hasKey(player, object)
    local keyId = assignedKeyRecordId(object)
    if keyId == '' then return false end
    local okInv, inventory = pcall(Actor.inventory, player)
    if not okInv or not inventory then return false end
    local okFind, key = pcall(inventory.find, inventory, keyId)
    return okFind and key ~= nil
end

local function illegalOwnership(player, object)
    if not valid(player) or not valid(object) then return false, nil end

    -- Match OpenMW's native ownership exception: an Owner Global with a non-zero
    -- value explicitly authorizes use (for example rented/temporarily permitted
    -- references), even when the reference also carries owner/faction metadata.
    local okGlobalName, globalName = pcall(function() return object.globalVariable end)
    globalName = okGlobalName and tostring(globalName or '') or ''
    if globalName ~= '' and world.mwscript and type(world.mwscript.getGlobalVariables) == 'function' then
        local okGlobals, globals = pcall(world.mwscript.getGlobalVariables, player)
        if okGlobals and globals then
            local value = nil
            local okValue = pcall(function() value = globals[globalName] end)
            if (not okValue or value == nil) and lower(globalName) ~= globalName then
                pcall(function() value = globals[lower(globalName)] end)
            end
            if number(value, 0) ~= 0 then return false, { ownerGlobal = globalName, ownerGlobalValue = value } end
        end
    end

    local okOwner, owner = pcall(function() return object.owner end)
    if not okOwner or not owner then return false, nil end

    local ownerRecord = lower(owner.recordId)
    local ownerFaction = lower(owner.factionId)
    if ownerRecord ~= '' then
        local playerRecord = lower(player.recordId)
        if ownerRecord == 'player' or ownerRecord == playerRecord then return false, nil end
        return true, { ownerRecord = ownerRecord }
    end

    if ownerFaction ~= '' then
        local rankOneBased = 0
        local okRank, value = pcall(NPC.getFactionRank, player, ownerFaction)
        if okRank then rankOneBased = number(value, 0) end
        local expelled = false
        local okExpelled, valueExpelled = pcall(NPC.isExpelled, player, ownerFaction)
        if okExpelled then expelled = valueExpelled == true end
        local requiredZeroBased = tonumber(owner.factionRank)
        -- OpenMW's NPC API exposes faction membership as 1..N (0 = no membership),
        -- while CellRef ownership ranks are stored zero-based. Compare like with like.
        local rankZeroBased = math.max(0, rankOneBased - 1)
        local allowed = not expelled
            and rankOneBased > 0
            and (requiredZeroBased == nil or rankZeroBased >= requiredZeroBased)
        if allowed then return false, nil end
        return true, {
            faction = ownerFaction,
            rank = rankOneBased,
            rankZeroBased = rankZeroBased,
            requiredRank = requiredZeroBased,
            expelled = expelled,
        }
    end

    return false, nil
end

local function commitIllegalLockpickCrime(player, object, purpose)
    local illegal, owner = illegalOwnership(player, object)
    if not illegal then
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sCRIME SKIP | purpose=%s | object=%s | reason=unowned-or-authorized',
                TAG, tostring(purpose or '?'), tostring(object and object.recordId or '?'))) end
        end
        return false
    end
    if not I.Crimes or type(I.Crimes.commitCrime) ~= 'function' then return false end

    local offense = Player.OFFENSE_TYPE and Player.OFFENSE_TYPE.Trespassing or 4
    local args = { type = offense }
    if owner and owner.faction and owner.faction ~= '' then args.faction = owner.faction end
    local ok, result = pcall(I.Crimes.commitCrime, player, args)
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sCRIME | purpose=%s | object=%s | committed=%s | owner=%s | faction=%s | seen=%s',
            TAG, tostring(purpose or '?'), tostring(object and object.recordId or '?'), tostring(ok),
            tostring(owner and owner.ownerRecord or ''), tostring(owner and owner.faction or ''),
            tostring(ok and result and result.wasCrimeSeen))) end
    end
    return ok
end

local function equippedInventoryPick(player, recordId)
    local okItem, item = pcall(Actor.getEquipment, player, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not okItem or not valid(item) then return nil, nil end
    local okPick, yes = pcall(Lockpick.objectIsInstance, item)
    if not okPick or yes ~= true then return nil, nil end
    local okRecord, record = pcall(Lockpick.record, item)
    if not okRecord or not record then return nil, nil end
    if recordId ~= nil and lower(record.id or item.recordId) ~= lower(recordId) then return nil, nil end
    local condition = getCondition(item, record)
    if condition <= 0.0001 then return nil, nil end
    return item, record
end

local function findInventoryPick(player, recordId, preferEquipped)
    if preferEquipped == true then
        local equipped, equippedRecord = equippedInventoryPick(player, recordId)
        if equipped and equippedRecord and equipped.count > 0 then
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format('%sTOOL LOOKUP | wanted=%s | source=equipped | found=%s',
                    TAG, tostring(recordId), tostring(equippedRecord.id or 'none'))) end
            end
            return equipped, equippedRecord
        end
    end

    local okInv, inventory = pcall(Actor.inventory, player)
    if not okInv or not inventory then return nil, nil end
    local wanted = lower(recordId)
    local okAll, all = pcall(inventory.getAll, inventory, Lockpick)
    if not okAll or all == nil then return nil, nil end

    local best, bestRecord, bestCondition = nil, nil, math.huge
    local seen = 0
    for _, pick in pairs(all) do
        seen = seen + 1
        if valid(pick) then
            local okRecord, record = pcall(Lockpick.record, pick)
            if okRecord and record and lower(record.id or pick.recordId) == wanted then
                local condition = getCondition(pick, record)
                if condition > 0.0001 and condition < bestCondition then
                    best, bestRecord, bestCondition = pick, record, condition
                end
            end
        end
    end
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sTOOL LOOKUP | getAllType=%s | seen=%d | wanted=%s | source=inventory | found=%s',
            TAG, type(all), seen, tostring(recordId), tostring(bestRecord and bestRecord.id or 'none'))) end
    end
    return best, bestRecord
end

local function consumeOrDestroy(pick, amount)
    if not valid(pick) then return nil, nil, false end
    local okRecord, record = pcall(Lockpick.record, pick)
    if not okRecord or not record then return nil, nil, false end
    local before = getCondition(pick, record)
    local after = math.max(0.0, before - math.max(0.0, number(amount, 0.0)))

    local okData, data = pcall(Item.itemData, pick)
    if not okData or not data then return before, before, false end

    if after <= 0.0001 then after = 0 end
    local okWrite = pcall(function() data.condition = after end)
    if not okWrite then return before, before, false end

    local verified = after
    local okVerify, verifyData = pcall(Item.itemData, pick)
    if okVerify and verifyData and tonumber(verifyData.condition) ~= nil then
        verified = tonumber(verifyData.condition)
    end
    return before, verified, math.abs(verified - after) < 0.001
end

local function replacementPick(player, requiredTier, normalAllowed, autoMode)
    -- If OpenMW still has a lockpick equipped after the break, explicit equipment
    -- remains authoritative. Otherwise follow the same auto-selection policy as
    -- the session start, including damaged-first tie breaking.
    local equipped, equippedRecord = equippedInventoryPick(player, nil)
    if equipped and equippedRecord and equipped.count > 0 then
        local isSkeleton = rules.isSkeletonKey(equippedRecord.id or equipped.recordId)
        local tier = rules.toolTier('lockpick', equippedRecord.quality)
        if isSkeleton or (normalAllowed == true and tier >= requiredTier) then
            return equipped, equippedRecord, 'equipped'
        end
    end

    local okInv, inventory = pcall(Actor.inventory, player)
    if not okInv or not inventory then return nil, nil, nil end
    local okAll, all = pcall(inventory.getAll, inventory, Lockpick)
    if not okAll or all == nil then return nil, nil, nil end

    local skeleton, skeletonRecord, skeletonCondition = nil, nil, math.huge
    local weakest, weakestRecord, weakestTier, weakestQuality, weakestCondition = nil, nil, math.huge, math.huge, math.huge
    local best, bestRecord, bestTier, bestQuality, bestCondition = nil, nil, -math.huge, -math.huge, math.huge

    for _, pick in pairs(all) do
        if valid(pick) and pick.count > 0 then
            local okRecord, record = pcall(Lockpick.record, pick)
            if okRecord and record then
                local condition = getCondition(pick, record)
                if condition > 0.0001 then
                    local isSkeleton = rules.isSkeletonKey(record.id or pick.recordId)
                    local tier = rules.toolTier('lockpick', record.quality)
                    local quality = number(record.quality, 0.0)
                    if isSkeleton then
                        if condition < skeletonCondition then
                            skeleton, skeletonRecord, skeletonCondition = pick, record, condition
                        end
                    elseif normalAllowed == true and tier >= requiredTier then
                        if tier < weakestTier
                            or (tier == weakestTier and quality < weakestQuality - 1e-6)
                            or (tier == weakestTier and math.abs(quality - weakestQuality) <= 1e-6 and condition < weakestCondition)
                        then
                            weakest, weakestRecord, weakestTier, weakestQuality, weakestCondition = pick, record, tier, quality, condition
                        end
                        if tier > bestTier
                            or (tier == bestTier and quality > bestQuality + 1e-6)
                            or (tier == bestTier and math.abs(quality - bestQuality) <= 1e-6 and condition < bestCondition)
                        then
                            best, bestRecord, bestTier, bestQuality, bestCondition = pick, record, tier, quality, condition
                        end
                    end
                end
            end
        end
    end

    autoMode = tostring(autoMode or '')
    if autoMode == 'SettingsLockpickAutoManual' then return nil, nil, nil end
    if autoMode == 'SettingsLockpickAutoWeakest' then
        if weakest and weakestRecord then return weakest, weakestRecord, 'auto-weakest' end
        if skeleton and skeletonRecord then return skeleton, skeletonRecord, 'auto-weakest-skeleton-fallback' end
        return nil, nil, nil
    end

    -- Default / best available: Skeleton Key is the strongest automatic choice.
    if skeleton and skeletonRecord then return skeleton, skeletonRecord, 'auto-best-skeleton' end
    if best and bestRecord then return best, bestRecord, 'auto-best' end
    return nil, nil, nil
end

local function lockpickingPrecision(session)
    if not session or not valid(session.player) or not pure or type(pure.effectMagnitude) ~= 'function' then
        return 0.0
    end
    return math.max(0.0, math.min(100.0, number(pure.effectMagnitude(session.player, 'lockpickingPrecision'), 0.0)))
end

local function strainDamageRate(session)
    local tier = math.max(1, math.min(5, math.floor(number(session and session.tier, 1))))
    local rates = mini.strainDamagePerSecondByTier or {}
    local raw = math.max(0.0, number(rates[tier], 18.0))
    local quality = math.max(number(mini.minimumDurabilityQuality, 0.10), number(session and session.record and session.record.quality, 1.0))
    local precisionMultiplier = 1.0 - lockpickingPrecision(session) / 100.0
    return raw / quality * precisionMultiplier
end

local function applyStrain(session, duration)
    duration = math.max(0.0, math.min(number(duration, 0.0), number(mini.maximumStrainPacketSeconds, 0.50)))
    if duration <= 0.0 or not session or session.spentPick then return true end
    if not valid(session.pick) or session.pick.parentContainer ~= session.player or session.pick.count ~= 1 then
        reply(session.player, 'RequiemSecurityMinigameResult', {token = session.token, result = 'changed'})
        return false, 'tool-changed'
    end

    local amount = strainDamageRate(session) * duration
    if amount <= 0.0 then return true end
    local before, after, consumed = consumeOrDestroy(session.pick, amount)
    if not consumed then return false, 'condition-write-failed' end

    session.strainDamage = number(session.strainDamage, 0.0) + math.max(0.0, number(before, 0.0) - number(after, 0.0))
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sSTRAIN | token=%d | tool=%s | duration=%.3f | rate=%.2f/s | damage=%.3f | condition=%.3f->%.3f',
            TAG, session.token, tostring(session.record and session.record.id or '?'), duration, strainDamageRate(session),
            math.max(0.0, number(before, 0.0) - number(after, 0.0)), number(before, 0.0), number(after, 0.0))) end
    end

    if number(after, 0.0) > 0.0001 then
        reply(session.player, 'RequiemSecurityMinigameCondition', {
            token = session.token,
            condition = after,
            maxCondition = number(session.record and session.record.maxCondition, 0.0),
            damage = math.max(0.0, number(before, 0.0) - number(after, 0.0)),
        })
        return true
    end

    -- The current pick broke. Normal sessions continue with the weakest sufficient
    -- replacement. A Skeleton Key session may only continue with another Skeleton Key
    -- because that artifact may have been the thing bypassing perk/tool/special gates.
    local brokenPick = session.pick
    local brokenRecord = session.record
    -- Zero condition excludes the spent pick from selection. Keep it in the
    -- hand until PLAYER equips the spare, so OpenMW never draws empty fists
    -- between two picks. Replacement or exit consumes it once.
    session.spentPick = brokenPick
    session.brokenPick = session.scenePick
    session.scenePick = nil
    session.brokenPickRecordId = tostring(brokenRecord and brokenRecord.id or brokenPick.recordId or '')
    session.brokenPickInWorld = session.pickInWorld == true
    session.pickInWorld = false
    local nextPick, nextRecord, replacementSource = replacementPick(
        session.player,
        math.max(1, number(session.tier, 1)),
        session.normalAllowed == true,
        session.autoMode
    )
    if nextPick and nextRecord then
        session.pick = nextPick
        session.record = nextRecord
        session.skeletonKey = rules.isSkeletonKey(nextRecord.id or nextPick.recordId)
        session.scenePick = nil
        session.pickInWorld = false
        -- Never let a stale pose from the broken pick teleport the replacement
        -- into the keyway during the broken-pick drop animation.
        session.pendingPickPos = nil
        session.pendingPickRot = nil
        session.nextPickTeleportAt = 0.0
        session.replacementVisualLocked = true
        local condition, maxCondition = getCondition(nextPick, nextRecord)
        reply(session.player, 'RequiemSecurityMinigameToolReplaced', {
            token = session.token,
            recordId = tostring(nextRecord.id or nextPick.recordId or ''),
            pickObject = nextPick,
            toolName = tostring(nextRecord.name or ''),
            icon = tostring(nextRecord.icon or ''),
            toolTier = rules.toolTier('lockpick', nextRecord.quality),
            quality = number(nextRecord.quality, 0.0),
            condition = condition,
            maxCondition = maxCondition,
            skeletonKey = session.skeletonKey,
            brokenRecordId = session.brokenPickRecordId,
            brokenVisual = valid(session.brokenPick),
        })
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sPICK BROKE -> REPLACED | token=%d | next=%s | source=%s | condition=%.2f/%.2f',
                TAG, session.token, tostring(nextRecord.id or '?'), tostring(replacementSource or '?'), condition, maxCondition)) end
        end
        return true, 'replaced'
    end

    reply(session.player, 'RequiemSecurityMinigameResult', {
        token = session.token,
        result = 'broke',
        tier = session.tier,
        damage = session.strainDamage,
        before = before,
        after = 0.0,
    })
    return false, 'broke'
end

local function strainSession(data)
    if type(data) ~= 'table' then return end
    local player = data.player
    local session = sessions[playerKey(player)]
    if not session or tonumber(data.token) ~= tonumber(session.token) then return end
    local ok, reason = applyStrain(session, data.duration)
    if not ok then
        clearSession(player, reason or 'strain-failed')
    end
end

local function mistakeSession(data)
    if type(data) ~= 'table' then return end
    local player = data.player
    local session = sessions[playerKey(player)]
    if not session or tonumber(data.token) ~= tonumber(session.token) then return end

    local tier = math.max(1, math.min(5, math.floor(number(session.tier, 1))))
    local failed = mini.failedAttemptDamageByTier or {}
    local severity = math.max(0.0, number(data.severity, 1.0))
    local rawDamage = math.max(0.0, number(failed[tier], 0.0)) * severity
    if rawDamage <= 0.0 then return end

    -- Reuse applyStrain's condition/break/replacement authority. Convert fixed raw
    -- damage into an equivalent duration before quality division.
    local rates = mini.strainDamagePerSecondByTier or {}
    local rawRate = math.max(0.0001, number(rates[tier], 18.0))
    local equivalentDuration = rawDamage / rawRate

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sFAILED ATTEMPT WEAR | token=%d | tier=%d | severity=%.2f | raw=%.3f | q=%.2f',
            TAG, session.token, tier, severity, rawDamage, number(session.record and session.record.quality, 1.0))) end
    end

    local ok, reason = applyStrain(session, equivalentDuration)
    if not ok then
        clearSession(player, reason or 'mistake-wear-failed')
    end
end

local function beginSession(data)
    if cfg.enabled ~= true or mini.enabled == false or type(data) ~= 'table' then return end
    local player = data.player
    local object = data.object
    if not valid(player) or not valid(object) then return end

    local purpose = tostring(data.purpose or 'lock')
    local trapId = lower(data.trapId)
    local lockLevel = 0.0
    local tierRow = nil

    if purpose == 'trap' then
        local currentTrapId = nativeTrapId(object)
        if currentTrapId == '' or (trapId ~= '' and currentTrapId ~= trapId) then
            reply(player, 'RequiemSecurityMinigameResult', { result = 'trap-missing', purpose = 'trap' })
            return
        end
        trapId = currentTrapId
        local tier = math.max(1, math.min(5, math.floor(number(data.expectedTier, 1))))
        for _, row in ipairs(cfg.lockTiers or {}) do
            if tonumber(row.tier) == tier then tierRow = row; break end
        end
        if not tierRow then
            reply(player, 'RequiemSecurityMinigameResult', { result = 'changed', purpose = 'trap' })
            return
        end
        lockLevel = number(data.difficultyLevel, number(tierRow.maxLevel, tier * 20))
    else
        local okLocked, locked = pcall(LOCKABLE.isLocked, object)
        if not okLocked or locked ~= true then
            reply(player, 'RequiemSecurityMinigameResult', { result = 'changed', purpose = 'lock' })
            return
        end
        -- A native/detected trap may coexist with the lock. Picking the lock is
        -- still safe because this session only calls Lockable.unlock; it never
        -- activates or opens the trapped object.
        local okLevel, actualLockLevel = pcall(LOCKABLE.getLockLevel, object)
        if not okLevel then return end
        lockLevel = number(actualLockLevel, 0.0)
        local keyRecordId = assignedKeyRecordId(object)
        if rules.isKeyOnlyLock(lockLevel, object.recordId, keyRecordId) then
            reply(player, 'RequiemSecurityMinigameResult', { result = 'key-only', purpose = 'lock' })
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format('%sSESSION BLOCK | object=%s | level=%.1f | key=%s | reason=explicit-key-only',
                    TAG, tostring(object.recordId or '?'), lockLevel, keyRecordId ~= '' and keyRecordId or '<none>')) end
            end
            return
        end
        tierRow = rules.lockTier(lockLevel, object.recordId, keyRecordId)
    end

    -- Equipping a native lockpick unstacks one in place. Pass its inventory
    -- reference to PLAYER. GameObject:split returns a disabled world object.
    local pick, record = findInventoryPick(player, data.recordId, data.preferEquipped == true)
    if not pick or not record then
        reply(player, 'RequiemSecurityMinigameResult', { result = 'tool-missing' })
        return
    end
    local condition, maxCondition = getCondition(pick, record)
    local skeletonKey = rules.isSkeletonKey(record.id or pick.recordId)

    if not skeletonKey then
        if not tierRow or tonumber(tierRow.tier) ~= tonumber(data.expectedTier) then
            reply(player, 'RequiemSecurityMinigameResult', { result = 'changed' })
            return
        end
        if rules.toolTier('lockpick', record.quality) < tonumber(tierRow.tier) then
            reply(player, 'RequiemSecurityMinigameResult', { result = 'invalid-tool' })
            return
        end
    end

    if condition <= 0.0001 then
        reply(player, 'RequiemSecurityMinigameResult', { result = 'depleted' })
        return
    end

    clearSession(player, 'replaced')
    local token = nextToken
    nextToken = nextToken + 1
    sessions[playerKey(player)] = {
        token = token,
        player = player,
        object = object,
        purpose = purpose,
        trapId = trapId,
        pick = pick,
        record = record,
        lockLevel = lockLevel,
        tier = tierRow and tierRow.tier or 0,
        strainDamage = 0.0,
        skill = number(data.skill, 0.0),
        skeletonKey = skeletonKey,
        normalAllowed = data.normalAllowed == true,
        autoMode = tostring(data.autoMode or ''),
        selection = tostring(data.selection or ''),
        reEquip = data.preferEquipped == true,
        scenePick = nil,
        pickInWorld = false,
    }

    -- Native-style crime semantics: attempting an owned/unauthorized lock or
    -- trap is a trespassing offense; unowned or faction-authorized objects do
    -- not generate a crime merely because the Requiem minigame started.
    commitIllegalLockpickCrime(player, object, purpose)

    reply(player, 'RequiemSecurityMinigameStart', {
        token = token,
        purpose = purpose,
        trapId = trapId,
        lockLevel = lockLevel,
        tier = tierRow and tierRow.tier or 0,
        recordId = tostring(record.id or pick.recordId or ''),
        pickObject = pick,
        toolName = tostring(record.name or ''),
        icon = tostring(record.icon or ''),
        toolTier = rules.toolTier('lockpick', record.quality),
        quality = number(record.quality, 0.0),
        condition = condition,
        maxCondition = maxCondition,
        skill = number(data.skill, 0.0),
        wear = 0.0,
        skeletonKey = skeletonKey,
        normalAllowed = data.normalAllowed == true,
    })

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sSESSION START | purpose=%s | object=%s | level=%.1f tier=%s | tool=%s q=%.2f cond=%.2f/%.2f | selection=%s normalAllowed=%s | Security=%.1f | strainRate=%.2f/s | token=%d',
            TAG,
            purpose,
            tostring(object.recordId or '?'),
            lockLevel,
            tostring(tierRow and tierRow.tier or 'SPECIAL'),
            tostring(record.id or '?'),
            number(record.quality, 0.0),
            condition,
            maxCondition,
            tostring(data.selection or ''),
            tostring(data.normalAllowed == true),
            number(data.skill, 0.0),
            strainDamageRate(sessions[playerKey(player)]),
            token)) end
    end
end

local function createSceneObject(recordId, scale)
    local ok, object = pcall(world.createObject, recordId, 1)
    if not ok or not object then return nil end
    pcall(object.setSaveState, object, false)
    pcall(object.setScale, object, scale)
    return object
end

local function createVisualActivator(modelPath)
    local okDraft, draft = pcall(Activator.createRecordDraft, { name = 'Requiem Lock Visual', model = modelPath })
    if not okDraft or not draft then
        return nil, 'draft:' .. tostring(draft)
    end
    local okRecord, record = pcall(world.createRecord, draft)
    if not okRecord or not record or not record.id then
        return nil, 'record:' .. tostring(record)
    end
    return record.id, nil
end

local function createVisualProbe(modelPath)
    -- z71r: Never wrap the native kitchen-knife NIF in an Activator.  In z71q
    -- that made the NIF's ordinary collision solid and OpenMW's depenetration
    -- pushed the player/camera during the minigame.  A generated Probe is an
    -- inventory-tool object, like the real Lockpick visual that has already
    -- proved actor-safe, while still resolving the exact vanilla/replacer NIF.
    if not Probe or type(Probe.createRecordDraft) ~= 'function' or not Probe.records then
        return nil, 'probe-api-unavailable'
    end
    local template = Probe.records['probe_apprentice_01'] or Probe.records[1]
    if not template then return nil, 'probe-template-missing' end
    local okDraft, draft = pcall(Probe.createRecordDraft, {
        template = template,
        name = 'Requiem Tension Wrench Visual',
        model = modelPath,
    })
    if not okDraft or not draft then return nil, 'probe-draft:' .. tostring(draft) end
    local okRecord, record = pcall(world.createRecord, draft)
    if not okRecord or not record or not record.id then
        return nil, 'probe-record:' .. tostring(record)
    end
    return record.id, nil
end

local function miscModelByRecordId(recordId)
    local id = tostring(recordId or '')
    if id == '' or not Miscellaneous or not Miscellaneous.records then
        return nil, 'missing-record-id'
    end
    local ok, record = pcall(function()
        return Miscellaneous.records[id] or Miscellaneous.records[string.lower(id)]
    end)
    if not ok or not record then
        return nil, 'record-not-found:' .. id
    end
    local model = tostring(record.model or '')
    if model == '' then
        return nil, 'record-has-no-model:' .. id
    end
    return model, nil
end

local function lockVisualPair(style)
    local cached = visualRecords.pairs[style]
    if cached then return cached end
    local visual = mini.visuals
    local assets = style == 'ordinary' and visual or visual.styles[style]
    local plate, cylinder
    if vfs.fileExists(assets.plateModel) and vfs.fileExists(assets.cylinderModel) then
        plate = createVisualActivator(assets.plateModel)
        cylinder = createVisualActivator(assets.cylinderModel)
    end
    local pair = { plate = plate, cylinder = cylinder, style = style }
    if not (plate and cylinder) then
        print(TAG .. 'Incomplete lock visual pair: ' .. style)
        if style ~= 'ordinary' then pair = lockVisualPair('ordinary') end
    end
    visualRecords.pairs[style] = pair
    return pair
end

local function targetVisualStyle(object)
    local model = lower(object.type.record(object).model):gsub('\\', '/'):gsub('^meshes/', '')
    for style, assets in pairs(mini.visuals.styles) do
        for _, path in ipairs(assets.targetModels) do
            if model == path then return style end
        end
    end
    return 'ordinary'
end

local function ensureWrenchRecord()
    if visualRecords.attempted then return end
    visualRecords.attempted = true

    -- Baked OSG assets avoid the COLLADA stream-loader failure; DAE sources remain editable.
    local visual = mini.visuals or {}
    local wrenchPath = nil
    local wrenchSource = 'disabled'
    local wrenchResolveErr = nil

    -- z71q: resolve the tension wrench through a vanilla Morrowind record at
    -- runtime. This preserves the game's own mesh/textures and lets replacers
    -- remain authoritative. Reference mod 58747 embeds this Wooden Knife geometry.
    local wrenchRecordId = visual.wrenchRecordId
    if wrenchRecordId ~= nil and wrenchRecordId ~= false then
        wrenchPath, wrenchResolveErr = miscModelByRecordId(wrenchRecordId)
        if wrenchPath then
            wrenchSource = 'misc-record:' .. tostring(wrenchRecordId)
        end
    end

    -- Developer fallback only for unusual content setups where that vanilla
    -- record/model cannot be resolved.
    if not wrenchPath and visual.wrenchFallbackModel ~= false then
        wrenchPath = tostring(visual.wrenchFallbackModel or 'meshes/Requiem/security/tension_wrench.dae')
        wrenchSource = 'fallback-dae'
    end

    local wrenchId, wrenchErr = nil, 'disabled'
    local wrenchType = 'none'
    if wrenchPath then
        wrenchId, wrenchErr = createVisualProbe(wrenchPath)
        if wrenchId then
            wrenchType = 'Probe'
        elseif visual.wrenchFallbackModel ~= false then
            -- Safe fallback only: our COLLADA fallback contains the remote tiny
            -- collision proxy.  Never fall back to an Activator using the native
            -- knife NIF, because that is exactly the z71q regression.
            local fallback = tostring(visual.wrenchFallbackModel or 'meshes/Requiem/security/tension_wrench.dae')
            wrenchId, wrenchErr = createVisualActivator(fallback)
            wrenchSource = 'fallback-safe-dae'
            wrenchPath = fallback
            wrenchType = wrenchId and 'ActivatorSafeDAE' or 'none'
        end
    end
    visualRecords.wrench = wrenchId
    visualRecords.wrenchType = wrenchType

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sWRENCH RECORD | wrench=%s | wrenchType=%s wrenchSource=%s model=%s resolve=%s | error=%s',
            TAG, tostring(wrenchId), tostring(wrenchType),
            tostring(wrenchSource), tostring(wrenchPath or 'none'), tostring(wrenchResolveErr or 'none'),
            tostring(wrenchErr or 'none'))) end
    end
end

local function scenePose(data)
    if type(data) ~= 'table' then return end
    local player = data.player
    local session = sessions[playerKey(player)]
    if not session or tonumber(data.token) ~= tonumber(session.token) then return end
    if not valid(player) or not player.cell then return end

    if session.sceneScale == nil then
        if not valid(session.object) then return end
        local pair = lockVisualPair(targetVisualStyle(session.object))
        ensureWrenchRecord()
        -- Deliberately no vanilla fallback here. A missing custom visual must
        -- never turn into unrelated Dwemer gears again.
        local sceneScale = math.max(0.1, number(data.sceneScale, 1.0))
        session.sceneScale = sceneScale
        if pair.plate then
            session.sceneCase = createSceneObject(pair.plate, number(mini.sceneCaseScale, 1.0) * sceneScale)
        end
        if pair.cylinder then
            session.sceneCylinder = createSceneObject(pair.cylinder, number(mini.sceneCylinderScale, 1.0) * sceneScale)
        end
        if visualRecords.wrench then
            session.sceneWrench = createSceneObject(visualRecords.wrench, number(mini.sceneWrenchScale, 1.0) * sceneScale)
        end
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sSCENE SPAWN | token=%d | plate=%s cylinder=%s wrench=%s wrenchType=%s | sceneScale=%.2f | style=%s | inventoryPick=%s record=%s',
                TAG, session.token, tostring(session.sceneCase ~= nil), tostring(session.sceneCylinder ~= nil),
                tostring(session.sceneWrench ~= nil), tostring(visualRecords.wrenchType or '?'), sceneScale,
                pair.style,
                tostring(valid(session.pick)), tostring(session.record and session.record.id or '?'))) end
        end
    end

    if valid(session.sceneCase) and data.casePos and data.caseRot then
        pcall(session.sceneCase.teleport, session.sceneCase, player.cell, data.casePos, data.caseRot)
    end
    if valid(session.sceneCylinder) and data.lockPos and data.lockRot then
        pcall(session.sceneCylinder.teleport, session.sceneCylinder, player.cell, data.lockPos, data.lockRot)
    end
    if valid(session.sceneWrench) and data.wrenchPos and data.wrenchRot then
        pcall(session.sceneWrench.teleport, session.sceneWrench, player.cell, data.wrenchPos, data.wrenchRot)
    end

    -- A zero-condition pick that just broke remains a real Lockpick object for a
    -- short presentation beat. The player script supplies its falling pose; it is
    -- removed only after the fall completes.
    if data.brokenPickLanded then
        discardBrokenPickVisual(session, 'drop-complete')
    elseif valid(session.brokenPick) and data.brokenPickPos and data.brokenPickRot then
        pcall(session.brokenPick.teleport, session.brokenPick, player.cell, data.brokenPickPos, data.brokenPickRot)
        session.brokenPickInWorld = true
    end

    -- Keep the authoritative inventory pick equipped on the player and use a
    -- disposable clone of the same record for the keyway visual. This preserves
    -- native/replacer meshes while making equipment state truthful.
    if session.replacementVisualLocked ~= true
        and valid(session.pick) and data.pickPos and data.pickRot then
        local scale = pickVisualScale(session) * math.max(0.1, number(session.sceneScale, 1.0))
        if not valid(session.scenePick) then
            local visualRecordId = tostring(session.record and session.record.id or session.pick.recordId or '')
            session.scenePick = createSceneObject(visualRecordId, scale)
        end
        if valid(session.scenePick) then
            session.pendingPickPos = data.pickPos
            session.pendingPickRot = data.pickRot
            if session.pickInWorld ~= true then
                pcall(session.scenePick.setScale, session.scenePick, scale)
                local okTeleport, errTeleport = pcall(session.scenePick.teleport, session.scenePick, player.cell, data.pickPos, data.pickRot)
                if okTeleport then
                    session.pickInWorld = true
                    session.pendingPickPos = nil
                    session.pendingPickRot = nil
                    session.nextPickTeleportAt = core.getRealTime() + 0.025
                    if cfg.debugLogging ~= false then
                        if requiemDebugEnabled() then print(string.format('%sPICK VISUAL SPAWN | token=%d | record=%s | clone=true | scale=%.2f | skeleton=%s',
                            TAG, session.token, visualRecordId, scale, tostring(session.skeletonKey == true))) end
                    end
                elseif cfg.debugLogging ~= false then
                    if requiemDebugEnabled() then print(string.format('%sPICK VISUAL SPAWN DEFERRED | token=%d | record=%s | error=%s',
                        TAG, session.token, visualRecordId, tostring(errTeleport))) end
                end
            end
        end
    end

end

local function selectToolSession(data)
    if type(data) ~= 'table' then return end
    local player = data.player
    local session = sessions[playerKey(player)]
    if not session or tonumber(data.token) ~= tonumber(session.token) then return end

    local wanted = tostring(data.recordId or '')
    if wanted == '' then return end
    if lower(session.record and session.record.id or '') == lower(wanted) then
        reply(player, 'RequiemSecurityMinigameToolSelected', {
            token = session.token,
            ok = true,
            recordId = tostring(session.record.id or session.pick.recordId or ''),
            pickObject = session.pick,
            toolName = tostring(session.record.name or ''),
            icon = tostring(session.record.icon or ''),
            toolTier = rules.toolTier('lockpick', session.record.quality),
            quality = number(session.record.quality, 0.0),
            condition = getCondition(session.pick, session.record),
            maxCondition = number(session.record.maxCondition, 0.0),
            skeletonKey = session.skeletonKey == true,
        })
        return
    end

    local pick, record = findInventoryPick(player, wanted, false)
    if not pick or not record then
        reply(player, 'RequiemSecurityMinigameToolSelected', {
            token = session.token, ok = false, recordId = wanted, reason = 'missing',
        })
        return
    end

    local skeleton = rules.isSkeletonKey(record.id or pick.recordId)
    local requiredTier = math.max(1, math.floor(number(session.tier, 1)))
    if not skeleton then
        if session.normalAllowed ~= true or rules.toolTier('lockpick', record.quality) < requiredTier then
            reply(player, 'RequiemSecurityMinigameToolSelected', {
                token = session.token, ok = false, recordId = wanted, reason = 'insufficient',
            })
            return
        end
    end

    removeActivePickVisual(session, 'selector-switch')

    session.pick = pick
    session.record = record
    session.skeletonKey = skeleton
    session.scenePick = nil
    session.pickInWorld = false
    session.pendingPickPos = nil
    session.pendingPickRot = nil
    session.selection = 'ui-selector'

    local condition, maxCondition = getCondition(pick, record)
    reply(player, 'RequiemSecurityMinigameToolSelected', {
        token = session.token,
        ok = true,
        recordId = tostring(record.id or pick.recordId or ''),
        pickObject = pick,
        toolName = tostring(record.name or ''),
        icon = tostring(record.icon or ''),
        toolTier = rules.toolTier('lockpick', record.quality),
        quality = number(record.quality, 0.0),
        condition = condition,
        maxCondition = maxCondition,
        skeletonKey = skeleton,
    })

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sSELECTOR SWITCH | token=%d | tool=%s | q=%.2f | condition=%.2f/%.2f',
            TAG, session.token, tostring(record.id or '?'), number(record.quality, 0.0), condition, maxCondition)) end
    end
end

local function discardBrokenPickEvent(data)
    if type(data) ~= 'table' then return end
    local player = data.player
    local session = sessions[playerKey(player)]
    if not session or tonumber(data.token) ~= tonumber(session.token) then return end
    discardBrokenPick(session, data.reason or 'animation-complete')
    session.replacementVisualLocked = false
    session.pendingPickPos = nil
    session.pendingPickRot = nil
    session.nextPickTeleportAt = 0.0
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sREPLACEMENT VISUAL UNLOCKED | token=%d | reason=%s',
            TAG, session.token, tostring(data.reason or 'animation-complete'))) end
    end
end

local function cancelSession(data)
    if type(data) ~= 'table' then return end
    local player = data.player
    local session = sessions[playerKey(player)]
    if not session then return end
    if data.token ~= nil and tonumber(data.token) ~= tonumber(session.token) then return end
    clearSession(player, data.reason or 'cancel')
end

local function successSession(data)
    if type(data) ~= 'table' then return end
    local player = data.player
    local session = sessions[playerKey(player)]
    if not session or tonumber(data.token) ~= tonumber(session.token) then return end

    -- Apply the tiny unflushed tail of strain first. There is never any fixed
    -- condition cost merely for succeeding at the minigame.
    local pending = math.max(0.0, number(data.pendingStrainSeconds, 0.0))
    if pending > 0.0 then
        local ok, reason = applyStrain(session, pending)
        if not ok then
            clearSession(player, reason or 'strain-before-success')
            return
        end
    end

    local object = session.object
    local pick = session.pick
    if not valid(object) or not valid(pick) then
        reply(player, 'RequiemSecurityMinigameResult', { token = session.token, result = 'changed' })
        clearSession(player, 'invalid-on-success')
        return
    end

    local condition = getCondition(pick, session.record)

    if session.purpose == 'trap' then
        local currentTrapId = nativeTrapId(object)
        if currentTrapId == '' or (session.trapId ~= '' and currentTrapId ~= session.trapId) then
            reply(player, 'RequiemSecurityMinigameResult', {
                token = session.token, result = 'trap-missing', purpose = 'trap'
            })
            clearSession(player, 'trap-missing-on-success')
            return
        end

        local cleared, method = clearNativeTrap(object)
        if cleared then
            core.sendGlobalEvent('RequiemHiddenTrapLockpickDisarmed', {
                player = player,
                object = object,
                trapId = currentTrapId,
            })
        end

        reply(player, 'RequiemSecurityMinigameResult', {
            token = session.token,
            purpose = 'trap',
            result = cleared and 'trap-disarmed' or 'trap-clear-failed',
            tier = session.tier,
            wear = 0.0,
            damage = session.strainDamage,
            before = condition,
            after = condition,
            skeletonKey = session.skeletonKey,
        })

        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sSUCCESS RESOLVE | purpose=trap | object=%s | cleared=%s | trap=%s | method=%s | tier=%s | tool=%s | successWear=0 | strainDamage=%.3f | condition=%.3f',
                TAG, tostring(object.recordId or '?'), tostring(cleared), currentTrapId, tostring(method),
                tostring(session.tier), tostring(session.record.id or '?'),
                number(session.strainDamage, 0.0), number(condition, 0.0))) end
        end
        clearSession(player, cleared and 'trap-disarmed' or 'trap-clear-failed')
        return
    end

    local okLocked, locked = pcall(LOCKABLE.isLocked, object)
    if not okLocked or locked ~= true then
        reply(player, 'RequiemSecurityMinigameResult', { token = session.token, result = 'changed', purpose = 'lock' })
        clearSession(player, 'already-unlocked')
        return
    end
    -- An armed trap does not prevent the lock itself from being picked. Requiem
    -- unlocks only; it never activates/opens the object here, so the trap remains
    -- armed and will fire only on the player's later container/door activation.
    local okUnlock = pcall(LOCKABLE.unlock, object)
    local okVerify, stillLocked = pcall(LOCKABLE.isLocked, object)
    local opened = okUnlock and okVerify and stillLocked == false
    reply(player, 'RequiemSecurityMinigameResult', {
        token = session.token,
        purpose = 'lock',
        result = opened and 'opened' or 'unlock-failed',
        tier = session.tier,
        wear = 0.0,
        damage = session.strainDamage,
        before = condition,
        after = condition,
        skeletonKey = session.skeletonKey,
    })

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sSUCCESS RESOLVE | purpose=lock | object=%s | opened=%s | tier=%s | tool=%s | successWear=0 | strainDamage=%.3f | condition=%.3f',
            TAG, tostring(object.recordId or '?'), tostring(opened), tostring(session.tier),
            tostring(session.record.id or '?'), number(session.strainDamage, 0.0), number(condition, 0.0))) end
    end
    clearSession(player, opened and 'opened' or 'unlock-failed')
end

local function activationHandler(object, actor)
    if cfg.enabled ~= true or mini.enabled == false then return end
    if not valid(actor) or actor.type ~= Player or not valid(object) then return end

    local okLockable, isLockable = pcall(LOCKABLE.objectIsInstance, object)
    if not okLockable or isLockable ~= true then return end
    local okLocked, locked = pcall(LOCKABLE.isLocked, object)
    if not okLocked or locked ~= true then return end

    -- z74z: lock and trap are independent obstacles. HiddenTraps runs before this
    -- handler and deliberately leaves a player's trap untouched while the object
    -- is locked. Even a physically restored/detected native trap must NOT block
    -- lockpicking: successful lockpicking removes only the lock and never opens
    -- the container, so the armed trap remains for the next real activation.
    if hasKey(actor, object) then return end

    local okLevel, lockLevel = pcall(LOCKABLE.getLockLevel, object)
    if not okLevel then return end
    local keyRecordId = assignedKeyRecordId(object)
    reply(actor, 'RequiemSecurityMinigameOffer', {
        object = object,
        lockLevel = number(lockLevel, 0.0),
        keyRecordId = keyRecordId,
    })
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sACTIVATION INTERCEPT | object=%s | level=%.1f | key=%s | keyOnly=%s | equippedPick=NOT_REQUIRED',
            TAG, tostring(object.recordId or '?'), number(lockLevel, 0.0),
            keyRecordId ~= '' and keyRecordId or '<none>',
            tostring(rules.isKeyOnlyLock(number(lockLevel, 0.0), object.recordId, keyRecordId)))) end
    end
    return false
end

local function installActivationHooks()
    if activationInstalled then return end
    if not I.Activation or type(I.Activation.addHandlerForType) ~= 'function' then
        if requiemDebugEnabled() then print(TAG .. 'ACTIVATION HOOK FAILED | I.Activation unavailable') end
        return
    end
    local okContainer, errContainer = pcall(I.Activation.addHandlerForType, types.Container, activationHandler)
    local okDoor, errDoor = pcall(I.Activation.addHandlerForType, types.Door, activationHandler)
    activationInstalled = okContainer or okDoor
    if requiemDebugEnabled() then print(string.format('%sACTIVATION HOOK | container=%s%s | door=%s%s',
        TAG,
        tostring(okContainer), okContainer and '' or (':' .. tostring(errContainer)),
        tostring(okDoor), okDoor and '' or (':' .. tostring(errDoor)))) end
end

local function processPendingPickPoses()
    local now = core.getRealTime()
    for _, session in pairs(sessions) do
        if session.replacementVisualLocked ~= true
            and session.pendingPickPos and session.pendingPickRot
            and valid(session.pick) and valid(session.player) and session.player.cell
            and now >= number(session.nextPickTeleportAt, 0.0)
        then
            local scale = pickVisualScale(session) * math.max(0.1, number(session.sceneScale, 1.0))
            if not valid(session.scenePick) then
                local visualRecordId = tostring(session.record and session.record.id or session.pick.recordId or '')
                session.scenePick = createSceneObject(visualRecordId, scale)
            end
            local ok = false
            if valid(session.scenePick) then
                pcall(session.scenePick.setScale, session.scenePick, scale)
                ok = pcall(session.scenePick.teleport, session.scenePick, session.player.cell,
                    session.pendingPickPos, session.pendingPickRot)
            end
            session.nextPickTeleportAt = now + 0.025
            if ok then
                session.pickInWorld = true
                session.pendingPickPos = nil
                session.pendingPickRot = nil
            end
        end
    end
end

local function processGlobalUpdate()
    processPendingSceneRemoval()
    processPendingPickPoses()
end

local function cleanupAll(reason)
    for key, session in pairs(sessions) do
        discardBrokenPick(session, reason or 'cleanup')
        returnPickToInventory(session)
        removeScene(session)
        sessions[key] = nil
    end
    if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(TAG .. 'CLEANUP ALL | reason=' .. tostring(reason or '?')) end end
end

local function onInit()
    cleanupAll('init')
    installActivationHooks()
    if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(TAG .. 'READY | v0.96z80zh | NATIVE ITEM PICK + SAFE DAE LOCK | fixed-zero keyway | vanilla Wooden Knife via generated Probe visual (actor-safe) | third-person scaled scene anchor | CLASSIC CIRCULAR KEYHOLE ACTIVE | TRUE KEYHOLE APERTURE | visibility-tuned SecretMaster/Skeleton pass | stable lower-slot wrench | centred circular chamber | non-inverted controls | dual-tool blocked shake | broken-pick zero-count ghost fix | audio-ready | pick insert/drop animation | real Lockpick items | deferred lock cleanup | pressure damage | success wear=OFF | numeric RNG=OFF') end end
end

-- The interaction ends on load. Native world objects survive a save, so keep
-- their exact disposal receipts, including a broken visual still in flight.
local function onSave()
    local visuals = {}
    local spentPicks = {}
    for _, row in ipairs(pendingSceneRemoval) do
        visuals[#visuals + 1] = row.object
    end
    for _, session in pairs(sessions) do
        if session.spentPick then spentPicks[#spentPicks + 1] = session.spentPick end
        for _, key in ipairs({'sceneCase', 'sceneCylinder', 'sceneWrench', 'scenePick', 'brokenPick'}) do
            if valid(session[key]) then visuals[#visuals + 1] = session[key] end
        end
    end
    return {visuals = visuals, spentPicks = spentPicks, nextToken = nextToken}
end

local function onLoad(data)
    cleanupAll('load')
    if data then
        nextToken = data.nextToken
        for _, pick in ipairs(data.spentPicks or {}) do removeSpentPick(pick) end
        for _, object in ipairs(data.visuals) do
            queueSceneRemoval(object, 'saved-scene')
        end
    end
    installActivationHooks()
end

return {
    engineHandlers = {
        onInit = onInit,
        onLoad = onLoad,
        onSave = onSave,
        onUpdate = processGlobalUpdate,
    },
    eventHandlers = {
        RequiemSecurityMinigameBegin = beginSession,
        RequiemSecurityMinigameScenePose = scenePose,
        RequiemSecurityMinigameDiscardBrokenPick = discardBrokenPickEvent,
        RequiemSecurityMinigameSelectTool = selectToolSession,
        RequiemSecurityMinigameCancel = cancelSession,
        RequiemSecurityMinigameStrain = strainSession,
        RequiemSecurityMinigameMistake = mistakeSession,
        RequiemSecurityMinigameSuccess = successSession,
    },
}
