-- Real poison receiver and real Combat-owned knockout ledger/facade. Only
-- native stats, active-spell receipts, pause and script lifecycle are modeled.
local balance=require('scripts.Requiem.balance_config')
local prefix='poison-paralysis:'
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local paused=false
local I={Combat={}}
local current
local Actor={stats={dynamic={
    health=function(a)assert(a==current);return a.health end,
    fatigue=function(a)assert(a==current);return a.fatigue end,
}}}
Actor.activeEffects=function(a)assert(a==current);return a.effects end
Actor.activeSpells=function(a)assert(a==current);return a.spells end
package.loaded['openmw.types']={Actor=Actor}
package.loaded['openmw.interfaces']=I
package.loaded['openmw.core']={isWorldPaused=function()return paused end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,
    print=function()error('disabled debug output')end}
local function victim(kind)
    local a={kind=kind,health={current=100},values={resistpoison=0,weaknesstopoison=0,paralyze=3},spells={}}
    a.raw=70;a.writes=0
    a.fatigue=setmetatable({base=100,modifier=0},{
        __index=function(_,k)if k=='current'then return a.raw end end,
        __newindex=function(_,k,v)
            assert(k=='current')
            if a.writeFault then error('native Fatigue setter unavailable')end
            a.writes=a.writes+1;a.raw=v
        end})
    a.effects={getEffect=function(_,id)return{magnitude=a.values[id] or 0}end,
        modify=function()error('poison must not apply native Paralyze or other effects')end}
    local function context()
        current=a;package.loaded['openmw.self']=a
        I.Combat.requiemNativeKnockout=not a.ownerMissing and a.ledger or nil
    end
    context()
    -- Load two real facade modules to model independent local-script require
    -- caches. Only the explicitly published Combat ledger owns resource debt.
    local combatModule=assert(loadfile('scripts/Requiem/native_knockout.lua'))()
    a.ledger=combatModule.new()
    context()
    a.facade=assert(loadfile('scripts/Requiem/native_knockout.lua'))()
    package.loaded['scripts.Requiem.native_knockout']=a.facade
    local function receiver(saved)
        context();package.loaded['scripts.Requiem.native_knockout']=a.facade
        a.receiver=assert(loadfile('scripts/Requiem/alchemy_poison_actor.lua'))()
        if saved then a.receiver.engineHandlers.onLoad(saved)end
    end
    receiver()
    function a:update(dt)
        context()
        if not paused then self.ledger.update()end -- actual Combat tick owner
        self.receiver.engineHandlers.onUpdate(dt or 0)
        assert(self.values.paralyze==3,'foreign magical Paralysis changed')
    end
    function a:receipt(id,duration)
        self.spells={{id='native:poison',activeSpellId=id,effects={
            {id='requiem_poison_paralysis',duration=duration,durationLeft=duration},
            {id='poison',duration=duration,durationLeft=duration,magnitudeThisFrame=0},
        }}}
        self:update()
    end
    function a:cure()
        for _,s in ipairs(self.spells)do
            for n=#s.effects,1,-1 do if s.effects[n].id=='poison'then table.remove(s.effects,n)end end
        end
        self:update()
    end
    function a:save()context();return self.receiver.engineHandlers.onSave(),self.ledger.onSave()end
    function a:load(saved,ledgerSaved,receiverFirst)
        context()
        if receiverFirst then receiver(saved);self.ledger.onLoad(ledgerSaved)
        else self.ledger.onLoad(ledgerSaved);receiver(saved)end
    end
    function a:inactive()context();self.receiver.engineHandlers.onInactive()end
    function a:active()context();if self.receiver.engineHandlers.onActive then self.receiver.engineHandlers.onActive()end end
    a.context=context
    return a
end

