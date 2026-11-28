-- Actual shared poison receiver/proc builder; only OpenMW's queue/effects are modeled.
local report=print
local balance=require('scripts.Requiem.balance_config')
local payload=require('scripts.Requiem.poison_payload_rules')
local definitions=balance.actorTraits.onHitProcs
local marker=payload.paralysisMarkerId
assert(balance.alchemyPoison.paralysisRepeatProtectionSeconds==10)
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
-- Exercise the production coating proc function, including cache and immutable
-- bottle effects. A mixed source keeps its native damaging poison and any other
-- effects when the zero-damage Cure Poison witness is appended.
local original={{id=marker,range='self',duration=5,magnitudeMin=0,magnitudeMax=0},
    {id='poison',range='self',duration=5,magnitudeMin=6,magnitudeMax=6}}
local procSource=assert(read('scripts/Requiem/weapon_poison_global.lua'):match(
    '(local function proc.-)\nlocal function copyProperties'))
local drafts,procCache={},{}
local env=setmetatable({procCache=procCache,poisonPayload=payload,
    core={magic={SPELL_TYPE={Spell=0},spells={createRecordDraft=function(d)return d end}}},
    world={createRecord=function(d)drafts[#drafts+1]=d;return{id='test:proc'..#drafts}end}}, {__index=_G})
local chunk=assert(loadstring(procSource..'\nreturn proc'));setfenv(chunk,env)
local proc=chunk()
assert(proc('mixed',{name='Mixed',effects=original})=='test:proc1')
assert(proc('mixed',{name='Mixed',effects=original})=='test:proc1' and #drafts==1)
assert(#original==2 and original[1].duration==5 and original[2].magnitudeMin==6)
local built=drafts[1].effects
assert(#built==3 and built~=original and built[1]~=original[1] and built[2]~=original[2])
assert(built[3].id=='poison' and built[3].duration==5
    and built[3].magnitudeMin==0 and built[3].magnitudeMax==0)
assert(#payload.withParalysisWitness(built)==3,'Existing witness was duplicated')
assert(#payload.withParalysisWitness({{id='poison',duration=5,magnitudeMin=3,magnitudeMax=3}})==1)

local records={}
for _,def in pairs(definitions)do
    if def.effectId=='poison' or def.effectId==marker then
        records[def.spellId]={effects=payload.withParalysisWitness({{id=def.effectId,range='self',
            magnitudeMin=def.magnitude,magnitudeMax=def.magnitude,duration=def.durationSeconds}})}
    end
end
local current,serial,paused
serial=0
paused=false
local debugEnabled,debugChecks=false,0
local logs={}
package.loaded['scripts.Requiem.debug_log']={
    enabled=function()debugChecks=debugChecks+1;return debugEnabled end,
    print=function(line)assert(debugEnabled);logs[#logs+1]=line end,
}
local calls={}
local Actor={objectIsInstance=function(a)return a and
    (a.kind=='Player' or a.kind=='NPC' or a.kind=='Creature')end,
    stats={dynamic={health=function(a)assert(a==current,'off-victim Health access');return a.health end}}}
Actor.activeEffects=function(a)assert(a==current,'off-victim effects access');return a.effects end
Actor.activeSpells=function(a)assert(a==current,'off-victim spell access');return a.sources end
package.loaded['openmw.types']={Actor=Actor}
package.loaded['openmw.core']={magic={spells={records=records}},isWorldPaused=function()return paused end}
local interfaces={Combat={}}
package.loaded['openmw.interfaces']=interfaces
package.loaded['scripts.Requiem.native_knockout']=nil
local function actor(id,kind)
    return{id=id,recordId=id,kind=kind or 'Creature',valid=true,
        sendEvent=function()error('Poison receiver must not command attacker behavior')end,
        isValid=function(a)return a.valid end}
end
local a1,a2=actor('scrib:first'),actor('scrib:second')
local function victim(kind)
    local a=actor('victim:'..kind,kind)
    a.object=a;a.hp=1000;a.values={resistpoison=0,weaknesstopoison=0,paralyze=4,resistmagicka=100,spellabsorption=100,reflect=100}
    a.health=setmetatable({},{__index=function(_,k)if k=='current'then return a.hp end end,
        __newindex=function()error('poison receiver must never write Health')end})
    a.effects={getEffect=function(_,id)return{magnitude=a.values[id] or 0}end,
        modify=function()error('poison knockout must not write native Paralyze')end}
    a.leases={};a.beginCalls=0;a.releaseCalls=0
    a.nativeOwner={has=function(key)return a.leases[key]==true end,
        begin=function(key)
            a.beginCalls=a.beginCalls+1
            if a.beginFault then return false end
            a.leases[key]=true;return true
        end,
        releaseOthers=function(prefix,keep)
            a.releaseCalls=a.releaseCalls+1
            local ok=true
            for key in pairs(a.leases)do
                if key:sub(1,#prefix)==prefix and key~=keep then
                    if a.releaseFault then ok=false else a.leases[key]=nil end
                end
            end
            return ok
        end}
    function a:poisonActive()
        assert(self.values.paralyze==4,'foreign native Paralyze changed')
        for key in pairs(self.leases)do if key:sub(1,17)=='poison-paralysis:'then return true end end
        return false
    end
    function a:noPoison()return not self:poisonActive()end
    a.queue={};a.sources={}
    setmetatable(a.sources,{__index={add=function(_,options)
        assert(a==current and options.caster and options.caster.kind~='Weapon')
        assert(type(options.stackable)=='boolean' and options.ignoreResistances==false
            and options.ignoreSpellAbsorption and options.ignoreReflect)
        calls[#calls+1]=options;a.queue[#a.queue+1]=options
    end,remove=function()error('receiver deleted a whole/mixed active source')end}})
    local function install(saved)
        current=a;package.loaded['openmw.self']=a
        interfaces.Combat.requiemNativeKnockout=a.nativeOwner
        -- ActorActiveSpells.__pairs walks the native list in array order. A
        -- Lua fixture table needs an explicit adapter to promise that order.
        local loader=assert(loadfile('scripts/Requiem/alchemy_poison_actor.lua'))
        setfenv(loader,setmetatable({pairs=function(value)
            if value==a.sources then return ipairs(value)end
            return pairs(value)
        end},{__index=_G}))
        a.receiver=loader()
        assert(a.receiver.interfaceName=='RequiemAlchemyPoison')
        if saved then a.receiver.engineHandlers.onLoad(saved)end
    end
    install();a.install=install
    function a:update(dt)
        current=self;interfaces.Combat.requiemNativeKnockout=not self.ownerMissing and self.nativeOwner or nil
        self.receiver.engineHandlers.onUpdate(dt or 0)
    end
    function a:apply(caster,id)
        current=self;interfaces.Combat.requiemNativeKnockout=not self.ownerMissing and self.nativeOwner or nil
        return self.receiver.interface.applyAnimalPoison(caster,id)
    end
    function a:flush()
        for _,options in ipairs(self.queue)do
            -- Native replacement applies only to nonstackable additions. Queue
            -- order also covers several contacts before the next local update.
            if not options.stackable then
                for _,old in ipairs(self.sources)do
                    if old.id==options.id and old.caster==options.caster and old.item==options.item then
                        for _,e in ipairs(old.effects)do e.durationLeft=0 end
                    end
                end
            end
            serial=serial+1
            local source={id=options.id,caster=options.caster,item=options.item,
                activeSpellId='native:'..serial,effects={}}
            for _,index in ipairs(options.effects)do
                local effect=records[options.id].effects[index+1]
                -- A fully resisted native Poison is removed, even at magnitude0.
                -- The inert custom marker is still present, without a witness.
                if effect.id~='poison' or self.values.resistpoison-self.values.weaknesstopoison<100 then
                    source.effects[#source.effects+1]={id=effect.id,index=index,duration=effect.duration,
                        durationLeft=effect.duration,magnitudeThisFrame=effect.magnitudeMin}
                end
            end
            self.sources[#self.sources+1]=source
        end
        self.queue={}
    end
    function a:tick(dt)
        if paused then self:update(dt);return end
        for _,source in ipairs(self.sources)do
            for _,effect in ipairs(source.effects)do
                local elapsed=math.min(dt,math.max(0,effect.durationLeft))
                if effect.id=='poison'then
                    -- Native poison damage, not the receiver, reads Poison
                    -- Resistance. MR/Reflect/absorption do not change contact venom.
                    self.hp=self.hp-effect.magnitudeThisFrame*elapsed*
                        math.max(0,1-(self.values.resistpoison-self.values.weaknesstopoison)/100)
                end
                effect.durationLeft=math.max(0,effect.durationLeft-dt)
            end
        end
        self:update(dt)
    end
    function a:cure()
        -- Native Cure Poison purges only Poison effects, including magnitude0;
        -- the inert marker and any non-Poison effect stay in their exact source.
        for _,source in ipairs(self.sources)do
            for i=#source.effects,1,-1 do if source.effects[i].id=='poison'then table.remove(source.effects,i)end end
        end
        self:update()
    end
    return a
end
local scribId=definitions.scribParalysis.spellId
-- All three existing actor routes use one native venom path and retain source.
local dotCount=0
for _,kind in ipairs({'Player','NPC','Creature'})do
    for _,key in ipairs({'alitVenom','kwamaVenom','netchVenom'})do
        local def=definitions[key];local a=victim(kind)
        a.values.resistpoison=50
        assert(a:apply(a1,def.spellId));a:flush();a:tick(1)
        assert(a:apply(a1,def.spellId));a:flush();a:tick(def.durationSeconds-1)
        near(a.sources[1].effects[1].durationLeft,0)
        near(a.sources[2].effects[1].durationLeft,1)
        a:tick(1);near(a.hp,1000-2*def.magnitude*def.durationSeconds*.5)
        assert(a.sources[1].caster==a1 and a.sources[2].caster==a1 and a:noPoison())
        dotCount=dotCount+1
    end
end
local a=victim('Player');local id=definitions.kwamaVenom.spellId
assert(a:apply(a1,id) and a:apply(a1,id));a:flush()
local live=0
for _,s in ipairs(a.sources)do if s.effects[1].durationLeft>0 then live=live+1 end end
assert(live==2,'same-animal contacts replaced a dose in the native queue')
assert(a.sources[1].activeSpellId~=a.sources[2].activeSpellId)
a:tick(1);near(a.hp,990)
assert(a:apply(a1,id) and a:apply(a2,id));a:flush();a:tick(1);near(a.hp,970)
-- The current local-script save/load neither duplicates native receipts nor
-- restarts their timers. The engine owns serialization of those receipts.
a.install(a.receiver.engineHandlers.onSave());a:update()
assert(#a.sources==4 and #a.queue==0)
a:tick(3);near(a.hp,910)
for i=1,2 do near(a.sources[i].effects[1].durationLeft,0)end
for i=3,4 do near(a.sources[i].effects[1].durationLeft,1)end
a:tick(1);near(a.hp,900)
a:tick(5);near(a.hp,900)
assert(a:apply(a1,id) and a:apply(a1,id) and a:apply(a2,id));a:flush();a:tick(1)
local before=a.hp;a:cure();a:tick(4);near(a.hp,before)
local n=#calls
assert(not a:apply(actor('weapon','Weapon'),id))
assert(not a:apply(a1,'unapproved_spell') and not a:apply(a1,definitions.shalkFire.spellId))
a1.valid=false;assert(not a:apply(a1,id));a1.valid=true
a.hp=0;assert(not a:apply(a1,id));assert(#calls==n,'rejected proc entered native queue')
a=victim('Creature');a.values.resistpoison=100
assert(a:apply(a1,id) and a:apply(a1,id));a:flush();a:tick(5);near(a.hp,1000)
assert(#a.sources[1].effects==0 and #a.sources[2].effects==0)
-- A fully resisted initial poison has no native witness; later weakness cannot
-- resurrect that rejected original source. This differs from temporary threshold
-- suppression of a source that native Poison actually admitted below100%.
a=victim('NPC');a.values.resistpoison=100
assert(a:apply(a1,scribId));a:flush();a:update();assert(a:noPoison())
assert(#a.sources[1].effects==1 and a.sources[1].effects[1].id==marker)
a.values.resistpoison=0;a:update();assert(a:noPoison())
-- Dynamic resistance and current save: temporary threshold suppression may
-- reverse only while the original admitted source and its witness still live.
a=victim('NPC');a.values.resistpoison=50
assert(a:apply(a1,scribId));a:flush();a:update();assert(a:noPoison())
a.values.resistpoison=49.99;a:update();assert(a:poisonActive())
a.values.resistpoison=100;a:update();assert(a:noPoison())
a.values.weaknesstopoison=60;a:update();assert(a:poisonActive())
local saved=a.receiver.engineHandlers.onSave();local begins=a.beginCalls
a.install(saved);a:update();assert(a:poisonActive() and a.beginCalls==begins,'current save reinjected a knockout lease')
a:cure();assert(a:noPoison() and a.receiver.engineHandlers.onSave().protectionRemaining==10)
assert(a.sources[1].effects[1].id==marker,'Cure incorrectly deleted the inert source')
a:tick(10);assert(a:noPoison(),'cured marker woke after protection expired')
-- Multiple Scribs/weapon markers cannot extend an episode or wait out immunity.
a=victim('Creature')
assert(a:apply(a1,scribId) and a:apply(a2,scribId));a:flush();a:update();assert(a:poisonActive())
assert(calls[#calls].stackable==false,'Scrib paralysis must retain its existing source policy')
assert(not a:apply(a2,scribId),'active paralysis accepted another animal source')
a:tick(4);assert(a:noPoison())
near(a.receiver.engineHandlers.onSave().protectionRemaining,10)
serial=serial+1
local suppressed={id='weapon:paralysis',activeSpellId='native:'..serial,caster=a2,effects={
    {id=marker,duration=30,durationLeft=30,magnitudeThisFrame=0},
    {id='poison',duration=30,durationLeft=30,magnitudeThisFrame=0}}}
a.sources[#a.sources+1]=suppressed;a:update()
saved=a.receiver.engineHandlers.onSave();a.install(saved)
a:tick(9);assert(not a:apply(a1,scribId));a:tick(1);a:update()
assert(a:noPoison() and suppressed.effects[1].durationLeft>0,
    'marker rejected during protection woke when cooldown expired')
assert(a:apply(a1,scribId));a:flush();a:update();assert(a:poisonActive())
a:tick(4);assert(a:noPoison())
-- Native iteration is an ordered list. Simultaneous short/long receipts must
-- select its first2s source, retire the20s source, and never extend the episode.
a=victim('Creature')
for index,duration in ipairs({2,20})do
    a.sources[index]={id='weapon:mixed:'..index,activeSpellId='mixed:'..index,effects={
        {id=marker,duration=duration,durationLeft=duration,magnitudeThisFrame=0},
        {id='poison',duration=duration,durationLeft=duration,magnitudeThisFrame=0}}}
end
a:update();assert(a.receiver.engineHandlers.onSave().episode=='mixed:1')
paused=true;a:tick(30)
assert(a:poisonActive() and a.sources[1].effects[1].durationLeft==2)
local pausedCount=#calls
assert(not a:apply(a1,id) and not a:apply(a1,scribId) and #calls==pausedCount)
paused=false;a:tick(2)
assert(a:noPoison() and a.sources[2].effects[1].durationLeft==18)
near(a.receiver.engineHandlers.onSave().protectionRemaining,10)
paused=true;a:tick(30)
near(a.receiver.engineHandlers.onSave().protectionRemaining,10)
assert(a:noPoison(),'paused protection changed foreign native Paralysis')
saved=a.receiver.engineHandlers.onSave();a.install(saved);a:update(30)
near(a.receiver.engineHandlers.onSave().protectionRemaining,10)
paused=false;a:tick(10);a:update()
assert(a:noPoison() and a.sources[2].effects[1].durationLeft==8,
    'long simultaneous receipt woke after first receipt/protection ended')
-- Dedicated witness cancellation preserves foreign native Paralysis and other
-- effects of a compound source. A marker-only source is not a current payload.
a=victim('Player');serial=serial+1
a.sources[1]={id='mixed',activeSpellId='native:'..serial,effects={
    {id=marker,duration=5,durationLeft=5,magnitudeThisFrame=0},
    {id='poison',duration=5,durationLeft=5,magnitudeThisFrame=0},
    {id='firedamage',duration=5,durationLeft=5,magnitudeThisFrame=7}}}
a:update();assert(a:poisonActive());a:cure();assert(a:noPoison())
assert(#a.sources[1].effects==2 and a.sources[1].effects[2].id=='firedamage')
a:tick(10);assert(a:noPoison())
serial=serial+1
a.sources[2]={id='foreign_paralyze',activeSpellId='native:'..serial,effects={
    {id='paralyze',duration=6,durationLeft=6,magnitudeThisFrame=1}}}
serial=serial+1
a.sources[3]={id='marker_without_witness',activeSpellId='native:'..serial,effects={
    {id=marker,duration=6,durationLeft=6,magnitudeThisFrame=1}}}
a:update();assert(a:noPoison())
-- Death retires accepted/current markers; current saved ownership clears once.
a=victim('NPC');assert(a:apply(a1,scribId));a:flush();a:update();assert(a:poisonActive())
a.hp=0;a:update();assert(a:noPoison())
saved=a.receiver.engineHandlers.onSave();a.install(saved);a:update();assert(a:noPoison())
-- Lease failures never claim an applied control. Restoration is delegated to
-- the Combat owner, retried after failures, and limited to our exact namespace.
a=victim('Player');a.beginFault=true
assert(a:apply(a1,scribId));a:flush();a:update()
assert(a:noPoison() and not a.receiver.engineHandlers.onSave().episodeApplied)
a:tick(4);near(a.receiver.engineHandlers.onSave().protectionRemaining,0)
a=victim('Player');a.ownerMissing=true
assert(a:apply(a1,scribId));a:flush();a:update()
assert(a:noPoison() and not a.receiver.engineHandlers.onSave().episodeApplied)
a.ownerMissing=false;a:update();assert(a:poisonActive())
saved=a.receiver.engineHandlers.onSave();begins=a.beginCalls
a.leases={};a.install(saved);a:update()
assert(a:noPoison() and a.beginCalls==begins,'missing restored lease was recreated')
a.leases[saved.leaseKey]=true;a:update()
assert(a:poisonActive() and a.beginCalls==begins,'existing restored lease was not adopted')
a.leases['sleep:other']=true;a.leases['combat:knockdown']=true
a.leases['poison-paralysis:stale']=true;a:update()
assert(not a.leases['poison-paralysis:stale'] and a.leases['sleep:other'] and a.leases['combat:knockdown'])
a.releaseFault=true;a:cure();assert(a:poisonActive())
saved=a.receiver.engineHandlers.onSave();assert(saved.releasePending and saved.leaseKey)
a.install(saved);a:update();assert(a:poisonActive())
a.releaseFault=false;a:update();assert(a:noPoison())
assert(a.leases['sleep:other'] and a.leases['combat:knockdown'],'poison cleanup released another KO owner')
a=victim('NPC');assert(a:apply(a1,scribId));a:flush();a:update()
a.leases['sleep:other']=true;a.receiver.engineHandlers.onInactive()
assert(a:noPoison() and a.leases['sleep:other'])
near(a.receiver.engineHandlers.onSave().protectionRemaining,0)
a:update();assert(a:poisonActive(),'inactivity retired a still-live poison episode')
a:tick(4);assert(a:noPoison());near(a.receiver.engineHandlers.onSave().protectionRemaining,10)
for duration=1,5 do
    a=victim('Creature')
    a.sources[1]={id='coating:'..duration,activeSpellId='coating:'..duration,effects={
        {id=marker,duration=duration,durationLeft=duration,magnitudeThisFrame=0},
        {id='poison',duration=duration,durationLeft=duration,magnitudeThisFrame=0}}}
    a:update();assert(a:poisonActive());a:tick(duration)
    assert(a:noPoison());near(a.receiver.engineHandlers.onSave().protectionRemaining,10)
end
-- Actual receiver logging is event-only and debug-gated. It retains enough
-- native receipt/context to distinguish queue refusal, resistance and Cure.
debugEnabled=true;debugChecks=0;logs={};a=victim('Player')
for _=1,100 do a:update()end
assert(debugChecks==0 and #logs==0,'idle poison actor polled/formatted diagnostic output')
assert(not a:apply(a1,'unapproved_spell'))
assert(logs[#logs]:find('event=apply ok=false reason=unsupported-proc',1,true)
    and logs[#logs]:find('proc=unapproved_spell',1,true))
assert(a:apply(a1,scribId));assert(logs[#logs]:find('ok=true reason=queued',1,true))
assert(logs[#logs]:find('target=',1,true) and logs[#logs]:find('source=',1,true)
    and logs[#logs]:find('poisonRes=0.00 protection=0.00',1,true))
a:flush();a:update()
local started,enabled=false,false
for _,line in ipairs(logs)do
    if line:find('event=episode-started',1,true)then
        started=line:find('poison[1 left=4 duration=4 magnitude=0]',1,true)~=nil
    end
    if line:find('event=knockout-acquired',1,true)then enabled=true end
end
assert(started and enabled,'admitted source/native witness or ownership transition was not logged')
local count,checks=#logs,debugChecks
for _=1,100 do a:update()end
assert(#logs==count and debugChecks==checks,'unchanged active source produced frame diagnostics')
a.values.resistpoison=50;a:update()
assert(logs[#logs]:find('event=knockout-released',1,true)
    and logs[#logs]:find('reason=resistance-threshold',1,true))
a.values.resistpoison=0;a:update();a:cure()
local retired,ended=false,false
for _,line in ipairs(logs)do
    retired=retired or line:find('event=source-retired ok=false reason=poison-witness-missing',1,true)~=nil
    ended=ended or line:find('event=episode-ended ok=false reason=poison-witness-missing',1,true)~=nil
end
assert(retired and ended and logs[#logs]:find('protection=10.00',1,true))
assert(not a:apply(a1,scribId) and logs[#logs]:find('reason=paralysis-protected',1,true))
a:tick(10)
local add=getmetatable(a.sources).__index.add
getmetatable(a.sources).__index.add=function()error('native queue diagnostic failure')end
local ok,reason=a:apply(a1,id)
assert(not ok and reason=='apply-failed' and logs[#logs]:find('reason=apply-failed',1,true)
    and logs[#logs]:find('native queue diagnostic failure',1,true),'native queue exception detail was swallowed')
getmetatable(a.sources).__index.add=add
debugEnabled=false;count=#logs
assert(a:apply(a1,id));a:flush();a:update();assert(#logs==count,'disabled diagnostics emitted output')
report('PASS: actual immutable coating proc/witness and shared animal poison receiver; '..dotCount..' modeled DOT actor routes; independent same-frame/staggered doses and expiry, same/different casters, whitelist/source/death gates, dynamic Poison Resistance/initial full-resist rejection, multiple Scribs/ordered2s20s sources,10s post-end protection/no delayed wake,pause/current local save/load,Cure Poison all doses/mixed-source cleanup and foreign Paralysis preservation; native gameplay is a separate check')
report('PASS poison diagnostics: debug-gated event-only contact result/rejections, native witness/source/target, ownership/resistance/Cure episode reasons and native queue failure detail;100 idle and100 unchanged active updates perform no debug polling')
