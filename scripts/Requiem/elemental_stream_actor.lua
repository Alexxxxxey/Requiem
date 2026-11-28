---@omw-context local
-- Victim-local owner for Requiem-owned target hits. One defense outcome governs
-- elemental or non-elemental Sun Health damage and any secondary resource.
local self = require('openmw.self')
local types = require('openmw.types')
local core = require('openmw.core')
local animation = require('openmw.animation')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local wardActors = require('scripts.Requiem.ward_actor_rules')
local cfg = balance.destructionStreams
local boltCfg = balance.destructionProjectiles
local adeptCfg = balance.destructionAdept
local expertCfg = balance.destructionExpert
local cloakCfg = balance.destructionCloaks
local auraCfg = balance.equipmentAuras or {}
local blockingCfg = balance.blockingItems or {}
local sunCfg = balance.restorationSun
local classification = require('scripts.Requiem.detection_actor')
local absorbVfxCfg = balance.ownedSpellAbsorptionVfx or {}
if not cfg.ownedDelivery.enabled then return {} end
local resolver = require('scripts.Requiem.elemental_hit_resolver')
local delivery = require('scripts.Requiem.elemental_hit_delivery')
local catalog = require('scripts.Requiem.spell_catalog')
local perkRules = require('scripts.Requiem.destruction_perk_rules')
local seen = {}
local seenOrder = {}
local transferSeen,transferOrder={},{}
local diagnosticCount = 0
local diagnosticMismatches = 0
local defenseLogCount = 0
local boltLogCount = 0
local pendingDiagnostic = nil
local impactVfxCooldown = 0
local absorbVfxCooldown = 0
local absorbVfxModel
local absorbVfxLogged = false
local healthLedgerBase
local healthLedgerDamage = 0
local healthLedgerFrames = 0
local burning
local jolts = {}
local burningVfx = false
local BURNING_VFX_ID = 'requiem_owned_fire_burning'
local FREEZE_VFX_ID = 'requiem_owned_frost_freeze'
local freezeRemaining,freezeCooldown,shockRemaining,shockCooldown=0,0,0,0
local controlGroup,controlKind,priorPlayerSwitches=nil,nil,nil
local controlSpell

local function stopBurningVfx()
    if burningVfx then pcall(animation.removeVfx,self,BURNING_VFX_ID) end
    burningVfx = false
end

local function startBurningVfx()
    if burningVfx then return end
    local magic = core.magic and core.magic.effects
    local effect = magic and magic.records and magic.records['firedamage']
    if not effect or not effect.continuousVfx or not effect.hitStatic then return end
    local ok, record = pcall(types.Static.record,effect.hitStatic)
    if not ok or not record or not record.model then return end
    burningVfx = pcall(animation.addVfx,self,record.model,{
        loop=true,vfxId=BURNING_VFX_ID,
        particleTextureOverride=tostring(effect.particle or ''),
    })
end

local function spellDefinition(spellId)
    -- Private weapon contacts share this victim owner, without enrolling an
    -- ordinary spell or inheriting the wielder's Destruction casting profile.
    local weapon=require('scripts.Requiem.bow_enchantments').weaponDefinition(spellId)
    if weapon then return weapon,true,false,false,weapon.hitSpellId end
    for publicId, def in pairs(cfg.spells) do
        if spellId == publicId..'_segment' or spellId == publicId..'_empowered_segment' then
            return def,false,false,false,publicId
        end
    end
    for publicId,def in pairs(boltCfg.spells) do
        if spellId==publicId..'_bolt' or spellId==publicId..'_empowered_bolt' then
            return def,true,spellId==publicId..'_empowered_bolt',false,publicId
        end
    end
    for publicId,def in pairs(adeptCfg.spells) do
        if spellId==publicId..'_bolt' or spellId==publicId..'_empowered_bolt' then
            return def,true,spellId==publicId..'_empowered_bolt',false,publicId
        end
    end
    for publicId,def in pairs(sunCfg.spells) do
        if spellId==publicId..'_bolt' or spellId==publicId..'_empowered_bolt' then
            return def,true,spellId==publicId..'_empowered_bolt',false,publicId
        end
    end
    if spellId=='requiem_firenova_nova' or spellId=='requiem_firenova_empowered_nova' then
        return expertCfg.firenova,true,spellId=='requiem_firenova_empowered_nova',false,'requiem_firenova'
    end
    if spellId=='requiem_fire_storm_nova' then
        return require('scripts.Requiem.balance_config').masterDestruction.fireStorm,true,false,false,'requiem_fire_storm'
    end
    for publicId,def in pairs(cloakCfg.spells) do
        if spellId==publicId..'_cloak' or spellId==publicId..'_empowered_cloak' then
            return def,false,spellId==publicId..'_empowered_cloak',true,publicId
        end
    end
    for _,def in pairs(auraCfg.enabled~=false and auraCfg.profiles or {}) do
        if spellId==def.hitSpellId then
            return def,false,false,true,def.hitSpellId,'RequiemElementalCloak'
        end
    end
    -- A successfully blocked melee contact is already spatially resolved by
    -- Guard. Reuse the aura-like presentation/defense path, with its own exact
    -- receipt owner rather than a projectile or a second native Absorb hit.
    for _,def in pairs(blockingCfg.enabled~=false and blockingCfg.profiles or {}) do
        if def.hitSpellId and spellId==def.hitSpellId then
            return def,false,false,true,def.hitSpellId,'RequiemGuard'
        end
    end
