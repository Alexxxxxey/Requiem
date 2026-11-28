---@omw-context player npc creature
-- Shared timed/equipped aura owner. Native activeSpells keeps spell Resist and
-- save/dispel lifetime; an exact equipped provider owns the independent aura.
local self=require('openmw.self')
local core=require('openmw.core')
local types=require('openmw.types')
local actorRules=require('scripts.Requiem.ward_actor_rules')
local canWearAura=actorRules.isEligible(self)
local nearby=require('openmw.nearby')
local animation=require('openmw.animation')
local I=require('openmw.interfaces')
local elementalHostility=require('scripts.Requiem.elemental_hostility')
local cfg=require('scripts.Requiem.balance_config').destructionCloaks
local equipmentCfg=require('scripts.Requiem.balance_config').equipmentAuras
local equipmentSources=require('scripts.Requiem.equipment_aura_sources')
local duels=require('scripts.Requiem.quest_duel_rules')
local feet=require('scripts.Requiem.balance_config').detectLife.unitsPerFoot
local VFX_ID='requiem_elemental_cloak_visual'
local state,sequence,vfxElement=nil,0,nil
local equipped,equipmentVisual={},{}
local equipmentAccumulator=0
local pendingTransfers,transferOrder={},{}
local elapsedClock=0
local EQUIPMENT_VFX_ID='requiem_equipment_cloak_visual'

local function effectSource(spellId,castSource)
    if castSource==nil then return nil,true end
    local rules=require('scripts.Requiem.channel_scroll_rules')
    if type(castSource)~='table' or castSource.kind~='scroll' then return nil,false end
    local ok=pcall(rules.skillValue,spellId,castSource)
    if not ok then return nil,false end
    -- The release controller authenticates and spends the exact receipt before
    -- native source application. Only immutable scaling identity survives the
    -- cast: later ticks/load must not depend on a finished receipt or item ref.
    return {kind='scroll',recordId=castSource.recordId},true
end

local function activeEntry(id)
    for _,entry in pairs(types.Actor.activeSpells(self)) do
        if entry.id==id then return entry end
    end
end

local function removeVisual()
    if vfxElement then pcall(animation.removeVfx,self,VFX_ID) end
    vfxElement=nil
end

local function showVisual()
    if not state or vfxElement==state.element then return end
    removeVisual()
    local def=cfg.spells[state.spellId]
    local record=def and core.magic.effects.records[def.effect]
    local static=record and record.hitStatic
    local ok,asset=pcall(types.Static.record,static)
    if not ok or not asset or not asset.model then
        print('[Requiem:Cloak] VFX_UNAVAILABLE | effect='..tostring(def and def.effect)
            ..' | static='..tostring(static))
        return
    end
    local success,err=pcall(animation.addVfx,self,asset.model,{
        loop=true,vfxId=VFX_ID,particleTextureOverride=tostring(record.particle or '')})
    if success then vfxElement=state.element
    else print('[Requiem:Cloak] VFX_FAILED | '..tostring(err)) end
end

local function clear(reason,removeSource)
    if not state then return end
    local id=state.spellId
    removeVisual()
    state=nil
    if removeSource then
        local entry=activeEntry(id)
        if entry and entry.activeSpellId then
            types.Actor.activeSpells(self):remove(entry.activeSpellId)
        end
    end
    print('[Requiem:Cloak] STOP | spell='..id..' | reason='..tostring(reason))
end

local function validTarget(actor,radius,targets)
    if not actor or not actor:isValid() or actor.id==self.object.id
        or not types.Actor.objectIsInstance(actor) or types.Actor.isDead(actor)
        or (self.cell and not self.cell:isInSameSpace(actor)) then return false end
    local delta=actor.position-self.position
    if delta:length()>radius then return false end
    return elementalHostility.isHostile(actor,self,targets)
end

local function eachTarget(radius,callback)
    local seen={}
    local targets=elementalHostility.snapshot(self)
    for _,actor in ipairs(nearby.actors) do
        local key=actor and tostring(actor.id)
        if key and not seen[key] and validTarget(actor,radius,targets) then
            seen[key]=true
            callback(actor,key)
        end
    end
end

