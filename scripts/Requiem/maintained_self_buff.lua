-- Maintained spell/scroll buffs and explicit weapon channels share ownership.
-- Inert dispellable markers track lifetime; native deltas must never replace
-- the aggregate from races/items/potions. Weapons consume paid item time.
local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local rules = require('scripts.Requiem.illusion_rules')
local scrollRules = require('scripts.Requiem.channel_scroll_rules')
local debug = require('scripts.Requiem.debug_log')
local M = {}

local function finite(value)
    return type(value) == 'number' and value == value
        and value > -math.huge and value < math.huge
end

local function integer(value)
    if not finite(value) then return nil end
    return math.max(0, math.floor(value + .5))
end

function M.new(actor)
    local states = {}
    local cfg = balance.illusion
    -- Private weapon channels reuse the same concealment union and reveal rules,
    -- while ordinary spells/scrolls retain their own independent state IDs.
    local definitions, weaponProfiles = setmetatable({}, {__index=cfg.spells}), {}
    for id, def in pairs(cfg.spells) do definitions[id] = def end
    local weaponChannels = balance.staffTest and require('scripts.Requiem.staff_profiles').all() or {}
    for _, profile in ipairs(weaponChannels) do
        if profile.maintainedBuff then
            local template = assert(cfg.spells[profile.maintainedBuff.templateSpellId])
            local def = {}
            for key, value in pairs(template) do def[key] = value end
            definitions[profile.spellId], weaponProfiles[profile.spellId] = def, profile
        end
    end
    local potionMagnitude = 0
    local potionWasConcealed = false
    local potionStopping = false
    local invisibilityId = 'requiem_illusion_invisibility'
    -- Configuration is fixed for this loaded actor. Keep only cleanup IDs so
    -- every NPC frame avoids rebuilding/scanning the full scroll catalog.
    -- These ungated identities never authorize a new cast.
    local scrollLifetimeOwners = {}
    for _, def in ipairs(scrollRules.declaredDefinitions()) do
        if def.illusionKind == 'invisibility' and def.lifetimeSpellId then
            scrollLifetimeOwners[def.lifetimeSpellId] = def.spellId
        end
    end

    local function refreshConcealment(id)
        if id and not (definitions[id] and definitions[id].concealment) then return end
        local stealth = I.RequiemStealth
        if stealth and type(stealth.refresh) == 'function' then
            local ok, err = pcall(stealth.refresh)
            if not ok then debug.print('[Requiem:MaintainedBuff] STEALTH_REFRESH_FAILED | ' .. tostring(err)) end
        end
    end

    local function hasPerk(id)
        local perks = I.RequiemActorPerks or I.RequiemPerks
        return perks and type(perks.isActive) == 'function'
            and perks.isActive(id) == true or false
    end

    local function sources(id, markerId)
        local result = {}
        local exact = definitions[id] and definitions[id].concealment == true
        markerId = markerId or (states[id] and states[id].markerId) or id
        for _, entry in pairs(types.Actor.activeSpells(actor)) do
            if (type(entry) == 'table' or type(entry) == 'userdata')
                and entry.id == markerId and (not exact
                    or (entry.caster == (actor.object or actor) and entry.item == nil)) then
                result[#result + 1] = entry
            end
        end
        return result
    end

    local function removeSources(id, markerId)
        local active = types.Actor.activeSpells(actor)
        for _, entry in ipairs(sources(id, markerId)) do
            if entry.activeSpellId then active:remove(entry.activeSpellId) end
        end
    end

    local function modify(effectId, delta)
        if delta ~= 0 then types.Actor.activeEffects(actor):modify(delta, effectId) end
    end

    local function cappedMagnitude(def, logical, owned)
        if def.capNativeMagnitude ~= true then return logical end
        local effects = types.Actor.activeEffects(actor)
        if not effects or type(effects.getEffect) ~= 'function' then error('effect magnitude unavailable') end
        local effect = effects:getEffect(def.effectId)
        local aggregate = effect and effect.magnitude or 0
        if not finite(aggregate) then error('invalid effect magnitude') end
        -- Subtract only our tracked contribution to obtain the live foreign
        -- aggregate. Recompose our delta when foreign spells arrive or expire;
        -- never set/remove the aggregate or restore an old external snapshot.
        local foreign = math.max(0, aggregate - owned)
        return math.max(0, math.floor(math.min(logical, logical - foreign)))
    end

    local function potionConcealed()
        if potionStopping then return false end
        local priority = I.RequiemPotionPriority
        if not priority or type(priority.isEffectActive) ~= 'function' then return false end
        local ok, active = pcall(priority.isEffectActive, 'invisibility')
        return ok and active == true
    end

    local function reconcileConcealment()
        local def = definitions[invisibilityId]
        if not def then return end
        local owned, chosen, logical = potionMagnitude, nil, 0
        local ids = {}
        for id, state in pairs(states) do
            if definitions[id] and definitions[id].concealment then
                owned = owned + state.magnitude
                if not state.stopping then ids[#ids + 1] = id end
            end
        end
        table.sort(ids)
        for _, id in ipairs(ids) do
            local state = states[id]
            if state.logicalMagnitude > logical then chosen, logical = state, state.logicalMagnitude end
        end
        local potionActive = potionConcealed()
        if potionActive then logical = math.max(logical, def.normalMagnitude) end
        local actual = cappedMagnitude(def, logical, owned)
        -- One rendering contribution serves the union of spell and potion.
        -- Transfer ownership without a native write when one source ends while
        -- the other survives. Foreign Chameleon/Invisibility is never removed.
        modify(def.effectId, actual - owned)
        for id, state in pairs(states) do
            if definitions[id] and definitions[id].concealment then state.magnitude = 0 end
        end
        potionMagnitude = chosen and 0 or actual
        if chosen then chosen.magnitude = actual end
        local changed = potionActive ~= potionWasConcealed
        potionWasConcealed = potionActive
        if actual ~= owned or changed then
            refreshConcealment()
            return true
        end
    end

    local function stopPotion()
        local hadPresentation = potionWasConcealed or potionMagnitude ~= 0 or potionConcealed()
        potionStopping = true
        local priority = I.RequiemPotionPriority
        local ok, removed = true, true
        if priority and type(priority.removeEffect) == 'function' then
            ok, removed = pcall(priority.removeEffect, 'invisibility')
        end
        local reconciled, refreshed = true, false
        if hadPresentation then
            reconciled, refreshed = pcall(reconcileConcealment)
            if not reconciled then
                debug.print('[Requiem:MaintainedBuff] POTION_CLEANUP_FAILED | ' .. tostring(refreshed))
            end
            if not reconciled or not refreshed then refreshConcealment() end
        end
        if ok and removed ~= false and reconciled then potionStopping = false end
        return not potionStopping
    end

    local function stopOne(id, reason)
        local state = states[id]
        if not state then
            local ok = pcall(removeSources, id)
            return ok
        end
        -- Keep failed cleanup ownership for the next update; no further charge
        -- or XP is allowed while this state is stopping.
        state.stopping = true
        local ok, err = pcall(function()
            if definitions[id] and definitions[id].concealment then reconcileConcealment()
            else
                modify(state.effectId, -state.magnitude)
                state.magnitude = 0
            end
            if state.speedMagnitude and state.speedMagnitude ~= 0 then
                modify(balance.pureBonuses.effects.movementSpeed.id, -state.speedMagnitude)
                state.speedMagnitude = 0
            end
            removeSources(id)
        end)
        if ok then states[id] = nil end
        -- Detach or mark stopping before notifying the input owner. Its cancel
        -- callback can re-enter setExternalActive(false) with this same token.
        if state.castSource and not state.stopNotified then
            state.stopNotified = true
            local api = I.RequiemStaffCasting
            if api and api.onChannelStopped then pcall(api.onChannelStopped, state.castSource, reason) end
        end
        if not ok then
            refreshConcealment(id)
            debug.print('[Requiem:MaintainedBuff] CLEANUP_FAILED | spell=' .. id .. ' | ' .. tostring(err))
            return false
        end
        refreshConcealment(id)
        debug.print('[Requiem:MaintainedBuff] STOP | spell=' .. id .. ' | reason=' .. tostring(reason))
        return true
    end

    local function stop(id, reason)
        if id then return stopOne(id, reason) end
        local ids = {}
        for spellId in pairs(states) do ids[#ids + 1] = spellId end
        local success = true
        for _, spellId in ipairs(ids) do
            if not stopOne(spellId, reason) then success = false end
        end
        if reason == 'death' or reason == 'inactive' or reason == 'disabled' then
            if not stopPotion() then success = false end
        end
        return success
    end

    local function interrupt(reason)
        local flag = reason == 'attack' and 'breakOnAttack'
            or reason == 'interaction' and 'breakOnInteraction'
        if not flag then return false end
        local ids = {}
        for id in pairs(states) do
            if definitions[id] and definitions[id][flag] == true then ids[#ids + 1] = id end
        end
        local success = true
        for _, id in ipairs(ids) do
            if not stopOne(id, reason) then success = false end
        end
        if not stopPotion() then success = false end
        return success
    end

    local function onCast(id)
        if type(id) ~= 'string' then return false end
        if definitions[id] and definitions[id].concealment then return false end
        for spellId,state in pairs(states) do
            if definitions[spellId].concealment and not state.stopping then return interrupt('attack') end
        end
        return potionConcealed() and stopPotion() or false
    end

    local function scanOrphans()
        -- activeSpells:add can enqueue a marker before reporting an error.
        -- One current native enumeration covers the whole configured namespace.
        -- Repeating it for every absent spell/weapon/scroll created native
        -- iterator userdata on every idle actor frame. No interval/cache: queued
        -- orphans are still reconciled on the first update that can see them.
        local active = types.Actor.activeSpells(actor)
        local removals = {}
        for _, entry in pairs(active) do
            if type(entry) == 'table' or type(entry) == 'userdata' then
                local id = entry.id
                local def = definitions[id]
                local orphan = def and not states[id]
                local scrollOwner = scrollLifetimeOwners[id]
                if scrollOwner and (not states[scrollOwner]
                    or states[scrollOwner].markerId ~= id) then
                    orphan, def = true, definitions[scrollOwner]
                end
                if orphan and (not (def and def.concealment == true)
                    or (entry.caster == (actor.object or actor) and entry.item == nil))
                    and entry.activeSpellId then
                    removals[#removals + 1] = entry.activeSpellId
                end
            end
        end
        -- Materialize IDs before removing: mutation must not invalidate the
        -- native iterator or prevent an independent orphan from being retried.
        for _, id in ipairs(removals) do
            local ok, err = pcall(active.remove, active, id)
            if not ok then debug.print('[Requiem:MaintainedBuff] ORPHAN_CLEANUP_FAILED | ' .. tostring(err)) end
        end
    end

    local function cleanupOrphans()
        local ok, err = pcall(scanOrphans)
        if not ok then debug.print('[Requiem:MaintainedBuff] ORPHAN_CLEANUP_FAILED | ' .. tostring(err)) end
    end

    local function scrollDefinition(id, castSource)
        local def = scrollRules.illusionDefinition(id, castSource, 'self')
        local api = I.RequiemChannelScrolls
        if not def or def.illusionKind ~= 'invisibility' or not api
            or type(api.isActiveSource) ~= 'function' or not api.isActiveSource(castSource) then return nil end
        return def
    end

    local function canRelease(id, castSource)
        local def = rules.definition(id)
        if not def then return false, 'IllusionMaintainedUnavailable' end
        local scroll = castSource and scrollDefinition(id, castSource)
        if castSource and not scroll then return false, 'IllusionMaintainedUnavailable' end
        if not scroll and states[id] and not states[id].stopping then return true end
        if (states[id] and states[id].stopping) or cfg.enabled == false or types.Actor.isDead(actor) then
            return false, 'IllusionMaintainedUnavailable'
        end
        local active = types.Actor.activeSpells(actor)
        local effects = types.Actor.activeEffects(actor)
        local record = core.magic.spells.records[scroll and scroll.lifetimeSpellId or id]
        if not active or type(active.add) ~= 'function' or type(active.remove) ~= 'function'
            or not effects or type(effects.modify) ~= 'function' or not record then
            return false, 'IllusionMaintainedUnavailable'
        end
        if scroll then
            local effects = record.effects
            local effect = effects and effects[1]
            local magnitude = integer(def.normalMagnitude)
            local threshold = (balance.stealthPrototype or {}).engineMagicalHiddenChameleonThreshold
            if not finite(scroll.durationSeconds) or scroll.durationSeconds <= 0
                or not magnitude or magnitude <= 0 or not finite(threshold) or magnitude >= threshold
                or record.type ~= core.magic.SPELL_TYPE.Spell or not effects or #effects ~= 1
                or not effect or effect.id ~= scroll.lifetimeEffectId
                or effect.range ~= core.magic.RANGE.Self or effect.area ~= 0
                or effect.duration ~= scroll.durationSeconds
                or effect.magnitudeMin ~= 1 or effect.magnitudeMax ~= 1 then
                return false, 'IllusionMaintainedUnavailable'
            end
            if not pcall(cappedMagnitude, def, magnitude, 0) then
                return false, 'IllusionMaintainedUnavailable'
            end
            return true
        end
        local stat = types.Actor.stats.dynamic.magicka(actor)
        if not stat or not finite(stat.current) or stat.current <= 0 then
            return false, 'IllusionMaintainedNoMagicka'
        end
        local preview = rules.preview(actor, id, false, hasPerk)
        if not preview or not finite(preview.upkeep) or preview.upkeep < 0
            or not integer(preview.magnitude) then return false, 'IllusionMaintainedUnavailable' end
        if def.capNativeMagnitude then
            local threshold = (balance.stealthPrototype or {}).engineMagicalHiddenChameleonThreshold
            if not finite(threshold) or preview.magnitude >= threshold then
                return false, 'IllusionMaintainedUnavailable'
            end
            if not pcall(cappedMagnitude, def, integer(preview.magnitude), 0) then
                return false, 'IllusionMaintainedUnavailable'
            end
        end
        return true
    end

    local function addMarker(id)
        local markerId = states[id] and states[id].markerId or id
        types.Actor.activeSpells(actor):add({id=markerId, effects={0}, caster=actor,
            stackable=false, ignoreResistances=true, ignoreReflect=true,
            ignoreSpellAbsorption=true})
    end

    local function sameWeaponSource(a, b)
        return type(a)=='table' and type(b)=='table' and a.kind=='staff' and b.kind=='staff'
            and a.token==b.token and a.recordId==b.recordId
    end

    local function validWeaponSource(id, source)
        local profile, api = weaponProfiles[id], I.RequiemStaffCasting
        if not profile or balance.staffTest.enabled==false or type(source)~='table'
            or source.kind~='staff' or source.recordId~=profile.recordId or not api
            or type(api.isActiveSource)~='function' or type(api.consumePaidTime)~='function'
            or type(api.onChannelStopped)~='function' then return false end
        local ok, active = pcall(api.isActiveSource, source, id)
        return ok and active==true
    end

    local function consumeWeaponTime(source)
        local ok, paid = pcall(I.RequiemStaffCasting.consumePaidTime, source)
        return ok and finite(paid) and paid>=0 and paid or nil
    end

    local function advanceWeaponChannel(id, state, dt)
        if not validWeaponSource(id,state.castSource) then return false end
        if state.paidSeconds<=weaponProfiles[id].tickSeconds then
            local paid = consumeWeaponTime(state.castSource)
            if not paid then return false end
            state.paidSeconds=state.paidSeconds+paid
        end
        if state.paidSeconds+0.000001<dt then return false end
        state.paidSeconds=math.max(0,state.paidSeconds-dt)
        return true
    end

    local function setExternalActive(value, reason, id, options)
        local profile, source = weaponProfiles[id], options and options.castSource
        if not profile then return false end
        local state = states[id]
        if value~=true then
            if not state or not sameWeaponSource(source, state.castSource) then return false end
            return state.stopping or stopOne(id, reason or 'weapon-release')
        end
        if cfg.enabled==false or types.Actor.isDead(actor) or not types.Actor.canMove(actor)
            or not validWeaponSource(id,source) then return false end
        if state then return not state.stopping and sameWeaponSource(source,state.castSource) end
        local def, active = definitions[id], types.Actor.activeSpells(actor)
        local magnitude = integer(def.normalMagnitude)
        local speed = integer(profile.maintainedBuff.movementSpeedPercent)
        if not core.magic.spells.records[id] or not active or type(active.add)~='function'
            or not magnitude or not speed or not pcall(cappedMagnitude,def,magnitude,0) then return false end
        state = {effectId=def.effectId,magnitude=0,logicalMagnitude=magnitude,
            sourceGrace=cfg.sourceGraceSeconds,sourceConfirmed=false,markerElapsed=0,
            stopping=false,empowered=false,speedMagnitude=0,staffRecordId=profile.recordId,
            castSource={kind='staff',recordId=source.recordId,token=source.token},paidSeconds=0}
        states[id] = state
        local ok = pcall(function()
            removeSources(id)
            addMarker(id)
            reconcileConcealment()
            modify(balance.pureBonuses.effects.movementSpeed.id,speed)
            state.speedMagnitude = speed
        end)
        if not ok then stopOne(id,'weapon-application-failed');return false end
        local paid = consumeWeaponTime(state.castSource)
        if not paid or paid<=0 then stopOne(id,'weapon-unpaid');return false end
        state.paidSeconds = paid
        if I.RequiemSpellNoise then I.RequiemSpellNoise.emitCast(id,false) end
        if core.sound then core.sound.playSound3d(profile.releaseSound,actor) end
        return true
    end

    local function applied(id, empowered, castSource)
        local scroll = castSource and scrollDefinition(id, castSource)
        if castSource and (not scroll or empowered == true) then return false, 'IllusionMaintainedUnavailable' end
        local allowed, reason = canRelease(id, castSource)
        if not allowed then return false, reason end
        local def = rules.definition(id)
        if empowered == true and def.canEmpower == false then
            return false, 'IllusionEmpoweredUnavailable'
        end
        if states[id] then
            if scroll and states[id].scrollToken == castSource.token then return false, 'IllusionMaintainedUnavailable' end
            if not stopOne(id, scroll and 'scroll-refresh' or 'toggle') then return false, 'IllusionMaintainedUnavailable' end
            if not scroll then return true, 'disabled' end
        end
        local preview = scroll and {magnitude=def.normalMagnitude, upkeep=0}
            or rules.preview(actor, id, empowered == true, hasPerk)
        if not preview or (empowered == true and preview.empoweredAvailable ~= true) then
            return false, 'IllusionEmpoweredUnavailable'
        end
        local magnitude = integer(preview.magnitude)
        if not magnitude or magnitude <= 0 or not finite(preview.upkeep) or preview.upkeep < 0 then
            return false, 'IllusionMaintainedUnavailable'
        end
        local state = {effectId=def.effectId, magnitude=0, empowered=empowered == true,
            sourceGrace=cfg.sourceGraceSeconds, sourceConfirmed=false,
            markerElapsed=0, stopping=false}
        if scroll then
            state.markerId, state.scrollRecordId = scroll.lifetimeSpellId, scroll.recordId
            state.scrollToken, state.remaining = castSource.token, scroll.durationSeconds
        end
        if def.capNativeMagnitude then state.logicalMagnitude = magnitude end
        states[id] = state
        local ok, err = pcall(function()
            removeSources(id)
            if def.concealment then reconcileConcealment()
            else
                local actual = cappedMagnitude(def, magnitude, 0)
                modify(state.effectId, actual)
                state.magnitude = actual
            end
            addMarker(id)
        end)
        if not ok then
            stopOne(id, 'application-failed')
            debug.print('[Requiem:MaintainedBuff] APPLY_FAILED | spell=' .. id .. ' | ' .. tostring(err))
            return false, 'IllusionMaintainedUnavailable'
        end
        debug.print(string.format('[Requiem:MaintainedBuff] START | spell=%s | magnitude=%d | empowered=%s',
            id, magnitude, tostring(state.empowered)))
        return true, 'enabled'
    end

    local function awardXp(def, paidTime)
        local leveling = I.RequiemLeveling
        if paidTime > 0 and def.xpPerSecond > 0 and leveling
            and type(leveling.addSkillUseXp) == 'function' then
            -- Fractional effect-time XP passes through the existing leveling
            -- authority. Missing API/errors create no deferred or replay XP.
            local ok, err = pcall(leveling.addSkillUseXp, 'illusion',
                paidTime * def.xpPerSecond, 'maintained-illusion')
            if not ok then debug.print('[Requiem:MaintainedBuff] XP_UNAVAILABLE | ' .. tostring(err)) end
        end
    end

    local function renew(id, state)
        local ok, err = pcall(function()
            removeSources(id)
            addMarker(id)
            -- A concealment source already proved ownership. The live exact
            -- marker check still gates concealment if replacement is queued.
            state.sourceConfirmed = definitions[id].concealment == true and #sources(id) > 0
        end)
        if not ok then
            stopOne(id, 'marker-renewal-failed')
            debug.print('[Requiem:MaintainedBuff] RENEW_FAILED | spell=' .. id .. ' | ' .. tostring(err))
            return false
        end
        state.markerElapsed = 0
        state.sourceGrace = cfg.sourceGraceSeconds
        return true
    end

    local function update(dt)
        if core.isWorldPaused() then return end
        dt = finite(dt) and math.max(0, dt) or 0
        if potionStopping then stopPotion() end
        if not next(states) and not I.RequiemPotionPriority and potionMagnitude == 0
            and not potionWasConcealed and not potionStopping then
            -- NPCs have no potion provider. A queued native marker may still
            -- arrive after its owner ended, including while dead or disabled.
            cleanupOrphans()
            return
        end
        if cfg.enabled == false or types.Actor.isDead(actor) then
            stop(nil, cfg.enabled == false and 'disabled' or 'death')
            cleanupOrphans()
            return
        end
        local ids = {}
        for id in pairs(states) do ids[#ids + 1] = id end
        -- Stable order makes simultaneous future buffs share a final Magicka
        -- frame deterministically instead of relying on table iteration order.
        table.sort(ids)
        for _, id in ipairs(ids) do
            local state = states[id]
            local sourceOk, currentSources = pcall(sources, id)
            if state.stopping then
                stopOne(id, 'cleanup-retry')
            elseif state.staffRecordId and not advanceWeaponChannel(id,state,dt) then
                stopOne(id, 'weapon-source-or-payment-ended')
            elseif state.scrollRecordId and not scrollRules.byRecord(state.scrollRecordId) then
                stopOne(id, 'scroll-disabled')
            elseif not sourceOk then
                stopOne(id, 'source-unavailable')
            elseif #currentSources == 0 then
                if state.sourceConfirmed then stopOne(id, 'dispel-or-expiry')
                else
                    state.sourceGrace = math.max(0, state.sourceGrace - dt)
                    if state.sourceGrace <= 0 then stopOne(id, 'marker-unavailable') end
                end
            else
                local newlyConfirmed = not state.sourceConfirmed
                state.sourceConfirmed = true
                state.sourceGrace = 0
                local def = definitions[id]
                local magnitudeChanged = false
                local recapped, capError = pcall(function()
                    if def and def.capNativeMagnitude then
                        local before = state.magnitude
                        if def.concealment then reconcileConcealment()
                        else
                            local actual = cappedMagnitude(def, state.logicalMagnitude, state.magnitude)
                            modify(state.effectId, actual - state.magnitude)
                            state.magnitude = actual
                        end
                        magnitudeChanged = before ~= state.magnitude
                    end
                end)
                if not recapped then
                    stopOne(id, 'effect-reconcile-failed')
                    debug.print('[Requiem:MaintainedBuff] RECONCILE_FAILED | ' .. tostring(capError))
                elseif newlyConfirmed or magnitudeChanged then refreshConcealment(id) end
                if not state.stopping then
                    if state.staffRecordId then
                        state.markerElapsed=state.markerElapsed+dt
                        if state.markerElapsed>=cfg.markerRenewalSeconds then renew(id,state) end
                    elseif state.scrollRecordId then
                        state.remaining = math.max(0, state.remaining - dt)
                        if state.remaining <= 0 then stopOne(id, 'scroll-expiry') end
                    else
                        local preview = rules.preview(actor, id, state.empowered, hasPerk)
                        local stat = types.Actor.stats.dynamic.magicka(actor)
                        local rate = preview and preview.upkeep
                        if not stat or not finite(stat.current) or not finite(rate) or rate < 0 then
                            stopOne(id, 'upkeep-unavailable')
                        else
                            local current = math.max(0, stat.current)
                            local paidTime = rate > 0 and math.min(dt, current / rate) or dt
                            if current <= 0 then paidTime = 0 end
                            local cost = math.min(current, rate * paidTime)
                            stat.current = math.max(0, current - cost)
                            awardXp(def, paidTime)
                            state.markerElapsed = state.markerElapsed + paidTime
                            if stat.current <= 0 then stopOne(id, 'magicka')
                            elseif state.markerElapsed >= cfg.markerRenewalSeconds then renew(id, state) end
                        end
                    end
                end
            end
        end
        -- A later maintained buff may spend the shared last Magicka after
        -- an earlier one was paid. Clear all remaining ownership this frame.
        local ordinaryActive = false
        for _, state in pairs(states) do
            if not state.scrollRecordId and not state.staffRecordId then ordinaryActive = true; break end
        end
        if ordinaryActive then
            local stat=types.Actor.stats.dynamic.magicka(actor)
            if stat and finite(stat.current) and stat.current<=0 then
                local unpaid = {}
                for id, state in pairs(states) do
                    if not state.scrollRecordId and not state.staffRecordId then unpaid[#unpaid + 1] = id end
                end
                for _, id in ipairs(unpaid) do stopOne(id, 'magicka') end
            end
        end
        cleanupOrphans()
        local ok, err = pcall(reconcileConcealment)
        if not ok then
            stopPotion()
            debug.print('[Requiem:MaintainedBuff] POTION_RECONCILE_FAILED | ' .. tostring(err))
        end
    end

    local function save()
        local saved = {}
        for id, state in pairs(states) do
            saved[id] = {effectId=state.effectId, magnitude=state.magnitude,
                empowered=state.empowered, sourceGrace=state.sourceGrace,
                sourceConfirmed=state.sourceConfirmed,
                markerElapsed=state.markerElapsed, stopping=state.stopping}
            if state.logicalMagnitude then saved[id].logicalMagnitude = state.logicalMagnitude end
            if state.scrollRecordId then
                saved[id].scrollRecordId, saved[id].markerId = state.scrollRecordId, state.markerId
                saved[id].scrollToken, saved[id].remaining = state.scrollToken, state.remaining
            end
            if state.staffRecordId then
                saved[id].staffRecordId, saved[id].speedMagnitude = state.staffRecordId, state.speedMagnitude
            end
        end
        return {states=saved, potionMagnitude=potionMagnitude, potionStopping=potionStopping}
    end

    local function load(data)
        -- The engine replaces/restores its native active-effects base itself.
        -- Reset only Lua ownership here; adding a second delta doubles vision.
        states = {}
        potionWasConcealed = false
        potionStopping = type(data) == 'table' and data.potionStopping == true
        local potionSaved = type(data) == 'table' and integer(data.potionMagnitude)
        local concealmentDef = definitions[invisibilityId]
        potionMagnitude = potionSaved and concealmentDef
            and potionSaved <= concealmentDef.normalMagnitude and potionSaved or 0
        local savedStates = type(data) == 'table' and type(data.states) == 'table' and data.states or {}
        for id, saved in pairs(savedStates) do
            -- Disabled gameplay still needs its saved ownership restored so
            -- the next update removes our engine-persisted delta safely.
            local def = definitions[id]
            local magnitude = type(saved) == 'table' and integer(saved.magnitude)
            local logical = type(saved) == 'table' and integer(saved.logicalMagnitude)
            local threshold = (balance.stealthPrototype or {}).engineMagicalHiddenChameleonThreshold
            local scroll = type(saved) == 'table' and saved.scrollRecordId
                and scrollRules.illusionDefinition(id, {kind='scroll', recordId=saved.scrollRecordId}, 'self', true)
            local scrollValid = not (type(saved) == 'table' and saved.scrollRecordId)
                or (scroll and saved.markerId == scroll.lifetimeSpellId
                    and type(saved.scrollToken) == 'string' and finite(saved.remaining)
                    and saved.remaining >= 0 and saved.remaining <= scroll.durationSeconds)
            if def and type(saved) == 'table' and saved.effectId == def.effectId and magnitude
                and scrollValid
                and finite(saved.markerElapsed) and saved.markerElapsed >= 0
                and (not def.capNativeMagnitude or (logical and logical > 0 and magnitude <= logical
                    and finite(threshold) and logical < threshold and logical <= def.normalMagnitude)) then
                states[id] = {effectId=def.effectId, magnitude=magnitude,
                    empowered=saved.empowered == true,
                    sourceGrace=cfg.sourceGraceSeconds,
                    sourceConfirmed=saved.sourceConfirmed == true,
                    markerElapsed=math.min(cfg.markerRenewalSeconds, saved.markerElapsed),
                    stopping=saved.stopping == true}
                if def.capNativeMagnitude then states[id].logicalMagnitude = logical end
                if scroll then
                    states[id].scrollRecordId, states[id].markerId = scroll.recordId, scroll.lifetimeSpellId
                    states[id].scrollToken, states[id].remaining = saved.scrollToken, saved.remaining
                    if cfg.enabled == false or not scrollRules.byRecord(scroll.recordId) then
                        states[id].stopping = true
                    end
                end
                if weaponProfiles[id] then
                    -- Channel input and credit are transient across load. Restore
                    -- only ownership, then remove the engine-persisted deltas.
                    states[id].staffRecordId = weaponProfiles[id].recordId
                    states[id].speedMagnitude = integer(saved.speedMagnitude) or 0
                    states[id].stopping = true
                end
            end
        end
    end

    return {canRelease=canRelease, applied=applied, setExternalActive=setExternalActive,
        update=update, save=save,
        load=load, stop=stop, interrupt=interrupt, onCast=onCast, isConcealed=function()
            if cfg.enabled == false or types.Actor.isDead(actor) then return false end
            if potionConcealed() then return true end
            for id, state in pairs(states) do
                if definitions[id] and definitions[id].concealment == true
                    and not state.stopping and state.sourceConfirmed then
                    local ok, current = pcall(sources, id)
                    if ok and #current > 0 then return true end
                end
            end
            return false
        end, isActive=function(id)
            return states[id] ~= nil and not states[id].stopping
        end}
end

return M