end

-- Current-save receipts make a repeated delivery/credit harmless. Both debit
-- and credit execute only on openmw.self: no writes to another local actor.
local function rememberTransfer(key)
    if transferSeen[key] then return false end
    transferSeen[key]=true
    transferOrder[#transferOrder+1]=key
    if #transferOrder>cfg.ownedDelivery.recentHitLimit then
        transferSeen[table.remove(transferOrder,1)]=nil
    end
    return true
end

local function receiveMagicka(data)
    if type(data)~='table' or type(data.hitId)~='string' or not data.victim
        or not data.victim:isValid() or not types.Actor.objectIsInstance(data.victim)
        or types.Actor.isDead(self) then return end
    local def,_,_,_,publicId=spellDefinition(data.spellId)
    local amount=tonumber(data.amount)
    if not def or def.transferResource~='magicka' or not amount
        or amount~=amount or amount<=0 or amount==math.huge then return end
    if not rememberTransfer('credit:'..tostring(data.victim.id)..':'..data.hitId) then return end
    local stat=types.Actor.stats.dynamic.magicka(self)
    local current=tonumber(stat.current) or 0
    local maximum=math.max(0,(tonumber(stat.base) or 0)+(tonumber(stat.modifier) or 0))
    -- Never reduce an already overfilled resource, or refill beyond its cap.
    local gained=math.min(amount,math.max(0,maximum-current))
    if gained>0 then stat.current=current+gained end
    if not data.reflected then
        self.object:sendEvent('RequiemStreamHit',{
            token=data.streamToken,spellId=publicId,transferred=true})
    end
end

local function sameSpace(actor)
    if not self.cell or not actor then return false end
    local ok,same=pcall(self.cell.isInSameSpace,self.cell,actor)
    return ok and same==true
end

local function validTransferActor(actor)
    local ok,valid=pcall(function()
        return actor~=nil and actor:isValid() and types.Actor.objectIsInstance(actor)
    end)
    return ok and valid==true
end

local function receiveHealth(data)
    if type(data)~='table' or type(data.hitId)~='string' or data.reflected==true
        or not validTransferActor(data.victim) or not sameSpace(data.victim)
        or types.Actor.isDead(self) then return end
    local def,_,_,_,_,transferOwner=spellDefinition(data.spellId)
    local amount=tonumber(data.amount)
    if not def or def.transferResource~='health' or not amount or amount~=amount
        or amount<=0 or amount==math.huge then return end
    local key='health-credit:'..tostring(data.victim.id)..':'..data.hitId
    if transferSeen[key] then return end
    local owner=transferOwner and I[transferOwner]
    if not owner or type(owner.acceptHealthTransfer)~='function' then return end
    local stat=types.Actor.stats.dynamic.health(self)
    local current=tonumber(stat.current) or 0
    if current<=0 then return end
    -- Only the current source owner can consume a pending exact victim/epoch.
    -- A legitimate victim may already be dead after its lethal damage packet.
    local ok,accepted=pcall(owner.acceptHealthTransfer,data)
    if not ok or accepted~=true or not rememberTransfer(key) then return end
    local maximum=math.max(0,(tonumber(stat.base) or 0)+(tonumber(stat.modifier) or 0))
    local gained=math.min(amount,math.max(0,maximum-current))
    if gained>0 then stat.current=current+gained end
end

local function healthTransferImmune()
    if not types.Player.objectIsInstance(self) then return false end
    -- Player debug is a public PLAYER-only API. Unknown status gives no credit;
    -- the ordinary Combat path still decides whether the damage itself applies.
    local ok,immune=pcall(function()return require('openmw.debug').isGodMode()end)
    return not ok or immune~=false
end

local function stopControl()
    if controlGroup then
        pcall(animation.cancel,self,controlGroup)
        -- The queued scripted lane must be released or the target can remain
        -- immobile after the timer/load/death cleanup (same policy as AlcoholFall).
        pcall(animation.clearAnimationQueue,self,true)
    end
    if controlKind=='freeze' then pcall(animation.removeVfx,self,FREEZE_VFX_ID) end
    if priorPlayerSwitches then
        for switch,enabled in pairs(priorPlayerSwitches) do
            pcall(types.Player.setControlSwitch,self,switch,enabled)
        end
    end
    controlGroup,controlKind,priorPlayerSwitches=nil,nil,nil
end

local function startControl(kind,duration)
    stopControl()
    local playerCaster=I.RequiemCastingController
    if playerCaster and playerCaster.interrupt then
        playerCaster.interrupt('elemental-'..kind)
    end
    local npcCaster=I.RequiemNpcCasting
    if npcCaster and npcCaster.cancelCast then
        npcCaster.cancelCast('elemental-'..kind)
    end
    local movement=I.RequiemMovement
    if movement and movement.interruptDodge then
        movement.interruptDodge('elemental-'..kind)
    end
    local group=kind=='freeze' and 'idle' or 'hit1'
    local hasGroupOk,hasGroup=pcall(animation.hasGroup,self,group)
    local animationStarted=false
    if hasGroupOk and hasGroup then
        -- Queued animations are exclusive in OpenMW 0.51. The Frost idle is
        -- held at its first pose; Shock uses a short hit response. Clearing
        -- only the ordinary lane leaves third-party scripted queues alone.
        pcall(animation.clearAnimationQueue,self,false)
        local speed=kind=='freeze' and 0 or 1
        local loops=kind=='freeze' and 0 or 1
        if kind=='shock' then
            for _,keys in ipairs({{'Hit1: Start','Hit1: Stop'},
                {'hit1: start','hit1: stop'}}) do
                local okStart,startAt=pcall(animation.getTextKeyTime,self,keys[1])
                local okStop,stopAt=pcall(animation.getTextKeyTime,self,keys[2])
                if okStart and okStop and type(startAt)=='number'
                    and type(stopAt)=='number' and stopAt>startAt then
                    speed=(stopAt-startAt)/duration
                    loops=0
                    break
                end
            end
        end
        animationStarted=pcall(animation.playQueued,self,group,
            {loops=loops,speed=speed})
    end
    if types.Player.objectIsInstance(self) then
        priorPlayerSwitches={}
        for _,switch in ipairs({types.Player.CONTROL_SWITCH.Controls,
            types.Player.CONTROL_SWITCH.Jumping,types.Player.CONTROL_SWITCH.Fighting,
            types.Player.CONTROL_SWITCH.Magic}) do
            local ok,enabled=pcall(types.Player.getControlSwitch,self,switch)
            if ok then
                priorPlayerSwitches[switch]=enabled
                pcall(types.Player.setControlSwitch,self,switch,false)
            end
        end
    end
    if not animationStarted and not priorPlayerSwitches then
        print(string.format('[Requiem:ElementalControl] UNAVAILABLE | kind=%s | target=%s | group=%s',
            kind,tostring(self.object.recordId),group))
        return false
    end
    controlGroup=animationStarted and group or nil
    controlKind=kind
    if kind=='freeze' then
        local magic=core.magic and core.magic.effects
        local effect=magic and magic.records and magic.records['frostdamage']
        local ok,record=pcall(types.Static.record,effect and effect.hitStatic)
        if ok and record and record.model then
            pcall(animation.addVfx,self,record.model,{loop=true,vfxId=FREEZE_VFX_ID,
                particleTextureOverride=tostring(effect.particle or '')})
        end
    end
    print(string.format('[Requiem:ElementalControl] %s | target=%s | duration=%.2f | animation=%s',
        string.upper(kind),tostring(self.object.recordId),duration,tostring(animationStarted)))
    return true
end

local function updateControl(dt)
    if types.Actor.isDead(self) then
        stopControl()
        freezeRemaining,freezeCooldown,shockRemaining,shockCooldown=0,0,0,0
        return
    end
    local elapsed=math.max(0,tonumber(dt) or 0)
    freezeRemaining=math.max(0,freezeRemaining-elapsed)
    freezeCooldown=math.max(0,freezeCooldown-elapsed)
    shockRemaining=math.max(0,shockRemaining-elapsed)
    shockCooldown=math.max(0,shockCooldown-elapsed)
    if (controlKind=='freeze' and freezeRemaining<=0)
        or (controlKind=='shock' and shockRemaining<=0) then stopControl() end
end

local function resetDiagnostics()
    diagnosticCount = 0
    diagnosticMismatches = 0
    defenseLogCount = 0
    boltLogCount = 0
    pendingDiagnostic = nil
    healthLedgerBase = nil
    healthLedgerDamage = 0
    healthLedgerFrames = 0
end

local function impactPresentation(hitPos, spellId)
    if not hitPos or impactVfxCooldown > 0 then return end
    impactVfxCooldown = cfg.ownedDelivery.impactVfxInterval
    local def=spellDefinition(spellId)
    core.sendGlobalEvent('RequiemElementalStreamVisualImpact',
        {position=hitPos,spellId=spellId,scale=def and def.impactScale})
end

local function showAbsorption()
    if absorbVfxCfg.enabled == false or absorbVfxCooldown > 0 then return end
    if absorbVfxModel == nil then
        local ok, record = pcall(types.Static.record, absorbVfxCfg.staticId or 'VFX_Absorb')
        absorbVfxModel = ok and record and record.model or false
    end
    if not absorbVfxModel then
        if not absorbVfxLogged then
            absorbVfxLogged = true
            print('[Requiem:SpellAbsorptionVfx] UNAVAILABLE | static=' .. tostring(absorbVfxCfg.staticId))
        end
        return
    end
    local ok, err = pcall(animation.addVfx, self, absorbVfxModel,
        {loop=false, vfxId='requiem_owned_spell_absorption_pulse'})
    if not ok then
        if not absorbVfxLogged then
            absorbVfxLogged = true
            print('[Requiem:SpellAbsorptionVfx] FAILED | target=' .. tostring(self.object.recordId)
                .. ' | ' .. tostring(err))
        end
        return
    end
    absorbVfxCooldown = math.max(0, tonumber(absorbVfxCfg.minIntervalSeconds) or 0.30)
    if not absorbVfxLogged then
        absorbVfxLogged = true
        print('[Requiem:SpellAbsorptionVfx] PLAY | target=' .. tostring(self.object.recordId)
            .. ' | model=' .. tostring(absorbVfxModel))
    end
end

local function sampleAppliedDamage(dt)
    local elapsed = math.max(0, tonumber(dt) or 0)
    impactVfxCooldown = math.max(0, impactVfxCooldown - elapsed)
    absorbVfxCooldown = math.max(0, absorbVfxCooldown - elapsed)
    if healthLedgerFrames > 0 then
        healthLedgerFrames = healthLedgerFrames - 1
        if healthLedgerFrames == 0 then
            -- OpenMW normally flushes HitAction before this point. If another
            -- system vetoed the hit, never leave projected Health at zero.
            healthLedgerBase = nil
            healthLedgerDamage = 0
        end
    end
    local sample = pendingDiagnostic
    if not sample then return end
    -- Actor._onHit queues a native HitAction. Reading dynamic stats in the hit
    -- event itself reports the pre-hit values, even when the hit succeeds.
    sample.frames = sample.frames - 1
    if sample.frames > 0 then return end
    pendingDiagnostic = nil
    local health = types.Actor.stats.dynamic.health(self)
    local resourceStat = sample.resourceKind and types.Actor.stats.dynamic[sample.resourceKind](self)
    local afterHealth = health and tonumber(health.current)
    local afterResource = resourceStat and tonumber(resourceStat.current)
    local healthDelta = sample.beforeHealth and afterHealth and sample.beforeHealth - afterHealth
    local resourceDelta = sample.beforeResource and afterResource and sample.beforeResource - afterResource
    local expectedHealth = sample.beforeHealth and math.min(sample.beforeHealth, sample.health) or sample.health
    local tolerance = math.max(0, tonumber(cfg.ownedDelivery.diagnosticTolerance) or 0)
    -- An exhausted secondary resource cannot lose the full requested amount.
    local resourceLimited = sample.beforeResource and sample.beforeResource <= sample.resource + tolerance
    local mismatch = healthDelta and
        (math.abs(healthDelta - expectedHealth) > tolerance
            or (sample.resourceKind and resourceDelta and not resourceLimited
                and math.abs(resourceDelta - sample.resource) > tolerance))
    local sampleLimit = math.max(0, tonumber(cfg.ownedDelivery.diagnosticSamplesPerTarget) or 0)
    if diagnosticCount < sampleLimit or (mismatch and diagnosticMismatches < sampleLimit) then
        diagnosticCount = diagnosticCount + 1
        if mismatch then diagnosticMismatches = diagnosticMismatches + 1 end
        local resourceName = sample.resourceKind or 'resource'
        local tag = sample.spellId and sample.spellId:find('_bolt$')
            and '[Requiem:ElementalBolt]'
            or sample.element == 'frost' and '[Requiem:IcewindPrototype]'
            or '[Requiem:ElementalStream]'
        print(string.format('%s APPLIED | hits=%d | target=%s | base=%.2f | resist=%.1f | weakness=%.1f | multiplier=%.3f | health=%.2f/%.2f | %s=%.2f/%.2f | %sLimited=%s | mismatch=%s | dead=%s',
            tag, sample.hits, tostring(self.object.recordId), sample.base, sample.resistance,
            sample.weakness, sample.multiplier, sample.health, healthDelta or -1,
            resourceName, sample.resource, resourceDelta or 0, resourceName,
            tostring(resourceLimited == true), tostring(mismatch == true), tostring(types.Actor.isDead(self))))
    end
end

local function magnitude(effects, id)
    local ok, effect = pcall(effects.getEffect, effects, id)
    return ok and effect and (tonumber(effect.magnitude) or 0) or 0
end

local function applyDamage(attacker, health, resource, resourceKind, contact, damageType)
    local currentHealth = tonumber(types.Actor.stats.dynamic.health(self).current) or 0
    if healthLedgerBase ~= currentHealth then
        healthLedgerBase = currentHealth
        healthLedgerDamage = 0
    end
    local remaining = currentHealth - healthLedgerDamage
    if remaining <= 0 then return nil end
    local lethal = health > 0 and health >= remaining
    local fatigue = resourceKind == 'fatigue' and resource or 0
    local magicka = resourceKind == 'magicka' and resource or 0
    -- Burning follows a successful direct hit: only a lethal tick needs the
    -- caster again for kill credit, rather than repeating aggression contact.
    local owner = contact == false and not lethal and nil or attacker
    local attack = delivery.apply(I.Combat, owner, health, fatigue, magicka, self, lethal, damageType)
    -- Share projected living Health with every owned hit, Burning and aura.
    -- A veto/zeroed final handler result must not reserve damage or fund a heal.
    local admitted=delivery.committedHealth(attack)
    healthLedgerDamage = healthLedgerDamage + admitted
    healthLedgerFrames = 2
    return attack,delivery.resolvedHealthTransfer(attack,health,remaining)
end

local function updateBurning(dt)
    if not burning then return end
    if types.Actor.isDead(self) then
        burning = nil
        stopBurningVfx()
        return
    end
    startBurningVfx()
    if burning.attacker and not burning.attacker:isValid() then burning.attacker=nil end
    local elapsed = math.min(math.max(0, tonumber(dt) or 0), burning.remaining)
    burning.remaining = burning.remaining - elapsed
    burning.accumulator = (burning.accumulator or 0) + elapsed
    local interval = math.max(0.01, tonumber(cfg.burnTickInterval) or 0.25)
    while burning.accumulator + 1e-9 >= interval do
        burning.accumulator = math.max(0,burning.accumulator-interval)
        if burning.dps > 0 then
            local attack=applyDamage(burning.attacker, burning.dps * interval, 0, nil, false)
            if attack and pendingDiagnostic then
                pendingDiagnostic.health=pendingDiagnostic.health+attack.damage.health
            end
        end
    end
    if burning.remaining <= 0 then
        if burning.accumulator > 1e-9 and burning.dps > 0 then
            local attack=applyDamage(burning.attacker,burning.dps*burning.accumulator,0,nil,false)
            if attack and pendingDiagnostic then
                pendingDiagnostic.health=pendingDiagnostic.health+attack.damage.health
            end
        end
        burning = nil
        stopBurningVfx()
    end
end

local function updateJolts(dt)
    if types.Actor.isDead(self) then jolts={};return end
    local elapsed=math.max(0,tonumber(dt) or 0)
    local interval=math.max(.01,tonumber(boltCfg.joltTickInterval) or .25)
    for owner,state in pairs(jolts) do
        if not state.attacker or not state.attacker:isValid() then state.attacker=nil end
        local step=math.min(elapsed,state.remaining)
        state.remaining=state.remaining-step
        state.accumulator=(state.accumulator or 0)+step
        while state.accumulator+1e-9>=interval do
            state.accumulator=math.max(0,state.accumulator-interval)
            applyDamage(state.attacker,state.healthDps*interval,
                state.magickaDps*interval,'magicka',false)
        end
        if state.remaining<=0 then
            if state.accumulator>1e-9 then
                applyDamage(state.attacker,state.healthDps*state.accumulator,
                    state.magickaDps*state.accumulator,'magicka',false)
            end
            jolts[owner]=nil
            print('[Requiem:ElementalBolt] JOLT_EXPIRE | target='..tostring(self.object.recordId)
                ..' | caster='..tostring(owner))
        end
    end
end

local function hit(data)
    if not cfg.ownedDelivery.enabled or type(data) ~= 'table' or type(data.hitId) ~= 'string'
        or not data.attacker or not data.attacker:isValid() then return end
    local def,isBolt,boltEmpowered,isCloak,publicId = spellDefinition(data.spellId)
    if not def or not tonumber(data.damage) or tonumber(data.damage) < 0 then return end
    if def.transferResource=='health' then
        local amount=tonumber(data.damage)
        if amount~=amount or amount==math.huge or data.attacker==self.object
            or not types.Actor.objectIsInstance(data.attacker) or types.Actor.isDead(data.attacker)
            or not sameSpace(data.attacker) then return end
    end
    local weapon=require('scripts.Requiem.bow_enchantments').weaponDefinition(data.spellId)
    -- Private melee definitions and the typed Sunburst weapon emitter are
    -- contact powers. They never spend WardPower or return through Mirror.
    local weaponHit=weapon~=nil or (data.fromWeapon==true and def.damageType=='sun')
    local meta=catalog.get(publicId)
    local profile=type(data.elementalProfile)=='table'
        and data.elementalProfile.element==def.element and data.elementalProfile or nil
    local isNpc = types.NPC.objectIsInstance(self)
    local isPlayer = types.Player.objectIsInstance(self)
    local isCreature = types.Creature.objectIsInstance(self)
    if not isNpc and not isPlayer and not isCreature then return end
    if weapon and weapon.daedraOnly and (not I.RequiemActorTags
        or I.RequiemActorTags.has('daedra')~=true) then return end
    if def.damageType=='sun' then
        local category=classification.classify(self)
        if category~='undead' and category~='daedra' then return end
    end
    if not weaponHit and def.wardBypass~=true and data.wardChecked ~= true and wardActors.isEligible(self)
        and not types.Actor.isDead(self) then
        core.sendGlobalEvent('RequiemElementalStreamWardCheck', {
            target=self.object,attacker=data.attacker,hitId=data.hitId,
            damage=data.damage,resourceDamage=data.resourceDamage,
            physicalDamage=data.physicalDamage,
            hitPos=data.hitPos,
            spellId=data.spellId,reflected=data.reflected,
            elementalProfile=data.elementalProfile,
            streamToken=data.streamToken,absorptionMagicka=data.absorptionMagicka,
            fromWeapon=data.fromWeapon,
        })
        return
    end
    if seen[data.hitId] then return end
    seen[data.hitId] = true
    seenOrder[#seenOrder + 1] = data.hitId
    if #seenOrder > cfg.ownedDelivery.recentHitLimit then
        seen[table.remove(seenOrder, 1)] = nil
    end
    if types.Actor.isDead(self) then return end
    if def.transferResource and not rememberTransfer('debit:'..data.hitId) then return end

    local effects = types.Actor.activeEffects(self)
    local magicDamage=def.damageType=='sun' or def.damageType=='magic'
    local resistance = magnitude(effects,magicDamage and 'resistmagicka' or def.resistance)
    local weakness = magnitude(effects,magicDamage and 'weaknesstomagicka' or def.weakness)
    -- Exceptions belong to the authenticated private definition, never event
    -- flags supplied alongside an otherwise ordinary spell/weapon packet.
    if weapon and weapon.ignoreMagicResistance==true then resistance,weakness=0,0 end
    local absorbChance=weapon and weapon.ignoreSpellAbsorption==true and 0 or magnitude(effects,'spellabsorption')
    local derived=I.RequiemDerivedAttributes
    local ordinary=def.element and derived and derived.getOrdinaryElementalResistance
        and derived.getOrdinaryElementalResistance(def.element)
    local resourceKind = (def.resourceEffect == 'damagefatigue' or def.fatigueDamage or def.fatigueDps) and 'fatigue'
        or (def.resourceEffect == 'damagemagicka' or def.magickaDamage or def.dotMagickaDps
            or def.magickaDps) and 'magicka' or nil
    local result = resolver.resolvePayload({
        healthMagic=magicDamage and data.damage or nil,
        healthElemental=not magicDamage and data.damage or nil,
        resourceDamage=resourceKind and (data.resourceDamage or data.damage) or 0,
        healthPhysical=data.physicalDamage or 0,
    },resistance,weakness,0,absorbChance,math.random,
        data.reflected~=true,function(raw)
            local combat=I.Combat
            return combat and combat.resolvePhysicalSpellComponent
                and combat.resolvePhysicalSpellComponent(self,raw) or 0
        end)
    if result.outcome == 'reflect' then
        data.attacker:sendEvent('RequiemElementalStreamHit', {
            hitId=data.hitId..':reflected',attacker=self.object,damage=data.damage,
            resourceDamage=data.resourceDamage,hitPos=data.hitPos,
            physicalDamage=data.physicalDamage,
            reflected=true,spellId=data.spellId,
            elementalProfile=data.elementalProfile,absorptionMagicka=data.absorptionMagicka,
            fromWeapon=data.fromWeapon,
        })
        if defenseLogCount < cfg.ownedDelivery.diagnosticSamplesPerTarget then
            defenseLogCount = defenseLogCount + 1
            print(string.format('%s REFLECT | spell=%s | hit=%s | target=%s | return=actor-event',
                isBolt and '[Requiem:ElementalBolt]' or '[Requiem:ElementalStream]',
                data.spellId, data.hitId, tostring(self.object.recordId)))
        end
        return
    end
    if result.outcome == 'absorb' then
        require('scripts.Requiem.spell_absorption').restore(self,data.absorptionMagicka)
        showAbsorption()
        if defenseLogCount < cfg.ownedDelivery.diagnosticSamplesPerTarget then
            defenseLogCount = defenseLogCount + 1
            local tag = isBolt and '[Requiem:ElementalBolt]'
                or def.element == 'frost' and '[Requiem:IcewindPrototype]'
                or '[Requiem:ElementalStream]'
            print(string.format('%s ABSORB | spell=%s | hit=%s | target=%s | chance=%.1f',
                tag, data.spellId, data.hitId, tostring(self.object.recordId),
                magnitude(effects, 'spellabsorption')))
        end
        return
    end

    if def.nativePayload then
        -- Existing owned transport has already resolved Ward/Mirror, absorption
        -- and Magic Resistance once. Soul/gem capture remains native Soultrap.
        if result.health<=0 then return end
        types.Actor.activeSpells(self):add({id=def.nativePayload,caster=data.attacker,
            effects={0},stackable=false,ignoreResistances=true,
            ignoreSpellAbsorption=true,ignoreReflect=true})
        I.Combat.onHit({attacker=data.attacker,successful=true,
            sourceType=I.Combat.ATTACK_SOURCE_TYPES.Magic,requiemResolvedElemental=true,
            damage={health=0,fatigue=0,magicka=0}})
        impactPresentation(data.hitPos,data.spellId)
        return
    end
    if def.transferResource=='magicka' then
        if data.attacker==self.object or types.Actor.isDead(data.attacker) then return end
        -- Retain native hostility/OnPCHitMe and the existing hostile-hit tail,
        -- without asking Combat to subtract Magicka a second time.
        I.Combat.onHit({attacker=data.attacker,successful=true,
            sourceType=I.Combat.ATTACK_SOURCE_TYPES.Magic,requiemResolvedElemental=true,
            damage={health=0,fatigue=0,magicka=0}})
        local stat=types.Actor.stats.dynamic.magicka(self)
        local current=math.max(0,tonumber(stat.current) or 0)
        local taken=math.min(current,result.resource)
        if taken>0 then
            -- OpenMW's SelfObject stat cache makes subsequent reads include
            -- this write, including multiple paid segments in one frame.
            stat.current=current-taken
            data.attacker:sendEvent('RequiemMagickaTransferred',{
                victim=self.object,hitId=data.hitId,spellId=data.spellId,
                amount=taken,streamToken=data.streamToken,reflected=data.reflected,
            })
            impactPresentation(data.hitPos,data.spellId)
        end
        return
    end

    local immediate=(tonumber(data.damage) or 0)+(tonumber(data.physicalDamage) or 0)
        +(tonumber(data.resourceDamage) or 0)
    if pendingDiagnostic and pendingDiagnostic.element ~= def.element then pendingDiagnostic = nil end
    if immediate>0 and not pendingDiagnostic then
        local health = types.Actor.stats.dynamic.health(self)
        local resourceStat = resourceKind and types.Actor.stats.dynamic[resourceKind](self)
        pendingDiagnostic = {
            frames = 2, hits = 0, base = 0, health = 0, resource = 0,
            beforeHealth = health and tonumber(health.current),
            beforeResource = resourceStat and tonumber(resourceStat.current),
            resourceKind=resourceKind, element=def.element, spellId=data.spellId,
            resistance = resistance, weakness = weakness, multiplier = result.multiplier,
        }
    end
    local sample = pendingDiagnostic
    if sample and immediate>0 then
        sample.hits = sample.hits + 1
        sample.base = sample.base + (tonumber(data.damage) or 0)
    end
    local totalHealth=result.health+result.physical
    if isBolt and boltLogCount<cfg.ownedDelivery.diagnosticSamplesPerTarget then
        boltLogCount=boltLogCount+1
        print(string.format('[Requiem:ElementalBolt] RESOLVE | spell=%s | target=%s | elemental=%.2f | physical=%.2f | %s=%.2f | multiplier=%.3f',
            tostring(data.spellId),tostring(self.object.recordId),result.health,result.physical,
            resourceKind or 'resource',result.resource,result.multiplier))
    end
    local attack,healthTransfer
    if totalHealth<=0 and result.resource<=0 then
        -- A real impact accepted by Ward/absorption still wakes Sleep when
        -- resistance removes its damage. No synthetic damage or aggression hit.
        local control=I.RequiemIllusionControl
        if control and control.onHostileHit then
            control.onHostileHit({attacker=data.attacker,successful=true})
        end
    end
    if totalHealth>0 or result.resource>0 then
        attack,healthTransfer=applyDamage(data.attacker,totalHealth,result.resource,resourceKind,nil,def.damageType)
        if not attack then return end
    elseif isBolt and def.dotDuration then
        -- Initial Jolt has no immediate damage, but a successful cast still
        -- counts as an attributed hostile contact before its timed state starts.
        I.Combat.onHit({attacker=data.attacker,successful=true,
            sourceType=I.Combat.ATTACK_SOURCE_TYPES.Magic,requiemResolvedElemental=true,
            damage={health=0,fatigue=0,magicka=0}})
    end
    if def.transferResource=='health' and healthTransfer and healthTransfer>0
        and not healthTransferImmune() then
        data.attacker:sendEvent('RequiemHealthTransferred',{
            victim=self.object,hitId=data.hitId,spellId=data.spellId,
            amount=healthTransfer,streamToken=data.streamToken,reflected=data.reflected,
        })
    end
    if not isCloak and attack and (attack.damage.health > 0 or attack.damage.fatigue > 0 or attack.damage.magicka > 0) then
        impactPresentation(data.hitPos,data.spellId)
    elseif isBolt then
        impactPresentation(data.hitPos,data.spellId)
    end
    if sample and immediate>0 then
        sample.health = sample.health + (attack and tonumber(attack.damage.health) or 0)
        sample.resource = sample.resource + (attack and tonumber(attack.damage[resourceKind or 'none']) or 0)
    end
    if def.element == 'fire' and cfg.burningEnabled and meta
        and perkRules.controlUnlocked(profile,meta.rank)
        and ((isBolt or isCloak) and def.burnDuration or cfg.burnDuration) > 0 then
        local empoweredScale=isCloak and cloakCfg.empoweredMagnitudeMultiplier
            or boltCfg.empoweredMagnitudeMultiplier
        local burnScale=(isBolt or isCloak) and (boltEmpowered and empoweredScale or 1) or 1
        local newDps=((isBolt or isCloak) and (def.burnDps or 0) or cfg.burnDps)
            *burnScale*perkRules.healthPowerMultiplier(profile)*result.multiplier
        local stronger=not burning or newDps>=burning.dps
        local duration=(isBolt or isCloak) and def.burnDuration or cfg.burnDuration
        burning = {spellId=stronger and publicId or burning.spellId, duration=duration, attacker=stronger and data.attacker or burning.attacker,
            remaining=duration,
            accumulator=burning and burning.accumulator or 0,
            dps=stronger and newDps or burning.dps}
        startBurningVfx()
    end
    if isBolt and def.dotDuration then
        local scale=boltEmpowered and boltCfg.empoweredMagnitudeMultiplier or 1
        scale=scale*perkRules.powerMultiplier(profile)
        local owner=tostring(data.attacker.id)
        local refreshed=jolts[owner]~=nil
        jolts[owner]={attacker=data.attacker,
            spellId=publicId,duration=def.dotDuration,remaining=def.dotDuration,accumulator=0,
            healthDps=def.dotHealthDps*scale*result.multiplier,
            magickaDps=def.dotMagickaDps*scale*result.multiplier}
        print(string.format('[Requiem:ElementalBolt] JOLT_%s | target=%s | caster=%s | duration=%.2f | health=%.2f/s | magicka=%.2f/s',
            refreshed and 'REFRESH' or 'START',tostring(self.object.recordId),owner,
            def.dotDuration,jolts[owner].healthDps,jolts[owner].magickaDps))
    end
    -- The ordinary pre-cap value includes ordinary Weakness but excludes the
    -- cap/post-cap corrections and Special Protection. Control happens only
    -- after the shared Ward/absorption/reflect outcome accepted this hit.
    local successful=(attack~=nil and result.health+result.resource>0)
        or (isBolt and def.dotDuration~=nil and result.multiplier>0)
    if profile and meta and ordinary and successful and result.multiplier>0
        and perkRules.controlEligible(profile,meta.rank,ordinary.rawNet) then
        if def.element=='frost' and freezeCooldown<=0 then
            local duration=balance.destructionPerks.freeze.durationSeconds
            if startControl('freeze',duration) then
                controlSpell=publicId
                freezeRemaining=duration
                freezeCooldown=balance.destructionPerks.freeze.cooldownSeconds
            end
        elseif def.element=='shock' and shockCooldown<=0 and freezeRemaining<=0 then
            local duration=balance.destructionPerks.shock.reactionSeconds
            if startControl('shock',duration) then
                controlSpell=publicId
                shockRemaining=duration
                -- Shock alone keeps a stagger cooldown after its reaction ends.
                shockCooldown=duration+balance.destructionPerks.shock.cooldownSeconds
            end
        end
    end
end

-- Project only accepted, still-active outcomes. The victim's existing clocks
-- remain authoritative while paused, when refreshed and across save/load.
local function activeStatuses()
    local rows={}
    local function add(kind,key,nameKey,iconId,spellId,remaining,duration,healthDps,magickaDps)
        rows[#rows+1]={kind=kind,key=key,nameKey=nameKey,iconId=iconId,spellId=spellId,
            remaining=remaining,duration=duration,healthDps=healthDps,magickaDps=magickaDps}
    end
    if burning and burning.dps>0 and burning.remaining>0 then
        add('burning','burning','ElementalBurningName','firedamage',burning.spellId,burning.remaining,burning.duration,burning.dps)
    end
    for caster,jolt in pairs(jolts) do
        if jolt.remaining>0 and (jolt.healthDps>0 or jolt.magickaDps>0) then
            add('jolt','jolt:'..caster,'LightningJoltName','requiem_lightning_jolt_selector',jolt.spellId,jolt.remaining,jolt.duration,jolt.healthDps,jolt.magickaDps)
        end
    end
    if controlKind=='freeze' and freezeRemaining>0 then
        add('freeze','freeze','ElementalFreezeName','frostdamage',controlSpell,freezeRemaining,balance.destructionPerks.freeze.durationSeconds)
    elseif controlKind=='shock' and shockRemaining>0 then
        add('shock','shock','ElementalShockName','shockdamage',controlSpell,shockRemaining,balance.destructionPerks.shock.reactionSeconds)
    end
    return rows
end

return {interfaceName='RequiemElementalControl',interface={
    getActiveStatuses=activeStatuses,
    isFrozen=function() return freezeRemaining>0 end,
    isShocked=function() return shockRemaining>0 end,
},eventHandlers = {RequiemElementalStreamHit = hit,
    RequiemMagickaTransferred=receiveMagicka,
    RequiemHealthTransferred=receiveHealth,
    RequiemElementalStreamDiagnosticReset = resetDiagnostics}, engineHandlers = {
    onUpdate = function(dt) sampleAppliedDamage(dt); updateBurning(dt);updateJolts(dt);updateControl(dt) end,
    onSave = function() return {burning=burning,jolts=jolts,transferOrder=transferOrder,seenOrder=seenOrder,
        controlKind=controlKind,priorPlayerSwitches=priorPlayerSwitches,
        freezeCooldown=freezeCooldown,shockCooldown=shockCooldown} end,
    onInactive = function() stopBurningVfx();stopControl();freezeRemaining=0;shockRemaining=0 end,
    onLoad = function(saved)
        stopControl()
        if saved and saved.controlKind then
            pcall(animation.clearAnimationQueue,self,true)
            pcall(animation.removeVfx,self,FREEZE_VFX_ID)
            if types.Player.objectIsInstance(self)
                and type(saved.priorPlayerSwitches)=='table' then
                for switch,enabled in pairs(saved.priorPlayerSwitches) do
                    pcall(types.Player.setControlSwitch,self,switch,enabled)
                end
            end
        end
        freezeRemaining,shockRemaining=0,0
        freezeCooldown=math.max(0,tonumber(saved and saved.freezeCooldown) or 0)
        shockCooldown=math.max(0,tonumber(saved and saved.shockCooldown) or 0)
        stopBurningVfx()
        seen = {}; seenOrder = {}
        for _,id in ipairs(saved and saved.seenOrder or {}) do
            seen[id]=true;seenOrder[#seenOrder+1]=id
        end
        transferSeen={};transferOrder={}
        for _,key in ipairs(saved and saved.transferOrder or {}) do rememberTransfer(key) end
        diagnosticCount = 0; diagnosticMismatches = 0; defenseLogCount = 0;boltLogCount=0
        pendingDiagnostic = nil
        impactVfxCooldown = 0
        absorbVfxCooldown = 0
        healthLedgerBase = nil
        healthLedgerDamage = 0
        healthLedgerFrames = 0
        burning = saved and saved.burning or nil
        jolts = saved and saved.jolts or {}
        if type(jolts)~='table' then jolts={} end
        for owner,state in pairs(jolts) do
            if type(state)~='table' or (tonumber(state.remaining) or 0)<=0
                or (tonumber(state.healthDps) or 0)<0
                or (tonumber(state.magickaDps) or 0)<0 then
                jolts[owner]=nil
            else
                state.accumulator=math.max(0,tonumber(state.accumulator) or 0)
            end
        end
    end,
}}
