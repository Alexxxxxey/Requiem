-- Real PLAYER controller functions and full NPC controller; engine input,
-- animation and transaction boundaries are mocked. Not native game validation.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end

-- Reuse the existing scroll authority/controller fixture without executing its
-- regression cases or copying any casting/resolver implementation.
local prefix=assert(read('tools/test_release_scroll_controller.lua'):match('^(.-)\nlocal releaseDefinitions={}'))
local fixture=assert(loadstring(prefix..[[
return {env=env,Actor=Actor,I=I,self=self,profiles=profiles,rules=rules,
 frame=frame,reset=reset,select=select,begin=begin,prepared=prepared,
 release=release,payAndComplete=payAndComplete,
 choose=function(id)reset();selectedItem=nil;selectedSpell=id end,
 chooseItem=function()reset();selectedSpell=nil;selectedItem={recordId='enchanted-ring',isValid=function()return true end}end,
 quick=function(v)physicalQuick=v end,use=function(v)physicalUse=v end,
 phase=function(v)phase=v end,
 counters=function()return {dispatch=dispatches,native=native,cost=costCalls,
     stat=statReads,removed=removals,scrollRefund=refunds}end}
]]))()
local f,e,I=fixture,fixture.env,fixture.I
local silence=0
f.Actor.activeEffects=function()return {getEffect=function(_,id)
 assert(id=='silence' or id=='sound');return {magnitude=id=='silence' and silence or 0}
end}end
package.loaded['scripts.Requiem.casting_status_rules']=nil
e.castingStatus=require('scripts.Requiem.casting_status_rules')
e.empoweredForReady=function()return false,nil end
local bank,reserves,refunds,commits,serial,owed=100,0,0,0,0,{}
I.RequiemMagicCostTransaction={
 reserveDirectCast=function()
  serial=serial+1;local token='reservation-'..serial
  bank=bank-10;reserves=reserves+1;owed[token]=10;return true,token,10
 end,
 refundDirectReservation=function(token)
  assert(owed[token],'reservation refunded twice');bank=bank+owed[token]
  owed[token]=nil;refunds=refunds+1;return true
 end,
 commitDirectReservation=function(token)
  assert(owed[token]);owed[token]=nil;commits=commits+1;return true
 end,
 commitDirectCast=function()error('unexpected unreserved ordinary cast')end,
 prepareCast=function()error('unexpected native spell fallback')end,
}
local scroll
for _,def in ipairs(f.rules.definitions())do
 if def.castType=='release' and f.profiles.releaseExecutor(f.profiles.get(def.spellId))=='ability-direct' then scroll=def;break end
end
assert(scroll,'existing ability-direct scroll fixture')
local spell=scroll.spellId
local function selectSpell()
 silence=0;f.choose(spell);assert(bank==100 and next(owed)==nil)
end
local function held(quick,seconds)
 if quick then f.quick(true)else f.use(true)end
 f.frame(0);f.frame(seconds or .01)
end

-- Native aggregate (including foreign Silence) rejects both entry paths before
-- any reservation, animation, effect, upkeep or skill progress.
selectSpell();silence=1
local reservedBefore=reserves
e.beginPress();assert(e.pressKind=='blocked' and reserves==reservedBefore)
e.endPress();e.beginReadyPress()
assert(not e.readyProfile and reserves==reservedBefore and f.counters().dispatch==0)

-- Ordinary Quick/Ready owners cancel in both preparation and READY. Keeping
-- the physical button held after Silence expires must not restart the cast.
for _,quick in ipairs({true,false})do
 for _,ready in ipairs({false,true})do
  selectSpell();local r,rr,d=reserves,refunds,f.counters().dispatch
  held(quick,ready and 3 or .01)
  assert(reserves==r+1 and bank==90)
  if ready then assert(e.profileReady or e.readyPrepared)end
  silence=1;f.frame(.01)
  assert(refunds==rr+1 and bank==100 and not e.readyProfile and not e.channelPreparation)
  f.frame(1);assert(refunds==rr+1 and reserves==r+1)
  silence=0;f.frame(1)
  assert(reserves==r+1 and f.counters().dispatch==d,'held input automatically resumed')
  f.quick(false);f.use(false);f.frame(0)
  assert(refunds==rr+1 and f.counters().dispatch==d)
 end
