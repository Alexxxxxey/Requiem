---@omw-context player
-- Healing Aura uses the existing self-buff release owner for cost and the
-- native active-spell marker for dispel/lifetime. Only healing is Lua-owned.
local self=require('openmw.self')
local core=require('openmw.core')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local animation=require('openmw.animation')
local balance=require('scripts.Requiem.balance_config')
local healingCfg=balance.restorationHealing
local cureCfg=balance.restorationDiseaseCure
local poisonCureCfg=balance.restorationPoisonCure
local poisonCfg=balance.restorationPoisonProtection.protection1
local healing=require('scripts.Requiem.restoration_healing')
local restorationPerks=require('scripts.Requiem.restoration_perks')
local scrollRules=require('scripts.Requiem.channel_scroll_rules')
local auraFamily=require('scripts.Requiem.restoration_aura_state')
local debug=require('scripts.Requiem.debug_log')

local auraState
local function hasRestorationPerk(id)
    local perks=I.RequiemActorPerks or I.RequiemPerks
    return perks and perks.isActive and perks.isActive(id)==true
end
local VFX_ID='requiem_restoration_healing_actor_particles'
local visualActive=false
local visualFailureLogged=false
local function auraDefinition(spellId)
    local def=auraFamily.definition(spellId)
    return def and def.spellId==spellId and def or nil
end
local function cureEffect(spellId)
    for _,def in pairs(cureCfg) do
        if type(def)=='table' and def.selfId==spellId then return def.effectId end
    end
    if spellId==poisonCureCfg.selfId then return poisonCureCfg.effectId end
end
local function showImpact(effectId,visualId)
    local effect=core.magic.effects.records[effectId]
    local static=effect and effect.hitStatic
    local ok,record=pcall(types.Static.record,static or '')
    if ok and record and record.model and record.model~='' then
        pcall(animation.addVfx,self,record.model,{
            loop=false,vfxId=visualId or 'requiem_restoration_cure_impact',
            particleTextureOverride=tostring(effect.particle or ''),
        })
    end