-- Both emission and the read-only Active Effects card use the same live
-- caster calculation, including committed scroll identity and empowerment.
local function payload(interval)
    local def=cfg.spells[state.spellId]
    local scale=state.empowered and cfg.empoweredMagnitudeMultiplier or 1
    local spellId=state.spellId..(state.empowered and '_empowered_cloak' or '_cloak')
    local damage,resource,profile=require('scripts.Requiem.elemental_caster_profile').payload(spellId,
        def.healthDps*scale*interval,
        ((def.fatigueDps or def.magickaDps) or 0)*scale*interval,state.castSource)
    return damage,resource,profile,spellId
end

local function activeDetails(spellId,nativeId)
    if not state or state.spellId~=spellId or state.remaining<=0
        or nativeId==nil or types.Actor.isDead(self) then return nil end
    local source=activeEntry(spellId)
    if not source or source.activeSpellId~=nativeId then return nil end
    local def=cfg.spells[spellId]
    local damage,resource,profile=payload(1)
    local result={healthDps=damage,
        fatigueDps=def.fatigueDps and resource or nil,
        magickaDps=def.magickaDps and resource or nil}
    -- Show this source's contribution, not the actor's capped aggregate or
    -- another potion/item's resistance. No native source is recreated here.
    for _,effect in ipairs(source.effects or {}) do
        if effect.id==def.defensiveEffect and (not effect.durationLeft or effect.durationLeft>0) then
            result.resistance=tonumber(effect.magnitudeThisFrame)
            break
        end
    end
    local burning=require('scripts.Requiem.balance_config').destructionStreams
    local rules=require('scripts.Requiem.destruction_perk_rules')
    local meta=require('scripts.Requiem.spell_catalog').get(spellId)
    if def.element=='fire' and burning.burningEnabled and meta
        and rules.controlUnlocked(profile,meta.rank) and (def.burnDuration or 0)>0 then
        local scale=state.empowered and cfg.empoweredMagnitudeMultiplier or 1
        result.burnDps=(def.burnDps or 0)*scale*rules.healthPowerMultiplier(profile)
        result.burnDuration=def.burnDuration
    end
    return result
end

local function tick(interval)
    local damage,resource,profile,spellId=payload(interval)
    local radius=cfg.radiusFeet*feet
    state.tick=state.tick+1
    eachTarget(radius,function(actor,key)
            actor:sendEvent('RequiemElementalStreamHit',{
                hitId=string.format('cloak:%s:%d:%d:%s',tostring(self.object.id),
                    state.sequence,state.tick,key),
                attacker=self.object,spellId=spellId,
                damage=damage,resourceDamage=resource,elementalProfile=profile,
                absorptionMagicka=require('scripts.Requiem.spell_absorption').value(
                    state.spellId,state.empowered,state.castSource)*interval/cfg.duration,
                hitPos=actor.position,
            })
    end)
end

local function equipmentVisualId(key)
    return EQUIPMENT_VFX_ID..'_'..key
end

local function clearEquipment(key)
    if key then
        if equipmentVisual[key] then pcall(animation.removeVfx,self,equipmentVisualId(key)) end
        equipped[key],equipmentVisual[key]=nil,nil
        for id,receipt in pairs(pendingTransfers) do
            if receipt.sourceKey==key then pendingTransfers[id]=nil end
        end
        return
    end
    for sourceKey in pairs(equipped) do clearEquipment(sourceKey) end
    pendingTransfers,transferOrder={},{}
end

local function equipmentVfx(key,profile)
    if profile.wearerVisual==false then
        if equipmentVisual[key] then pcall(animation.removeVfx,self,equipmentVisualId(key)) end
        equipmentVisual[key]=nil
        return
    end
    if equipmentVisual[key] then return end
    local effect=core.magic.effects.records[profile.effect]
    local ok,asset=pcall(types.Static.record,effect and effect.hitStatic)
    if ok and asset and asset.model then
        local success=pcall(animation.addVfx,self,asset.model,
            {loop=true,vfxId=equipmentVisualId(key),particleTextureOverride=tostring(effect.particle or '')})
        if success then equipmentVisual[key]=true end
    end
end