-- All three victim routes share real additive Fatigue debt. A coexisting Sleep
-- or combat lease neither injects another offset nor gets released by Cure.
for _,kind in ipairs({'Player','NPC','Creature'})do
    local a=victim(kind)
    assert(a.ledger.begin('sleep:foreign'))
    local offset=a.ledger.snapshot().offset
    assert(a.ledger.begin('combat:knockdown'));near(a.ledger.snapshot().offset,offset)
    a:receipt('source:1',5)
    assert(a.ledger.has(prefix..'source:1'));near(a.ledger.snapshot().offset,offset)
    a.raw=a.raw-12 -- real external resource loss remains after every owner ends
    a:cure()
    assert(not a.ledger.has(prefix..'source:1') and a.ledger.has('sleep:foreign')
        and a.ledger.has('combat:knockdown') and a.raw<0)
    near(a.receiver.engineHandlers.onSave().protectionRemaining,10)
    assert(a.ledger.finish('combat:knockdown') and a.raw<0)
    assert(a.ledger.finish('sleep:foreign'));near(a.raw,58)
    near(a.ledger.snapshot().offset,0)
    a:update(10);near(a.raw,58)
end

-- Current save/load adopts exact leases after either callback order, without
-- reinjection/restoring an earlier resource snapshot. The other owner survives.
for _,receiverFirst in ipairs({true,false})do
    local a=victim('NPC');a:receipt('saved:1',5)
    assert(a.ledger.begin('sleep:saved'))
    a.raw=a.raw-7
    local saved,ledgerSaved=a:save()
    local raw,writes=a.raw,a.writes
    a:load(saved,ledgerSaved,receiverFirst)
    near(a.raw,raw);assert(a.writes==writes)
    a:update();near(a.raw,raw);assert(a.writes==writes,'current load reinjected Fatigue')
    a:cure();assert(a.ledger.has('sleep:saved') and a.raw<0)
    assert(a.ledger.finish('sleep:saved'));near(a.raw,63)
end

-- Poison Resistance changes suspend/reacquire only poison within its original
-- native episode. Pause makes no writes; inactive cleanup does not invent an
-- expiry, cooldown or retirement of a still-live source.
local a=victim('Player');a:receipt('dynamic',5)
assert(a.raw<0)
a.values.resistpoison=50;a:update();near(a.raw,70)
near(a.receiver.engineHandlers.onSave().protectionRemaining,0)
a.values.resistpoison=49.99;a:update();assert(a.raw<0)
local raw,writes=a.raw,a.writes
paused=true;a:cure();near(a.raw,raw);assert(a.writes==writes)
paused=false;a:update();near(a.raw,70)
a:update(10);a:receipt('inactive',5)
a:inactive();near(a.raw,70)
assert(a.receiver.engineHandlers.onSave().episode=='inactive')
near(a.receiver.engineHandlers.onSave().protectionRemaining,0)
a:active();a:update();assert(a.ledger.has(prefix..'inactive') and a.raw<0)
a.health.current=0;a:update();near(a.raw,70)
assert(not a.ledger.isActive())

-- A failing last restore retains real debt across current save/load, then
-- returns it exactly once. True exhaustion remains after poison ends.
a=victim('Creature');a:receipt('failure',2)
a.raw=a.raw-9;a.writeFault=true;a:cure()
assert(a.raw<0 and a.ledger.has(prefix..'failure'))
local saved,ledgerSaved=a:save();raw=a.raw
a:load(saved,ledgerSaved,true);near(a.raw,raw)
a.writeFault=false;a:update();near(a.raw,61)
assert(not a.ledger.isActive())
writes=a.writes;a:update();assert(a.writes==writes,'restored twice')
a=victim('NPC');a.raw=-20;a:receipt('exhausted',2)
a:cure();near(a.raw,-20)

-- No fallback resource owner before Combat is published; the same admitted
-- receipt can retry once it is ready. Failed begin does not start protection.
a=victim('Player');a.ownerMissing=true;a:receipt('late-owner',2)
near(a.raw,70);assert(not a.receiver.engineHandlers.onSave().episodeApplied)
a.ownerMissing=false;a:update();assert(a.ledger.has(prefix..'late-owner'))
a:cure();near(a.raw,70)
a=victim('Player');a.writeFault=true;a:receipt('failed-begin',2)
near(a.raw,70);a.spells={};a:update()
near(a.receiver.engineHandlers.onSave().protectionRemaining,0)

print('PASS real poison receiver + Combat knockout ledger/facades: Player/NPC/Creature, Sleep/physical overlap, exact external Fatigue conservation, both current-load orders/no reinjection, dynamic PR/pause/Cure, inactive resume, death, failed restore save/retry, true exhaustion and late owner; native animation UNTESTED')
