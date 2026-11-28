-- Real ranged Fear uses the established carrier/engine fixture and shared owner.
-- Crime-at-impact policy has its own model; no alternate transport/lifecycle here.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local source=assert(read('tools/test_illusion_calm_target.lua'):match('^(.-)\nlocal f=ranged%(%)'))
-- Reuse only the fixture section, selecting another real data-driven profile.
local old="assert(def.kind=='calm' and def.breakOnDamage and def.delivery=='projectile')"
local first,last=assert(source:find(old,1,true))
source=source:sub(1,first-1).."assert(def.kind=='fear' and not def.breakOnDamage and def.delivery=='projectile')"..source:sub(last+1)
local replaced
source,replaced=source:gsub("'requiem_illusion_calm_target'","'requiem_illusion_fear_target'",1)
assert(replaced==1)
local helpers=assert(loadstring(source..'\nreturn {fixture=fixture,ranged=ranged,reload=reload,state=state,count=count}'))()
local fixture,ranged,reload,state,count=helpers.fixture,helpers.ranged,helpers.reload,helpers.state,helpers.count
local balance=require('scripts.Requiem.balance_config')
local id,calm,calmTarget,fearTouch,courage='requiem_illusion_fear_target','requiem_illusion_calm_touch',
    'requiem_illusion_calm_target','requiem_illusion_fear_touch','requiem_illusion_courage_touch'
local def=assert(balance.illusion.controls[id])
local f=ranged()
local rules=require('scripts.Requiem.illusion_control_rules')
for _,base in ipairs({0,25,50,100,200})do
    f.player.illusionBase=base
    local plain=rules.preview(f.player,id,false,false)
    near(plain.power,20);near(plain.durationSeconds,30);near(plain.wardPower,35)
    near(rules.preview(f.player,id,true,false).power,20)
    local normal=20*(1+math.min(base,100)/100)
    near(rules.preview(f.player,id,false,true).power,normal)
    local empowered=rules.preview(f.player,id,true,true)
    near(empowered.power,normal*2);near(empowered.durationSeconds,30);near(empowered.wardPower,52.5)
end
assert(rules.ownerSlot(def)=='control');f.close()

