-- Actual maintained provider. Native effects/animation and current held
-- receipt authority are modeled; payment/controller have separate models.
local report=print
local balance=require('scripts.Requiem.balance_config')
local scrollRules=require('scripts.Requiem.channel_scroll_rules')
local categories={'life','key','enchantment','container','ingredient','ore',
    'objects','undead','daedra','construct','presence'}
local definitions,legacy={},{}
for index,category in ipairs(categories)do
    local spell=category=='life' and balance.detectLife
        or balance.detectObjects[category] or balance.detection.spells[category]
    local def=assert(scrollRules.byRecord('requiem_scroll_detect_'..category))
    assert(def.spellId==spell.spellId and def.castType=='channel'
        and def.school=='mysticism' and def.detectionKind==category)
    local short=index<=4
    definitions[#definitions+1]={source=def,spell=spell,provider=short and category or spell.spellId,
        effect=spell.channelEffectId,passive=spell.effectId,legacy=short}
    if short then legacy[spell.spellId]=true end
    assert(spell.rangeFeet==150 and spell.magickaPerSecond>0)
end
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local magnitudes={levitate=5,waterwalking=3,waterbreathing=7}
local baseline={levitate=5,waterwalking=3,waterbreathing=7}
for index,def in ipairs(definitions)do
    magnitudes[def.effect]=0
    baseline[def.passive]=100+index
    magnitudes[def.passive]=baseline[def.passive]
