-- Actual shared controller + PLAYER/GLOBAL exact-copy authority. Creature
-- runtime and native bound equipment lifetime are checked in companion models.
local function read(path)
    local f=assert(io.open(path)); local text=f:read('*a'); f:close(); return text
end
local balance=require('scripts.Requiem.balance_config')
local rules=require('scripts.Requiem.channel_scroll_rules')
local catalog=require('scripts.Requiem.spell_catalog')
local duration=require('scripts.Requiem.conjuration_duration')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local prefix=assert(read('tools/test_release_scroll_controller.lua'):match('^(.-)local releaseDefinitions={}'))
local exports=[[
return {env=env,Actor=Actor,core=core,I=I,self=self,select=select,begin=begin,
 prepared=prepared,release=release,complete=payAndComplete,drain=drain,reset=reset,
 frame=frame,global=global,count=count,
 counts=function()return removals,refunds,costCalls,statReads,empowerCalls,native end,
 stopHeld=function(quick)if quick then physicalQuick=false else physicalUse=false;handlers.Use(nil,false)end end,
 loadCurrent=function()
  local savedLocal=localScript.engineHandlers.onSave()
  local savedGlobal=globalScript.engineHandlers.onSave()
  local savedController=env.onSave()
  env.resetInput('load');globalEvents={};playerEvents={}
  runtime();globalScript.engineHandlers.onLoad(savedGlobal);localScript.engineHandlers.onLoad(savedLocal)
  env.onLoad(savedController);drain()
  assert(not env.readyProfile and not env.pressKind and not env.pendingScrollRelease)
  assert(not localScript.engineHandlers.onSave().context)
 end}
]]
local fixture=assert(loadstring(prefix..exports))()
local env,Actor,core,I,self=fixture.env,fixture.Actor,fixture.core,fixture.I,fixture.self
local defs={}
for _,def in ipairs(rules.definitions())do
    if def.school=='conjuration' and def.conjurationKind~='commandDaedra' then defs[#defs+1]=def end
end
assert(#defs==32)
local perks,realSkill,skillReads={},100,0
env.NPC={stats={skills={conjuration=function()
    skillReads=skillReads+1; return {base=realSkill,modified=realSkill}
end}}}
env.conjurationDuration=duration
I.RequiemPerks={isActive=function(id)return perks[id]==true end}
I.SkillProgression={skillUsed=function()error('scroll granted Conjuration XP')end}
core.magic.spells={records={}}
local active,applications={},{}
local rejectAdd=false
Actor.activeSpells=function()
    return setmetatable(active,{__index={add=function(_,options)
        if rejectAdd then error('native marker dispatch failed')end
        assert(options.effects[1]==0 and #options.effects==1 and options.stackable)
        assert(options.ignoreResistances and options.ignoreSpellAbsorption and options.ignoreReflect)
        assert(core.magic.spells.records[options.id],options.id)
        applications[#applications+1]=options
        active[#active+1]={id=options.id,activeSpellId='active'..#applications}
    end}})
end
for _,def in ipairs(defs)do
    core.magic.spells.records[def.spellId]={id=def.spellId}
    if profiles.releaseExecutor(profiles.get(def.spellId))=='bound-weapon-direct' then
        core.magic.spells.records[duration.boundMarkerId(def.spellId,25)]={id=def.spellId}
    elseif def.spellId=='requiem_conj_bound_armor' then
        core.magic.spells.records[duration.boundArmorMarkerId(def.spellId,25)]={id=def.spellId}
    elseif def.spellId=='requiem_conj_bound_shield' then
        core.magic.spells.records[duration.boundShieldMarkerId(def.spellId,25)]={id=def.spellId}
    end
end
local compatible=true
local shield={canCast=function(show)assert(show==true);return compatible end}
I.RequiemBoundShield=shield
local summonCalls,placements={},0
env.resolveSummonPlacement=function()
    placements=placements+1
    return {spawnX=10,spawnY=20,spawnZ=30,spawnRange=450,extendedBinding=true}
end
local rejectSummon=false
local summonApi={canDirectCast=function(id)return catalog.hasTag(catalog.get(id),'summon')end,
 castDirect=function(id,ctx)
    assert(not ctx.empowered and ctx.durationMultiplier==1)
    assert(ctx.castSource and ctx.castSource.kind=='scroll')
    assert(ctx.spawnX==10 and ctx.spawnY==20 and ctx.spawnZ==30 and ctx.spawnRange==450 and ctx.extendedBinding)
    if rejectSummon then return false end
    assert(I.RequiemChannelScrolls.isActiveSource(ctx.castSource))
    assert(I.RequiemChannelScrolls.consumeRelease(ctx.castSource,id))
    summonCalls[#summonCalls+1]={id=id,source=ctx.castSource}
    return true,'summon'..#summonCalls
 end}
I.RequiemConjuration=summonApi
local function resetAPIs()
    I.RequiemConjuration=summonApi;I.RequiemBoundShield=shield
    compatible=true;rejectSummon=false;rejectAdd=false
end
local function effectCount()return #applications+#summonCalls end
local function cast(def,quick,count,expires)
    resetAPIs()
    local stack=fixture.select(def,count or 1,expires)
    fixture.begin(quick);fixture.prepared(quick);fixture.release(quick);fixture.complete()
    return stack
end
local baseline={fixture.counts()}
local creatures,gear=0,0
for _,def in ipairs(defs)do
    local profile=profiles.get(def.spellId)
    local executor=profiles.releaseExecutor(profile)
    local creature=executor=='conjuration-direct'
    assert(profiles.quickCastEnabled(profile)==(executor~='bound-weapon-direct'),
        'scroll must inherit the ordinary spell Quick permission')
    if creature then creatures=creatures+1 else gear=gear+1 end
    for _,real in ipairs({0,25,100,175})do
        realSkill=real
        perks={['requiem.conjuration.mystic_binding']=true,['requiem.conjuration.mystic_maelstrom']=true}
        local modes=profiles.quickCastEnabled(profile) and {false,true} or {false}
        for _,quick in ipairs(modes)do
            local before=effectCount()
            for _,expires in ipairs({false,true})do
                cast(def,quick,1,expires)
                before=before+1;assert(effectCount()==before)
                if creature then
                    local call=summonCalls[#summonCalls]
                    assert(call.id==def.spellId and call.source.recordId==def.recordId)
                else
                    local expected=executor=='bound-weapon-direct' and duration.boundMarkerId(def.spellId,25)
                        or executor=='bound-armor-direct' and duration.boundArmorMarkerId(def.spellId,25)
                        or duration.boundShieldMarkerId(def.spellId,25)
                    assert(applications[#applications].id==expected)
                end
                fixture.frame(.5);assert(effectCount()==before,'spent copy dispatched twice')
            end
            local stack=cast(def,quick,3)
            assert(stack.count==2)
            -- Release before preparation leaves the original copy untouched.
            stack=fixture.select(def,2);fixture.begin(quick);fixture.frame(.01)
            local count=effectCount();fixture.stopHeld(quick);fixture.frame(0);fixture.drain()
            assert(stack.count==2 and effectCount()==count)
        end
    end
    if executor=='bound-weapon-direct' then
        resetAPIs();local stack=fixture.select(def,2)
        local count=effectCount();local removed=fixture.counts()
        env.rawQuickCast=true;env.beginPress()
        assert(env.pressKind=='blocked')
        env.resetPressState();env.rawQuickCast=false;fixture.drain()
        assert(stack.count==2 and effectCount()==count and fixture.counts()==removed)
    end
    -- A missing executor/record is a refundable pre-dispatch failure.
    resetAPIs();local stack=fixture.select(def,2)
    fixture.begin(false);fixture.prepared(false);fixture.release(false)
    local count=effectCount();local refunds=select(2,fixture.counts())
    local marker
    if creature then I.RequiemConjuration=nil
    elseif executor=='bound-shield-direct' then compatible=false
    else
        marker=executor=='bound-weapon-direct' and duration.boundMarkerId(def.spellId,25)
            or duration.boundArmorMarkerId(def.spellId,25)
        core.magic.spells.records[marker]=nil
    end
    fixture.complete();assert(effectCount()==count and select(2,fixture.counts())==refunds+1)
    if marker then core.magic.spells.records[marker]={id=marker}end
    -- A fresh current-version load cancels preparation and refunds paid,
    -- undispatched receipts; completed summons stay spent.
    for _,when in ipairs({'preparing','paid','dispatched'})do
        resetAPIs();stack=fixture.select(def,2);fixture.begin(false)
        refunds=select(2,fixture.counts());count=effectCount()
        if when~='preparing' then
            fixture.prepared(false);fixture.release(false);fixture.global()
        end
        if when=='dispatched' then fixture.drain()end
        fixture.loadCurrent()
        assert(effectCount()==count+(when=='dispatched' and 1 or 0))
        assert(select(2,fixture.counts())==refunds+(when=='paid' and 1 or 0))
        fixture.frame(.5)
        assert(effectCount()==count+(when=='dispatched' and 1 or 0))
    end
end
assert(creatures==18 and gear==14 and skillReads==0)
local final={fixture.counts()}
for i=3,6 do assert(final[i]==baseline[i],'scroll touched Magicka, empowerment or native cast')end
-- Applying a bound marker is the paid attempt. A native error after this
-- dispatch boundary stays spent rather than providing a free retry.
local def=balance.channelScrolls.boundArmor
resetAPIs();local stack=fixture.select(def,2)
fixture.begin(false);fixture.prepared(false);fixture.release(false)
local refunds=select(2,fixture.counts());rejectAdd=true
fixture.complete();assert(stack.count==1 and select(2,fixture.counts())==refunds)
resetAPIs()
io.write('PASS: 32 Conjuration scrolls through real controller/receipts; Ready/allowed Quick; last copy/stack/cancel/refund/load; fixed25 bound duration; exact placement/source; no Magicka/skill/XP/empowerment/native cast\n')