end
report('PASS Silence PLAYER: native aggregate blocks Quick/Ready before reserve; preparation/READY refund once; held input never auto-resumes')

-- Channel preparation and an already activated channel lose their owner without
-- starting it again or entering the ordinary Magicka reservation path.
local channelId='requiem_detect_life_spell'
assert(f.profiles.get(channelId).type=='channel')
local active,starts,stops,cancels=false,0,0,0
I.RequiemDetectChannel={canStart=function()return true end,isActive=function()return active end,
 cancelPreparation=function()cancels=cancels+1 end,
 setExternalActive=function(v)active=v;if v then starts=starts+1 else stops=stops+1 end;return true end}
for _,prepared in ipairs({false,true})do
 silence=0;f.choose(channelId);local r,s=reserves,starts
 held(true,prepared and 3 or .01)
 assert(reserves==r)
 if prepared then assert(active and starts==s+1)else assert(e.channelPreparation and starts==s)end
 silence=1;f.frame(.01)
 assert(not active and not e.channelPreparation and reserves==r)
 silence=0;f.frame(1);assert(starts==s+(prepared and 1 or 0))
 f.quick(false);f.frame(0)
end
assert(cancels>0 and stops>0)
report('PASS Silence PLAYER channels: preparation and active owner stopped; no ordinary reserve, delayed activation or held restart')

-- A Silence appearing after the frame-level check but before direct release is
-- caught by the real executor gate, with one refund and no native fallback.
selectSpell();held(true,3)
local baseStop=e.stopPreparationAnimation
e.stopPreparationAnimation=function(reason,release)
 if release then silence=1 end;return baseStop(reason,release)
end
local rr,d=refunds,f.counters().dispatch
f.quick(false);f.frame(0)
assert(e.quickReleasePending);e.finishQuickRelease();e.finishQuickRelease()
assert(refunds==rr+1 and bank==100 and f.counters().dispatch==d)
e.stopPreparationAnimation=baseStop
selectSpell();held(false,3);f.use(false);f.frame(0)
assert(e.readyReleasePending)
silence=1;rr=refunds;d=f.counters().dispatch
e.finishReadyRelease();e.finishReadyRelease()
assert(refunds==rr+1 and bank==100 and f.counters().dispatch==d)

-- An enchanted item has no selected spell ID. It retains the original multi-
-- frame Quick owner and native item release even while Silence is active.
silence=0;f.chooseItem();silence=1
local nativeCasts=0;e.triggerUnprofiled=function()nativeCasts=nativeCasts+1 end
held(true,.02);assert(e.pressKind=='legacy-normal' and e.pressSpellId==nil)
f.frame(.02);f.frame(.02)
assert(e.pressKind=='legacy-normal')
f.quick(false);f.frame(0);assert(nativeCasts==1 and bank==100)
report('PASS Silence PLAYER final release: late Quick/Ready gate refunds once; multi-frame enchanted-item Quick remains usable')

-- Use the actual selected item, GLOBAL payment and one-shot receipt. Silence
-- must not reset a verified scroll during preparation, READY or paid release.
for _,quick in ipairs({true,false})do
 silence=0;local stack=f.select(scroll,2);silence=1
 local r,d,removed=reserves,f.counters().dispatch,f.counters().removed
 f.begin(quick);f.frame(.01)
 assert((quick and e.pressScrollSource)or(not quick and e.readyScrollSource))
 f.prepared(quick);f.release(quick);f.payAndComplete()
 assert(stack.count==1 and f.counters().removed==removed+1 and f.counters().dispatch==d+1)
 assert(reserves==r and bank==100 and f.counters().cost==0 and f.counters().stat==0)
end
assert(commits==0 and f.counters().native==0)
report('PASS Silence PLAYER scrolls: actual Quick/Ready receipt survives; one scroll payment/release; no Magicka, empowerment or native fallback')