for _,kind in ipairs({'npc','creature'})do
    f=ranged({kind=kind});f.hasEmotion=true
    f.victim.level.current=35
    f.victim.effects.resistmagicka=50;f.victim.effects.spellabsorption=50;f.victim.effects.reflect=100
    -- Another actor was under the release ray. The collision recipient wins.
    local decoy={id='release-ray-actor',recordId='release-ray-actor',kind='npc',cell=f.victim.cell,
        position=f.player.position+(f.victim.position-f.player.position)*.5,isValid=function()return true end,
        sendEvent=function()error('release-time actor received ranged payload')end}
    local aim=package.loaded['scripts.Requiem.elemental_projectile_aim']
    aim.resolveBolt=function()return f.player.position,decoy.position-f.player.position end
    local bolt=f.launch(true,'frozen-fear')
    assert(f.adds==0 and f.rolls==0 and f.rawXp==0 and f.castXp==0 and not f.lastHit)
    assert(f.commits[1]=='frozen-fear' and #f.commits==1 and #f.refunds==0)
    assert(f.launches[1].spellId==id..'_projectile' and f.launches[1].isFree
        and f.launches[1].unreflectable and f.launches[1].userData.requiemTargetedSpell==id)
    f.hasEmotion=false;f.player.illusionBase=0
    f.victim.position.x=90 -- actual engine collision may differ from release aim.
    f.impact(bolt)
    assert(f.adds==1 and f.rolls==1 and f.lastHit.wardChecked and f.result().result=='APPLIED')
    near(f.lastHit.power,80);near(f.lastHit.wardPower,52.5);near(f.lastHit.durationSeconds,30)
    near(state(f).power,40)
    assert(f.lastAdd.id==(kind=='npc' and def.humanoidPayloadId or def.creaturePayloadId))
    assert(f.lastAdd.ignoreResistances and f.lastAdd.ignoreSpellAbsorption and f.lastAdd.ignoreReflect)
    assert(not state(f).sourceConfirmed and f.rawXp==0)
    local beforeAdds,beforeRolls=f.adds,f.rolls
    f.impact(bolt);f.owner.eventHandlers.RequiemIllusionControlHit(f.lastHit)
    assert(f.adds==beforeAdds and f.rolls==beforeRolls and #f.commits==1 and #f.refunds==0)
    f.step(.2)
    assert(f.owner.interface.isFeared() and not f.owner.interface.isCalmed()
        and f.victim.flee.modifier==1000 and f.victim.fight.modifier==0)
    assert(f.calmed and f.cancelled and #f.aiRemoves==0 and #f.packages==4 and f.aiStarts==0)
    for _,resource in ipairs({'health','fatigue','magicka'})do
        assert(not f.owner.interface.onResolvedDamage({successful=true,damage={[resource]=10}}))
    end
    f.victim.health.current=50;f.step(.3);assert(f.owner.interface.isFeared());near(f.rawXp,.05)
    local ownerSave,receiverSave=f.owner.engineHandlers.onSave(),f.xpReceiver.engineHandlers.onSave()
    local globalSave=f.global.engineHandlers.onSave();beforeAdds=f.adds
    reload(f);f.xpReceiver.engineHandlers.onLoad(receiverSave);f.global.engineHandlers.onLoad(globalSave)
    assert(f.adds==beforeAdds and state(f).sourceId==ownerSave.state.sourceId);near(f.rawXp,.05)
    f.paused=true;f.step(50);near(f.rawXp,.05);f.paused=false
    f.step(.25);near(f.rawXp,.075)
    f.player.sendEvent(f.player,'RequiemIllusionEffectTimeXp',{spellId=id,target=f.victim,
        sourceId=ownerSave.state.sourceId,totalSeconds=.75});near(f.rawXp,.075)
    assert(#f.commits==1 and #f.refunds==0 and f.castXp==0);f.close()
end
report('PASS: actual ranged Fear750 selects collision recipient, commits one launch, freezes80/52.5, resolves one typed defense and preserves damage/Combat with current-save/pause/XP dedup')

for _,case in ipairs({{resistance=100,reason='resisted'},{absorption=100,reason='absorbed'},
        {level=21,reason='resisted'}})do
    f=ranged();f.victim.effects.resistmagicka=case.resistance
    f.victim.effects.spellabsorption=case.absorption
    if case.level then f.victim.level.current=case.level end
    local bolt=f.launch(false,case.reason);f.impact(bolt)
    assert(f.result().result=='SPENT' and f.result().reason==case.reason and f.adds==0)
    assert(f.rawXp==0 and f.castXp==0 and f.rolls==(case.absorption and 1 or 0)
        and #f.commits==1 and #f.refunds==0)
    f.impact(bolt);assert(f.rolls==(case.absorption and 1 or 0) and #f.commits==1);f.close()
end
for _,options in ipairs({{kind='creature',nativeType='undead'},{kind='creature',nativeType='daedra'},
        {kind='creature',recordId='centurion_sphere'},{vampirism=100}})do
    f=ranged(options);f.victim.effects.spellabsorption=100;f.impact(f.launch(false))
    assert(f.result().result=='INVALID_CATEGORY' and f.adds==0 and f.rolls==0 and f.rawXp==0
        and #f.commits==1 and #f.refunds==0);f.close()
end
-- Courage rejects both new ranged Fear and direct duplicate victim deliveries.
f=ranged();f.cast(1,'requiem:illusion:9',true,courage,30);f.step(.01)
local encouraged=f.owner.engineHandlers.onSave().courage;local before=f.rawXp
f.victim.effects.resistmagicka=100;f.victim.effects.spellabsorption=100
local bolt=f.launch(false,'protected');f.impact(bolt)
assert(f.result().reason=='courage-protected' and f.result().result=='SPENT'
    and f.adds==1 and f.rolls==0 and not state(f) and f.owner.interface.isEncouraged())
f.impact(bolt);assert(f.adds==1 and f.rolls==0);near(f.rawXp,before)
assert(f.owner.engineHandlers.onSave().courage.activeSpellId==encouraged.activeSpellId
    and #f.commits==1 and #f.refunds==0);f.close()
-- Rally cures owned Fear only after confirmation, and a failed Rally preserves it.
for _,fail in ipairs({false,true})do
    f=ranged();f.impact(f.launch(false));f.step(.1);local feared=state(f).activeSpellId
    if fail then f.addFault=true end
    f.cast(1,'requiem:illusion:9',true,courage,30)
    assert(f.owner.interface.isFeared() and f.sources[feared])
    f.step(.01)
    if fail then assert(f.owner.interface.isFeared() and not f.owner.interface.isEncouraged()
        and f.sources[feared] and count(f)==1)
    else assert(not state(f) and f.owner.interface.isEncouraged() and not f.sources[feared] and count(f)==1)end
    f.close()
end
report('PASS: ranged Fear rejects MR/absorption/level/ineligible living categories once, and Courage immunity/confirmed cure/failure preserves exact ownership and spent payment')

-- A neutral victim receives one native Combat context only after Flee confirms.
f=ranged();table.remove(f.packages,4);local routineCount=#f.packages
f.impact(f.launch(false));assert(f.aiStarts==0 and #f.packages==routineCount and f.rawXp==0)
reload(f);assert(f.adds==1 and f.aiStarts==0 and f.rawXp==0)
f.step(.1);assert(f.aiStarts==1 and #f.packages==routineCount+1)
assert(f.packages[#f.packages].type=='Combat' and f.packages[#f.packages].target==f.player
    and f.packages[#f.packages].cancelOther==false)
reload(f);f.step(.1);assert(f.aiStarts==1 and #f.aiRemoves==0)
f.owner.engineHandlers.onInactive();f.flush()
assert(not state(f) and f.aiStarts==1 and #f.packages==routineCount+1 and #f.aiRemoves==0
    and f.victim.flee.modifier==0 and f.victim.disposition==25 and f.victim.crimeId==17);f.close()

local controls={calm,calmTarget,fearTouch,id}
for _,firstId in ipairs(controls)do for _,second in ipairs(controls)do
    if firstId==id or second==id then
        f=fixture({spellId=firstId});f.cast(40,'requiem:illusion:1',true,firstId);f.step(.2)
        local owned=state(f).activeSpellId
        f.cast(20,'requiem:illusion:2',true,second)
        assert(f.result().reason=='stronger-active' and f.adds==1 and f.sources[owned])
        f.cast(40,'requiem:illusion:3',true,second);f.step(.1)
        assert(state(f).spellId==second and not f.sources[owned] and count(f)==1)
        local isFear=balance.illusion.controls[second].kind=='fear'
        near(f.victim.fight.modifier,isFear and 0 or -100)
        near(f.victim.flee.modifier,isFear and 1000 or 0)
        reload(f);f.step(.1);assert(count(f)==1);f.close()
    end
end end
for _,previous in ipairs({calm,calmTarget,fearTouch})do
    f=fixture({spellId=previous});f.cast(20,'requiem:illusion:1',true,previous)
    f.cast(40,'requiem:illusion:2',true,id);f.cast(60,'requiem:illusion:3',true,previous)
    f.step(.01);f.step(.01)
    assert(state(f).spellId==previous and state(f).power==60 and count(f)==1)
    reload(f);f.step(.01);assert(count(f)==1);f.close()
end
f=fixture({spellId=calm});f.cast(20,'requiem:illusion:1',true,calm);f.cast(40,'requiem:illusion:2',true,id)
assert(state(f).deferredAdd);reload(f);f.step(.01)
assert(not state(f) and count(f)==0,'load replayed unsubmitted Fear replacement');f.close()
report('PASS: ranged Fear confirms one Combat seed; all Touch/ranged Calm/Fear weaker/equal and queued replacements share one exact source through current load')

f=fixture({spellId=id});f.cast(20);f.step(.2);local owned=state(f).activeSpellId
f.sources.foreign={id=def.humanoidPayloadId,activeSpellId='foreign',caster=f.player,
    effects={{durationLeft=60}},fear=50};f.victim.flee.modifier=f.victim.flee.modifier+50
f.cast(40,'requiem:illusion:2',true,calm);f.step(.1)
assert(not f.sources[owned] and f.sources.foreign and count(f)==2 and f.victim.flee.modifier==50)
f.owner.engineHandlers.onInactive();f.flush()
assert(f.sources.foreign and count(f)==1 and f.victim.flee.modifier==50 and f.victim.fight.modifier==0);f.close()

f=ranged();f.impact(f.launch(false));f.step(1);near(f.rawXp,.1)
local earlier=f.lastHit.sourceId
f.cast(40,'requiem:illusion:2',true,calm);f.step(.5);near(f.rawXp,.15)
f.player.sendEvent(f.player,'RequiemIllusionEffectTimeXp',{spellId=id,target=f.victim,
    sourceId=earlier,totalSeconds=10});near(f.rawXp,.15)
local savedXp=f.xpReceiver.engineHandlers.onSave()
assert(savedXp.latest[f.victim.id..':control'].sequence==2 and not savedXp.latest[f.victim.id..':courage'])
f.xpReceiver.engineHandlers.onLoad(savedXp)
f.player.sendEvent(f.player,'RequiemIllusionEffectTimeXp',{spellId=calm,target=f.victim,
    sourceId='requiem:illusion:2',totalSeconds=.5});near(f.rawXp,.15);f.close()
for _,fps in ipairs({30,60,144})do
    f=ranged();f.impact(f.launch(false))
    for _=1,30*fps do f.step(1/fps)end
    near(f.rawXp,3);assert(not state(f) and count(f)==0 and f.castXp==0 and f.victim.flee.modifier==0);f.close()
end
for _,ending in ipairs({'source-loss','death','inactive','disabled-load','queued-fail','behavior-fail'})do
    f=ranged()
    if ending=='queued-fail' then f.addFault=true end
    if ending=='behavior-fail' then table.remove(f.packages,4)
        f.victimInterfaces.AI.startPackage=function()error('native AI fault')end end
    f.impact(f.launch(false))
    if ending=='source-loss' then f.step(.2);local owned=state(f).activeSpellId
        f.sources[owned]=nil;f.victim.flee.modifier=0;f.owner.engineHandlers.onUpdate(.1);near(f.rawXp,.02)
    elseif ending=='death' then f.victim.dead=true;f.step(.1)
    elseif ending=='inactive' then f.owner.engineHandlers.onInactive();f.flush();f.step(.1)
    elseif ending=='disabled-load' then reload(f);balance.illusion.enabled=false;f.step(.1);balance.illusion.enabled=true
    else f.step(.1)end
    assert(not state(f) and count(f)==0 and f.castXp==0 and f.victim.flee.modifier==0,
        'Fear cleanup failed: '..ending)
    if ending~='source-loss' then near(f.rawXp,0)end
    assert(#f.commits==1 and #f.refunds==0);f.close()
end
report('PASS: ranged Fear foreign-source preservation, shared control XP ordering/save dedup, exact30s at30/60/144FPS and source/death/inactive/disabled/native/behavior failure cleanup')
