---@omw-context local
-- Attached only to the generated caster from the cumulative development starter.
-- This decision loop requests the existing controller; it owns no spell timing,
-- payment, summon delivery or generic NPC combat policy.
local self=require('openmw.self')
local core=require('openmw.core')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local cfg=require('scripts.Requiem.balance_config').magicCasting.npc.testBootstrap
local castingStatus=require('scripts.Requiem.casting_status_rules')
local debugLog=require('scripts.Requiem.debug_log')
local Actor=types.Actor
local target,configured,pending,stopped=nil,false,false,false
local remaining,ownedCast,combatStarted=0,false,false
local recoverPendingPerks,perkRetryRemaining=false,0
local setupWaitReason=nil
local ownedResistance={resistmagicka=0,weaknesstomagicka=0}
local function valid(o)return o and o.isValid and o:isValid()end
local function same(a,b)return a==b or a and b and a.id==b.id end
local function magnitude(effects,id)
    local effect=effects:getEffect(id)
    return effect and (tonumber(effect.magnitude) or 0) or 0
end
local function alive(o)
    if not valid(o) then return false end
    local ok,dead=pcall(Actor.isDead,o)
    return ok and dead==false
end
local function cancelOwned(reason)
    local api=I.RequiemNpcCasting
    if ownedCast and api and api.getState and api.cancelCast then
        local state=api.getState()
        if state and state.source==cfg.castSource then api.cancelCast(reason) end
    end
    ownedCast=false
end
local function normalizeResistance()
    if cfg.normalizeMagicResistance~=true then return end
    local effects=Actor.activeEffects(self)
    for id in pairs(ownedResistance) do
        local delta=-magnitude(effects,id)
        if delta~=0 then
            effects:modify(delta,id)
            ownedResistance[id]=ownedResistance[id]+delta
        end
    end
end
local function releaseResistance()
    local effects=Actor.activeEffects(self)
    for id,delta in pairs(ownedResistance) do
        if delta~=0 then
            local ok=pcall(effects.modify,effects,-delta,id)
            if ok then ownedResistance[id]=0 end
        end
    end
end
local function ready()
    core.sendGlobalEvent('RequiemNpcMagicTestActorReady',{actor=self.object})
end
local function perksReady()
    local perks=I.RequiemActorPerks
    if not perks or not perks.getActivePerks or not perks.isActive then return false end
    if #perks.getActivePerks()~=#cfg.perks then return false end
    for _,id in ipairs(cfg.perks) do if not perks.isActive(id) then return false end end
    return true
end
local function confirmSetup()
    -- Health is not attribute-derived; it witnesses the one-time setup batch.
    -- Native attribute/racial-effect updates can recalculate Fatigue/Magicka
    -- bases after their writes, so those derived maxima are not readiness IDs.
    if Actor.stats.dynamic.health(self).base~=cfg.health then return false,'health-base' end
    for _,key in ipairs({'health','fatigue','magicka'}) do
        local stat=Actor.stats.dynamic[key](self)
        if stat.current<=0 then return false,'empty-'..key end
    end
    if types.NPC.stats.skills.conjuration(self).base~=cfg.setConjurationSkill then return false,'conjuration' end
    if Actor.stats.attributes.willpower(self).base~=cfg.setWillpower then return false,'willpower' end
    if not perksReady() then return false,'perks' end
    local effects=Actor.activeEffects(self)
    if cfg.normalizeMagicResistance and (magnitude(effects,'resistmagicka')~=0
        or magnitude(effects,'weaknesstomagicka')~=0) then return false,'magic-resistance' end
    return true
end
local function setupWaiting(reason)
    if reason==setupWaitReason then return end
    setupWaitReason=reason
    debugLog.print(string.format('[Requiem:NpcMagicTest] SETUP WAIT | actor=%s | reason=%s',
        tostring(self.id),tostring(reason)))
end
local function configure(data)
    local candidate=type(data)=='table' and data.target
    if cfg.enabled~=true or stopped or not alive(candidate)
        or not types.Player.objectIsInstance(candidate) then return end
    if configured then
        if same(candidate,target) then ready() end -- Repeat only the handshake, never setup.
        return
    end
    if pending then return end
    target=candidate
    types.NPC.stats.skills.conjuration(self).base=cfg.setConjurationSkill
    local willpower=Actor.stats.attributes.willpower(self)
    willpower.base=cfg.setWillpower;willpower.modifier=0;willpower.damage=0
    for _,key in ipairs({'fight','flee','alarm','hello'}) do
        local stat=Actor.stats.ai[key](self)
        stat.base=cfg[key];stat.modifier=0
    end
    -- Keep fresh one-time resource writes last. Native caches are keyed by
    -- setter, not Lua statement order; readiness also tolerates recalculated bases.
    for _,key in ipairs({'health','fatigue','magicka'}) do
        local stat=Actor.stats.dynamic[key](self)
        stat.base=cfg[key];stat.current=cfg[key]
    end
    -- No native castable selector: native AI must not bypass our controller.
    Actor.spells(self):clear()
    self:sendEvent('RequiemNpcPerksSet',{replace=cfg.perks})
    pending=true
