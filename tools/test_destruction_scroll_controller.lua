-- Actual shared controller + PLAYER/GLOBAL receipts. Companion models exercise
-- the real projectiles, defenses and Cloak ticks; native timing remains untested.
local function read(path)
    local f=assert(io.open(path));local s=f:read('*a');f:close();return s
end
local balance=require('scripts.Requiem.balance_config')
local rules=require('scripts.Requiem.channel_scroll_rules')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local prefix=assert(read('tools/test_release_scroll_controller.lua'):match('^(.-)local releaseDefinitions={}'))
local exports=[[
return {env=env,Actor=Actor,core=core,I=I,self=self,select=select,begin=begin,
 prepared=prepared,release=release,complete=payAndComplete,drain=drain,frame=frame,
 counts=function()return removals,refunds,costCalls,statReads,empowerCalls,native end,
 stopHeld=function(quick)if quick then physicalQuick=false else physicalUse=false;handlers.Use(nil,false)end end,
 global=global,loadCurrent=function()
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
local env,Actor,core,I=fixture.env,fixture.Actor,fixture.core,fixture.I
env.balance=balance
env.mageArmorDurationPreview=function()return nil end
I.SkillProgression={skillUsed=function()error('scroll granted skill XP')end}
local defs={}
for _,def in ipairs(rules.definitions())do
    if def.school=='destruction' then defs[#defs+1]=def end
end
assert(#defs==10)
core.magic.SPELL_TYPE={Spell=0};core.magic.RANGE={Self=0}
core.magic.spells={records={}}
local active,applications,dispatches={},0,{}
local rejectAdd,rejectExecutor=false,false
local activeApi={add=function(_,options)
    if rejectAdd then error('native source dispatch failed')end
    assert(options.effects[1]==0 and options.effects[2]==1 and #options.effects==2)
    assert(not options.stackable and options.ignoreResistances
        and options.ignoreSpellAbsorption and options.ignoreReflect)
    applications=applications+1
    active[#active+1]={id=options.id,activeSpellId='native:'..applications}
end,remove=function(_,id)
    for index=#active,1,-1 do
        if active[index].activeSpellId==id then table.remove(active,index)end
    end
end}
setmetatable(active,{__index=activeApi})
Actor.activeSpells=function()return active end
local function payload(id)
    local cfg=balance.destructionCloaks
    local def=assert(cfg.spells[id])
    return {type=0,effects={
        {id=id..'_selector',range=0,area=0,duration=cfg.duration,magnitudeMin=1,magnitudeMax=1},
        {id=def.defensiveEffect,range=0,area=0,duration=cfg.duration,
            magnitudeMin=def.defensiveBonus,magnitudeMax=def.defensiveBonus}}}
end
for id in pairs(balance.destructionCloaks.spells)do core.magic.spells.records[id]=payload(id)end
local function record(id,source)
    assert(source and source.kind=='scroll' and rules.byRecord(source.recordId).spellId==id)
    dispatches[#dispatches+1]={id=id,source=source}
end
local targetApi={release=function(id,empowered,costToken,source)
    assert(not empowered and costToken==nil)
    if rejectExecutor then return false end
    assert(I.RequiemChannelScrolls.isActiveSource(source))
    assert(I.RequiemChannelScrolls.consumeRelease(source,id))
    record(id,source);return true
end}
local cloakApi={applied=function(id,empowered,source)
    assert(not empowered and balance.destructionCloaks.spells[id])
    record(id,source);return true
end}
local function APIs()
    I.RequiemTargetedSpells=targetApi;I.RequiemElementalCloak=cloakApi
    rejectAdd,rejectExecutor=false,false
end
local function start(def,quick,n,expires)
    local stack=fixture.select(def,n or 1,expires)
    APIs();fixture.begin(quick);return stack
end
local baseline={fixture.counts()}
local projectiles,cloaks=0,0
for _,def in ipairs(defs)do
    local isCloak=def.destructionKind=='cloak'
    if isCloak then cloaks=cloaks+1 else projectiles=projectiles+1 end
    assert(profiles.quickCastEnabled(profiles.get(def.spellId)))
    for _,quick in ipairs({false,true})do
        for _,expires in ipairs({false,true})do
            local before=#dispatches
            local stack=start(def,quick,1,expires)
            fixture.prepared(quick);fixture.frame(2)
            assert(stack.count==1 and #dispatches==before,'READY spent without release')
            fixture.release(quick);fixture.complete()
            assert(stack.count==0 and #dispatches==before+1)
            local call=dispatches[#dispatches]
            assert(call.id==def.spellId and call.source.recordId==def.recordId)
            fixture.frame(1);assert(#dispatches==before+1)
            assert(not env.executeProfiledRelease(def.spellId,profiles.get(def.spellId),
                'forged-replay',false,nil,nil,call.source),'spent source replayed')
        end
        local stack=start(def,quick,3)
        fixture.prepared(quick);fixture.release(quick);fixture.complete();assert(stack.count==2)
        local before=#dispatches
        stack=start(def,quick,2);fixture.frame(.01);fixture.stopHeld(quick)
        fixture.frame(0);fixture.drain();assert(stack.count==2 and #dispatches==before)
        stack=start(def,quick,2);fixture.prepared(quick);fixture.release(quick)
        local refunds=select(2,fixture.counts());before=#dispatches
        if isCloak then I.RequiemElementalCloak=nil else I.RequiemTargetedSpells=nil end
        fixture.complete()
        assert(#dispatches==before and select(2,fixture.counts())==refunds+1)
    end
    for _,when in ipairs({'preparing','paid','dispatched'})do
        local stack=start(def,false,2)
        local refunds=select(2,fixture.counts());local before=#dispatches
        if when~='preparing' then fixture.prepared(false);fixture.release(false);fixture.global()end
        if when=='dispatched' then fixture.drain()end
        fixture.loadCurrent();fixture.frame(1)
        assert(#dispatches==before+(when=='dispatched' and 1 or 0))
        assert(select(2,fixture.counts())==refunds+(when=='paid' and 1 or 0))
    end
    if isCloak then
        for _,failure in ipairs({'missing-record','wrong-effect','wrong-time','wrong-magnitude','missing-add'})do
            local stack=start(def,false,2);fixture.prepared(false);fixture.release(false)
            local old=core.magic.spells.records[def.spellId]
            local oldAdd=activeApi.add
            if failure=='missing-record' then core.magic.spells.records[def.spellId]=nil
            elseif failure=='wrong-effect' then old.effects[2].id='reflect'
            elseif failure=='wrong-time' then old.effects[2].duration=999
            elseif failure=='wrong-magnitude' then old.effects[2].magnitudeMin=999
            else activeApi.add=nil end
            local before=#dispatches;local refunds=select(2,fixture.counts())
            fixture.complete();assert(#dispatches==before and select(2,fixture.counts())==refunds+1)
            core.magic.spells.records[def.spellId]=payload(def.spellId);activeApi.add=oldAdd
        end
        local stack=start(def,false,2);fixture.prepared(false);fixture.release(false)
        local refunds=select(2,fixture.counts());rejectAdd=true
        fixture.complete();assert(stack.count==1 and select(2,fixture.counts())==refunds,
            'post-dispatch native failure refunded the spent scroll')
    end
end
assert(projectiles==7 and cloaks==3)
local final={fixture.counts()}
for index=3,6 do assert(final[index]==baseline[index],'scroll touched Magicka, empowerment or native cast')end
io.write('PASS: all 10 Destruction scrolls via actual Quick/Ready controller and receipts; last-copy/stack/cancel/load/refund/replay; Cloak native preflight and spent add failures; no Magicka/XP/empowerment\n')
