-- Actual ranged delivery, Ward, victim, additive native debt and timed XP.
-- OpenMW0.51 add returns NIL; modify synchronously accepts integer BaseEffect.
local report=print
local function read(p)local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,debug.traceback(tostring(a)..' ~= '..tostring(b)))end
local source=assert(read('tools/test_illusion_calm_target.lua'):match('^(.-)\nlocal f=ranged%(%)'))
source=source:gsub("assert%(def.kind=='calm' and def.breakOnDamage and def.delivery=='projectile'%)",
    "assert(def.kind=='blind' and def.delivery=='projectile')",1)
source=source:gsub("'requiem_illusion_calm_target'","'requiem_illusion_blind_target'",1)
local make=assert(loadstring(source..'\nreturn {fixture=fixture,ranged=ranged,reload=reload,count=count}'))()
local balance=require('scripts.Requiem.balance_config')
local id='requiem_illusion_blind_target'
local def=assert(balance.illusion.controls[id])
local effectId=balance.illusion.blindPenalty.effectId
local grace=balance.illusion.controlSourceGraceSeconds or balance.illusion.sourceGraceSeconds
local function state(f)return f.owner.engineHandlers.onSave().blind end
local function confirmations(f)
    local n=0;for _,event in ipairs(f.globals)do if event.event=='RequiemIllusionCrimeConfirmed'then n=n+1 end end;return n
