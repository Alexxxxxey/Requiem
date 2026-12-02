-- Morrowind Requiem v0.95b SPEECHCRAFT PERKS + MAGIC + POST-DIALOGUE VANILLA ROLLBACK
-- Deterministic Persuade / Bribe / Intimidate resolver for generated Bethesda Topic barriers.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local massData = require('scripts.Requiem.speechcraft_mass_data')
local pureBonuses = require('scripts.Requiem.pure_bonuses')
local socialActors = require('scripts.Requiem.social_actor_rules')

local Actor = types.Actor
local NPC = types.NPC
local cfg = balance.speechcraft or {}
local TAG = '[Requiem:Speechcraft]'
local massCfg = cfg.mass or {}
local requiredAddon = tostring(massCfg.languageAddon or 'Requiem_RU.omwaddon')
local massActive = true
if core.contentFiles and type(core.contentFiles.has) == 'function' then
    massActive = core.contentFiles.has(requiredAddon) or core.contentFiles.has('Requiem_EN.omwaddon')
end

local resolved = {}
local pendingBribe = {}
local dispositionSnapshots = {}
local vanillaPersuasionRollbacks = {}
local postDialogueRollbackFrames = 0
local clearRollbacksWhenDone = false

local POST_DIALOGUE_ROLLBACK_FRAMES = 12
local POST_DIALOGUE_RESTORE_MARKS = { [12] = true, [8] = true, [4] = true, [1] = true }

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function clamp(value, lo, hi)
    return math.max(lo, math.min(hi, value))
end

local function modified(getter, actor)
    if type(getter) ~= 'function' then return 0.0 end
    local ok, stat = pcall(getter, actor)
    if not ok or not stat then return 0.0 end
    return number(stat.modified, number(stat.current, number(stat.base, 0.0)))
end

local function skill(actor, id)
    local getter = NPC.stats and NPC.stats.skills and NPC.stats.skills[id]
    return modified(getter, actor)
end

local function attr(actor, id)
    local getter = Actor.stats and Actor.stats.attributes and Actor.stats.attributes[id]
    return modified(getter, actor)
end

local function ai(actor, id)
    local getter = Actor.stats and Actor.stats.ai and Actor.stats.ai[id]
    return modified(getter, actor)
end

local function level(actor)
    local getter = Actor.stats and Actor.stats.level
    if type(getter) ~= 'function' then return 1.0 end
    local ok, stat = pcall(getter, actor)
    if not ok or not stat then return 1.0 end
    return number(stat.current, number(stat.base, 1.0))
end

local function playerSkill(id)
    if I.RequiemLeveling and I.RequiemLeveling.getSkillBase then
        local ok, value = pcall(I.RequiemLeveling.getSkillBase, id)
        if ok and value ~= nil then return number(value, 0.0) end
    end
    return skill(self, id)
end


local function speechcraftPerks()
    local out = { haggling = false, silverTongue = false, merchant = false, fencing = false }
    local perks = I.RequiemPerks
    if not perks then return out end
    if type(perks.getSpeechcraftStatus) == 'function' then
        local ok, value = pcall(perks.getSpeechcraftStatus)
        if ok and type(value) == 'table' then
            out.haggling = value.haggling == true
            out.silverTongue = value.silverTongue == true
            out.merchant = value.merchant == true
            out.fencing = value.fencing == true
            return out
        end
    end
    if type(perks.hasPerk) == 'function' then
        local ids = {
            haggling = 'requiem.speechcraft.haggling',
            silverTongue = 'requiem.speechcraft.silver_tongue',
            merchant = 'requiem.speechcraft.merchant',
            fencing = 'requiem.speechcraft.fencing',
        }
        for key, id in pairs(ids) do
            local ok, value = pcall(perks.hasPerk, id)
            if ok then out[key] = value == true end
        end
    end
    return out
end

