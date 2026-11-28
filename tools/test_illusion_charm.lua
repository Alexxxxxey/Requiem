-- Actual Charm Touch/global/Ward/victim/XP modules and existing social consumers.
-- Engine add returns NIL, exposes sources only after its queue is applied, and
-- activeEffects.modify synchronously accepts an integer additive delta.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,debug.traceback(tostring(a)..' ~= '..tostring(b)))end
local source=read('tools/test_illusion_control_actor.lua')
local base=assert(loadstring(assert(source:match('^(.-)\nlocal f=fixture%(%)'))..'\nreturn fixture'))()
source=read('tools/test_illusion_control_integration.lua')
local integrated=assert(loadstring(assert(source:match('^(.-)\nlocal f=integrated%(%)'))..'\nreturn integrated'))()
local balance=require('scripts.Requiem.balance_config')
local id='requiem_illusion_charm_touch'
local def=assert(balance.illusion.controls[id])
local sourceGrace=balance.illusion.controlSourceGraceSeconds or balance.illusion.sourceGraceSeconds
local function state(f)return f.owner.engineHandlers.onSave().charm end
local function count(f,name)
    local n=0;for _,event in ipairs(f.globals)do if event.event==name then n=n+1 end end;return n
end
local function nativeCount(f)
    local n=0;for _,entry in pairs(f.sources)do if type(entry)=='table' and entry.activeSpellId then n=n+1 end end;return n
