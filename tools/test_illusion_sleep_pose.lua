-- Historical test path, now actual Sleep owner + shared native-KO ledger.
-- A narrow native-state model consumes committed raw Fatigue; its key timing
-- and root curve are fixtures, not proof of a real skeleton/engine animation.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local factory=assert(loadstring(assert(read('tools/test_illusion_control_actor.lua'):match('^(.-)\nlocal f=fixture%(%)'))..'\nreturn fixture'))()
local integrated=assert(loadstring(assert(read('tools/test_illusion_control_integration.lua'):match('^(.-)\nlocal f=integrated%(%)'))..'\nreturn integrated'))()
local balance=require('scripts.Requiem.balance_config')
local id='requiem_illusion_sleep_touch'
local function clearCombat(f)
    for n=#f.packages,1,-1 do if f.packages[n].type=='Combat' then table.remove(f.packages,n)end end
end
local function actor(options,touch)
    options=options or {};options.spellId=id
    local f=(touch and integrated or factory)(options);clearCombat(f)
    -- Sleep must not read/write controls or manually operate an animation.
    f.victim.controls=setmetatable({},{__index=function()error('Sleep read controls')end,
        __newindex=function()error('Sleep wrote controls')end})
    return f
end
local function state(f)return f.owner.engineHandlers.onSave().state end
local function key(f)return 'sleep:'..assert(state(f)).sourceId end
local function borrow(f,source)
    f.cast(20,source or 'native-sleep',true,id)
    assert(#f.statWrites==0,'unconfirmed native marker changed Fatigue')
    f.step(0);assert(f.owner.interface.isSleeping() and f.knockout.has(key(f)))
    assert(f.victim.paralyze==0 and f.rawFatigue<0)
    near(f.knockout.virtualCurrent(),100)
end
local function noManual(f)
    assert(#f.animation.plays==0 and #f.animation.cancels==0 and #f.animation.speeds==0,
        'Sleep must leave all animation/root motion/recovery to the engine')
    assert(f.aiStarts==0 and #f.aiRemoves==0 and #f.packages==3)
    assert(f.victim.fight.base==90 and f.victim.fight.modifier==0 and f.victim.flee.modifier==0)
end
local function restore(f,order,ownerSave,ledgerSave)
    ownerSave=ownerSave or f.owner.engineHandlers.onSave()
    ledgerSave=ledgerSave or f.knockoutSave()
    f.commitFatigue();local raw,writes,adds,reports=f.rawFatigue,#f.statWrites,f.adds,#f.xp
    local oldSelf,oldI=package.loaded['openmw.self'],package.loaded['openmw.interfaces']
    package.loaded['openmw.self'],package.loaded['openmw.interfaces']=f.victim,f.interfaces
    package.loaded['scripts.Requiem.native_knockout']=nil
    package.loaded['scripts.Requiem.illusion_sleep_pose']=nil
    f.knockout=require('scripts.Requiem.native_knockout').new()
    f.interfaces.Combat.requiemNativeKnockout=f.knockout
    f.owner=dofile('scripts/Requiem/illusion_control_actor.lua')
    f.interfaces.RequiemIllusionControl=f.owner.interface
    if order=='actor-first' then f.owner.engineHandlers.onLoad(ownerSave);f.knockout.onLoad(ledgerSave)
    else f.knockout.onLoad(ledgerSave);f.owner.engineHandlers.onLoad(ownerSave)end
    -- Native saves do not promise the same fall/getup phase. This model resets
    -- native controller animation while retaining engine stats + Lua owners.
    f.nativeKO.phase='standing';f.nativeKO.knockedDown=false
    package.loaded['openmw.self'],package.loaded['openmw.interfaces']=oldSelf,oldI
    near(f.rawFatigue,raw)
    assert(#f.statWrites==writes and f.adds==adds and #f.xp==reports,
        'current-load replayed a Fatigue borrow/native marker/effect reward')
end

local f=actor({nativeRootDistance=9})
borrow(f)
assert(f.nativeKO.phase=='standing','cached Lua stat write must wait for the native frame')
f.step(.6);assert(f.nativeKO.phase=='loop' and f.nativeKO.knockedDown and f.nativeKO.starts==1)
near(f.nativeKO.rootDistance,9);near(f.victim.position.x,9)
f.step(10);assert(f.nativeKO.phase=='loop' and f.nativeKO.starts==1 and f.rawFatigue<0)
near(f.knockout.virtualCurrent(),100);noManual(f)
assert(f.owner.interface.onHostileHit({attacker=f.player,successful=true,damage={health=0}}))
f.flush();f.commitFatigue();near(f.rawFatigue,100)
assert(not state(f) and not f.knockout.isActive() and f.nativeKO.knockedDown,
    'effect ends immediately, engine owns the remaining recovery')
f.step(2);assert(f.nativeKO.phase=='standing' and not f.nativeKO.knockedDown)
noManual(f);f.close()
report('PASS: confirmed inert marker acquires native underflow once; engine model owns speed1 fall/loop/root/getup without Lua animation/controls/AI writes')

for _,fps in ipairs({30,60,144})do
    f=actor(nil,true);f.release(false,'full-native-sleep')
    for _=1,30*fps do f.step(1/fps)end
    near(f.rawXp,3);near(f.rawFatigue,100)
    assert(not state(f) and not f.knockout.isActive() and f.victim.paralyze==0 and f.castXp==0)
    assert(f.nativeKO.starts==1 and f.nativeKO.knockedDown)
    f.step(2);assert(not f.nativeKO.knockedDown);near(f.rawXp,3);noManual(f);f.close()
end
f=actor(nil,true);f.release(false,'paused');f.step(.7)
local owner,ledger,clock,raw,xp=f.owner.engineHandlers.onSave(),f.knockoutSave(),f.nativeKO.time,f.rawFatigue,f.rawXp
f.paused=true;f.step(90)
near(f.rawXp,xp);near(f.rawFatigue,raw);near(f.nativeKO.time,clock)
near(state(f).remaining,owner.state.remaining);near(f.knockoutSave().offset,ledger.offset)
f.paused=false;f.step(.3);near(f.rawXp,xp+.03);f.close()
report('PASS:30/60/144FPS complete30s/3XP native lease and immediate resource return; pause freezes source/time/ledger/native animation')

for _,order in ipairs({'actor-first','combat-first'})do
    f=actor(nil,true);f.release(false,'load-'..order);f.step(.7)
    local elapsed,remaining,xp=state(f).elapsed,state(f).remaining,f.rawXp
    restore(f,order);f.step(0)
    near(state(f).elapsed,elapsed);near(state(f).remaining,remaining);near(f.rawXp,xp)
    assert(f.knockout.has(key(f)) and f.rawFatigue<0 and f.adds==1)
    f.step(.3);near(f.rawXp,xp+.03)
    f.owner.interface.onHostileHit({attacker=f.player,successful=true,damage={health=0}})
    f.flush();f.commitFatigue();near(f.rawFatigue,100);assert(not f.knockout.isActive());noManual(f);f.close()
end
f=actor();borrow(f);f.step(.8)
local oldKey,writes,starts=key(f),#f.statWrites,f.nativeKO.starts
f.cast(20,'native-refresh',true,id)
assert(not f.knockout.has(oldKey) and f.knockout.has('sleep:native-refresh'))
assert(#f.statWrites==writes,'strongest-slot Sleep refresh must transfer the existing borrow')
f.step(.1);assert(state(f).sourceId=='native-refresh' and f.nativeKO.starts==starts)
near(f.knockout.virtualCurrent(),100)
f.cast(20,'courage',true,'requiem_illusion_courage_touch',30);f.step(.1)
assert(f.owner.interface.isEncouraged() and f.owner.interface.isSleeping())
f.cast(30,'calm-replacement',true,'requiem_illusion_calm_touch');f.step(.1)
assert(f.owner.interface.isCalmed() and f.owner.interface.isEncouraged() and not f.knockout.isActive())
near(f.rawFatigue,100);f.close()
report('PASS: either current-save load order preserves exact resources/source/time/XP; Sleep refresh transfers debt and Calm replacement preserves independent Courage')

-- Restoring gathered source ownership cannot keep an orphaned Sleep borrow;
-- another Requiem knockout owner remains intact.
f=actor();borrow(f);f.knockout.begin('combat:knockdown');f.commitFatigue()
local ownerSave,ledgerSave=f.owner.engineHandlers.onSave(),f.knockoutSave()
f.sources[ownerSave.state.activeSpellId]=nil
restore(f,'actor-first',ownerSave,ledgerSave);f.step(0)
assert(not state(f) and not f.knockout.has('sleep:'..ownerSave.state.sourceId)
    and f.knockout.has('combat:knockdown') and f.rawFatigue<0)
f.knockout.finish('combat:knockdown');f.commitFatigue();near(f.rawFatigue,100);f.close()
f=actor();f.nativeSetFatigue(-25);f.cast(20,'natural-ko',true,id);f.step(0)
near(f.knockout.virtualCurrent(),-25);assert(f.rawFatigue<0)
f.nativeFatigueDelta(10);f.step(.1);near(f.knockout.virtualCurrent(),-15)
f.owner.interface.onHostileHit({attacker=f.player,successful=true,damage={health=0}})
f.flush();f.commitFatigue();near(f.rawFatigue,-15);assert(not f.knockout.isActive())
f.step(2);assert(f.nativeKO.knockedDown,'Sleep cannot cure a genuine native resource knockout');f.close()
report('PASS: orphan current-save Sleep leases restore without touching combat leases; foreign natural Fatigue knockout survives wake with real additive resource changes')

-- The actual Requiem successful-hit tail releases the borrow. OpenMW0.51
-- omw/combat/local.lua then calls Actor._onHit: first cached stat schedules a
-- StatUpdateAction, then _onHit schedules HitAction; delayed actions run FIFO.
-- Model that native queue, rather than applying damage before the cached write.
local tailBody=assert(read('scripts/Requiem/combat.lua'):match('(interface%.adjustDamageForDifficulty = function%(attack, defendant%).-\nend)'))
local construct=assert(loadstring('return function(interface,baseCombat,I,self)\n'..tailBody..'\nend'))()
for _,successful in ipairs({true,false})do
    f=actor();borrow(f);f.nativeFatigueDelta(-20)
    local combat=f.interfaces.Combat;combat.ATTACK_SOURCE_TYPES={Magic='magic',Melee='melee',Ranged='ranged',Unspecified='unspecified'}
    local interface={};construct(interface,{adjustDamageForDifficulty=function()end},f.interfaces,f.victim)
    local hit={attacker=f.player,sourceType='melee',successful=successful,damage={health=0,fatigue=10}}
    f.delayedActions={};interface.adjustDamageForDifficulty(hit)
    f.delayedActions[#f.delayedActions+1]=function()
        if hit.successful then f.rawFatigue=f.rawFatigue-hit.damage.fatigue end
    end
    local actions=f.delayedActions;f.delayedActions=nil
    for _,action in ipairs(actions)do action()end
    if successful then
        assert(not state(f) and not f.knockout.isActive() and #actions==2)
        near(f.rawFatigue,70)
    else assert(f.owner.interface.isSleeping() and #actions==1);near(f.knockout.virtualCurrent(),80)end
    assert(hit.damage.fatigue==10 and hit.damage.health==0,'wake must not manufacture a second damage packet')
    f.close()
end
report('PASS: actual Combat wake tail plus FIFO native stat/hit model restores own offset before accepted damage; failed contact preserves Sleep and damage is applied once')

for _,reason in ipairs({'source-loss','death','inactive','disabled','disabled-before-confirm','pending-marker'})do
    f=actor();f.cast(20,'end-'..reason,true,id)
    if reason=='disabled-before-confirm' then balance.illusion.sleepKnockout.enabled=false
    elseif reason=='pending-marker' then f.queue={}end
    if reason~='disabled-before-confirm' and reason~='pending-marker' then f.step(.2)end
    if reason=='source-loss' then f.sources[state(f).activeSpellId]=nil
    elseif reason=='death' then f.victim.dead=true;f.victim.health.current=0
    elseif reason=='inactive' then f.owner.engineHandlers.onInactive()
    elseif reason=='disabled' then balance.illusion.sleepKnockout.enabled=false end
    f.step(reason=='pending-marker' and 3 or .1)
    balance.illusion.sleepKnockout.enabled=true
    assert(not state(f) and not f.knockout.isActive() and f.victim.paralyze==0)
    near(f.rawFatigue,100);noManual(f)
    if reason=='pending-marker' or reason=='disabled-before-confirm' then assert(#f.xp==0 and #f.statWrites==0)end
    f.close()
end
f=actor();f.fatigueReadOnly=true;f.cast(20,'unavailable',true,id);f.step(.1)
assert(not state(f) and not f.knockout.isActive() and #f.xp==0 and #f.statWrites==0)
near(f.rawFatigue,100);f.close()
f=actor();borrow(f);f.nativeFatigueDelta(-13);f.fatigueReadOnly=true
f.owner.interface.onHostileHit({attacker=f.player,successful=true,damage={health=0}});f.flush()
assert(not state(f) and f.knockout.has('sleep:native-sleep') and f.rawFatigue<0)
f.fatigueReadOnly=false;f.step(.1);near(f.rawFatigue,87);assert(not f.knockout.isActive())
noManual(f);f.close()
f=actor();f.nativeSetFatigue(70);f.cast(20,'hold-failed',true,id);f.step(0)
f.nativeFatigueDelta(5);f.fatigueReadOnly=true;f.step(.1)
assert(not state(f) and #f.xp==0 and f.knockout.has('sleep:hold-failed'),
    'an unmaintainable underflow must stop Sleep before earning more effect time')
f.fatigueReadOnly=false;f.step(0);near(f.rawFatigue,75);assert(not f.knockout.isActive())
noManual(f);f.close()
report('PASS: source/death/inactive/disable cleanup, unconfirmed/native-unavailable no borrow/reward, failed release retries own exact debt without keeping Sleep')