local function effectiveDialogueSpeech(actor)
    local base = clamp(playerSkill('speechcraft'), 0.0, 100.0)
    local perks = speechcraftPerks()
    local silverCfg = ((((balance.perks or {}).speechcraft or {}).silverTongue) or {})
    local unlockSkill = (silverCfg.unlockDialogueSkillScaling ~= false and perks.silverTongue == true)
        or pureBonuses.effectMagnitude(self, 'dialogueSkillUnlock') > 0
    local skillContribution = unlockSkill and base or 0.0
    local silver = perks.silverTongue and math.max(0.0, number(silverCfg.dialogueCheckBonus, 15.0)) or 0.0
    local oppositeSex = actor ~= nil and socialActors.oppositeSex(NPC, self, actor)
    if perks.silverTongue and oppositeSex then
        silver = silver + math.max(0.0, number(silverCfg.oppositeSexDialogueExtraBonus, 0.0))
    end
    local magic = math.max(0.0, number(pureBonuses.effectMagnitude(self, 'speechChecks'), 0.0))
    if oppositeSex then
        magic = magic + math.max(0.0, number(pureBonuses.effectMagnitude(self, 'oppositeSexSpeech'), 0.0))
    end
    local cap = math.max(100.0, number(cfg.socialCheckMaxEffectiveSpeech, 150.0))
    return clamp(skillContribution + silver + magic, 0.0, cap), base, skillContribution, silver, magic, perks, oppositeSex
end

local function playerCombatThreat()
    -- Requiem combat threat must stay on the same 0..100 scale as the social
    -- formula. Native Hand-to-Hand can be modified by Requiem's derived
    -- unarmed bonus and is therefore deliberately not used here.
    return math.max(
        clamp(playerSkill('onehanded'), 0.0, 100.0),
        clamp(playerSkill('twohanded'), 0.0, 100.0),
        clamp(playerSkill('marksman'), 0.0, 100.0),
        clamp(playerSkill('destruction'), 0.0, 100.0)
    )
end

local function npcCombatThreat(actor)
    return clamp(math.max(
        skill(actor, 'longblade'), skill(actor, 'shortblade'),
        skill(actor, 'axe'), skill(actor, 'bluntweapon'),
        skill(actor, 'spear'), skill(actor, 'marksman'),
        skill(actor, 'handtohand'), skill(actor, 'destruction')
    ), 0.0, 100.0)
end

local function roundTo(value, step)
    step = math.max(1, math.floor(number(step, 10)))
    return math.floor((value + step * 0.5) / step) * step
end

