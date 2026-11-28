-- Real cloak runtime and shared caster rules. The controller owns scroll
-- authentication/payment/native defensive application; applied receives its
-- committed source, and must never replay those operations on ticks or load.
local report=print
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.destructionCloaks
local scrollRules=require('scripts.Requiem.channel_scroll_rules')
local ids={'requiem_fire_cloak','requiem_frost_cloak','requiem_lightning_cloak'}
local recordIds={'requiem_scroll_fire_cloak','requiem_scroll_frost_cloak',
    'requiem_scroll_lightning_cloak'}
local defensiveEffects={'resistfrost','resistfire','resistshock'}
local branch={fire={'pyromancy','cremation','fire_mastery'},
    frost={'cryomancy','deep_freeze','frost_mastery'},
    shock={'electromancy','electrostatic_discharge','lightning_mastery'}}
for index,id in ipairs(ids) do
    local def=assert(scrollRules.byRecord(recordIds[index]))
    assert(def.spellId==id and def.school=='destruction'
        and def.destructionKind=='cloak' and def.castType=='release')
    assert(cfg.spells[id].defensiveEffect==defensiveEffects[index]
        and cfg.spells[id].defensiveBonus==10)
end
assert(cfg.duration==60 and balance.channelScrolls.effectiveSkill==25)