end
local magicka={current=0}
local skill,skillReads=0,0
local moving,dead,paused=true,false,false
local stance,selected=0,nil
local animation,animationFailure=false,nil
local failEffect=false
local statReads,costReads,selectionReads,noise,xp,starts,stops=0,0,0,0,0,0,0
local authorityReads,serial=0,0
local receipt
local forbidExpense=true
local stoppedIds={}
local effectDeltas={}
local effects={getEffect=function(_,id)return {magnitude=magnitudes[id] or 0}end,
    modify=function(_,amount,id)
        if failEffect then error('native effect modification unavailable')end
        effectDeltas[#effectDeltas+1]={id=id,amount=amount}
        magnitudes[id]=(magnitudes[id] or 0)+amount
    end}
local Actor={STANCE={Nothing=0,Spell=1,Weapon=2},
    activeEffects=function()return effects end,
    canMove=function()return moving end,isDead=function()return dead end,
    getStance=function()return stance end,
    getSelectedSpell=function()
        selectionReads=selectionReads+1
        assert(not forbidExpense,'scroll queried learned/selected spell')
        return selected and {id=selected}
    end,
    stats={dynamic={magicka=function()
        statReads=statReads+1
        assert(not forbidExpense,'scroll queried Magicka')
        return magicka
    end}}}
local function schoolStat()
    skillReads=skillReads+1
    error('fixed Detect range must never read actual magic-school skill '..skill)
end
package.loaded['openmw.types']={Actor=Actor,NPC={stats={skills={
    mysticism=schoolStat,alteration=schoolStat}}}}
package.loaded['openmw.self']={object={},cell={hasWater=false},position={z=0}}
package.loaded['openmw.core']={isWorldPaused=function()return paused end,
    l10n=function()return function(k)return k end end}
package.loaded['openmw.camera']={}
package.loaded['openmw.nearby']={}
package.loaded['openmw.util']={}
package.loaded['openmw.ui']={showMessage=function()end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
package.loaded['scripts.Requiem.casting_vfx']={release=function()end,start=function()end,
    maintainHands=function()end,stop=function()end}
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function(id,rate)
    costReads=costReads+1
    assert(not forbidExpense,'scroll queried ordinary spell cost')
    return rate*(legacy[id] and 1 or .45)
end}
package.loaded['scripts.Requiem.stream_channel']={reset=function()end,
    start=function()error('Detection must not start damage transport')end,
    update=function()error('Detection must not tick damage transport')end,
    stop=function()error('Detection must not stop damage transport')end,
    save=function()return {pending=false}end,hit=function()end}
local function unexpected()error('provider replayed payment/refund/casting authority')end
local function activeSource(source)
    authorityReads=authorityReads+1
    return receipt and receipt.held and source.kind=='scroll'
        and source.token==receipt.token and source.recordId==receipt.recordId
        and stance~=Actor.STANCE.Weapon or false
end
local I={RequiemChannelScrolls={isActiveSource=activeSource,
    confirmActivated=unexpected,requestActivation=unexpected,
    consumeRelease=unexpected,cancel=unexpected,finish=unexpected},
    RequiemChannelAnimation={
        start=function(profile,_,prepared,mode)
            assert(profile=='detect' and mode==nil,'Detect scroll must remain normal')
            if animationFailure=='throw' then error('animation API unavailable')end
            if animationFailure=='reject' then return false end
            animation=true;starts=starts+1;return true
        end,
        stop=function()animation=false end,isActive=function()return animation end},
    RequiemSpellNoise={emitCast=function(_,empowered)
        assert(not empowered);noise=noise+1
    end},
    RequiemCastingController={channelStopped=function(id,reason)
        stops=stops+1;stoppedIds[#stoppedIds+1]={id=id,reason=reason}
    end},
    RequiemMovement={refresh=function()end},
    RequiemThreat={isInCombat=function()return false end,isEngineCombat=function()return false end},
    SkillProgression={skillUsed=function()xp=xp+1 end}}
package.loaded['openmw.interfaces']=I
local provider=dofile('scripts/Requiem/detect_channel_player.lua')
local api=provider.interface
local function cleanEffects()
    for _,def in ipairs(definitions)do near(magnitudes[def.effect],0)end
    for id,value in pairs(baseline)do near(magnitudes[id],value)end
end
local function inactive()
    assert(not api.isActive() and not animation)
    cleanEffects()
end
local function noExpense()
    assert(statReads==0 and costReads==0 and selectionReads==0 and skillReads==0 and xp==0)
    near(magicka.current,0)
end
local function sourceFor(def)
    serial=serial+1
    receipt={held=true,token=serial,recordId=def.source.recordId,phase='active',copies=0}
    -- Native selected scroll is gone after paying the last copy; the held
    -- receipt owns the source and Nothing stance exception.
    selected=nil;stance=Actor.STANCE.Nothing
    return {kind='scroll',token=receipt.token,recordId=receipt.recordId}
end
local function start(def,source,reason)
    return api.setExternalActive(true,reason or 'channel-prepared',def.provider,
        {castSource=source,empowered=true})
end
assert(not api.canStart('unknown'))
assert(not api.setExternalActive(true,'channel-prepared','unknown'))
for _,def in ipairs(definitions)do
    assert(api.canStart(def.provider))
    for _,actualSkill in ipairs({0,25,100,175})do
        skill=actualSkill
        for _,reason in ipairs({'channel-prepared','ossc-quickcast'})do
            for _,fps in ipairs({30,60,144})do
                local source=sourceFor(def)
                local beforeNoise,beforeStops,beforeDeltas=noise,stops,#effectDeltas
                assert(start(def,source,reason))
                assert(api.isActive() and api.getProvider()==def.provider)
                near(magnitudes[def.effect],150)
                assert(#effectDeltas==beforeDeltas+1 and effectDeltas[#effectDeltas].id==def.effect)
                near(effectDeltas[#effectDeltas].amount,150)
                assert(api.getMovementProfile()==nil)
                for _=1,fps do provider.engineHandlers.onUpdate(1/fps)end
                assert(api.isActive() and animation)
                near(magnitudes[def.effect],150)
                assert(#effectDeltas==beforeDeltas+1,'held effect was stacked or reapplied')
                assert(noise-beforeNoise==(def.legacy and 0 or 1),'existing Detect noise changed')
                api.setExternalActive(false,'release',def.provider)
                inactive();noExpense()
                assert(#effectDeltas==beforeDeltas+2 and effectDeltas[#effectDeltas].id==def.effect)
                near(effectDeltas[#effectDeltas].amount,-150)
                assert(stops==beforeStops+1 and stoppedIds[#stoppedIds].id==def.spell.spellId)
            end
        end
    end
end
report('PASS: all eleven actual held Detect providers at skills0/25/100/175 and30/60/144FPS; legacy aliases/full IDs; fixed150ft, last-copy Nothing, zero Magicka/skill/selection/payment reads, no XP/empowerment, existing noise')

-- A declared record supplies no casting authority on its own. Validate both
-- its exact spell mapping and the current held receipt before changing effects.
for _,def in ipairs(definitions)do
    local source=sourceFor(def)
    local beforeStarts,beforeNoise=starts,noise
    for _,other in ipairs(definitions)do
        if other~=def then assert(not start(other,source));inactive()end
    end
    for _,candidate in ipairs({
        {kind='spell',token=source.token,recordId=source.recordId},
        {kind='scroll',token='forged',recordId=source.recordId},
        {kind='scroll',token=source.token,recordId='unknown'},
        {kind='scroll',token=source.token,recordId=source.recordId:upper()},
        {kind='scroll',token=source.token,recordId=balance.channelScrolls.jump.recordId},
        'malformed',
    })do assert(not start(def,candidate));inactive()end
    local authority=I.RequiemChannelScrolls
    I.RequiemChannelScrolls=nil;assert(not start(def,source));inactive()
    I.RequiemChannelScrolls={};assert(not start(def,source));inactive()
    I.RequiemChannelScrolls={isActiveSource=function()error('authority unavailable')end}
    assert(not start(def,source));inactive()
    I.RequiemChannelScrolls={isActiveSource=function()return 1 end}
    assert(not start(def,source));inactive();I.RequiemChannelScrolls=authority
    balance.channelScrolls.enabled=false;assert(not start(def,source));inactive()
    balance.channelScrolls.enabled=true
    def.source.castType='release';assert(not start(def,source));inactive()
    def.source.castType='channel'
    failEffect=true;assert(not start(def,source));inactive();failEffect=false
    moving=false;assert(not start(def,source));inactive();moving=true
    assert(starts==beforeStarts and noise==beforeNoise)
    for _,failure in ipairs({'reject','throw','missing'})do
        local nativeAnimation=I.RequiemChannelAnimation
        if failure=='missing' then I.RequiemChannelAnimation=nil
        else animationFailure=failure end
        local beforeStops=stops
        assert(not start(def,source));inactive()
        assert(stops==beforeStops+1 and stoppedIds[#stoppedIds].id==def.spell.spellId)
        I.RequiemChannelAnimation=nativeAnimation;animationFailure=nil
    end
end
inactive();noExpense()
report('PASS: eleven exact record/spell/current-source guards; cross-map/forgery/API/feature/effect/animation failure before activation; canonical controller cleanup for legacy and generic scrolls')

-- After activation the provider owns a detached source snapshot. It must stop
-- promptly on loss of that receipt/animation/movement/death and on current load,
-- with no source/payment replay or change to independent passive effects.
for _,def in ipairs(definitions)do
    local source=sourceFor(def)
    assert(start(def,source))
    source.token='external-mutation';source.recordId='external-mutation'
    provider.engineHandlers.onUpdate(.1);assert(api.isActive())
    api.setExternalActive(false,'release');inactive()
    for _,failure in ipairs({'release','new-source','weapon','death','movement',
        'animation','animation-api','animation-throws','authority-api','disabled'})do
        source=sourceFor(def);assert(start(def,source))
        local animationApi,authority=I.RequiemChannelAnimation,I.RequiemChannelScrolls
        if failure=='release' then receipt.held=false
        elseif failure=='new-source' then receipt.token=receipt.token+1
        elseif failure=='weapon' then stance=Actor.STANCE.Weapon
        elseif failure=='death' then dead=true
        elseif failure=='movement' then moving=false
        elseif failure=='animation' then animation=false
        elseif failure=='animation-api' then I.RequiemChannelAnimation=nil
        elseif failure=='animation-throws' then I.RequiemChannelAnimation={
            isActive=function()error('animation state unavailable')end,stop=animationApi.stop}
        elseif failure=='authority-api' then I.RequiemChannelScrolls=nil
        elseif failure=='disabled' then balance.magicCasting.enabled=false end
        local beforeStops=stops
        provider.engineHandlers.onUpdate(.1)
        I.RequiemChannelAnimation=animationApi;I.RequiemChannelScrolls=authority
        -- The native animation service may disappear while holding; its fake
        -- local flag is presentation-only and the real service owns teardown.
        animation=false
        inactive()
        assert(stops==beforeStops+1 and stoppedIds[#stoppedIds].id==def.spell.spellId)
        dead=false;moving=true;balance.magicCasting.enabled=true;stance=Actor.STANCE.Nothing
    end
    source=sourceFor(def);assert(start(def,source))
    paused=true;receipt.held=false;local beforeReads=authorityReads
    provider.engineHandlers.onUpdate(100)
    assert(api.isActive() and authorityReads==beforeReads)
    paused=false;provider.engineHandlers.onUpdate(.1);inactive()
    source=sourceFor(def);assert(start(def,source))
    provider.engineHandlers.onInactive();inactive()
    source=sourceFor(def);assert(start(def,source))
    local saved=provider.engineHandlers.onSave()
    assert(saved.castSource==nil and saved.nativeEffectId==nil and saved.applied==nil)
    local beforeReads=authorityReads
    -- Fresh PLAYER script instance restores the engine's saved modifiers;
    -- this current implementation removes its dedicated hold, never resumes.
    provider=dofile('scripts/Requiem/detect_channel_player.lua');api=provider.interface
    provider.engineHandlers.onLoad(saved);animation=false;inactive()
    provider.engineHandlers.onUpdate(1)
    assert(authorityReads==beforeReads)
end
noExpense()
report('PASS: detached source; release/stale receipt/weapon/death/movement/animation/API/disable/pause/inactive/current-load cleanup; independent passive and native movement effects preserved; no authority replay')

-- Provider replacement can cancel the incoming receipt through its controller
-- callback. Reauthenticate before applying a new effect/presentation owner.
local first,second=definitions[1],definitions[7]
local source=sourceFor(first);assert(start(first,source))
local stoppedCallback=I.RequiemCastingController.channelStopped
source=sourceFor(second)
I.RequiemCastingController.channelStopped=function(id,reason)
    stoppedCallback(id,reason);receipt.held=false
end
local beforeStarts,beforeNoise=starts,noise
assert(not start(second,source));inactive()
assert(starts==beforeStarts and noise==beforeNoise)
I.RequiemCastingController.channelStopped=stoppedCallback
source=sourceFor(first);assert(start(first,source))
source=sourceFor(second);assert(start(second,source))
near(magnitudes[first.effect],0);near(magnitudes[second.effect],150)
api.setExternalActive(false,'release');inactive();noExpense()

-- Existing eleven ordinary detectors retain payment, selection, magnitude,
-- fractional upkeep and legacy animation/noise/callback semantics.
forbidExpense=false
for _,def in ipairs(definitions)do
    receipt=nil;selected=def.spell.spellId;stance=Actor.STANCE.Spell
    magicka.current=0
    assert(not api.setExternalActive(true,'channel-prepared',def.provider));inactive()
    magicka.current=1000;local beforeNoise,beforeStops=noise,stops
    assert(api.setExternalActive(true,'channel-prepared',def.provider))
    near(magnitudes[def.effect],150)
    provider.engineHandlers.onUpdate(1)
    near(magicka.current,1000-def.spell.magickaPerSecond*(def.legacy and 1 or .45))
    assert(noise-beforeNoise==(def.legacy and 0 or 1))
    selected='other';provider.engineHandlers.onUpdate(.1);inactive()
    assert(stops-beforeStops==(def.legacy and 0 or 1))
    selected=def.spell.spellId;magicka.current=1000;animationFailure='reject'
    local started=api.setExternalActive(true,'channel-prepared',def.provider)
    assert(started==def.legacy,'ordinary legacy animation policy changed')
    if started then
        provider.engineHandlers.onUpdate(.1);assert(api.isActive())
        api.setExternalActive(false,'release')
    end
    animationFailure=nil;inactive()
end
assert(statReads>0 and costReads>0 and selectionReads>0 and skillReads==0 and xp==0)
cleanEffects()
report('PASS: switch-time reauthentication prevents canceled effects; ordinary eleven Detect spell upkeep/selection/noise/magnitude and legacy animation policy preserved')
