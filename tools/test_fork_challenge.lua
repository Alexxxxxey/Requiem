-- Real victim/GLOBAL owners and actual Requiem final boundary/native tail.
local report=print
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.questWeaponChallenges
local p=cfg.profiles.forkNetch
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function clone(x)
    if type(x)~='table' or x.__object then return x end
    local t={};for k,v in pairs(x)do t[k]=clone(v)end;return t
end
local function fixture(recordId)
    local f={events={},native={},journal={},journalPending={},stage=10,context=nil,paused=false,
        healthReads=0,now=0,spells={},armor=1}
    local A,P,C,W={},{},{},{}
    local function actor(id,rid,kind)
        local a={__object=true,id=id,recordId=rid,type=kind,hp=100}
        a.object=a;a.isValid=function()return not a.invalid end
        a.sendEvent=function(_,name,data)f.events[#f.events+1]={localEvent=true,name=name,data=data}end
        return a
    end
    f.player=actor('player','player',P)
    f.target=actor('original-netch',recordId or p.targetRecordId,C)
    f.ally=actor('ally','companion',C)
    f.fork={recordId=p.weaponRecordId,weapon=true}
    f.sword={recordId='steel longsword',weapon=true}
    local I={}
    A.objectIsInstance=function(a)return a and a.__object==true end
    A.stats={dynamic={health=function(a)
        f.healthReads=f.healthReads+1
        return setmetatable({}, {__index=function(_,key)if key=='current'then return a.hp end end,
            __newindex=function()error('quest owner must not write Health')end})
    end}}
    A.activeSpells=function(a)assert(a==f.target);return f.spells end
    A.getEquipment=function()error('equipment at death is not contact evidence')end
    P.objectIsInstance=function(a)return a and a.type==P end
    W.objectIsInstance=function(w)return w and w.weapon==true end
    local quest={}
    setmetatable(quest,{__index=function(_,key)if key=='stage'then return f.stage end end})
    function quest:addJournalEntry(stage)
        assert(f.context=='global','journal mutation must be GLOBAL')
        f.journal[#f.journal+1]=stage
        if f.deferJournal then f.journalPending[#f.journalPending+1]=stage else f.stage=stage end
    end
    P.quests=function(a)assert(a==f.player);return {[p.questId]=quest}end
    local core={isWorldPaused=function()return f.paused end,
        getSimulationTime=function()return f.now end,
        magic={EFFECT_TYPE={}},sound={playSound3d=function()end},
        sendGlobalEvent=function(name,data)f.events[#f.events+1]={name=name,data=data}end}
    local types={Actor=A,Player=P,Creature=C,Weapon=W,NPC={}}
    local modules={['openmw.self']=f.target,['openmw.types']=types,['openmw.core']=core,
        ['openmw.interfaces']=I,['openmw.world']={players={f.player}},
        ['scripts.Requiem.balance_config']=balance,
        ['scripts.Requiem.elemental_hit_delivery']={isResolvedElemental=function()return false end},
        ['scripts.Requiem.animal_combat']={resolved=function()end}}
    local function load(path,scope,extra)
        local fn=assert(loadfile(path))
        local env=setmetatable({require=function(name)return assert(modules[name],name)end},{__index=_G})
        setfenv(fn,env)
        return fn()
    end
    f.actor=load('scripts/Requiem/quest_weapon_challenge_actor.lua')
    f.global=load('scripts/Requiem/quest_weapon_challenge_global.lua')
    I.RequiemQuestWeaponChallenge=f.actor.interface
    local function call(scope,fn,...)
        f.context=scope;local result=fn(...);f.context=nil;return result
    end
    local nativeRoot=os.getenv('REQUIEM_OPENMW_RESOURCES') or '/Applications/OpenMW.app/Contents/Resources/resources'
    local handlers={}
    I.Combat={ATTACK_SOURCE_TYPES={Melee='melee',Magic='magic',Ranged='ranged'},
        addOnHitHandler=function(fn)handlers[#handlers+1]=fn end,
        applyArmor=function(a)a.damage.health=(a.damage.health or 0)*f.armor end}
    I.Combat.onHit=function(data)
        for index=#handlers,1,-1 do if handlers[index](data)==false then return end end
    end
    A._onHit=function(v,data)
        assert(v==f.target);f.native[#f.native+1]=clone(data)
    end
    local native=read(nativeRoot..'/vfs-mw/scripts/omw/combat/local.lua')
    local tail=assert(native:match('(local function onHit%(data%).-)\nI.Combat.addOnHitHandler%(onHit%)'))
    local combat=read('scripts/Requiem/combat.lua')
    local boundary=assert(combat:match('(interface.adjustDamageForDifficulty = function%(attack, defendant%).-)\n\n\nfunction interface%._onDurabilityReequipBroken'))
    local env=setmetatable({I=I,Actor=A,Player=P,NPC=types.NPC,self=f.target,core=core,
        require=function(name)return assert(modules[name],name)end,
        interface=I.Combat,baseCombat={adjustDamageForDifficulty=function()end},
        godMode=function()return false end,
        getDamage=function(a,k)return a.damage[k]or 0 end},{__index=_G})
    local fn=assert(loadstring(boundary));setfenv(fn,env);fn()
    fn=assert(loadstring(tail..'\nreturn onHit'));setfenv(fn,env)
    I.Combat.addOnHitHandler(fn())
    function f.hit(weapon,damage,attacker,source,successful,extra)
        local a={attacker=attacker or f.player,weapon=weapon,sourceType=source or 'melee',
            successful=successful~=false,damage={health=damage or 0,fatigue=0,magicka=0}}
        for k,v in pairs(extra or {})do a[k]=v end
        call('local',I.Combat.onHit,a);return a
    end
    function f.commit()
        for _,a in ipairs(f.native)do
            if a.successful then f.target.hp=math.max(0,f.target.hp-(a.damage.health or 0)) end
        end
        f.native={}
    end
    function f.flush()
        while #f.events>0 do
            local e=table.remove(f.events,1)
            local owner=e.localEvent and f.actor or f.global
            call(e.localEvent and 'local' or 'global',assert(owner.eventHandlers[e.name]),e.data)
        end
    end
    function f.step(dt)
        dt=dt or .1;f.now=f.now+dt
        if f.actor.engineHandlers then call('local',f.actor.engineHandlers.onUpdate,dt)end;f.flush()
        call('global',f.global.engineHandlers.onUpdate,dt);f.flush()
    end
    function f.reload()
        local a=clone(f.actor.engineHandlers.onSave())
        local g=clone(f.global.engineHandlers.onSave())
        f.actor.engineHandlers.onLoad(a);f.global.engineHandlers.onLoad(g)
    end
    function f.finish(wanted)
        f.hit(f.fork,1000);f.commit();f.step()
        assert(f.stage==wanted,tostring(f.stage)..' ~= '..wanted)
        assert(#f.journal==1 and f.journal[1]==wanted)
        for _=1,6 do f.step()end
        assert(#f.journal==1,'result replay duplicated the journal')
    end
    if f.actor.engineHandlers then call('local',f.actor.engineHandlers.onInit)end
    return f
end

do
    local f=fixture();f.hit(f.fork,30)
    f.equipped=f.sword;f.step();assert(f.stage==10,'queued contact cannot itself award victory')
    f.reload();f.commit();f.step();assert(not f.actor.engineHandlers.onSave().violated)
    f.finish(60)
end
for _,cause in ipairs({'sword','unarmed','arrow','magic','companion','magic-with-fork','fatigue'})do
    local f=fixture()
    if cause=='sword'then f.hit(f.sword,10)
    elseif cause=='unarmed'then f.hit(nil,10)
    elseif cause=='arrow'then f.hit(f.sword,10,nil,'ranged')
    elseif cause=='magic'then f.hit(nil,10,nil,'magic')
    elseif cause=='companion'then f.hit(f.fork,10,f.ally)
    elseif cause=='magic-with-fork'then f.hit(f.fork,10,nil,'magic')
    else f.hit(nil,0,nil,'magic',true,{damage={health=0,fatigue=10}})end
    f.commit();f.step();f.reload();f.finish(55)
end
do
    local f=fixture();f.hit(f.sword,30,nil,nil,false);f.commit();f.step()
    f.armor=0;f.hit(f.sword,30);f.commit();f.step()
    f.armor=1;f.finish(60)
end
for _,effect in ipairs({'poison','firedamage','damagehealth','drainmagicka'})do
    local f=fixture();f.spells={{effects={{id=effect,magnitudeThisFrame=5,durationLeft=5}}}}
    f.step();f.spells={};f.reload();f.finish(55)
end
do
    local f=fixture();f.spells={{effects={{id='poison',magnitudeThisFrame=0,durationLeft=5}}}}
    f.step();f.finish(60)
end
do
    local f=fixture();f.hit(f.fork,30);f.commit()
    f.target.hp=95 -- Healing masks most of the simultaneous poison loss.
    f.spells={{effects={{id='poison',magnitudeThisFrame=5}}}}
    f.step();f.spells={};f.finish(55)
end
do
    local f=fixture();f.target.hp=90;f.step();f.reload();f.finish(55)
end
do
    local f=fixture();f.target.hp=0;f.step();assert(f.stage==55,'outside kill cannot succeed without Fork hits')
end
do
    local f=fixture();f.hit(f.fork,1000);f.hit(f.sword,20,f.ally)
    f.commit();f.step();assert(f.stage==60,'a late contact after projected death is not a living-target wound')
end
do
    local f=fixture();f.deferJournal=true
    f.hit(f.fork,1000);f.commit();f.step()
    assert(f.stage==10 and #f.journal==1)
    f.step(.6);f.reload();f.step(.6);assert(#f.journal==1,'queued journal entry was resubmitted early')
    f.stage=assert(f.journalPending[1]);f.step()
    assert(f.actor.engineHandlers.onSave().reported)
    f.global.eventHandlers.RequiemQuestWeaponOutcome({profileId='forkNetch',target=f.target,valid=true,forkHits=1})
    assert(#f.journal==1)
end
do
    local f=fixture()
    f.global.eventHandlers.RequiemQuestWeaponOutcome({profileId='forkNetch',target=f.target,valid=true,forkHits=1})
    assert(#f.journal==0,'living target claim awarded a quest result')
    f=fixture('netch_bull');local before=f.healthReads
    f.hit(f.sword,10);f.step();assert(f.healthReads==before and #f.events==0 and #f.journal==0,
        'ordinary netches must not acquire the quest audit or Health polling')
end
report('PASS Fork challenge: actual owners/final Combat/native tail, per-contact weapon/source, delayed Health/death/journal, wrong weapon/magic/poison/companions/resources, ignored misses/zero damage, unknown loss, healing-masked poison, projected overkill, exact target, retries and current saves; native gameplay UNTESTED')
