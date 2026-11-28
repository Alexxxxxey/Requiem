-- Actual Self healing provider, shared caster power and target-owned Aura.
-- Native marker lifetime/animation are modeled; release/payment/native Cure
-- dispatch is exercised by the separate controller integration model.
local report=print
local balance=require('scripts.Requiem.balance_config')
local scrollRules=require('scripts.Requiem.channel_scroll_rules')
local cfg=balance.restorationHealing
local aura1,aura2=cfg.healingAura1,cfg.healingAura2
local selfDefs,touchDefs={},{}
for _,def in ipairs(scrollRules.definitions())do
    if def.school=='restoration' and def.restorationKind~='panacea' then
        assert(def.castType=='release')
        local list=def.restorationTarget=='self' and selfDefs or touchDefs
        assert(scrollRules.restorationDefinition(def.spellId,
            {kind='scroll',recordId=def.recordId},def.restorationTarget)==def)
        list[#list+1]=def
    end
end
assert(#selfDefs==5 and #touchDefs==4 and cfg.healSelf2.restoreHealth==40)
assert(aura1.healthPerSecond==.2 and aura1.durationSeconds==1200)
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local paused,forbidSkill=false,true
local skillReads,authorityReads,nativeAdds,nativeRemoves,impacts=0,0,0,0,0
local serial,receipt=0,nil
local function forbidden()error('healing runtime replayed payment/Magicka/XP/hostile delivery')end
local actorSerial=0
local function actor(kind,category)
    actorSerial=actorSerial+1
    local a={id='actor-'..actorSerial,recordId='actor-'..actorSerial,
        kind=kind or 'player',category=category or 'living',valid=true,
        baseSkill=100,perks={},health={current=100,base=1000,modifier=0},
        fatigue={current=100,base=1000,modifier=0},active={}}
    a.object=a
    function a:isValid()return self.valid end
    local methods={
        add=function(list,data)
            nativeAdds=nativeAdds+1
            list[#list+1]={id=data.id,activeSpellId=nativeAdds,remainingTime=data.duration or 1200}
            return nativeAdds
        end,
        remove=function(list,id)
            nativeRemoves=nativeRemoves+1
            for i=#list,1,-1 do if list[i].activeSpellId==id then table.remove(list,i);return end end
            error('native source removed twice')
        end,
    }
    setmetatable(a.active,{__index=methods})
    return a
end
local caster=actor()
local types={}
types.Player={objectIsInstance=function(a)return a.kind=='player'end}
types.NPC={objectIsInstance=function(a)return a.kind=='player' or a.kind=='npc'end,
    record=function(a)return {class=a.category=='undead' and 'vampire' or 'commoner'}end,
    stats={skills={restoration=function(a)
        skillReads=skillReads+1
        assert(not forbidSkill,'scroll or loaded Aura read actor Restoration')
        return {base=a.baseSkill,modified=a.baseSkill+500}
    end}}}
types.Creature={TYPE={Undead=1,Daedra=2,Humanoid=3},
    objectIsInstance=function(a)return a.kind=='creature'end,
    record=function(a)return {type=a.category=='undead' and 1 or a.category=='daedra' and 2 or 0,
        model=a.category=='construct' and 'r/g_centurionspider.nif' or ''}end}
types.Actor={isDead=function(a)return a.dead==true end,
    activeSpells=function(a)return a.active end,
    activeEffects=function(a)return {getEffect=function(_,id)
        return {magnitude=id=='vampirism' and a.category=='undead' and 1 or 0}
    end}end,
    spells=function()return {}end,
    stats={dynamic={health=function(a)return a.health end,fatigue=function(a)return a.fatigue end,
        magicka=forbidden}}}
types.Static={record=function(id)return {model=id..'.nif'}end}
package.loaded['openmw.types']=types
package.loaded['openmw.self']=caster
package.loaded['openmw.core']={isWorldPaused=function()return paused end,
    sendGlobalEvent=forbidden,
    magic={effects={records={restorehealth={hitStatic='heal',particle='heal.dds'},
        curecommondisease={hitStatic='cureCommon'},cureblightdisease={hitStatic='cureBlight'},
        curepoison={hitStatic='curePoison'}}}}}
package.loaded['openmw.animation']={addVfx=function(_,_,options)
    if not options.loop then impacts=impacts+1 end
end,removeVfx=function()end}
package.loaded['scripts.Requiem.debug_log']={print=function()end}
local function activeSource(source)
    authorityReads=authorityReads+1
    assert(not receipt or receipt.phase~='consumed','applied/tick/load rechecked consumed receipt')
    return receipt and receipt.current and receipt.phase=='paid'
        and source.kind=='scroll' and source.recordId==receipt.recordId and source.token==receipt.token or false
end
local I={RequiemActorPerks={isActive=function(id)return caster.perks[id]==true end},
    RequiemChannelScrolls={isActiveSource=activeSource,consumeRelease=forbidden,
        confirmActivated=forbidden,requestActivation=forbidden,cancel=forbidden,finish=forbidden},
    RequiemDetectChannel={getProvider=function()return nil end},
    SkillProgression={skillUsed=forbidden},Combat={onHit=forbidden}}
package.loaded['openmw.interfaces']=I
local perks=require('scripts.Requiem.restoration_perks')
local family=require('scripts.Requiem.restoration_aura_state')
local healing=require('scripts.Requiem.restoration_healing')
local function own(id)return caster.perks[id]==true end
local function sourceFor(def)
    serial=serial+1
    receipt={phase='paid',current=true,token=serial,recordId=def.recordId}
    return {kind='scroll',token=serial,recordId=def.recordId}
end
local function owner(a)
    package.loaded['openmw.self']=a
    local player=a.kind=='player' and dofile('scripts/Requiem/restoration_healing_player.lua') or nil
    local localActor=dofile('scripts/Requiem/restoration_healing_actor.lua')
    package.loaded['openmw.self']=caster
    function a:sendEvent(name,data)
        if localActor.eventHandlers[name] then localActor.eventHandlers[name](data)end
        if player and player.eventHandlers[name] then player.eventHandlers[name](data)end
    end
    return {player=player,localActor=localActor,
        update=function(dt)
            if player then player.engineHandlers.onUpdate(dt)end
            localActor.engineHandlers.onUpdate(dt)
        end,
        save=function()
            return player and player.engineHandlers.onSave() or localActor.engineHandlers.onSave()
        end,
        load=function(saved)
            localActor.engineHandlers.onLoad(saved)
            if player then player.engineHandlers.onLoad(saved)end
        end}
end
local function replaceNative(a,id)
    local old={}
    for _,item in ipairs(family.sources(a))do old[#old+1]=item.entry.activeSpellId end
    for _,activeId in ipairs(old)do a.active:remove(activeId)end
    a.active:add({id=id,duration=family.definition(id).durationSeconds})
end
local function nativeStep(a,dt)
    if paused then return end
    for i=#a.active,1,-1 do
        local entry=a.active[i]
        if family.definition(entry.id) then
            entry.remainingTime=entry.remainingTime-dt
            if entry.remainingTime<=0 then a.active:remove(entry.activeSpellId)end
        end
    end
end
local healDef=assert(scrollRules.bySpell(cfg.healSelf2.spellId))
local auraSelf=assert(scrollRules.bySpell(aura1.spellId))
local auraTouch=assert(scrollRules.bySpell(aura1.touchSpellId))
local script=owner(caster)
local api=script.player.interface

-- Self preflight authenticates an exact paid/current source. Applying a source
-- uses the controller's committed dispatch identity, after consumption.
for _,def in ipairs(selfDefs)do
    local source=sourceFor(def)
    assert(api.canRelease(def.spellId,source))
    for _,bad in ipairs({
        {kind='spell',recordId=def.recordId,token=source.token},
        {kind='scroll',recordId=def.recordId,token='forged'},
        {kind='scroll',recordId='unknown',token=source.token},
        {kind='scroll',recordId=def.recordId:upper(),token=source.token},
        'malformed',
    })do assert(not api.canRelease(def.spellId,bad))end
    for _,other in ipairs(selfDefs)do
        if other~=def then assert(not api.canRelease(other.spellId,source))end
    end
    local authority=I.RequiemChannelScrolls
    I.RequiemChannelScrolls=nil;assert(not api.canRelease(def.spellId,source))
    I.RequiemChannelScrolls={};assert(not api.canRelease(def.spellId,source))
    I.RequiemChannelScrolls={isActiveSource=function()error('missing authority')end}
    assert(not api.canRelease(def.spellId,source));I.RequiemChannelScrolls=authority
    receipt.current=false;assert(not api.canRelease(def.spellId,source));receipt.current=true
    receipt.phase='preparing';assert(not api.canRelease(def.spellId,source));receipt.phase='paid'
    for _,badSkill in ipairs({-1,math.huge,'25'})do
        balance.channelScrolls.effectiveSkill=badSkill
        assert(not api.canRelease(def.spellId,source))
    end
    balance.channelScrolls.effectiveSkill=25
    local before=impacts
    assert(not api.applied(def.spellId,true,source),'scroll must not empower')
    assert(not api.applied(def.spellId,false,{kind='spell',recordId=def.recordId}))
    assert(impacts==before)
end
for _,def in ipairs(touchDefs)do
    local source=sourceFor(def)
    assert(not api.canRelease(def.spellId,source) and not api.applied(def.spellId,false,source))
end
assert(skillReads==0)

-- Cure callbacks have no healing, purge, resistance or power snapshot. The
-- controller's one native beneficial Cure remains the sole gameplay payload.
for _,def in ipairs(selfDefs)do
    if def.restorationKind:find('cure',1,true)==1 then
        local source=sourceFor(def)
        assert(api.canRelease(def.spellId,source))
        receipt.phase='consumed'
        local beforeReads,beforeAdds,beforeHealth,beforeFatigue=authorityReads,nativeAdds,
            caster.health.current,caster.fatigue.current
        local beforeImpacts=impacts
        assert(api.applied(def.spellId,false,source))
        assert(authorityReads==beforeReads and nativeAdds==beforeAdds and impacts==beforeImpacts+1)
        near(caster.health.current,beforeHealth);near(caster.fatigue.current,beforeFatigue)
    end
end
report('PASS: exact five Self/four Touch identities; authenticated preflight; wrong source/API/phase/virtual-skill rejection; committed identity applies without authority replay; Cure callbacks add no second payload')

for _,realSkill in ipairs({0,25,100,175})do
    caster.baseSkill=realSkill
    for _,improved in ipairs({false,true})do for _,respite in ipairs({false,true})do
        caster.perks={[perks.ids.improvedHealing]=improved,[perks.ids.respite]=respite}
        local expected=improved and 42.5 or 40
        for _,fullHealth in ipairs({false,true})do
            caster.health.current=fullHealth and 1000 or 100
            caster.fatigue.current=100
            local source=sourceFor(healDef)
            assert(api.canRelease(healDef.spellId,source));receipt.phase='consumed'
            local beforeReads=authorityReads
            assert(api.applied(healDef.spellId,false,source))
            near(caster.health.current,fullHealth and 1000 or 100+expected)
            near(caster.fatigue.current,respite and 100+expected or 100)
            assert(authorityReads==beforeReads)
        end
        caster.health.current=995;caster.fatigue.current=990
        local source=sourceFor(healDef);assert(api.canRelease(healDef.spellId,source))
        receipt.phase='consumed';assert(api.applied(healDef.spellId,false,source))
        near(caster.health.current,1000);near(caster.fatigue.current,respite and 1000 or 990)
        assert(skillReads==0)
    end end
end
report('PASS: Heal Self II40/42.5 at actual Restoration0/25/100/175; shared virtual25 Improved Healing; flat Respite and independent modified Health/Stamina caps; no skill/Magicka/XP reads')

-- Both Self and Touch freeze one rate/Respite snapshot. Touch events may reach
-- both PLAYER and LOCAL owners; exactly the intended owner ticks the Aura.
for _,sourceDef in ipairs({auraSelf,auraTouch})do
    for _,kind in ipairs(sourceDef==auraSelf and {'player'} or {'player','npc','creature'})do
        for _,realSkill in ipairs({0,25,100,175})do
            caster.baseSkill=realSkill
            for _,improved in ipairs({false,true})do for _,respite in ipairs({false,true})do
                caster.perks={[perks.ids.improvedHealing]=improved,[perks.ids.respite]=respite}
                local recipient=sourceDef==auraSelf and caster or actor(kind)
                recipient.health.current=100;recipient.fatigue.current=100
                local current=owner(recipient)
                local source=sourceFor(sourceDef)
                local power=perks.snapshot(caster,own,sourceDef.spellId,source)
                assert(power.baseRestoration==25 and power.respiteEnabled==respite)
                near(power.healingMultiplier,improved and 1.0625 or 1)
                if sourceDef==auraSelf then assert(current.player.interface.canRelease(sourceDef.spellId,source))end
                replaceNative(recipient,sourceDef.spellId)
                receipt.phase='consumed'
                local beforeReads=authorityReads
                if sourceDef==auraSelf then assert(current.player.interface.applied(sourceDef.spellId,false,source))
                else recipient:sendEvent('RequiemHealingAuraApplied',{spellId=sourceDef.spellId,power=power})end
                local expectedRate=improved and .2125 or .2
                near(current.save().state.healthPerSecond,expectedRate)
                assert(current.save().state.respiteEnabled==respite)
                -- Neither later perk/skill changes nor missing finished receipt
                -- can resize the frozen magical rate or flat Respite snapshot.
                caster.baseSkill=175;caster.perks={};receipt=nil
                for _=1,60 do current.update(1/60);nativeStep(recipient,1/60)end
                near(recipient.health.current,100+expectedRate)
                near(recipient.fatigue.current,100+(respite and expectedRate or 0))
                local saved=current.save()
                near(saved.state.remaining,1199)
                local native=assert(family.source(recipient,sourceDef.spellId))
                near(native.remainingTime,1199)
                local beforeAdds,beforeRemoves=nativeAdds,nativeRemoves
                current=owner(recipient);current.load(saved)
                assert(nativeAdds==beforeAdds and nativeRemoves==beforeRemoves)
                balance.channelScrolls.enabled=false
                current.update(1);nativeStep(recipient,1)
                balance.channelScrolls.enabled=true
                near(recipient.health.current,100+2*expectedRate)
                near(recipient.fatigue.current,100+(respite and 2*expectedRate or 0))
                near(current.save().state.remaining,1198)
                assert(authorityReads==beforeReads and skillReads==0)
                paused=true;current.update(10);nativeStep(recipient,10)
                near(current.save().state.remaining,1198);paused=false
                native=assert(family.source(recipient,sourceDef.spellId))
                recipient.active:remove(native.activeSpellId)
                local beforeHealth=recipient.health.current
                current.update(.5)
                assert(not current.save().state)
                near(recipient.health.current,beforeHealth)
            end end
        end
    end
end
report('PASS: Self/Touch Aura I.2/.2125Health/s at all four actual skills; player/NPC/creature recipient and one player owner; frozen Respite; fresh-instance save1199s→1198s without source/native/skill replay; disable/pause/Dispel preserve lifetime rules')

-- Existing family rank/recast/category/expiry rules consume those concrete
-- snapshots unchanged. They retain other native buff sources.
caster.perks={};caster.health.current=100;caster.fatigue.current=100
caster.active:add({id=balance.restorationPoisonProtection.protection1.spellId,duration=3600})
script=owner(caster);api=script.player.interface
replaceNative(caster,aura2.spellId)
forbidSkill=false
caster.baseSkill=100;caster.perks={[perks.ids.improvedHealing]=true,[perks.ids.respite]=true}
assert(api.applied(aura2.spellId,true))
near(script.save().state.healthPerSecond,5)
local source=sourceFor(auraSelf);assert(api.canRelease(auraSelf.spellId,source))
forbidSkill=true;receipt.phase='consumed'
assert(not api.applied(auraSelf.spellId,false,source))
near(script.save().state.healthPerSecond,5)
replaceNative(caster,aura1.spellId)
source=sourceFor(auraSelf);receipt.phase='consumed'
assert(api.applied(auraSelf.spellId,false,source));script.update(7)
near(script.save().state.remaining,1193)
source=sourceFor(auraSelf);receipt.phase='consumed'
replaceNative(caster,aura1.spellId);assert(api.applied(auraSelf.spellId,false,source))
near(script.save().state.remaining,1200)
script.update(1200);assert(not script.save().state and #family.sources(caster)==0)
assert(#caster.active==1 and caster.active[1].id==balance.restorationPoisonProtection.protection1.spellId)
for _,category in ipairs({'undead','daedra','construct','dead'})do
    local invalid=actor(category=='undead' and 'npc' or 'creature',category=='dead' and 'living' or category)
    invalid.dead=category=='dead'
    assert(not healing.canReceiveHealing(invalid))
    package.loaded['openmw.self']=invalid
    local rejected=dofile('scripts/Requiem/restoration_healing_player.lua')
    package.loaded['openmw.self']=caster
    source=sourceFor(healDef)
    assert(not rejected.interface.canRelease(healDef.spellId,source))
    receipt.phase='consumed';assert(not rejected.interface.applied(healDef.spellId,false,source))
    local state=family.new(invalid)
    assert(not state.applied(aura1.touchSpellId,{healingMultiplier=1.0625,respiteEnabled=true}))
end
-- The actual ordinary helper still uses unmodified caster skill and permits
-- the existing ×2 Empowered healing, without changing Sun perk scaling.
forbidSkill=false;caster.baseSkill=100
near(perks.snapshot(caster,own).healingMultiplier,1.25)
near(perks.healingMultiplier(caster,own),1.25)
caster.perks[perks.ids.exorcism]=true
near(perks.sunMultiplier(caster,own),1.25)
assert(skillReads>0)
report('PASS: stronger Aura rejection, equal refresh, expiry and category eligibility preserve native family/other buffs; ordinary actual-skill healing, Empowered and Sun perk behavior retained')