end
local function enhance(f,foreign)
    f.types=package.loaded['openmw.types'];f.deltaWrites={};f.victim.effects[effectId]=foreign or 0
    local oldEffects=f.types.Actor.activeEffects
    f.types.Actor.activeEffects=function(actor)
        local effects=oldEffects(actor)
        effects.modify=function(_,delta,key)
            assert(actor==f.victim and (key==effectId or key=='charm') and delta==math.floor(delta),
                'public additive API accepts only integer self-owned contributions')
            if f.modifyFault=='all' or f.modifyFault=='add' and delta>0
                or f.modifyFault=='remove' and delta<0 then error('native modifier unavailable')end
            actor.effects[key]=(actor.effects[key] or 0)+delta
            f.deltaWrites[#f.deltaWrites+1]={key=key,delta=delta}
        end
        effects.set=function()error('must not overwrite a foreign aggregate')end
        effects.remove=function()error('must not purge foreign spell effects')end
        return effects
    end
    local oldRemove=f.sources.remove
    f.sources.remove=function(active,activeId)
        if f.removeFault then error('native exact marker removal unavailable')end
        oldRemove(active,activeId)
    end
    f.cast=function(power,serial,spell,duration,extra)
        local data={attacker=f.player,spellId=spell or id,sourceId='requiem:illusion:'..tostring(serial or 1),
            power=power or 20,durationSeconds=duration or 20,wardPower=35,token=7,wardChecked=true}
        for k,v in pairs(extra or {})do data[k]=v end
        f.owner.eventHandlers.RequiemIllusionControlHit(data)
    end
    f.reload=function()
        local saved=f.owner.engineHandlers.onSave();local adds,writes=f.adds,#f.deltaWrites
        make.reload(f)
        assert(f.adds==adds and #f.deltaWrites==writes,'current load replayed a persisted native source/delta')
        return saved
    end
    assert(f.sources.getByActiveSpellId==nil,'native API supports iteration, not an invented ID getter')
    return f
end
local function fixture(options)
    options=options or {};options.spellId=id
    local f=enhance((options.ranged and make.ranged or make.fixture)(options),options.foreign)
    if options.ranged then
        f.playerInterfaces.RequiemActorPerks=nil
        f.playerInterfaces.RequiemPerks={isActive=function(perk)
            return f.hasVisual and perk=='requiem.illusion.visual_manipulation'
        end}
    end
    return f
end
assert(def.kind=='blind' and def.slot=='blind' and def.fixedPower and def.inertPayload
    and def.basePower==20 and def.durationSeconds==20 and def.baseCost==35 and not def.breakOnDamage)
local f=fixture({ranged=true})
local rules=require('scripts.Requiem.illusion_control_rules')
assert(rules.ownerSlot(def)=='blind' and rules.isCrimeControl(def))
-- A future normal family bonus must not accidentally scale this fixed spell.
local family=balance.perks.illusion.visual_manipulation
local previousBonus=family.powerBonusAtSkill100;family.powerBonusAtSkill100=9
for _,skill in ipairs({0,25,50,100,175})do
    f.player.illusionBase=skill
    near(rules.preview(f.player,id,true,false).power,20)
    near(rules.preview(f.player,id,false,true).power,20)
    near(rules.preview(f.player,id,true,true).power,40)
    near(rules.preview(f.player,id,true,true).durationSeconds,20)
    near(rules.preview(f.player,id,true,true).wardPower,52.5)
end
family.powerBonusAtSkill100=previousBonus;f.close()
for _,kind in ipairs({'npc','creature'})do for _,empowered in ipairs({false,true})do
    f=fixture({ranged=true,kind=kind,foreign=7});f.hasVisual=true;f.player.illusionBase=100
    f.victim.level.current=999;f.victim.effects.resistmagicka=50
    f.victim.effects.spellabsorption=50;f.victim.effects.reflect=100
    local packages=f.packages;local bolt=f.launch(empowered,'paid-blind')
    assert(f.adds==0 and f.rawXp==0 and #f.deltaWrites==0 and #f.commits==1 and #f.refunds==0)
    f.hasVisual=false;f.player.illusionBase=0;f.impact(bolt)
    local penalty=empowered and 20 or 10
    near(state(f).power,penalty);near(f.lastHit.power,penalty*2)
    near(state(f).remaining,20);near(f.lastHit.durationSeconds,20)
    near(f.lastHit.wardPower,empowered and 52.5 or 35)
    assert(f.adds==1 and f.rolls==1 and f.lastAdd.caster==f.victim
        and f.lastAdd.ignoreResistances and f.lastAdd.ignoreSpellAbsorption and f.lastAdd.ignoreReflect)
    assert(f.lastAdd.id==(kind=='npc' and def.humanoidPayloadId or def.creaturePayloadId))
    near(f.owner.interface.getBlindPenalty(),0);near(f.victim.effects[effectId],7)
    assert(not state(f).sourceConfirmed and confirmations(f)==0 and #f.deltaWrites==0)
    f.impact(bolt);f.owner.eventHandlers.RequiemIllusionControlHit(f.lastHit)
    assert(f.adds==1 and f.rolls==1 and #f.commits==1)
    f.step(.25);near(f.rawXp,.025);near(f.owner.interface.getBlindPenalty(),penalty)
    near(f.owner.interface.getActiveStatuses()[1].power,penalty)
    near(f.victim.effects[effectId],7+penalty)
    near(f.types.Actor.activeEffects(f.victim):getEffect('blind').magnitude,0)
    assert(#f.deltaWrites==1 and state(f).appliedMagnitude==penalty and confirmations(f)==1
        and not f.cancelled and not f.owner.interface.isControlled() and not f.calmed
        and f.packages==packages and f.aiStarts==0 and #f.aiRemoves==0)
    local saved=f.reload();local xpSave=f.xpReceiver.engineHandlers.onSave()
    f.xpReceiver.engineHandlers.onLoad(xpSave);f.step(.25)
    near(f.rawXp,.05);near(f.victim.effects[effectId],7+penalty)
    assert(#f.deltaWrites==1 and confirmations(f)==1)
    f.paused=true;f.step(100);near(f.rawXp,.05);assert(#f.deltaWrites==1);f.paused=false
    f.victim.health.current=99
    assert(not f.owner.interface.onHostileHit({successful=true,attacker=f.player,damage={health=1}}))
    f.step(.25);near(f.owner.interface.getBlindPenalty(),penalty);near(f.rawXp,.075)
    f.sources:remove(state(f).activeSpellId);f.flush();f.owner.engineHandlers.onUpdate(.1)
    assert(not state(f));near(f.owner.interface.getBlindPenalty(),0);near(f.victim.effects[effectId],7)
    near(f.rawXp,.075);assert(#f.deltaWrites==2 and f.castXp==0)
    f.player:sendEvent('RequiemIllusionEffectTimeXp',{sourceId=saved.blind.sourceId,
        spellId=id,target=f.victim,totalSeconds=.75});near(f.rawXp,.075)
    assert(f.xpReceiver.engineHandlers.onSave().latest[f.victim.id..':blind'])
    f.close()
end end
report('PASS: fixed Visual20/40, actual ranged/Ward/absorption/MR once, level999, NIL source confirmation then additive custom delta, native Blind0, current-load/Dispel/XP and damage persistence')

for _,case in ipairs({{resistance=100,reason='resisted'},{resistance=97.55,reason='resisted'},
    {absorption=100,reason='absorbed'}})do
    f=fixture({ranged=true});f.victim.effects.resistmagicka=case.resistance
    f.victim.effects.spellabsorption=case.absorption;f.impact(f.launch(false))
    assert(f.result().reason==case.reason and f.adds==0 and f.rawXp==0 and #f.deltaWrites==0);f.close()
end
f=fixture();f.victim.effects.resistmagicka=97.5;f.cast();f.step(.1)
near(state(f).power,1);near(f.victim.effects[effectId],1);f.close()
f=fixture();f.victim.effects.resistmagicka=33;f.cast();f.step(.1)
near(state(f).power,13);f.victim.effects.resistmagicka=0;f.step(.1);near(state(f).power,13);f.close()
for _,options in ipairs({{kind='player'},{dead=true},{kind='creature',nativeType='undead'},
    {kind='creature',nativeType='daedra'},{kind='creature',recordId='centurion_sphere'}})do
    f=fixture(options);if options.dead then f.victim.dead=true end
    f.cast(100);assert(not state(f) and f.adds==0 and #f.deltaWrites==0);f.close()
end
f=fixture({foreign=11});f.cast(20.4);f.step(19);local first=state(f).activeSpellId
f.cast(19,2);assert(f.result().reason=='stronger-active');near(state(f).remaining,1)
f.cast(20.1,3);f.step(.1)
assert(not f.sources[first] and state(f).sourceId=='requiem:illusion:3' and state(f).power==20)
near(f.victim.effects[effectId],31);near(state(f).remaining,19.9)
f.victim.effects.weaknesstomagicka=500;f.cast(40,4);f.step(.1)
near(state(f).power,100);near(f.victim.effects[effectId],111)
f.sources.foreign={id=def.humanoidPayloadId,activeSpellId='foreign',caster=f.player,effects={{durationLeft=60}}}
f.owner.engineHandlers.onInactive();f.flush();near(f.victim.effects[effectId],11)
assert(f.sources.foreign and make.count(f)==1);f.close()
-- Multiple refreshes before the first NIL add binds retain its cancellation
-- receipt and apply only the latest source after exact cleanup.
f=fixture();f.cast(20);f.cast(40,2);f.cast(100,3)
assert(state(f).deferredAdd and #f.deltaWrites==0);f.step(.1);f.step(.1)
assert(f.adds==2 and make.count(f)==1 and #f.deltaWrites==1);near(f.victim.effects[effectId],100);f.close()
-- An ended stronger source cannot win priority over a fresh weaker source.
f=fixture();f.cast(40);f.step(.1);f.sources[state(f).activeSpellId]=nil
f.cast(20,2);assert(state(f).power==20 and state(f).deferredAdd)
f.step(grace);f.step(.1);near(f.victim.effects[effectId],20);f.close()
report('PASS: MR integer0.49/0.5/fractional boundaries, category exclusions, equal rounded refresh/weak spent/cap100, foreign preservation, queued latest replacement and ended-source priority')

-- Independent clocks: Courage does not cure Blind, and Blind never cancels AI,
-- control, Silence or another additive Charm source.
f=fixture({ranged=true});f.cast(10,1,'requiem_illusion_calm_touch',30);f.step(.1)
f.cast(1,2,'requiem_illusion_courage_touch',30);f.step(.1)
f.cast(20,3,'requiem_illusion_charm_touch',60);f.step(.1)
f.cast(1,4,'requiem_illusion_silence_target',5);f.step(.1)
f.cast(20,5);f.step(.1)
local saved=f.reload();near(f.victim.effects[effectId],20);near(f.victim.effects.charm,20)
assert(f.owner.interface.isCalmed() and f.owner.interface.isEncouraged() and f.owner.interface.isCharmed())
f.sources:remove(state(f).activeSpellId);f.flush();f.step(.1)
assert(not state(f) and f.owner.interface.isCalmed() and f.owner.interface.isEncouraged()
    and f.owner.interface.isCharmed() and f.owner.engineHandlers.onSave().silence)
near(f.victim.effects[effectId],0);near(f.victim.effects.charm,20)
local slots=f.xpReceiver.engineHandlers.onSave().latest
for _,slot in ipairs({'control','courage','charm','silence','blind'})do assert(slots[f.victim.id..':'..slot])end
f.close()
for _,fps in ipairs({30,60,144})do
    f=fixture({ranged=true,foreign=9});f.impact(f.launch(false))
    for _=1,21*fps do f.step(1/fps)end
    near(f.rawXp,2);near(f.victim.effects[effectId],9)
    assert(not state(f) and make.count(f)==0 and #f.deltaWrites==2);f.close()
end
for _,mode in ipairs({'queued-add-error','missing-marker','expired-before-confirmation','modifier-add-error',
    'dead','inactive','disabled','invalid-load','deferred-load'})do
    f=fixture({foreign=11})
    if mode=='queued-add-error' then f.addFault=true end
    f.cast();f.addFault=false
    if mode=='missing-marker' then f.queue={};f.owner.engineHandlers.onUpdate(grace+1)
    elseif mode=='expired-before-confirmation' then
        f.flush();for _,entry in pairs(f.sources)do if type(entry)=='table' then entry.effects[1].durationLeft=0 end end
        f.owner.engineHandlers.onUpdate(grace+1)
    elseif mode=='modifier-add-error' then f.modifyFault='add';f.step(.1);f.modifyFault=nil
    elseif mode=='deferred-load' then f.cast(40,2);f.reload()
    elseif mode~='queued-add-error' then
        f.step(.1)
        if mode=='dead' then f.victim.dead=true
        elseif mode=='inactive' then f.owner.engineHandlers.onInactive()
        elseif mode=='disabled' then balance.illusion.enabled=false
        elseif mode=='invalid-load' then local s=f.owner.engineHandlers.onSave();s.blind.power=-1;f.owner.engineHandlers.onLoad(s)end
    end
    f.step(.1);f.step(.1);balance.illusion.enabled=true
    assert(not state(f) and make.count(f)==0,mode)
    near(f.victim.effects[effectId],11)
    if mode=='queued-add-error' or mode=='missing-marker' or mode=='modifier-add-error'
        or mode=='expired-before-confirmation' or mode=='deferred-load' then
        assert(#f.deltaWrites==0 and #f.xp==0 and confirmations(f)==0,mode..' cannot confirm effect/XP/crime')
    end
    f.close()
end
-- Removal debt survives grace exhaustion, current save and repeated failure.
-- A new marker cannot overtake the unpaid native additive removal.
for _,fault in ipairs({'modifier','marker'})do
    f=fixture({foreign=8});f.cast();f.step(.1)
    if fault=='modifier' then f.modifyFault='remove' else f.removeFault=true end
    f.owner.engineHandlers.onInactive();local saved=f.reload()
    assert(#saved.cleanup==1);f.cast(40,2);assert(state(f).deferredAdd)
    f.step(grace+1);assert(not state(f) and #f.owner.engineHandlers.onSave().cleanup==1)
    near(f.victim.effects[effectId],fault=='modifier' and 28 or 8)
    f.modifyFault=nil;f.removeFault=false;f.step(.1);f.step(.1)
    near(f.victim.effects[effectId],8);assert(make.count(f)==0 and #f.owner.engineHandlers.onSave().cleanup==0)
    f.cast(40,3);f.step(.1);near(f.victim.effects[effectId],48);f.close()
end
report('PASS: independent control/Courage/Charm/Silence/Blind clocks, 30/60/144FPS expiry, pause/current-save no doubling, queued/native/modifier failures and persisted removal debt without phantom XP/crime')

local crimeSource=assert(read('tools/test_illusion_fear_target_crime.lua'):match('^(.-)\nlocal f=fixture%(%);local bolt='))
crimeSource=crimeSource:gsub('requiem_illusion_fear_target','requiem_illusion_blind_target')
crimeSource=crimeSource:gsub("assert%(def.kind=='fear' and def.delivery=='projectile' and not def.breakOnDamage%)",
    "assert(def.kind=='blind' and def.delivery=='projectile')",1)
local crimeFixture=assert(loadstring(crimeSource..'\nreturn fixture'))()
for _,mode in ipairs({'victim-only','witness','concealed','combat','previous-fear','modifier-failure','reflected'})do
    local c=enhance(crimeFixture(),0)
    if mode~='victim-only' then local witness=c.addActor('witness');if mode=='concealed' then witness.invisible=true end end
    if mode=='combat' then c.packages={{type='Combat',target=c.player}}end
    if mode=='previous-fear' then
        c.cast(20,100,'requiem_illusion_fear_touch',30);c.tick(.01)
        assert(c.owner.interface.isFeared() and c.aiStarts==1)
    end
    local before=#c.crimes
    if mode=='modifier-failure' then c.modifyFault='add'end
    if mode=='reflected' then
        local original=c.victim.sendEvent
        c.victim.sendEvent=function(actor,event,data)
            if event=='RequiemIllusionControlHit' then data.reflected=true end
            original(actor,event,data)
        end
    end
    local bolt=c.launch('blind-crime');c.impact(bolt)
    assert(#c.crimes==before and #c.deltaWrites==0,'queued marker cannot confirm Assault')
    c.tick(.01);c.tick(1.1)
    assert(#c.crimes==before+(mode=='witness' and 1 or 0),mode)
    if mode=='modifier-failure' then assert(not state(c) and confirmations(c)==0)
    else
        assert(state(c) and state(c).crimeSubmitted)
        if mode=='combat' or mode=='previous-fear' then assert(not state(c).crimeEligible)end
        if mode=='reflected' then assert(c.rawXp==0)end
        local active=c.owner.engineHandlers.onSave();local globals=c.global.engineHandlers.onSave()
        c.owner.engineHandlers.onLoad(active);c.global.engineHandlers.onLoad(globals)
        c.impact(bolt);c.tick(.1);assert(#c.crimes==before+(mode=='witness' and 1 or 0))
    end
    if mode~='previous-fear' then assert(c.aiStarts==0 and not c.calmed)end
    c.close()
end
report('PASS: actual witnessed Assault after confirmed native delta, victim-only/concealed/reflected/failed exclusions, ANY Combat and prior-Fear exemption, no duplicate crime/load/payment or AI suppression')