end
local function poisonSources()
    local sources={}
    for _,entry in pairs(types.Actor.activeSpells(self)) do
        if (type(entry)=='table' or type(entry)=='userdata')
            and (entry.id==poisonCfg.spellId or entry.id==poisonCfg.empoweredRecordId) then
            sources[#sources+1]=entry
        end
    end
    return sources
end

local function removeVisual()
    if visualActive then pcall(animation.removeVfx,self,VFX_ID) end
    visualActive=false
end

local function showVisual()
    local channel=I.RequiemDetectChannel
    local channelled=channel and channel.getProvider
        and channel.getProvider()==healingCfg.healSelf1.spellId
        and healing.canReceiveHealing(self)
    local auraActive=auraState and auraState.active() and healing.canReceiveHealing(self)
    if not channelled and not auraActive then removeVisual();return end
    local effect=core.magic.effects.records.restorehealth
    local static=effect and effect.hitStatic
    local ok,record=pcall(types.Static.record,static or '')
    if not ok or not record or not record.model or record.model=='' then
        if not visualFailureLogged then
            visualFailureLogged=true
            debug.print('[Requiem:RestorationVFX] UNAVAILABLE | effect=restorehealth | static='..tostring(static))
        end
        return
    end
    -- The native Restore Health hit particles are presentation only. One
    -- private loop serves the held heal or either Aura, so concurrent healing never
    -- doubles the visual or applies native healing.
    local added,err=pcall(animation.addVfx,self,record.model,{
        loop=true,vfxId=VFX_ID,particleTextureOverride=tostring(effect.particle or ''),
    })
    if added then visualActive=true;visualFailureLogged=false
    elseif not visualFailureLogged then
        visualFailureLogged=true
        debug.print('[Requiem:RestorationVFX] FAILED | '..tostring(err))
    end
end

auraState=auraFamily.new(self,showVisual)

local function releaseItem(spellId,castSource)
    local authored=balance.channelItems.ashamanu
    if spellId~=authored.spellId or type(castSource)~='table' or castSource.kind~='enchantedItem' then return false end
    local def=require('scripts.Requiem.channel_item_profiles').byRecord(castSource.recordId)
    local cfg=def and def.craftedEffectKey and def.health~=nil and def or authored
    local api=I.RequiemChannelScrolls
    if not def or def.recordId~=castSource.recordId or def.spellId~=spellId
        or def.castType~='release' or def.school~='restoration'
        or not api or type(api.isActiveSource)~='function' or type(api.consumeRelease)~='function'
        or not healing.canReceiveHealing(self) then return false end
    local ok,authorized=pcall(api.isActiveSource,castSource)
    if not ok or authorized~=true then return false end
    local amount=tonumber(cfg.health)
    if not amount or amount<0 or amount~=amount or amount==math.huge then return false end
    local activeOk,active=pcall(types.Actor.activeSpells,self)
    if not activeOk or not active or type(active.add)~='function' then return false end
    -- Reuse the exact ordinary Self Cure records and native category removal.
    -- Neither the private item selector nor a manual disease purge is a cure.
    local cures={}
    for _,effectId in ipairs(cfg.cureEffectIds)do
        local cureId
        for _,entry in pairs(cureCfg)do
            if type(entry)=='table' and entry.effectId==effectId then cureId=entry.selfId;break end
        end
        local recordOk,record=pcall(function()return core.magic.spells.records[cureId]end)
        local effects=recordOk and record and record.effects
        local effect=effects and effects[1]
        if not cureId or not effects or #effects~=1 or record.type~=core.magic.SPELL_TYPE.Spell
            or effect.id~=effectId or effect.range~=core.magic.RANGE.Self
            or (tonumber(effect.area)or 0)~=0 or effect.duration~=0
            or (tonumber(effect.magnitudeMin)or 0)~=0 or (tonumber(effect.magnitudeMax)or 0)~=0 then return false end
        cures[#cures+1]={spellId=cureId,effectId=effectId}
    end
    if #cures~=#cfg.cureEffectIds or (#cures==0 and amount<=0)then return false end
    local consumed,accepted=pcall(api.consumeRelease,castSource,spellId)
    if not consumed or accepted~=true then return false end
    -- Dispatch attempts remain spent, including native API errors. Never
    -- replay a partial heal/cure or offer a native fallback for this selector.
    for _,cure in ipairs(cures)do
        local applied,err=pcall(active.add,active,{id=cure.spellId,effects={0},caster=self,stackable=true,
            ignoreResistances=true,ignoreSpellAbsorption=true,ignoreReflect=true})
        if applied then showImpact(cure.effectId)
        else debug.print('[Requiem:Ashamanu] CURE FAILED | '..tostring(err))end
    end
    if amount>0 then
        local applied,restored=pcall(healing.apply,self,amount,false)
        if applied then showImpact('restorehealth','requiem_ashamanu_healing_impact')
        else debug.print('[Requiem:Ashamanu] HEAL FAILED | '..tostring(restored))end
    end
    if I.RequiemSpellNoise then I.RequiemSpellNoise.emitCast(spellId,false)end
    return true
end

local function applied(spellId,empowered,castSource)
    -- The self-buff controller authenticates and consumes before native
    -- dispatch. Recheck the declared identity, never replay or depend on the
    -- already-committed receipt while applying/ticking the owned effect.
    if castSource~=nil and (empowered==true
        or not scrollRules.restorationDefinition(spellId,castSource,'self')) then return false end
    if spellId==healingCfg.healSelf2.spellId then
        if not healing.canReceiveHealing(self) then return false end
        local power=restorationPerks.snapshot(self,hasRestorationPerk,spellId,castSource)
        local restored,stamina=healing.apply(self,
            healingCfg.healSelf2.restoreHealth*power.healingMultiplier
                *restorationPerks.empoweredMultiplier(empowered),power.respiteEnabled)
        showImpact('restorehealth','requiem_restoration_heal_self_2_impact')
        debug.print(string.format('[Requiem:HealSelfII] APPLY | restored=%.2f | stamina=%.2f',restored,stamina))
        return true
    end
    if spellId==poisonCfg.spellId then
        if not healing.canReceiveHealing(self) then return false end
        debug.print(string.format('[Requiem:PoisonProtection] APPLY | bonus=%.1fpp | duration=%.1fs',
            poisonCfg.bonusPercent*restorationPerks.empoweredMultiplier(empowered),poisonCfg.durationSeconds))
        return true
    end
    local effectId=cureEffect(spellId)
    if effectId then
        if not healing.canReceiveHealing(self) then return false end
        showImpact(effectId)
        return true
    end
    local aura=auraDefinition(spellId)
    if not aura or not healing.canReceiveHealing(self) then return false end
    local power=restorationPerks.snapshot(self,hasRestorationPerk,spellId,castSource)
    power.healingMultiplier=power.healingMultiplier*restorationPerks.empoweredMultiplier(empowered)
    if not auraState.applied(spellId,power) then return false end
    debug.print(string.format(
        '[Requiem:HealingAura] START | spell=%s | heal=%.2f/s | duration=%.1fs',
        spellId,aura.healthPerSecond*power.healingMultiplier,aura.durationSeconds))
    return true
end

local function update(dt)
    if not healing.canReceiveHealing(self) then
        for _,entry in ipairs(poisonSources()) do
            if entry.activeSpellId then
                types.Actor.activeSpells(self):remove(entry.activeSpellId)
                debug.print('[Requiem:PoisonProtection] STOP | reason=not-living')
            end
        end
    end
    auraState.update(dt)
    showVisual()
end

local function load(saved)
    removeVisual()
    auraState.load(saved and saved.state)
end

return {
    interfaceName='RequiemRestorationHealing',
    interface={
        canRelease=function(spellId,castSource)
            local cure=cureEffect(spellId)
            if not auraDefinition(spellId) and spellId~=healingCfg.healSelf2.spellId
                and spellId~=poisonCfg.spellId and not cure then return false end
            if castSource~=nil then
                if not scrollRules.restorationDefinition(spellId,castSource,'self') then return false end
                local api=I.RequiemChannelScrolls
                if not api or type(api.isActiveSource)~='function' then return false end
                local ok,active=pcall(api.isActiveSource,castSource)
                if not ok or active~=true then return false end
                local valid=pcall(scrollRules.skillValue,spellId,castSource)
                if not valid then return false end
            end
            if not healing.canReceiveHealing(self) then
                return false,cure and 'RestorationCureLivingOnly' or
                    spellId==poisonCfg.spellId and 'RestorationProtectionLivingOnly'
                    or 'RestorationHealingLivingOnly'
            end
            return true
        end,
        applied=applied,
        releaseItem=releaseItem,
    },
    eventHandlers={RequiemHealingAuraApplied=function(data)
        if data and auraFamily.definition(data.spellId) then auraState.applied(data.spellId,data.power) end
    end},
    engineHandlers={onUpdate=update,onSave=function() return {state=auraState.save()} end,
        onLoad=load,onInit=function() auraState.load(nil);removeVisual() end,onInactive=removeVisual},
}