end
local function makePassive()
    -- Object removal can be deferred or fail. Keep this private fixture passive
    -- while the global helper retries, including queued setup writes.
    local fight=Actor.stats.ai.fight(self)
    if fight.base~=0 then fight.base=0 end
    if fight.modifier~=0 then fight.modifier=0 end
    if target and I.AI and I.AI.filterPackages then
        I.AI.filterPackages(function(package)
            return package.type~='Combat' or not same(package.target,target)
        end)
    end
    combatStarted=false
end
local function stop()
    stopped=true;pending=false;recoverPendingPerks=false
    cancelOwned('test-fixture-stop')
    makePassive()
    releaseResistance()
end
local function controlsAllowCast()
    local control=I.RequiemIllusionControl
    if control and control.isControlled and control.isControlled() then return false end
    local elemental=I.RequiemElementalControl
    if elemental and ((elemental.isFrozen and elemental.isFrozen())
        or (elemental.isShocked and elemental.isShocked())) then return false end
    return not castingStatus.blocksSpell(self)
end
local function playerCombat()
    if not I.AI or not I.AI.getActiveTarget then return false end
    -- A suspended Combat package below another AI action does not authorize a cast.
    return same(I.AI.getActiveTarget('Combat'),target)
end
local function onUpdate(dt)
    if core.isWorldPaused() then return end
    if cfg.enabled~=true or stopped then
        cancelOwned('test-fixture-disabled');makePassive();releaseResistance();return
    end
    if not pending and not configured then return end
    normalizeResistance()
    if pending then
        if not alive(self) or not alive(target) then return end
        -- Saved queued Lua events may be lost at startup. Recover only an
        -- unfinished setup's perk event, never its resource/stat writes or AI.
        if recoverPendingPerks then
            if perksReady() then recoverPendingPerks=false
            else
                perkRetryRemaining=math.max(0,perkRetryRemaining-math.max(0,tonumber(dt) or 0))
                if perkRetryRemaining<=0 then
                    self:sendEvent('RequiemNpcPerksSet',{replace=cfg.perks})
                    perkRetryRemaining=cfg.retryDelaySeconds
                end
            end
        end
        local confirmed,reason=confirmSetup()
        if not confirmed then setupWaiting(reason);return end
        if not I.AI or not I.AI.startPackage then setupWaiting('ai-api');return end
        setupWaitReason=nil
        I.AI.startPackage({type='Combat',target=target,cancelOther=true})
        combatStarted=true;configured=true;pending=false
        remaining=cfg.initialAttackDelaySeconds
        ready()
        return
    end
    if not alive(self) or not alive(target) or self.cell~=target.cell
        or not controlsAllowCast() or not playerCombat() then
        cancelOwned('test-fixture-ineligible');return
    end
    local api=I.RequiemNpcCasting
    if not api or not api.isCasting or not api.requestCast then return end
    if api.isCasting() then return end
    if ownedCast then
        ownedCast=false;remaining=cfg.recastDelaySeconds;return
    end
    remaining=math.max(0,remaining-math.max(0,tonumber(dt) or 0))
    if remaining>0 then return end
    local accepted=api.requestCast(cfg.spellId,target,{mode=cfg.castMode,source=cfg.castSource})
    if accepted==true then ownedCast=true
    else remaining=cfg.retryDelaySeconds end
end
return {
    interfaceName='RequiemNpcMagicTest',
    interface={isFixture=function()return configured or pending end},
    eventHandlers={RequiemNpcMagicTestConfigure=configure,RequiemNpcMagicTestStop=stop},
    engineHandlers={
        onUpdate=onUpdate,
        onInactive=function()cancelOwned('test-fixture-inactive')end,
        onSave=function()return {target=target,configured=configured,pending=pending,
            stopped=stopped,remaining=ownedCast and cfg.recastDelaySeconds or remaining,
            combatStarted=combatStarted,
            ownedResistance=ownedResistance}end,
        onLoad=function(saved)
            saved=type(saved)=='table' and saved or {}
            target=saved.target;configured=saved.configured==true;pending=saved.pending==true
            stopped=saved.stopped==true;remaining=math.max(0,tonumber(saved.remaining) or 0)
            combatStarted=saved.combatStarted==true;ownedCast=false
            recoverPendingPerks=pending and not stopped;perkRetryRemaining=0
            setupWaitReason=nil
            ownedResistance=saved.ownedResistance or {resistmagicka=0,weaknesstomagicka=0}
        end,
    },
}