local function emitEquipment(interval)
    if not canWearAura then return end
    local providers=equipmentSources.list(self)
    local present={}
    for _,provider in ipairs(providers) do
        local fresh,profile=provider.source,provider.profile
        local key=fresh.key
        present[key]=true
        local source=equipped[key]
        if not source or source.item~=fresh.item or source.slot~=fresh.slot
            or source.cell~=self.cell then
            clearEquipment(key)
            sequence=sequence+1
            source=fresh
            source.sequence,source.tick,source.cell=sequence,0,self.cell
            equipped[key]=source
        end
        equipmentVfx(key,profile)
    end
    for key in pairs(equipped) do
        if not present[key] then clearEquipment(key) end
    end
    if #providers==0 then return end
    for _,provider in ipairs(providers) do
        local source=equipped[provider.source.key]
        source.tick=source.tick+1
    end
    -- One spatial/hostility scan serves every independent equipped provider.
    eachTarget(cfg.radiusFeet*feet,function(actor,targetKey)
        for _,provider in ipairs(providers) do
            local profile=provider.profile
            local source=equipped[provider.source.key]
            local hitId=string.format('equip-cloak:%s:%d:%d:%s',tostring(self.object.id),
                source.sequence,source.tick,targetKey)
            if profile.transferResource=='health' then
                pendingTransfers[hitId]={victim=actor,spellId=profile.hitSpellId,
                    sourceKey=source.key,sourceItem=source.item,sourceSlot=source.slot,
                    sourceSequence=source.sequence,sourceCell=source.cell,
                    expires=elapsedClock+equipmentCfg.receiptTtl}
                transferOrder[#transferOrder+1]=hitId
                while #transferOrder>equipmentCfg.recentReceiptLimit do
                    pendingTransfers[table.remove(transferOrder,1)]=nil
                end
            end
            actor:sendEvent('RequiemElementalStreamHit',{hitId=hitId,attacker=self.object,
                spellId=profile.hitSpellId,damage=profile.healthDps*interval,
                resourceDamage=0,absorptionMagicka=0,hitPos=actor.position})
        end
    end)
end

local function acceptHealthTransfer(data)
    if not duels.permission(self,'magic') then return false end
    if type(data)~='table' or data.reflected or types.Actor.isDead(self) then return false end
    local receipt=pendingTransfers[data.hitId]
    local source=receipt and equipped[receipt.sourceKey]
    local profile=receipt and equipmentCfg.profiles[receipt.sourceKey]
    if not receipt or receipt.victim~=data.victim or receipt.spellId~=data.spellId
        or receipt.expires<elapsedClock or not data.victim or not data.victim:isValid()
        or (self.cell and not self.cell:isInSameSpace(data.victim))
        or not source or not profile or profile.transferResource~='health'
        or source.item~=receipt.sourceItem or source.slot~=receipt.sourceSlot
        or source.sequence~=receipt.sourceSequence or self.cell~=receipt.sourceCell
        or not equipmentSources.validate(self,source) then return false end
    pendingTransfers[data.hitId]=nil
    return true
end

local function applied(spellId,empowered,castSource)
    if not duels.permission(self,'magic') then return false end
    local def=cfg.spells[spellId]
    if not def then return false end
    local source,valid=effectSource(spellId,castSource)
    if not valid or (source and empowered==true) then return false end
    if state then clear('replace',false) end
    sequence=sequence+1
    state={spellId=spellId,element=def.element,empowered=empowered==true,
        castSource=source,remaining=cfg.duration,accumulator=0,tick=0,
        sequence=sequence,sourceGrace=.5}
    showVisual()
    print(string.format('[Requiem:Cloak] START | spell=%s | empowered=%s | duration=%.2f | radius=%.1fft | tick=%.2fs',
        spellId,tostring(state.empowered),state.remaining,cfg.radiusFeet,cfg.tickInterval))
    return true
end

local function update(dt)
    if not canWearAura and not state then return end
    if core.isWorldPaused and core.isWorldPaused() then return end
    local elapsedDt=math.max(0,tonumber(dt) or 0)
    elapsedClock=elapsedClock+elapsedDt
    if types.Actor.isDead(self) then
        clear('death',true)
        if next(equipped) or next(equipmentVisual) or next(pendingTransfers) then clearEquipment() end
        equipmentAccumulator=0
        return
    end
    for key,source in pairs(equipped) do
        if source.cell~=self.cell then clearEquipment(key) end
    end
    local equipmentInterval=math.max(.01,tonumber(cfg.tickInterval) or .25)
    local magicAllowed=duels.permission(self,'magic')
    if not magicAllowed then
        -- Suspend combat emission only. Passive equipment/racial effects and
        -- the timed source's native lifetime retain their existing owners.
        removeVisual();clearEquipment();equipmentAccumulator=0
    else
        equipmentAccumulator=math.min(equipmentAccumulator+elapsedDt,
            equipmentInterval*equipmentCfg.maxCatchupTicks)
        while equipmentAccumulator+1e-9>=equipmentInterval do
            equipmentAccumulator=math.max(0,equipmentAccumulator-equipmentInterval)
            emitEquipment(equipmentInterval)
        end
    end
    while #transferOrder>0 do
        local id=transferOrder[1]
        local entry=pendingTransfers[id]
        if entry and entry.expires>=elapsedClock then break end
        pendingTransfers[id]=nil;table.remove(transferOrder,1)
    end
    if not state then return end
    if not activeEntry(state.spellId) then
        state.sourceGrace=math.max(0,(state.sourceGrace or 0)-math.max(0,tonumber(dt) or 0))
        if state.sourceGrace<=0 then clear('dispel-or-expiry',false) end
        return
    end
    state.sourceGrace=0
    local elapsed=math.min(math.max(0,tonumber(dt) or 0),state.remaining)
    state.remaining=state.remaining-elapsed
    if not magicAllowed then
        state.accumulator=0 -- Never release stored duel-time damage afterward.
        if state.remaining<=0 then clear('expiry',true) end
        return
    end
    showVisual()
    state.accumulator=state.accumulator+elapsed
    local interval=math.max(.01,tonumber(cfg.tickInterval) or .25)
    while state.accumulator+1e-9>=interval and state do
        state.accumulator=math.max(0,state.accumulator-interval)
        tick(interval)
    end
    if state and state.remaining<=0 then clear('expiry',true) end
end

local function load(saved)
    removeVisual()
    clearEquipment()
    equipmentAccumulator,elapsedClock=0,0
    state=nil
    sequence=math.max(0,tonumber(saved and saved.sequence) or 0)+1
    local entry=saved and saved.state
    if type(entry)=='table' and cfg.spells[entry.spellId]
        and (tonumber(entry.remaining) or 0)>0 then
        local source,valid=effectSource(entry.spellId,entry.castSource)
        if not valid or (source and entry.empowered==true) then return end
        state={spellId=entry.spellId,element=cfg.spells[entry.spellId].element,
            empowered=entry.empowered==true,castSource=source,
            remaining=math.min(cfg.duration,entry.remaining),
            accumulator=math.max(0,tonumber(entry.accumulator) or 0),
            tick=math.max(0,tonumber(entry.tick) or 0),
            sequence=math.max(0,tonumber(entry.sequence) or sequence),
            sourceGrace=.5}
        showVisual()
    end
end

local function cast(spellId,empowered)
    local profile=require('scripts.Requiem.spell_cast_profiles').get(spellId)
    if not cfg.spells[spellId] or not profile or not duels.permission(self,'magic') then return false end
    local active=types.Actor.activeSpells(self)
    local prior={}
    for _,entry in pairs(active) do
        if cfg.spells[entry.id] then prior[#prior+1]=entry.activeSpellId end
    end
    active:add({id=spellId,effects=profile.directEffects,caster=self.object,stackable=true,
        ignoreResistances=true,ignoreSpellAbsorption=true,ignoreReflect=true})
    for _,id in ipairs(prior) do active:remove(id) end
    return applied(spellId,empowered)
end
return {interfaceName='RequiemElementalCloak',interface={applied=applied,cast=cast,acceptHealthTransfer=acceptHealthTransfer,
    getActiveDetails=activeDetails},
    engineHandlers={onUpdate=update,onSave=function() return {state=state,sequence=sequence} end,
        onLoad=load,onInactive=function()removeVisual();clearEquipment();equipmentAccumulator=0 end}}