local function compute(barrier, actor)
    local disposition = number(NPC.getDisposition(actor, self), 0.0)
    local gap = math.max(0.0, number(barrier.requiredDisposition, 0.0) - disposition)
    local checkSpeech, playerSpeech, dialogueSkillContribution, silverTongueBonus, magicSpeechBonus, speechPerks, oppositeSex = effectiveDialogueSpeech(actor)
    local npcSpeech = skill(actor, 'speechcraft')

    local pcfg = cfg.persuade or {}
    local persuadeRequired = number(pcfg.baseRequired, 15.0)
        + number(pcfg.dispositionGapMultiplier, 1.25) * gap
        + number(pcfg.npcSpeechcraftMultiplier, 0.15)
            * (npcSpeech - number(pcfg.npcSpeechcraftNeutral, 40.0))
    persuadeRequired = clamp(
        persuadeRequired,
        number(pcfg.minRequired, 15.0),
        number(pcfg.maxRequired, 100.0)
    )
    local persuade = barrier.methods.persuade == true and checkSpeech + 1e-6 >= persuadeRequired

    local icfg = cfg.intimidate or {}
    local pStrength = attr(self, 'strength')
    local pThreat = playerCombatThreat()
    local nThreat = npcCombatThreat(actor)
    local fight = ai(actor, 'fight')
    local flee = ai(actor, 'flee')
    local intimidationPower =
        number(icfg.playerSpeechcraftWeight, 0.65) * checkSpeech
        + number(icfg.playerStrengthWeight, 0.20) * pStrength
        + number(icfg.playerCombatThreatWeight, 0.15) * pThreat
    local intimidationRequired =
        number(icfg.baseRequired, 10.0)
        + number(icfg.dispositionGapMultiplier, 0.75) * gap
        + number(icfg.npcCombatThreatMultiplier, 0.20) * nThreat
        + number(icfg.npcSpeechcraftMultiplier, 0.10) * npcSpeech
        + number(icfg.npcFightMultiplier, 0.10) * fight
        + number(icfg.npcFleeMultiplier, -0.10) * flee
    local intimidate = false
    if barrier.methods and barrier.methods.intimidate == true then
        intimidate = (intimidationPower + 1e-6 >= intimidationRequired)
    end

    local bcfg = cfg.bribe or {}
    local bribeCost = number(bcfg.baseGold, 50.0)
        + number(bcfg.dispositionGapGold, 5.0) * gap
        + number(bcfg.npcLevelGold, 2.0) * level(actor)
        - number(bcfg.playerSpeechcraftDiscount, 1.0) * dialogueSkillContribution
    bribeCost = math.max(number(bcfg.minimumGold, 10), roundTo(bribeCost, number(bcfg.roundTo, 10)))
    local inv = Actor.inventory(self)
    local gold = inv and inv:countOf('gold_001') or 0
    local bribe = barrier.methods.bribe == true and gold >= bribeCost

    return {
        disposition = disposition,
        gap = gap,
        playerSpeech = playerSpeech,
        dialogueSkillContribution = dialogueSkillContribution,
        checkSpeech = checkSpeech,
        silverTongueBonus = silverTongueBonus,
        magicSpeechBonus = magicSpeechBonus,
        silverTongue = speechPerks.silverTongue == true,
        oppositeSex = oppositeSex,
        npcSpeech = npcSpeech,
        persuade = persuade,
        persuadeRequired = persuadeRequired,
        intimidate = intimidate,
        intimidationPower = intimidationPower,
        intimidationRequired = intimidationRequired,
        playerStrength = pStrength,
        playerThreat = pThreat,
        npcThreat = nThreat,
        fight = fight,
        flee = flee,
        bribe = bribe,
        bribeCost = bribeCost,
        gold = gold,
    }
end

local function actorKey(actor)
    if not actor then return nil end
    local ok, id = pcall(function() return actor.id end)
    if ok and id ~= nil then return tostring(id) end
    return tostring(actor.recordId or '')
end

local function snapshotBaseDisposition(actor)
    if not actor or not NPC.objectIsInstance(actor) then return end
    local key = actorKey(actor)
    if not key or key == '' then return end
    local ok, value = pcall(NPC.getBaseDisposition, actor, self)
    if ok and value ~= nil then
        dispositionSnapshots[key] = number(value, 0.0)
    end
end

local function neutralizeVanillaPersuasion(actor, recordId, infoId)
    if not actor or not NPC.objectIsInstance(actor) then return end
    local key = actorKey(actor)
    local restore = key and dispositionSnapshots[key] or nil
    if restore == nil then
        -- If this was the first response we observed for the actor we cannot
        -- know the pre-persuasion value reliably. Store the current base and
        -- block all future vanilla changes.
        snapshotBaseDisposition(actor)
        restore = key and dispositionSnapshots[key] or nil
    end
    if restore ~= nil then
        vanillaPersuasionRollbacks[key] = {
            actor = actor,
            baseDisposition = restore,
            recordId = tostring(recordId or ''),
            infoId = tostring(infoId or ''),
        }
        core.sendGlobalEvent('RequiemSpeechcraftRestoreDisposition', {
            actor = actor,
            baseDisposition = restore,
            recordId = tostring(recordId or ''),
            infoId = tostring(infoId or ''),
            reason = 'immediate-persuasion-result',
        })
    end
    if requiemDebugEnabled() then print(string.format(
        '%s VANILLA PERSUASION BLOCK | actor=%s restoreBaseD=%s record=%s info=%s | gameplay=NEUTRALIZED | ui=ENGINE_HARDCODED',
        TAG, tostring(actor.recordId), tostring(restore), tostring(recordId), tostring(infoId)
    )) end