-- Borrow only the native animation fixture prefix; load the complete NPC
-- controller, including its real timer, prepared timeline and source guards.
package.loaded['scripts.Requiem.cast_animation']=nil
local nativePrefix=assert(read('tools/test_prepared_animation.lua'):match('^(.-)\nfor _,fp in ipairs'))
local n=assert(loadstring(nativePrefix..'\n'..[[
return {self=self,I=I,anim=anim,bump=function(dt)if playing then clock=clock+speed*dt end end}
]]))()
local npcSilence,lateGate,reads=0,false,0
local value,writes,executed=100,0,0
local magicka=setmetatable({base=100,modifier=0},{__index=function(_,k)if k=='current'then return value end end,
 __newindex=function(t,k,v)if k=='current'then value=v;writes=writes+1 else rawset(t,k,v)end end})
n.self.position={x=0,y=0,z=0};n.self.id='npc';n.self.recordId='npc'
local actor={STANCE={Spell=1},setStance=function()end,
 activeEffects=function()return {getEffect=function(_,id)
  assert(id=='silence' or id=='sound')
  if id=='sound'then return {magnitude=0}end
  reads=reads+1
  if lateGate then lateGate=false;npcSilence=1;return {magnitude=0}end
  return {magnitude=npcSilence}
 end}end,
 stats={dynamic={magicka=function()return magicka end,health=function()return {current=100}end}}}
package.loaded['openmw.types']={Actor=actor}
package.loaded['openmw.core']={isWorldPaused=function()return false end,magic={spells={records={}}}}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.casting_vfx']={update=function()end,release=function()end,start=function()return true,{}end,stop=function()end}
package.loaded['scripts.Requiem.magic_cost_rules']={getCostBreakdown=function()return {finalCost=10}end}
package.loaded['scripts.Requiem.casting_status_rules']=nil
n.I.RequiemActorPerks={isActive=function()return true end}
n.I.RequiemConjuration={castDirect=function()executed=executed+1;return true,'summon'end}
n.I.RequiemSkillProgression={advance=function()error('Silence cancellation awarded XP')end}
local npc=dofile('scripts/Requiem/casting_controller_npc.lua')
local function tick(dt)n.bump(dt);npc.engineHandlers.onUpdate(dt)end
local function advance(t)for _=1,math.floor(t/.01+.5)do tick(.01)end end
local function resetNpc()
 npcSilence=0;lateGate=false;npc.engineHandlers.onLoad();value=100;writes=0;advance(.3)
end
local function request(mode,hold)
 return npc.interface.requestCast('requiem_conj_summon_scamp',nil,{mode=mode or 'empowered',readyHoldSeconds=hold})
end
resetNpc();npcSilence=1
local ok,reason=request();assert(not ok and reason=='silenced' and writes==0 and not npc.interface.isCasting())
for _,phase in ipairs({'preparing','ready','releasing'})do
 resetNpc();assert(request('empowered',phase=='ready' and 5 or nil))
 assert(value==85 and writes==1)
 if phase~='preparing'then advance(.45)end
 assert(npc.interface.getState().phase==phase)
 npcSilence=1;tick(.01)
 assert(value==100 and writes==2 and not npc.interface.isCasting() and executed==0)
 advance(1);npcSilence=0;advance(1)
 assert(value==100 and writes==2 and executed==0 and not npc.interface.isCasting())
end
-- Quick (timer-only) and Empowered (same native animation) both recheck at the
-- final release after an initially clear onUpdate check in that same frame.
for _,mode in ipairs({'quick','empowered'})do
 resetNpc();assert(request(mode))
 if mode=='empowered'then advance(.45);assert(npc.interface.getState().phase=='releasing')end
 local before=reads;lateGate=true;tick(mode=='quick' and 1 or .29)
 assert(reads>=before+2 and value==100 and writes==2 and executed==0 and not npc.interface.isCasting())
 npcSilence=0;advance(1);assert(writes==2 and executed==0)
end
resetNpc();assert(request('empowered'));advance(.45);advance(.29)
assert(executed==1 and value==85 and writes==1 and not npc.interface.isCasting())
report('PASS Silence full NPC controller: request/preparation/READY/release blocked or canceled; one refund; late Quick/Empowered release rechecks; no retry, upkeep or XP; unsilenced control casts once')
