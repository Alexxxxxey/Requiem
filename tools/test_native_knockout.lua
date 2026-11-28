-- Actual shared underflow ledger. Only dynamic-stat cache/native commit is
-- mocked; this model does not establish real CharacterController behaviour.
local report=print
local balance=require('scripts.Requiem.balance_config')
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function fresh(current,maximum,shared)
    local f=shared or {raw=current or 100,writes={},actor={dead=false,enabled=true,health={current=100}}}
    f.actor.object=f.actor;f.actor.isValid=function()return true end
    local stat={base=maximum or 100,modifier=0}
    setmetatable(stat,{__index=function(s,key)
        if key=='current' then
            if f.getterFault then error('stat read unavailable')end
            return f.cached~=nil and f.cached or f.raw
        end
        if key=='modified' then return s.base+s.modifier end
    end,__newindex=function(s,key,value)
        if key=='current' then
            if f.setterFault then error('stat write unavailable')end
            f.cached=value;f.writes[#f.writes+1]=value
        else rawset(s,key,value)end
    end})
    f.stat=stat;f.commit=function()
        if f.cached~=nil then f.raw=f.cached;f.cached=nil end
    end
    f.delta=function(value)f.commit();f.raw=f.raw+value end
    package.loaded['openmw.self']=f.actor
    package.loaded['openmw.types']={Actor={isDead=function(a)return a.dead end,
        stats={dynamic={fatigue=function(a)assert(a==f.actor);return stat end,
            health=function(a)assert(a==f.actor);return a.health end}}}}
    package.loaded['openmw.core']={isWorldPaused=function()return f.paused end}
    package.loaded['openmw.interfaces']={Combat={}}
    package.loaded['scripts.Requiem.native_knockout']=nil
    local module=require('scripts.Requiem.native_knockout')
    f.ledger=module.new()
    package.loaded['openmw.interfaces'].Combat.requiemNativeKnockout=f.ledger
    -- Distinct facade cache, sharing only the supported actor interface.
    f.consumer=dofile('scripts/Requiem/native_knockout.lua')
    return f
end
local function unchanged(f,fn)
    f.commit();local before,count=f.raw,#f.writes;fn();f.commit()
    near(f.raw,before);assert(#f.writes==count,'idempotent ownership wrote the resource again')
end

local f=fresh();local m=f.ledger
local combat=package.loaded['openmw.interfaces'].Combat
local a=dofile('scripts/Requiem/native_knockout.lua')
local b=dofile('scripts/Requiem/native_knockout.lua')
assert(a~=b,'consumer caches must be independent')
combat.requiemNativeKnockout=nil
assert(not a.begin('sleep:too-early') and not b.isActive() and b.virtualCurrent()==nil)
assert(#f.writes==0,'a pre-Combat consumer created its own resource owner')
combat.requiemNativeKnockout=m
assert(a.begin('sleep:isolated'));f.commit();local sharedOffset=m.onSave().offset
assert(b.begin('combat:knockdown'));f.commit();near(m.onSave().offset,sharedOffset)
assert(a.has('combat:knockdown') and b.has('sleep:isolated'))
assert(a.finish('sleep:isolated'));f.commit();assert(f.raw<0 and b.has('combat:knockdown'))
local savedOwner=m.onSave();local newOwner=require('scripts.Requiem.native_knockout').new()
newOwner.onLoad(savedOwner);combat.requiemNativeKnockout=newOwner
assert(b.finish('combat:knockdown'));f.commit();near(f.raw,100)
assert(not a.isActive() and not newOwner.isActive(),'consumer retained an obsolete interface owner')
report('PASS: independent script facade caches delegate to one dynamically published Combat owner; no pre-interface borrow, second offset or stale owner')

f=fresh();m=f.ledger
assert(m.begin('sleep:a'));f.commit();assert(f.raw<0 and m.has('sleep:a'))
near(m.virtualCurrent(),100)
unchanged(f,function()assert(m.begin('sleep:a'));m.transfer('sleep:a','sleep:b')end)
assert(not m.has('sleep:a') and m.has('sleep:b'))
unchanged(f,function()m.finish('sleep:unrelated');m.update()end)
-- External native additive Fatigue loss is retained after the technical lease.
f.delta(-17);near(m.virtualCurrent(),83)
assert(m.finish('sleep:b'));f.commit();near(f.raw,83);assert(not m.isActive())
unchanged(f,function()m.finish('sleep:b');m.update()end)
report('PASS: real ledger begin/transfer/idempotence, external additive loss and exact once own release')

f=fresh();m=f.ledger
assert(m.begin('combat:knockdown'));assert(m.begin('sleep:a'));f.commit()
near(m.virtualCurrent(),100)
f.delta(-10);assert(m.finish('combat:knockdown'));f.commit()
assert(m.has('sleep:a') and f.raw<0);near(m.virtualCurrent(),90)
assert(m.transfer('sleep:a','sleep:b'));near(m.virtualCurrent(),90)
m.begin('sleep:stale');m.releaseOthers('sleep:','sleep:b');f.commit()
assert(not m.has('sleep:stale') and m.has('sleep:b'))
m.begin('combat:knockdown');m.releaseOthers('sleep:',nil);f.commit()
assert(m.has('combat:knockdown') and not m.has('sleep:b') and f.raw<0)
assert(m.finish('combat:knockdown'));f.commit();near(f.raw,90)
report('PASS: combat/Sleep overlapping leases share one debt; prefix reconciliation preserves other owners')

-- Genuine resource depletion remains negative after Sleep ends, and positive
-- native restoration can recover it without manufacturing a full refill.
for _,restore in ipairs({0,10,40})do
    f=fresh(-25);m=f.ledger;assert(m.begin('sleep:natural'));f.commit()
    near(m.virtualCurrent(),-25);f.delta(restore);m.update();f.commit()
    assert(f.raw<0);near(m.virtualCurrent(),-25+restore)
    assert(m.finish('sleep:natural'));f.commit();near(f.raw,-25+restore)
end
f=fresh();m=f.ledger;m.begin('sleep:cap');f.commit()
assert(m.setVirtualCurrent(100));f.commit()
f.delta(30);assert(m.setVirtualCurrent(math.min(100,m.virtualCurrent())));f.commit()
assert(f.raw<0);near(m.virtualCurrent(),100)
assert(m.setVirtualCurrent(42));f.commit();near(m.virtualCurrent(),42)
m.finish('sleep:cap');f.commit();near(f.raw,42)
report('PASS: true negative depletion, native restoration, virtual cap and owned writes retain resource semantics')

f=fresh();m=f.ledger;m.begin('sleep:saved');f.commit();f.delta(-9)
local saved=m.onSave();local raw,writes=f.raw,#f.writes
f=fresh(nil,100,f);m=f.ledger;m.onLoad(saved)
near(f.raw,raw);near(m.virtualCurrent(),91);assert(#f.writes==writes and m.has('sleep:saved'))
unchanged(f,function()m.begin('sleep:saved')end)
m.finish('sleep:saved');f.commit();near(f.raw,91)
-- Returned tables cannot mutate the private lease set.
f=fresh();m=f.ledger;m.begin('sleep:copy');f.commit()
local snapshot=m.snapshot();snapshot.leases['sleep:copy']=nil
assert(m.has('sleep:copy'))
saved=m.onSave();saved.leases['sleep:copy']=nil;assert(m.has('sleep:copy'))
local before=f.raw;m.onLoad(nil);near(f.raw,before);assert(not m.isActive())
report('PASS: current-save ledger assignment never reinjects; copied telemetry/save state cannot change ownership')

f=fresh();m=f.ledger;m.begin('sleep:retry');f.commit();f.delta(-7)
f.setterFault=true;assert(not m.finish('sleep:retry'))
assert(m.has('sleep:retry') and m.onSave().pendingRelease['sleep:retry'])
saved=m.onSave();raw=f.raw
f=fresh(nil,100,f);m=f.ledger;m.onLoad(saved);near(f.raw,raw)
assert(not m.update() and m.has('sleep:retry'))
f.setterFault=false;assert(m.update());f.commit();near(f.raw,93);assert(not m.isActive())
unchanged(f,function()m.update()end)
f=fresh();m=f.ledger;f.setterFault=true
assert(not m.begin('sleep:failed'));assert(not m.has('sleep:failed'))
f.setterFault=false;f.commit();near(f.raw,100)
f=fresh();m=f.ledger;m.begin('sleep:dead');f.commit();f.delta(-12)
f.actor.dead=true;f.actor.health.current=0;m.update();f.commit();near(f.raw,88);assert(not m.isActive())
unchanged(f,function()m.update()end)
report('PASS: failed stat writes retain pending exact release across load, failed begin is atomic, death restores once')

-- Exercise real consumers with only their unrelated helpers/context mocked.
local function read(path)local file=assert(io.open(path));local text=file:read('*a');file:close();return text end
local function extract(path,first,nextName)
    return assert(read(path):match('(local function '..first..'%b().-)\nlocal function '..nextName),path..':'..first)
end
local function compile(body,returns,env)
    local chunk=assert(loadstring(body..'\nreturn '..returns))
    setfenv(chunk,setmetatable(env,{__index=_G}));return chunk()
end
local function number(v,fallback)return tonumber(v) or fallback end
local function clamp(v,lo,hi)return math.max(lo,math.min(hi,v))end
local correctionBody=extract('scripts/Requiem/attribute_effects.lua','applyFatigueRegenCorrection','printSpellCostCapabilityStatus')
local movementBody=extract('scripts/Requiem/movement.lua','drainMovementFatigue','logNpcState')
local staminaBody=extract('scripts/Requiem/combat_stamina.lua','spendFatigue','getSkill')
local guardSpendBody=extract('scripts/Requiem/guard.lua','spendFatigue','sendAttackerFatigue')
local guardRefundBody=extract('scripts/Requiem/guard.lua','refundFatigue','lowerGuard')
local guardRatioBody=extract('scripts/Requiem/guard.lua','getFatigueRatio','getEndurance')
local guardContactBody=extract('scripts/Requiem/guard.lua','onAttackerFatigue','onUpdate')
local maximumBody=extract('scripts/Requiem/attribute_effects.lua','applyMaximumResourceBonus','applyPureMaximumResources')
local function correction(f,target)
    return compile(correctionBody,'applyFatigueRegenCorrection',{
        self=f.actor,Actor=package.loaded['openmw.types'].Actor,nativeKnockout=f.consumer or f.ledger,
        number=number,EPSILON=.0001,core={getGMST=function(key)
            return key=='fFatigueReturnBase' and 2.5 or key=='fFatigueReturnMult' and .02
        end},fatigueRegenSnapshot=function()
            return {maximum=f.stat.base+f.stat.modifier,pointsPerSecond=target}
        end})
end
local function costs(f)
    local maximum=function(s)return math.max(0,s.base+s.modifier)end
    local env={self=f.actor,nativeKnockout=f.consumer or f.ledger,number=number,EPSILON=.0001,
        getFatigue=function()return f.stat end,getFatigueStat=function()return f.stat end,
        dynamicMaximum=maximum,clamp=clamp,racialStaminaCostMultiplier=function()return 1 end,
        intoxicationStaminaCostMultiplier=function()return 1 end}
    local spend,refund=compile(staminaBody,'spendFatigue,refundFatigue',env)
    local guardSpend=compile(guardSpendBody,'spendFatigue',env)
    local guardRefund=compile(guardRefundBody,'refundFatigue',env)
    local guardRatio=compile(guardRatioBody,'getFatigueRatio',env)
    local guardContact=compile(guardContactBody,'onAttackerFatigue',env)
    f.actor.controls={run=true,sneak=false}
    local Actor=package.loaded['openmw.types'].Actor
    Actor.canMove=function()return true end -- Even stale axes/root motion reach the protective raw check.
    Actor.isSwimming=function()return false end
    local movement=compile(movementBody,'drainMovementFatigue',{
        self=f.actor,Actor=Actor,types={Creature={}},nativeKnockout=f.consumer or f.ledger,
        number=number,isMoving=function()return true end,cfg={runFatiguePerSecond=5},
        athleticsFatigueMultiplier=function()return 1 end,armorFatigueMultiplier=function()return 1 end,
        pure={get=function()return {}end,effectMagnitude=function()return 0 end},clamp=clamp,mobility={eaw=0}})
    return {spend=spend,refund=refund,guardSpend=guardSpend,guardRefund=guardRefund,
        guardRatio=guardRatio,guardContact=guardContact,movement=movement}
end

-- Native natural restoration happens before the Requiem percentage correction.
-- A full *virtual* resource still has a negative raw pool, so the engine keeps
-- adding its baseline. Equal-rate and both signed corrections must remove any
-- virtual overflow; the offset itself is never a clamp floor.
for _,target in ipairs({.8,4.5,7})do for _,start in ipairs({90,100,-20})do
    f=fresh(start);m=f.ledger;m.begin('sleep:regen');f.commit()
    local adjust=correction(f,target)
    for _=1,100 do
        f.delta(.45);adjust(100,{},.1);m.update();f.commit()
    end
    near(m.virtualCurrent(),math.min(100,start+target*10))
    assert(f.raw<0);m.finish('sleep:regen');f.commit()
    near(f.raw,math.min(100,start+target*10))
end end
-- Non-owned negative behaviour remains exactly the existing zero floor.
f=fresh(-20);correction(f,.8)(100,{},.1);f.commit();near(f.raw,0)
f=fresh(90);f.delta(.45);correction(f,.8)(100,{},.1);f.commit();near(f.raw,90.08)
f=fresh(100);local writes=#f.writes;correction(f,.8)(100,{},.1);f.commit()
assert(#f.writes==writes);near(f.raw,100)
-- Flat native restoration stays additive and is bounded again at release even
-- if a wake happens before the next correction interval.
f=fresh(92);m=f.ledger;m.begin('sleep:restore');f.commit();f.delta(4.45)
correction(f,.8)(100,{},.1);f.commit();near(m.virtualCurrent(),96.08)
f.delta(1000);m.finish('sleep:restore');f.commit();near(f.raw,100)
report('PASS: actual attribute correction signed/equal rates, virtual-full cap, owned negative vs unchanged non-owned floor, flat restore and capped immediate wake')

f=fresh(83);m=f.ledger;m.begin('sleep:costs');f.commit();local c=costs(f)
local writes=#f.writes
near(c.movement(1,50,0,true,false),0);near(c.spend(25),0);near(c.guardSpend(25),0)
near(c.guardRatio(),0);assert(#f.writes==writes)
near(m.virtualCurrent(),83);near(c.refund(30),17);f.commit();near(m.virtualCurrent(),100)
near(c.guardRefund(30),0);f.commit();near(m.virtualCurrent(),100)
c.guardContact({amount=17});f.commit();near(m.virtualCurrent(),83)
-- Native real Contact debt may exceed the virtual resource and must survive
-- Sleep release as genuine negative Fatigue, rather than a free recovery.
c.guardContact({amount=100});f.commit();near(m.virtualCurrent(),-17)
m.finish('sleep:costs');f.commit();near(f.raw,-17)
f=fresh(43);c=costs(f)
near(c.spend(100),43);f.commit();near(f.raw,0)
near(c.refund(20),20);f.commit();near(f.raw,20)
near(c.movement(.5,50,0,false,false),5);f.commit();near(f.raw,17.5)
near(c.guardSpend(7),7);f.commit();near(f.raw,10.5)
near(c.guardRefund(3),3);f.commit();near(f.raw,13.5)
near(c.guardRatio(),.135)
f=fresh(50);m=f.ledger;m.begin('sleep:failed-refund');f.commit();c=costs(f)
f.setterFault=true;near(c.refund(7),0);near(c.guardRefund(7),0);near(m.virtualCurrent(),50)
f.setterFault=false;m.finish('sleep:failed-refund');f.commit();near(f.raw,50)
report('PASS: actual movement/stamina/guard raw-KO gating prevents root/stale-input costs; virtual capped refunds/contact losses and unchanged ordinary costs, setter failures give no refund')

local function maximumBonus(f)
    return compile(maximumBody,'applyMaximumResourceBonus',{
        self=f.actor,Actor=package.loaded['openmw.types'].Actor,nativeKnockout=f.consumer,
        number=number,EPSILON=.0001,ownedResourceModifier={}})
end
f=fresh(70);m=f.ledger;m.begin('sleep:maximum');m.begin('combat:knockdown');f.commit()
local grant=maximumBonus(f)
near(grant('fatigue',40),140);f.commit();assert(f.raw<0)
near(m.virtualCurrent(),110);near(f.stat.modifier,40)
f.delta(-20);near(grant('fatigue',0),100);f.commit()
near(m.virtualCurrent(),50);near(f.stat.modifier,0);assert(f.raw<0)
m.finish('combat:knockdown');f.commit();assert(f.raw<0 and m.has('sleep:maximum'))
m.finish('sleep:maximum');f.commit();near(f.raw,50)
f=fresh(-25);m=f.ledger;m.begin('sleep:negative-maximum');f.commit();grant=maximumBonus(f)
near(grant('fatigue',10),110);f.commit();near(m.virtualCurrent(),-15)
near(grant('fatigue',0),100);f.commit();near(m.virtualCurrent(),-25)
m.finish('sleep:negative-maximum');f.commit();near(f.raw,-25)
-- The owned modifier delta excludes a simultaneous foreign Fortify layer.
f=fresh(70);f.stat.modifier=20;m=f.ledger;m.begin('sleep:foreign-max');f.commit();grant=maximumBonus(f)
near(grant('fatigue',40),160);f.commit();near(m.virtualCurrent(),110)
f.stat.modifier=80;f.delta(20)
near(grant('fatigue',0),140);f.commit();near(f.stat.modifier,40);near(m.virtualCurrent(),90)
f.delta(1000+.45);near(grant('fatigue',0),140)
correction(f,.8)(100,{},.1);f.commit();near(m.virtualCurrent(),140)
m.finish('sleep:foreign-max');f.commit();near(f.raw,140)
-- Actual update order is maximum bonus first, natural correction second. An
-- earlier virtual cap would erase gain before subtracting its native baseline.
f=fresh(100);m=f.ledger;m.begin('sleep:sequence');f.commit();grant=maximumBonus(f)
f.delta(.45);near(grant('fatigue',0),100);correction(f,.8)(100,{},.1);f.commit()
near(m.virtualCurrent(),100)
f.delta(.45);near(grant('fatigue',40),140);correction(f,.8)(100,{},.1);f.commit()
near(m.virtualCurrent(),140)
f.delta(.45);near(grant('fatigue',0),100);correction(f,.8)(100,{},.1);f.commit()
near(m.virtualCurrent(),100);m.finish('sleep:sequence');f.commit();near(f.raw,100)
report('PASS: actual maximum-Fatigue grant/expiry/cap uses virtual resource through concurrent owners, retains real damage/negative depletion and preserves foreign modifiers')

local combatText=read('scripts/Requiem/combat.lua')
local startBody=extract('scripts/Requiem/combat.lua','startCustomKnockdown','queueImpactOutcome')
local updateBody=extract('scripts/Requiem/combat.lua','updateImpactResponse','onBullRushImpact')
local saveLoad=assert(combatText:match('(local function saveImpactResponse%b().-)\n%-%- Handler order'))
local function combatOwner(f)
    return compile('local customKnockdownTimer=0\nlocal scriptedAlcoholFallTimer=0\n'
        ..'local physicalControl=reactionState.new(impactCfg,function()return false end)\nlocal pendingImpactTtl=0\n'
        ..startBody..'\n'..updateBody..'\n'..saveLoad,
        'startCustomKnockdown,updateImpactResponse,saveImpactResponse,loadImpactResponse',{
            nativeKnockout=f.ledger,impactCfg=balance.combat.impact,
            reactionState=require('scripts.Requiem.impact_reaction_state'),
            -- This fixture isolates the player's knockout lease. Contact
            -- payloads and animal-only motion observers have separate models.
            require=function(name)
                if name=='scripts.Requiem.bow_enchantments_actor'
                    or name=='scripts.Requiem.charge_contact_fallback'
                    or name=='scripts.Requiem.weapon_supernatural_effects' then
                    return {update=function()end,save=function()return{}end,load=function()end}
                end
                return require(name)
            end,
            equipmentRuntime={animalAttacks={update=function()end,
                save=function()return{}end,load=function()end}},
            self=f.actor,balance=balance,core={getSimulationTime=function()return 0 end,
                isWorldPaused=function()return f.paused end}})
end
f=fresh();m=f.ledger;m.begin('sleep:timed-overlap');f.commit()
local start,tick,save,load=combatOwner(f);assert(start(1))
f.commit();local offset=m.onSave().offset
assert(m.has('combat:knockdown') and m.has('sleep:timed-overlap'))
local data=save();local before,writes=f.raw,#f.writes
load(data);f.commit();near(f.raw,before);assert(#f.writes==writes)
tick(1.01);f.commit();assert(not m.has('combat:knockdown') and m.has('sleep:timed-overlap'))
near(m.onSave().offset,offset);assert(f.raw<0)
data=save();data.customKnockdownTimer=10;load(data)
near(save().customKnockdownTimer,0);assert(m.has('sleep:timed-overlap'))
m.begin('combat:knockdown');data=save();data.customKnockdownTimer=0;load(data);f.commit()
assert(not m.has('combat:knockdown') and m.has('sleep:timed-overlap') and f.raw<0)
m.finish('sleep:timed-overlap');f.commit();near(f.raw,100)
f=fresh(-20);start=combatOwner(f);assert(not start(1));near(f.ledger.virtualCurrent(),-20)
report('PASS: actual Combat timed knockout/current-save owner releases only its lease, rejects unmatched/stale timers and preserves genuine exhaustion/Sleep debt')