end


local function sendVanillaDispositionRollbacks(reason)
    local sent = 0
    for key, rollback in pairs(vanillaPersuasionRollbacks) do
        local actor = rollback.actor
        if actor and actor.isValid and actor:isValid() and NPC.objectIsInstance(actor) then
            core.sendGlobalEvent('RequiemSpeechcraftRestoreDisposition', {
                actor = actor,
                baseDisposition = rollback.baseDisposition,
                recordId = rollback.recordId,
                infoId = rollback.infoId,
                reason = tostring(reason or 'post-dialogue'),
            })
            sent = sent + 1
        else
            vanillaPersuasionRollbacks[key] = nil
        end
    end
    return sent
end

local function onUiModeChanged(data)
    if cfg.enabled ~= true or cfg.disableVanillaPersuasionMenu ~= true then return end
    data = type(data) == 'table' and data or {}
    local oldMode = data.oldMode
    local newMode = data.newMode

    if oldMode == 'Dialogue' and next(vanillaPersuasionRollbacks) ~= nil then
        postDialogueRollbackFrames = POST_DIALOGUE_ROLLBACK_FRAMES
        clearRollbacksWhenDone = (newMode == nil)
        local count = sendVanillaDispositionRollbacks(newMode == nil and 'dialogue-close-immediate' or 'dialogue-service-transition')
        if requiemDebugEnabled() then print(string.format(
            '%s VANILLA POST-DIALOGUE ROLLBACK ARMED | old=%s new=%s actors=%d frames=%d finalClose=%s',
            TAG, tostring(oldMode), tostring(newMode), count, POST_DIALOGUE_ROLLBACK_FRAMES,
            tostring(clearRollbacksWhenDone)
        )) end
    elseif newMode == 'Dialogue' then
        -- Returning from Barter/Training/etc. is still the same conversation.
        -- Keep the rollback snapshots until the actual Goodbye closes Dialogue.
        clearRollbacksWhenDone = false
    end
end

local function onFrame()
    if postDialogueRollbackFrames <= 0 then return end
    if POST_DIALOGUE_RESTORE_MARKS[postDialogueRollbackFrames] then
        sendVanillaDispositionRollbacks('post-dialogue-frame-' .. tostring(postDialogueRollbackFrames))
    end
    postDialogueRollbackFrames = postDialogueRollbackFrames - 1
    if postDialogueRollbackFrames <= 0 and clearRollbacksWhenDone then
        vanillaPersuasionRollbacks = {}
        clearRollbacksWhenDone = false
        if requiemDebugEnabled() then print(TAG .. ' VANILLA POST-DIALOGUE ROLLBACK COMPLETE | snapshots=cleared') end
    end
end

local function socialActorKey(actor)
    if not actor then return '?' end
    return string.lower(tostring(actor.recordId or '?'))
end

local function transactionKey(barrier, actor)
    return tostring(barrier.key) .. '|' .. tostring(actorKey(actor) or socialActorKey(actor))
end

local function resolutionKey(barrier, actor)
    -- Resolve XP once per source INFO + actor record. Shared guard records therefore
    -- cannot be farmed by talking to many identical instances.
    return tostring(barrier.key) .. '|' .. socialActorKey(actor)
end