local vectorMeta={}
vectorMeta.__sub=function(a,b) return setmetatable({x=a.x-b.x},vectorMeta) end
vectorMeta.__index={length=function(a) return math.abs(a.x) end}
local function actor(id,x)
    return {id=id,position=setmetatable({x=x},vectorMeta),events={},
        isValid=function() return true end,
        sendEvent=function(a,name,data) a.events[#a.events+1]={name=name,data=data} end}
end
local owner=actor('owner',0);owner.object=owner
local Player={objectIsInstance=function(value)return value==owner end}
owner.type=Player
owner.cell={isInSameSpace=function() return true end}
local enemy,neutral=actor('enemy',100),actor('neutral',100)
local active,activeSerial,adds,removes={},0,0,0
setmetatable(active,{__index={
    add=function(list,entry)
        adds=adds+1;activeSerial=activeSerial+1
        entry.activeSpellId=activeSerial;list[#list+1]=entry
    end,
    remove=function(list,id)
        removes=removes+1
        for index=#list,1,-1 do
            if list[index].activeSpellId==id then table.remove(list,index) end
        end
    end,
}})
local skill,skillReads,forbidSkill,paused,dead=0,0,false,false,false
local fireBonus=0
local perks,visualAdds,visualRemoves={},0,0
local function forbidden() error('Cloak runtime replayed casting/payment/XP') end
package.loaded['openmw.self']=owner
package.loaded['openmw.types']={
    Player=Player,
    Actor={activeSpells=function() return active end,
        activeEffects=function()return {getEffect=function(_,id)
            return {magnitude=id==balance.pureBonuses.effects.fireSpellDamage.id and fireBonus or 0}
        end}end,
        objectIsInstance=function() return true end,isDead=function(a) return a==owner and dead end},
    NPC={stats={skills={destruction=function()
        skillReads=skillReads+1
        assert(not forbidSkill,'Scroll cloak read actual Destruction skill')
        return {base=skill,modified=skill+500}
    end}}},
    Static={record=function(id) return {model=id..'.nif'} end},
}
package.loaded['openmw.core']={
    isWorldPaused=function() return paused end,sendGlobalEvent=forbidden,
    magic={effects={records={fireshield={hitStatic='fire',particle='fire'},
        frostshield={hitStatic='frost',particle='frost'},
        lightningshield={hitStatic='shock',particle='shock'}}}},
}
package.loaded['openmw.animation']={
    addVfx=function() visualAdds=visualAdds+1 end,
    removeVfx=function() visualRemoves=visualRemoves+1 end,
}
package.loaded['openmw.nearby']={actors={enemy,enemy,neutral}}
package.loaded['openmw.interfaces']={
    RequiemActorPerks={isActive=function(id) return perks[id]==true end},
    RequiemThreat={getObserverState=function(a)
        return {state=a==enemy and 'COMBAT' or 'WARNING'}
    end},
    RequiemChannelScrolls={isActiveSource=forbidden,consumeRelease=forbidden},
    RequiemMagicCost={getCost=forbidden,begin=forbidden,commit=forbidden},
    SkillProgression={skillUsed=forbidden},
}
local function reloadModule()
    return dofile('scripts/Requiem/elemental_cloak_player.lua')
end
local api=reloadModule()
local function reset()
    api.engineHandlers.onInactive()
    api=reloadModule()
    for index=#active,1,-1 do table.remove(active,index) end
    enemy.events={};neutral.events={};paused=false;dead=false;perks={};fireBonus=0
end
local function source(index)
    return {kind='scroll',recordId=recordIds[index],token='already-spent-receipt',item={}}
end
local function prepareNative(id)
    -- Same native exclusive family source that the controller already owns.
    for index=#active,1,-1 do active:remove(active[index].activeSpellId) end
    active:add({id=id,remainingTime=60,defensiveEffect=cfg.spells[id].defensiveEffect,
        defensiveBonus=cfg.spells[id].defensiveBonus,effects={
            {id=id..'_selector',index=0,magnitudeThisFrame=1,durationLeft=60},
            {id=cfg.spells[id].defensiveEffect,index=1,magnitudeThisFrame=cfg.spells[id].defensiveBonus,durationLeft=60}}})
end
local function apply(index,castSource,empowered)
    prepareNative(ids[index])
    assert(api.interface.applied(ids[index],empowered or false,castSource))
end
local function update(dt) api.engineHandlers.onUpdate(dt) end
local function close(a,b) assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b)) end
local function flags(element,base,advanced,mastery)
    perks={}
    for index,value in ipairs({base,advanced,mastery}) do
        if value then perks['requiem.destruction.'..branch[element][index]]=true end
    end
end
local function expectedPayload(index,power,empowered)
    local def=cfg.spells[ids[index]]
    local scale=empowered and cfg.empoweredMagnitudeMultiplier or 1
    return def.healthDps*cfg.tickInterval*power*scale,
        (def.fatigueDps or def.magickaDps or 0)*cfg.tickInterval*power*scale
end

-- Each element uses virtual25 for every skill-dependent perk term; ordinary
-- flat mastery remains additive, and advanced Burning/control eligibility stays.
for index,id in ipairs(ids) do
    for _,actorSkill in ipairs({0,25,100,175}) do
        for _,tier in ipairs({'none','base','all'}) do
            reset();skill=actorSkill;forbidSkill=true
            local element=cfg.spells[id].element
            flags(element,tier~='none',tier=='all',tier=='all')
            local power=tier=='none' and 1 or 1+.25*25/100
            if tier=='all' then power=power+balance.destructionPerks.mastery.extraPowerPercent/100 end
            local input=source(index)
            apply(index,input)
            local state=api.engineHandlers.onSave().state
            assert(state.remaining==60 and not state.empowered
                and state.castSource.recordId==recordIds[index])
            assert(state.castSource.token==nil and state.castSource.item==nil)
            input.recordId='caller-mutated-identity'
            local beforeReads=skillReads
            update(.25)
            assert(skillReads==beforeReads and #enemy.events==1 and #neutral.events==0)
            local hit=enemy.events[1]
            local damage,resource=expectedPayload(index,power)
            assert(hit.name=='RequiemElementalStreamHit' and hit.data.spellId==id..'_cloak')
            close(hit.data.damage,damage);close(hit.data.resourceDamage,resource)
            assert(hit.data.elementalProfile.baseSkill==25
                and hit.data.elementalProfile.advanced==(tier=='all')
                and hit.data.elementalProfile.mastery==(tier=='all'))
            assert(active[1].defensiveEffect==defensiveEffects[index]
                and active[1].defensiveBonus==10 and active[1].remainingTime==60)
            local remaining,ticks,visuals=state.remaining,state.tick,visualAdds
            local details=assert(api.interface.getActiveDetails(id,active[1].activeSpellId))
            close(details.healthDps*cfg.tickInterval,hit.data.damage)
            close((details.fatigueDps or details.magickaDps or 0)*cfg.tickInterval,hit.data.resourceDamage)
            assert(details.resistance==10 and state.remaining==remaining and state.tick==ticks
                and visualAdds==visuals and #enemy.events==1,'Reading details advanced the aura')
            if cfg.spells[id].element=='fire' and tier=='all' and balance.destructionStreams.burningEnabled then
                close(details.burnDps,cfg.spells[id].burnDps*power)
                assert(details.burnDuration==cfg.spells[id].burnDuration)
            else assert(details.burnDps==nil)end
        end
    end
end

-- Ordinary/empowered previews follow the next actual tick, including live
-- equipment and perk changes. They never start an aura or adopt another row.
for index,id in ipairs(ids)do
    for _,empowered in ipairs({false,true})do
        reset();forbidSkill=false;skill=100
        prepareNative(id)
        assert(api.interface.getActiveDetails(id,active[1].activeSpellId)==nil)
        apply(index,nil,empowered)
        flags(cfg.spells[id].element,true,true,true);fireBonus=37.5
        local details=assert(api.interface.getActiveDetails(id,active[1].activeSpellId))
        assert(api.interface.getActiveDetails(id,'different-source')==nil)
        assert(api.interface.getActiveDetails(ids[index%#ids+1],active[1].activeSpellId)==nil)
        local nativeAdds,nativeRemoves=adds,removes
        update(cfg.tickInterval)
        local hit=enemy.events[1].data
        close(details.healthDps*cfg.tickInterval,hit.damage)
        close((details.fatigueDps or details.magickaDps or 0)*cfg.tickInterval,hit.resourceDamage)
        local power=1+100*balance.destructionPerks.elementalPowerPerBaseSkillPercent/100
            +balance.destructionPerks.mastery.extraPowerPercent/100
        local scale=empowered and cfg.empoweredMagnitudeMultiplier or 1
        local equipment=cfg.spells[id].element=='fire' and 1.375 or 1
        close(details.healthDps,cfg.spells[id].healthDps*scale*power*equipment)
        assert(details.resistance==10 and adds==nativeAdds and removes==nativeRemoves)
        if cfg.spells[id].element=='fire' then
            close(details.burnDps,cfg.spells[id].burnDps*scale*power*equipment)
        end
        active[1].effects[2].magnitudeThisFrame=7.5
        assert(api.interface.getActiveDetails(id,active[1].activeSpellId).resistance==7.5,
            'Use the exact native source, not the configured default or an aggregate')
        details.healthDps=-100
        flags(cfg.spells[id].element,false,false,false);fireBonus=0
        details=api.interface.getActiveDetails(id,active[1].activeSpellId)
        close(details.healthDps,cfg.spells[id].healthDps*scale)
        assert(details.burnDps==nil)
        active:remove(active[1].activeSpellId)
        assert(api.interface.getActiveDetails(id,activeSerial)==nil)
    end
end

-- Ongoing flat perks retain their existing live behavior, while their numeric
-- skill input stays25 even after the receipt has been closed by its provider.
reset();forbidSkill=true;flags('fire',true,false,false);apply(1,source(1));update(.25)
local first=enemy.events[1].data.damage
flags('fire',true,true,true);update(.25)
assert(enemy.events[2].data.damage>first and enemy.events[2].data.elementalProfile.baseSkill==25)

-- Current load keeps remaining lifetime/tick identity/scaling without source
-- creation, payment, XP, receipt authentication or any native add/remove.
for index,id in ipairs(ids) do
    reset();forbidSkill=true;skill=175;flags(cfg.spells[id].element,true,true,true)
    apply(index,source(index));update(.4)
    local saved=api.engineHandlers.onSave()
    local remaining,accumulator,ticks=saved.state.remaining,saved.state.accumulator,saved.state.tick
    local nativeAdds,nativeRemoves=adds,removes
    local beforeDetails=api.interface.getActiveDetails(id,active[1].activeSpellId)
    local beforeReads=skillReads
    api.engineHandlers.onInactive();api=reloadModule();api.engineHandlers.onLoad(saved)
    local state=api.engineHandlers.onSave().state
    assert(adds==nativeAdds and removes==nativeRemoves and skillReads==beforeReads)
    assert(state.castSource.recordId==recordIds[index] and state.remaining==remaining
        and state.accumulator==accumulator and state.tick==ticks)
    local afterDetails=api.interface.getActiveDetails(id,active[1].activeSpellId)
    close(afterDetails.healthDps,beforeDetails.healthDps)
    assert(afterDetails.resistance==beforeDetails.resistance and adds==nativeAdds and removes==nativeRemoves)
    update(.1)
    assert(#enemy.events==2 and enemy.events[2].data.elementalProfile.baseSkill==25)
    assert(enemy.events[2].data.hitId~=enemy.events[1].data.hitId)
    close(api.engineHandlers.onSave().state.remaining,59.5)
    active:remove(active[1].activeSpellId);update(.25)
    assert(not api.engineHandlers.onSave().state,'Dispel retained scroll offense')
end

-- Turning off new scroll casting does not convert a saved owned effect into a
-- real-skill spell or discard its authenticated scaling identity.
reset();forbidSkill=true;flags('fire',true,false,false);apply(1,source(1));update(.25)
local saved=api.engineHandlers.onSave()
local enabled=balance.channelScrolls.enabled;balance.channelScrolls.enabled=false
api=reloadModule();api.engineHandlers.onLoad(saved);update(.25)
assert(enemy.events[2].data.elementalProfile.baseSkill==25)
balance.channelScrolls.enabled=enabled

-- Recast replaces one aura, expiry removes the native defensive source, pause
-- does not spend lifetime, and death clears both offense and defense.
reset();forbidSkill=true;apply(1,source(1));update(.25)
local oldSequence=api.engineHandlers.onSave().state.sequence
apply(2,source(2));update(.25)
assert(api.engineHandlers.onSave().state.sequence==oldSequence+1 and #active==1)
assert(enemy.events[2].data.spellId==ids[2]..'_cloak')
paused=true;update(20);assert(api.engineHandlers.onSave().state.remaining==59.75)
paused=false;update(59.75)
assert(not api.engineHandlers.onSave().state and #active==0)
apply(3,source(3));dead=true;update(.25)
assert(not api.engineHandlers.onSave().state and #active==0)

-- Keep the existing load grace while native ActiveSpells finishes restoring.
-- Waiting does not consume/add aura lifetime or emit offensive ticks.
reset();forbidSkill=true
assert(api.interface.applied(ids[1],false,source(1)))
update(.25);saved=api.engineHandlers.onSave()
assert(saved.state.sourceGrace==.25)
api=reloadModule();api.engineHandlers.onLoad(saved);update(.25)
assert(api.engineHandlers.onSave().state.sourceGrace==.25
    and api.engineHandlers.onSave().state.remaining==saved.state.remaining
    and #enemy.events==0)
update(.25)
assert(not api.engineHandlers.onSave().state)

-- Incorrect sources/scroll empowerment cannot replace a valid ongoing aura.
reset();forbidSkill=true;apply(1,source(1))
local token=api.engineHandlers.onSave().state.sequence
for _,invalid in ipairs({{kind='spell',recordId=recordIds[1]},
    {kind='scroll',recordId='missing'},source(2),{kind='scroll'},true}) do
    assert(not api.interface.applied(ids[1],false,invalid))
    assert(api.engineHandlers.onSave().state.sequence==token)
end
assert(not api.interface.applied(ids[1],true,source(1)))
saved=api.engineHandlers.onSave();saved.state.castSource={kind='scroll',recordId='missing'}
local beforeAdds,beforeRemoves=adds,removes
api=reloadModule();api.engineHandlers.onLoad(saved)
assert(not api.engineHandlers.onSave().state and adds==beforeAdds and removes==beforeRemoves)

-- Ordinary cloaks keep real base skill and ordinary empowerment; modified
-- school stats remain irrelevant to the existing perk formula.
for _,actorSkill in ipairs({0,25,100,175}) do
    reset();forbidSkill=false;skill=actorSkill;flags('frost',true,true,true)
    apply(2,nil,true)
    local beforeReads=skillReads;update(.25)
    assert(skillReads==beforeReads+1 and not api.engineHandlers.onSave().state.castSource)
    local power=1+(.25*math.min(100,actorSkill)
        +balance.destructionPerks.mastery.extraPowerPercent)/100
    local damage,resource=expectedPayload(2,power,true)
    close(enemy.events[1].data.damage,damage);close(enemy.events[1].data.resourceDamage,resource)
    assert(enemy.events[1].data.elementalProfile.baseSkill==math.min(100,actorSkill))
end
assert(visualAdds>0 and visualRemoves>0)
report('PASS: three scroll Cloaks use virtual25/current flat perks; 60s/+10 defense; ordinary real skill; saved identity/ticks/lifetime; no payment/XP replay; replacement, expiry, Dispel and death')