end
local function fixture(options)
    options=options or {};options.spellId=id
    local f=(options.integrated and integrated or base)(options)
    f.packages={{type='Follow',target=f.player},{type='Travel'},{type='Pursue'}}
    f.deltaWrites={};f.victim.effects.charm=options.foreignCharm or 0
    f.types=package.loaded['openmw.types'];f.core=package.loaded['openmw.core']
    local oldEffects=f.types.Actor.activeEffects
    f.types.Actor.activeEffects=function(actor)
        local effects=oldEffects(actor)
        effects.modify=function(_,delta,key)
            assert(actor==f.victim and key=='charm' and delta==math.floor(delta))
            if f.modifyFault=='all' or f.modifyFault=='add' and delta>0
                or f.modifyFault=='remove' and delta<0 then error('native Charm modifier unavailable')end
            actor.effects[key]=(actor.effects[key] or 0)+delta
            f.deltaWrites[#f.deltaWrites+1]=delta
        end
        effects.set=function()error('Charm must not overwrite aggregate native effects')end
        effects.remove=function()error('Charm must not purge foreign sources')end
        return effects
    end
    -- Native derived disposition includes aggregate Charm, clamped0..100;
    -- changing a quest/base value is independent of temporary effect ownership.
    f.types.NPC.getBaseDisposition=function(actor)return actor.disposition end
    f.types.NPC.getDisposition=function(actor)return math.max(0,math.min(100,
        actor.disposition+(actor.effects.charm or 0)))end
    f.types.NPC.setBaseDisposition=function()error('Charm must not write base disposition')end
    f.types.NPC.modifyBaseDisposition=function()error('Charm must not write base disposition')end
    local oldRemove=f.sources.remove
    f.sources.remove=function(active,activeId)
        if f.removeFault then error('native exact marker removal unavailable')end
        oldRemove(active,activeId)
    end
    local oldAdd=f.sources.add
    f.sources.add=function(active,params)
        local returned=oldAdd(active,params);assert(returned==nil,'installed0.51 add has no returned ID')
        return nil
    end
    assert(f.sources.getByActiveSpellId==nil,'installed0.51 has iteration, not an invented lookup method')
    f.cast=function(power,sourceId,wardChecked,spell,duration)
        f.owner.eventHandlers.RequiemIllusionControlHit({attacker=f.player,spellId=spell or id,
            sourceId=sourceId or 'requiem:illusion:1',power=power or 20,durationSeconds=duration or 60,
            wardPower=30,token=7,wardChecked=wardChecked~=false})
    end
    f.reload=function()
        local saved=f.owner.engineHandlers.onSave();local adds,writes=f.adds,#f.deltaWrites
        f.owner.engineHandlers.onLoad(saved)
        assert(f.adds==adds and #f.deltaWrites==writes,'current load must not re-add/modify the persisted source')
        return saved
    end
    if options.integrated then
        f.playerInterfaces.RequiemTargetedSpells=f.client.interface
        f.bank={};f.reserves=0;f.player.magicka.current=10000
        local cost=f.playerInterfaces.RequiemMagicCostTransaction
        cost.reserveDirectCast=function(spell,multiplier)
            assert(spell==id);f.reserves=f.reserves+1
            local token='charm-bank:'..f.reserves;local amount=def.baseCost*(multiplier or 1)
            f.bank[token]=amount;f.player.magicka.current=f.player.magicka.current-amount
            return true,token,amount
        end
        cost.commitDirectReservation=function(token)
            assert(f.bank[token],'only the actual reservation can commit once')
            f.commits[#f.commits+1]=token;f.bank[token]=nil;return true
        end
        cost.refundDirectReservation=function(token)
            assert(f.bank[token],'a spent bank cannot refund')
            f.player.magicka.current=f.player.magicka.current+f.bank[token]
            f.refunds[#f.refunds+1]=token;f.bank[token]=nil;return true
        end
        cost.commitDirectCast=function(spell,multiplier)
            local ok,token,amount=cost.reserveDirectCast(spell,multiplier)
            assert(ok and cost.commitDirectReservation(token));return true,token,amount
        end
        local profiles=require('scripts.Requiem.spell_cast_profiles')
        local controller=read('scripts/Requiem/casting_controller_player.lua')
        local helpers=assert(controller:match('(local function reserveDirectMagicCost%b().-)\nlocal function prepareMagicCost'))
        local direct=assert(controller:match('(local function commitDirectMagicCost%b().-)\nlocal function executeProfiledRelease'))
        local execute=assert(controller:match('(local function executeProfiledRelease%b().-)\nlocal function'))
        local chunk=assert(loadstring(helpers..'\n'..direct..'\n'..execute..'\nreturn executeProfiledRelease'))
        setfenv(chunk,setmetatable({I=f.playerInterfaces,profiles=profiles,balance=balance,cfg=balance.magicCasting,
            number=function(v,d)return tonumber(v) or d or 0 end,playPreparedReleaseSound=function()end,
            setCastMode=function()end,requiemDebugEnabled=function()return false end},{__index=_G}))
        f.execute=chunk();f.profile=assert(profiles.get(id))
        f.begin=function(route,empowered)
            local token
            if route=='ready' then local ok;ok,token=cost.reserveDirectCast(id,
                empowered and f.profile.empowered.magickaMultiplier or 1);assert(ok)end
            assert(f.execute(id,f.profile,route,empowered==true,f.profile.empowered,token,nil))
        end
        f.land=function(target)
            assert(f.rays[#f.rays],'Touch requires actual aimed rendering ray')
            f.rays[#f.rays]({hitObject=target or f.victim,hitPos=f.victim.position});f.drain()
        end
    end
    return f
end

assert(def.kind=='charm' and def.slot=='charm' and def.npcOnly and def.onlyOutOfCombat
    and def.inertPayload and def.basePower==20 and def.durationSeconds==60 and def.baseCost==30)
local f=fixture({integrated=true})
local rules=require('scripts.Requiem.illusion_control_rules')
assert(rules.ownerSlot(def)=='charm' and not rules.isCrimeControl(def))
for _,skill in ipairs({0,25,50,100,175})do
    f.player.illusionBase=skill
    near(rules.preview(f.player,id,false,false).power,20)
    near(rules.preview(f.player,id,true,false).power,20)
    local scaled=20*(1+math.min(skill,100)/100)
    near(rules.preview(f.player,id,false,true).power,scaled)
    near(rules.preview(f.player,id,true,true).power,scaled*2)
    near(rules.preview(f.player,id,true,true).durationSeconds,60)
end
f.close()
for _,route in ipairs({'ready','quick'})do for _,case in ipairs({
    {emotion=false,empowered=false,power=20,cost=30},
    {emotion=true,empowered=false,power=40,cost=30},
    {emotion=true,empowered=true,power=80,cost=45},
})do if route=='ready' or not case.empowered then
    f=fixture({integrated=true,foreignCharm=13});f.hasEmotion=case.emotion
    f.player.illusionBase=100;f.victim.level.current=999
    f.victim.effects.resistmagicka=50;f.victim.effects.spellabsorption=50
    f.victim.effects.reflect=100;local packages=f.packages
    local before=f.player.magicka.current;f.begin(route,case.empowered)
    f.hasEmotion=false;f.player.illusionBase=0;f.land()
    assert(f.result().result=='APPLIED' and f.reserves==1 and #f.commits==1 and #f.refunds==0 and next(f.bank)==nil)
    near(before-f.player.magicka.current,case.cost);near(f.lastHit.power,case.power)
    near(f.lastHit.wardPower,case.cost);near(state(f).power,case.power/2)
    assert(f.rolls==1 and count(f,'RequiemIllusionControlWardCheck')==1 and f.adds==1
        and f.lastAdd.caster==f.victim and f.lastAdd.id==def.humanoidPayloadId
        and f.lastAdd.ignoreResistances and f.lastAdd.ignoreSpellAbsorption and f.lastAdd.ignoreReflect)
    assert(not f.owner.interface.isCharmed() and f.victim.effects.charm==13 and #f.deltaWrites==0
        and f.rawXp==0 and f.castXp==0,'a NIL-return queued marker grants no bonus or XP')
    f.owner.eventHandlers.RequiemIllusionControlHit(f.lastHit)
    assert(f.adds==1 and f.rolls==1 and #f.commits==1)
    f.step(1);assert(f.owner.interface.isCharmed() and not f.owner.interface.isControlled())
    near(f.victim.effects.charm,13+case.power/2);near(f.rawXp,.1)
    assert(f.packages==packages and #f.aiRemoves==0 and f.aiStarts==0 and not f.cancelled and not f.calmed)
    assert(count(f,'RequiemIllusionCrimeConfirmed')==0 and next(f.global.engineHandlers.onSave().illusionCrime)==nil)
    local native=state(f).activeSpellId;local remaining=state(f).remaining
    local ownerSave=f.reload();local xpSave=f.xpReceiver.engineHandlers.onSave()
    f.xpReceiver.engineHandlers.onLoad(xpSave)
    assert(state(f).activeSpellId==native and f.owner.interface.isCharmed());near(state(f).remaining,remaining)
    f.paused=true;f.step(100);f.paused=false;near(f.rawXp,.1)
    f.victim.disposition=f.victim.disposition+12 -- a legitimate quest/base change during Charm
    f.step(1);near(f.rawXp,.2)
    f.sources:remove(native);f.flush();f.owner.engineHandlers.onUpdate(.1)
    assert(not f.owner.interface.isCharmed() and not state(f) and f.victim.disposition==37)
    near(f.victim.effects.charm,13);near(f.rawXp,.2)
    f.xpReceiver.eventHandlers.RequiemIllusionEffectTimeXp({spellId=id,target=f.victim,
        sourceId=ownerSave.charm.sourceId,totalSeconds=ownerSave.charm.elapsed})
    near(f.rawXp,.2);assert(f.xpReceiver.engineHandlers.onSave().latest[f.victim.id..':charm'])
    f.close()
end end end
report('PASS: actual normal Ready/Quick and prepared empowered Emotion20/40/80, frozen30/45 payment, one Ward/absorption/MR without level ceiling/native Reflect, NIL marker before one integer delta, separate XP/current save, foreign Charm and quest disposition preserved')

for _,options in ipairs({{kind='creature'},{kind='player'},{dead=true},
    {recordId='vampire_berne',vampirism=100}})do
    f=fixture(options);if options.dead then f.victim.dead=true end
    f.cast(1000);assert(f.result().result~='APPLIED' and f.adds==0 and #f.deltaWrites==0);f.close()
end
for _,case in ipairs({{resistance=100,reason='resisted'},{resistance=99,reason='resisted'},
    {absorption=100,reason='absorbed'}})do
    f=fixture({integrated=true});f.victim.effects.resistmagicka=case.resistance
    f.victim.effects.spellabsorption=case.absorption
    f.begin('quick',false);f.land()
    assert(f.result().result=='SPENT' and f.result().reason==case.reason
        and f.adds==0 and #f.deltaWrites==0 and f.rawXp==0 and #f.commits==1 and #f.refunds==0)
    f.close()
end
for _,phase in ipairs({'before-ward','after-ward','before-confirmation','active','missing-ai'})do
    f=fixture();if phase=='before-ward' then f.packages[#f.packages+1]={type='Combat',target=f.player}
    elseif phase=='missing-ai' then f.interfaces.AI=nil end
    if phase=='after-ward' then
        f.cast(20,nil,false);assert(count(f,'RequiemIllusionControlWardCheck')==1)
        f.packages[#f.packages+1]={type='Combat',target=f.player}
        f.cast(20,nil,true)
    else
        f.cast(20)
        if phase=='active' then f.step(.1);assert(f.owner.interface.isCharmed())end
        if phase=='before-confirmation' or phase=='active' then
            f.packages[#f.packages+1]={type='Combat',target=f.player}
        end
    end
    f.step(.1);assert(not f.owner.interface.isCharmed() and not state(f) and f.victim.effects.charm==0,phase)
    if phase~='active' then assert(#f.deltaWrites==0 and #f.xp==0,phase..' cannot receive a bonus/XP')end
    assert(#f.aiRemoves==0 and f.aiStarts==0 and not f.cancelled and not f.calmed)
    f.close()
end
report('PASS: living NPC-only eligibility, full/sub-integer resistance and absorption paid once, Combat before/after Ward/queued/active plus unavailable AI fail closed without AI or crime changes')

-- Two slots coexist. Charm never replaces/cures Courage or Calm, and Courage
-- does not cure/block Charm. Each actual source owns its own XP clock.
f=fixture({integrated=true});f.cast(10,'requiem:illusion:1',true,'requiem_illusion_calm_touch',30)
f.step(.1);local calm=f.owner.engineHandlers.onSave().state.activeSpellId
f.cast(1,'requiem:illusion:2',true,'requiem_illusion_courage_touch',30);f.step(.1)
local courage=f.owner.engineHandlers.onSave().courage.activeSpellId
f.cast(20,'requiem:illusion:3');f.step(.1)
assert(f.owner.interface.isCharmed() and f.owner.interface.isCalmed() and f.owner.interface.isEncouraged()
    and nativeCount(f)==3 and f.sources[calm] and f.sources[courage])
local charm=state(f).activeSpellId
assert(f.owner.interface.onResolvedDamage({attacker=f.player,successful=true,damage={health=0}}));f.flush()
assert(not f.owner.interface.isCharmed() and f.victim.effects.charm==0
    and f.owner.interface.isCalmed() and f.owner.interface.isEncouraged() and not f.sources[charm])
local slots=f.xpReceiver.engineHandlers.onSave().latest
assert(slots[f.victim.id..':control'] and slots[f.victim.id..':courage'] and slots[f.victim.id..':charm'])
f.close()
for _,confirmed in ipairs({false,true})do
    f=fixture();f.cast(20);if confirmed then f.step(.1)end
    assert(not f.owner.interface.onHostileHit({attacker=f.player,successful=false,damage={health=0}}))
    assert(not f.owner.interface.onHostileHit({attacker=f.victim,successful=true,damage={health=0}}))
    assert(state(f),'miss/self callbacks must preserve Charm')
    assert(f.owner.interface.onHostileHit({attacker=f.player,successful=true,damage={health=0}}))
    f.step(.1);assert(not f.owner.interface.isCharmed() and f.victim.effects.charm==0 and nativeCount(f)==0)
    if not confirmed then assert(#f.deltaWrites==0 and #f.xp==0)end;f.close()
end
-- Weak sources are spent; equal/stronger refresh clean exactly one accepted
-- delta and marker, including multiple refreshes before the first NIL add lands.
f=fixture({foreignCharm=7});f.cast(40);f.step(.1);local first=state(f).activeSpellId
f.cast(20,'requiem:illusion:2');assert(f.result().reason=='stronger-active' and f.adds==1)
f.cast(40,'requiem:illusion:3');f.step(.1)
assert(f.adds==2 and not f.sources[first] and nativeCount(f)==1);near(f.victim.effects.charm,47)
f.cast(80,'requiem:illusion:4');f.step(.1);near(f.victim.effects.charm,87)
f.cast(20,'requiem:illusion:5');assert(f.result().reason=='stronger-active')
local owned=state(f).activeSpellId;f.sources[owned]=nil;f.owner.engineHandlers.onUpdate(0)
near(f.victim.effects.charm,7);f.cast(20,'requiem:illusion:6')
assert(state(f).deferredAdd and #f.deltaWrites==6)
f.step(sourceGrace);f.step(.1)
near(f.victim.effects.charm,27);f.close()
f=fixture();f.cast(20.4);f.step(.1);assert(state(f).power==20)
local rounded=state(f).activeSpellId;f.cast(20.1,'requiem:illusion:2');f.step(.1)
assert(state(f).sourceId=='requiem:illusion:2' and state(f).power==20 and not f.sources[rounded])
near(f.victim.effects.charm,20);f.close()
f=fixture();f.cast(20);f.cast(40,'requiem:illusion:2');f.cast(80,'requiem:illusion:3')
assert(state(f).deferredAdd and #f.deltaWrites==0);f.step(.1);f.step(.1)
assert(nativeCount(f)==1 and f.adds==2);near(f.victim.effects.charm,80);f.close()
report('PASS: independent Calm/Courage/Charm clocks, Courage coexistence, accepted hostile zero hit and queued cancellation, misses/self preserve, stronger/equal refresh and queued replacements preserve one source/delta')

for _,mode in ipairs({'add-failure','missing-native','modify-add-failure','remove-delta-failure','remove-marker-failure',
    'dead','inactive','disabled','pending-load','deferred-load'})do
    f=fixture({foreignCharm=11})
    if mode=='add-failure' then f.addFault=true end
    f.cast(20);f.addFault=false
    if mode=='missing-native' then f.queue={};f.owner.engineHandlers.onUpdate(sourceGrace+1)
    elseif mode=='modify-add-failure' then f.modifyFault='add';f.step(.1);f.modifyFault=nil;f.step(.1)
    elseif mode=='pending-load' then f.reload();f.step(.1);assert(f.adds==1);f.owner.engineHandlers.onInactive();f.flush()
    elseif mode=='deferred-load' then
        f.cast(40,'requiem:illusion:2');assert(state(f).deferredAdd);f.reload();f.step(.1)
    elseif mode~='add-failure' then
        f.step(.1);assert(f.owner.interface.isCharmed());near(f.victim.effects.charm,31)
        if mode=='remove-delta-failure' then
            f.modifyFault='remove';f.owner.interface.onHostileHit({attacker=f.player,successful=true,damage={health=0}})
            assert(not f.owner.interface.isCharmed());near(f.victim.effects.charm,31)
            f.owner.engineHandlers.onUpdate(sourceGrace+1)
            local saved=f.reload();assert(#saved.cleanup==1 and saved.cleanup[1].appliedMagnitude==20)
            f.modifyFault=nil;f.step(.1)
        elseif mode=='remove-marker-failure' then
            f.removeFault=true;f.owner.interface.onHostileHit({attacker=f.player,successful=true,damage={health=0}})
            near(f.victim.effects.charm,11);local writes=#f.deltaWrites
            f.reload();f.removeFault=false;f.step(.1);assert(#f.deltaWrites==writes,'marker retry cannot subtract twice')
        elseif mode=='dead' then f.victim.dead=true;f.step(.1)
        elseif mode=='inactive' then f.owner.engineHandlers.onInactive();f.flush()
        elseif mode=='disabled' then balance.illusion.enabled=false;f.reload();f.step(.1);balance.illusion.enabled=true end
    else f.step(.1)end
    f.step(.1);assert(not f.owner.interface.isCharmed() and not state(f) and nativeCount(f)==0,mode)
    near(f.victim.effects.charm,11);assert(f.victim.disposition==25,mode);f.close()
end
for _,fps in ipairs({30,60,144})do
    f=fixture({integrated=true,foreignCharm=9});f.begin('quick',false);f.land()
    for frame=1,fps*60 do f.step(1/fps)end
    assert(not f.owner.interface.isCharmed() and nativeCount(f)==0 and #f.deltaWrites==2)
    near(f.victim.effects.charm,9);near(f.rawXp,6);assert(f.castXp==0 and #f.commits==1);f.close()
end
report('PASS: NIL pending/current/deferred saves, exact additive cleanup/retry debts beyond grace, marker retry without double subtraction, add/confirmation failures, death/inactive/disabled, effect-time XP/expiry at30/60/144FPS')

-- Reuse the existing real Nightmare delivery/Combat-tail fixture rather than
-- fabricate an accepted damage event. Its nil-attacker nonlethal tick must end
-- Charm while its private source-bound exemption leaves native Sleep intact.
local nightmareSource=assert(read('tools/test_illusion_nightmare.lua'):match('^(.-)\nfor _,kind in ipairs'))
local nightmareHelpers=assert(loadstring(nightmareSource..'\nreturn {fixture=fixture,apply=apply,active=active,asleep=asleep}'))()
for _,accepted in ipairs({false,true})do
    local nf=nightmareHelpers.fixture();local o=nf.owners[1]
    local effects=o.types.Actor.activeEffects;local writes={};o.victim.effects.charm=7
    o.types.Actor.activeEffects=function(actor)
        local api=effects(actor)
        api.modify=function(_,delta,key)
            assert(actor==o.victim and key=='charm' and delta==math.floor(delta))
            o.victim.effects.charm=o.victim.effects.charm+delta;writes[#writes+1]=delta
        end
        return api
    end
    o.cast(20,'requiem:illusion:2000',true,id,60);nf.step(.1)
    assert(o.owner.interface.isCharmed());near(o.victim.effects.charm,27)
    if not accepted then o.deliveryFault='zero' end
    nightmareHelpers.apply(nf,o);nf.step(.25);nightmareHelpers.asleep(o)
    assert(o.packetCount==1 and nf.packets[1].attack.attacker==nil)
    if accepted then
        assert(not o.owner.interface.isCharmed() and #writes==2)
        near(o.victim.effects.charm,7);near(o.victim.health.current,98.75)
        near(nf.nightmareXp,.025);nightmareHelpers.active(o)
    else
        assert(o.owner.interface.isCharmed() and #writes==1 and not o.owner.interface.isNightmared())
        near(o.victim.effects.charm,27);near(o.victim.health.current,100);near(nf.nightmareXp,0)
    end
    nf.close()
end
report('PASS: actual Nightmare projectile/native marker/Combat resolved tail ends Charm on accepted nil-attacker damage while preserving Sleep/native KO; cancelled zero-health tick preserves Charm and Sleep')

-- Run the actual existing social formulas over the native disposition aggregate
-- exposed by our accepted Charm owner. No copied Charm/economy resolver.
f=fixture();f.victim.disposition=50
local speechPrefix=assert(read('scripts/Requiem/speechcraft.lua'):match('^(.-)\nlocal function actorKey'))
local moduleRequire=require
local consumerEnv=setmetatable({require=function(name)
    if name=='openmw.self' then return f.player end
    if name=='scripts.Requiem.pure_bonuses' then return {effectMagnitude=function()return 0 end}end
    if name=='openmw.interfaces' then return {RequiemPerks={getSpeechcraftStatus=function()return {silverTongue=true}end},
        RequiemLeveling={getSkillBase=function()return 20 end}}end
    return moduleRequire(name)
end},{__index=_G})
local chunk=assert(loadstring(speechPrefix..'\nreturn compute'));setfenv(chunk,consumerEnv);local compute=chunk()
local barrier={requiredDisposition=80,methods={persuade=true,intimidate=true,bribe=true}}
f.types.Actor.inventory=function()return {countOf=function()return 1000 end}end
local before=compute(barrier,f.victim)
local economy=read('scripts/Requiem/economy_barter_probe.lua')
local actualTrade=assert(economy:match('(local function dispositionTo%b().-)\nlocal function baseValue'))
local actualPrice=assert(economy:match('(local function priceFor%b().-)\nlocal function quoteSpellPurchase'))
local tradeEnv=setmetatable({NPC=f.types.NPC,Creature=f.types.Creature,self=f.player,balance=balance,
    tradeCfg=balance.economy.trade,number=function(v,d)return tonumber(v) or d or 0 end,
    clamp=function(v,lo,hi)return math.max(lo,math.min(hi,v))end,
    pureBonuses={effectMagnitude=function()return 0 end},haggleMath=dofile('scripts/Requiem/economy_haggling.lua'),
    playerSpeechcraft=function()return 20 end,speechcraftPerks=function()return {}end,
    oppositeSexMerchant=function()return false end},{__index=_G})
chunk=assert(loadstring(actualTrade..'\n'..actualPrice..'\nreturn {tradeFactor=tradeFactor,priceFor=priceFor}'))
setfenv(chunk,tradeEnv);local trade=chunk();local firstFactor=trade.tradeFactor(f.victim)
near(firstFactor,2.5);near(trade.priceFor(100,firstFactor,true),250)
f.cast(20);f.step(.1);local after=compute(barrier,f.victim)
near(after.disposition,70);near(after.gap,10)
near(before.persuadeRequired-after.persuadeRequired,25)
near(before.intimidationRequired-after.intimidationRequired,15)
near(before.bribeCost-after.bribeCost,100)
near(before.checkSpeech,after.checkSpeech);near(f.types.NPC.getBaseDisposition(f.victim),50)
local factor,_,haggling=trade.tradeFactor(f.victim);near(factor,2.4);assert(not haggling)
near(trade.priceFor(100,factor,true),240)
assert(trade.priceFor(100,factor,false)>trade.priceFor(100,firstFactor,false))
f.owner.interface.onHostileHit({attacker=f.player,successful=true,damage={health=0}});f.flush()
near(trade.tradeFactor(f.victim),firstFactor);near(compute(barrier,f.victim).disposition,50)
f.close()
report('PASS: actual Speechcraft gap/Persuade/Intimidate/Bribe and trade buy/sell consumers see temporary+20 derived disposition; Speech/perks/base unchanged and cleanup returns prices without a disposition snapshot')