local function gateResponse(barrier, actor)
    if not actor or not NPC.objectIsInstance(actor) then return end

    snapshotBaseDisposition(actor)
    local r = compute(barrier, actor)
    pendingBribe[transactionKey(barrier, actor)] = r.bribeCost
    core.sendGlobalEvent('RequiemSpeechcraftOutcomes', {
        barrierId = barrier.key,
        persuade = r.persuade,
        bribe = r.bribe,
        intimidate = r.intimidate,
    })

    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '%s GATE | %s | topic=%s source=%s category=%s actor=%s oppositeSex=%s | D %.1f/%d gap %.1f | Speech base=%.1f active=%.1f silver=+%.1f magic=+%.1f effective=%.1f | Persuade %.1f >= %.1f => %s | Intimidate %.1f >= %.1f => %s | Bribe %d gold (have %d) => %s | NPC speech %.1f threat %.1f Fight %.1f Flee %.1f',
            TAG, barrier.key, tostring(barrier.topic), tostring(barrier.sourceInfoId), tostring(barrier.category), tostring(actor.recordId), tostring(r.oppositeSex),
            r.disposition, barrier.requiredDisposition, r.gap,
            r.playerSpeech, r.dialogueSkillContribution, r.silverTongueBonus, r.magicSpeechBonus, r.checkSpeech,
            r.checkSpeech, r.persuadeRequired, tostring(r.persuade),
            r.intimidationPower, r.intimidationRequired, tostring(r.intimidate),
            r.bribeCost, r.gold, tostring(r.bribe), r.npcSpeech, r.npcThreat, r.fight, r.flee
        )) end
        pcall(ui.showMessage, string.format(
            'Requiem Speechcraft DEBUG | Speech %.0f (active %.0f) + Silver %.0f + Magic %.0f = %.0f | Persuade %.0f / %.0f | Intimidate %.0f / %.0f | Bribe %d gold',
            r.playerSpeech, r.dialogueSkillContribution, r.silverTongueBonus, r.magicSpeechBonus, r.checkSpeech,
            r.checkSpeech, r.persuadeRequired, r.intimidationPower, r.intimidationRequired, r.bribeCost
        ))
    end
end

local function payBribe(barrier, actor)
    local key = transactionKey(barrier, actor)
    local cost = math.max(0, math.floor(number(pendingBribe[key], 0)))
    pendingBribe[key] = nil
    if cost <= 0 then return end
    core.sendGlobalEvent('RequiemSpeechcraftPayBribe', {
        barrierId = barrier.key,
        cost = cost,
    })
end

local function resolveSuccess(entry, actor)
    local barrier = entry.barrier
    local method = entry.method
    if method == 'bribe' then payBribe(barrier, actor) end

    local key = resolutionKey(barrier, actor)
    if resolved[key] ~= true then
        resolved[key] = true
        local xp = number((cfg.xp or {})[method], 0.0)
        if xp > 0 and I.RequiemLeveling then
            -- v0.92r: social actions are gameplay use, so Major/Minor and
            -- specialization learning multipliers apply just like other skills.
            if type(I.RequiemLeveling.addSkillUseXp) == 'function' then
                pcall(I.RequiemLeveling.addSkillUseXp, 'speechcraft', xp, 'speechcraft-' .. tostring(method))
            elseif type(I.RequiemLeveling.addSkillXp) == 'function' then
                pcall(I.RequiemLeveling.addSkillXp, 'speechcraft', xp)
            end
        end
        if requiemDebugEnabled() then print(string.format('%s RESOLVED | barrier=%s actor=%s topic=%s method=%s xp=%.2f',
            TAG, barrier.key, socialActorKey(actor), tostring(barrier.topic), method, xp)) end
    else
        if requiemDebugEnabled() then print(string.format('%s RESOLVED AGAIN | barrier=%s actor=%s method=%s xp=0 (already granted)',
            TAG, barrier.key, socialActorKey(actor), method)) end
    end
end



local function onDialogueResponse(e)
    if cfg.enabled ~= true or type(e) ~= 'table' then return end

    -- OpenMW 0.51 keeps the native persuasion modal hardcoded inside the C++
    -- DialogueWindow and does not expose an open/close hook for it. We cannot
    -- safely hide the widget without replacing the entire Dialogue window, but
    -- we can retire the mechanic completely: every native persuasion outcome is
    -- rolled back and grants no Requiem Speechcraft XP.
    if e.type == 'persuasion' then
        if cfg.disableVanillaPersuasionMenu == true then
            neutralizeVanillaPersuasion(e.actor, e.recordId, e.infoId)
        end
        return
    end

    if massActive ~= true then return end

    -- Keep the latest legitimate base disposition as the rollback target.
    -- Topic result scripts are allowed to change disposition normally.
    if e.actor and NPC.objectIsInstance(e.actor) then
        snapshotBaseDisposition(e.actor)
    end

    if e.type ~= 'topic' then return end
    local infoId = string.lower(tostring(e.infoId or ''))
    local barrier = massData.byGate[infoId]
    if barrier then
        gateResponse(barrier, e.actor)
        return
    end
    local success = massData.bySuccess[infoId]
    if success then
        resolveSuccess(success, e.actor)
        -- Capture any legitimate disposition change from the original
        -- Bethesda result script after resolving the social barrier.
        snapshotBaseDisposition(e.actor)
    end
end



local function addTestSpell(recordId)
    recordId = tostring(recordId or '')
    if recordId == '' then return false, 'empty-id' end
    local record = core.magic and core.magic.spells and core.magic.spells.records[recordId] or nil
    if not record then return false, 'missing-record' end
    local spellbook = Actor.spells(self)
    if not spellbook then return false, 'missing-spellbook' end
    local ok, err = pcall(function() spellbook:add(record) end)
    return ok, ok and 'added' or tostring(err)
end

local function onSpeechcraftOverhaulTestSetup(data)
    local testCfg = cfg.overhaulTest or {}
    if testCfg.enabled ~= true then return end
    data = type(data) == 'table' and data or {}
    local target = math.max(0, math.floor(number(data.speechcraft, number(testCfg.speechcraft, 25))))
    local leveling = I.RequiemLeveling
    local skillOk, skillDetail = false, 'RequiemLeveling unavailable'
    if leveling and type(leveling.debugSetSkillBase) == 'function' then
        local callOk, ok, result = pcall(leveling.debugSetSkillBase, 'speechcraft', target)
        skillOk = callOk and ok == true
        skillDetail = callOk and tostring(result) or tostring(ok)
    end

    local tests = (balance.pureBonuses or {}).testSpells or {}
    local barterId = ((tests.barter or {}).id)
    local speechId = ((tests.speechChecks or {}).id)
    local barterAdded, barterDetail = addTestSpell(barterId)
    local speechAdded, speechDetail = addTestSpell(speechId)
    local effective, base, skillContribution, silver, magic = effectiveDialogueSpeech()

    if requiemDebugEnabled() then print(string.format(
        '%s TEST READY | v0.96z75a | Speech target=%d set=%s (%s) | effective=%.1f base=%.1f active=%.1f silver=%.1f magic=%.1f | FortifyBarterSpell=%s:%s | FortifySpeechSpell=%s:%s | vanillaPersuasionGameplay=NEUTRALIZED|persuasionUi=OPENMW_0_51_HARDCODED',
        TAG, target, tostring(skillOk), tostring(skillDetail), effective, base, skillContribution, silver, magic,
        tostring(barterAdded), tostring(barterDetail), tostring(speechAdded), tostring(speechDetail)
    )) end
end

local function onSave()
    return { resolved = resolved }
end

local function onLoad(data)
    resolved = (type(data) == 'table' and type(data.resolved) == 'table') and data.resolved or {}
    pendingBribe = {}
    dispositionSnapshots = {}
    vanillaPersuasionRollbacks = {}
    postDialogueRollbackFrames = 0
    clearRollbacksWhenDone = false
end

return {
    engineHandlers = { onSave = onSave, onLoad = onLoad, onFrame = onFrame },
    eventHandlers = {
        DialogueResponse = onDialogueResponse,
        UiModeChanged = onUiModeChanged,
        RequiemSpeechcraftOverhaulTestSetup = onSpeechcraftOverhaulTestSetup,
    },
}
