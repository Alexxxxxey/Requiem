-- Actual GLOBAL authority across current-save reload: original objects and
-- generated records survive, with no respawn, duplicate buffs or timer reset.
local report = print
local creates, recordCreates, objectRemoves = 0, 0, 0
local actors, records = {}, {}
local queue,localScripts={},{}
local localSelf=nil
local script
local function actor(id)
    local a = {id=id, gameObject=true, valid=true, events={}, cell='test-cell',
        position={x=0,y=0,z=0}, health={base=40,current=40,modifier=0},
        level={current=1},
        magicka={base=20,current=20,modifier=0}, fatigue={base=30,current=30,modifier=0},
        ai={fight={base=70,modifier=3},alarm={base=80,modifier=4},
            flee={base=15,modifier=2},hello={base=20,modifier=1}}, abilities={},packages={}}
    a.object=a
    function a:isValid()
        assert(not self.throwValidity, 'unavailable restored object')
        return self.valid
    end
    function a:sendEvent(name,data)
        self.events[#self.events+1]={name=name,data=data}
        queue[#queue+1]={actor=self,name=name,data=data}
    end
    function a:teleport(cell,pos) self.cell=cell;self.position=pos end
    function a:remove() assert(self.valid);self.valid=false;objectRemoves=objectRemoves+1 end
    actors[id]=a
    return a
end
local owner, npc, commander = actor('player'), actor('npc-owner'), actor('commander')
records.scamp = {id='scamp',name='Scamp',combatSkill=20,magicSkill=15}
local function protectedStat(a,stat)
    return setmetatable({},{__index=stat,__newindex=function(_,key,value)
        assert(localSelf==a,'Allowed only in local scripts for openmw.self')
        stat[key]=value
    end})
end
local function dynamic(key)return function(a)return protectedStat(a,a[key])end end
local aiStats = {}
for _,key in ipairs({'fight','alarm','flee','hello'}) do
    local statKey=key
    aiStats[key]=function(a)return a.ai[statKey]end
end
local Actor={stats={dynamic={health=dynamic('health'),magicka=dynamic('magicka'),fatigue=dynamic('fatigue')},ai=aiStats},
    spells=function(a)return {add=function(_,id)a.abilities[id]=true end}end}
Actor.stats.level=function(a)return protectedStat(a,a.level)end
Actor.isDead=function(a)return a.health.current<=0 end
package.loaded['openmw.types']={Actor=Actor,Creature={records=records,
    createRecordDraft=function(data)return data end}}
package.loaded['openmw.util']={vector3=function(x,y,z)return {x=x,y=y,z=z}end}
package.loaded['openmw.core']={
    l10n=function()return function(key)return key end end,
    getGMST=function(key)assert(key=='sMagicScampID');return 'scamp'end,
    isWorldPaused=function()return false end,
    sendGlobalEvent=function(name,data)queue[#queue+1]={name=name,data=data}end,
}
package.loaded['openmw.world']={players={owner},
    createRecord=function(data)
        recordCreates=recordCreates+1
        local record={id='generated:'..recordCreates}
        for key,value in pairs(data.template)do if key~='id' then record[key]=value end end
        for key,value in pairs(data)do if key~='template' then record[key]=value end end
        records[record.id]=record
        return record
    end,
    createObject=function(id)
        assert(records[id]);creates=creates+1
        local a=actor('summon:'..creates);a.recordId=id;return a
    end,
}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local registry={}
package.loaded['openmw.storage']={globalSection=function()return {
    set=function(_,key,value)registry[key]=value end,get=function(_,key)return registry[key]end}
end}
local function install()return dofile('scripts/Requiem/conjuration_global.lua')end
local function locally(a,fn,data)
    assert(localSelf==nil);localSelf=a
    local ok,result=pcall(fn,data);localSelf=nil;assert(ok,result);return result
end
local function installLocal(a,saved)
    package.loaded['openmw.self']=a
    package.loaded['openmw.interfaces']={AI={
        filterPackages=function(fn)
            local keep={};for _,p in ipairs(a.packages)do if fn(p)then keep[#keep+1]=p end end;a.packages=keep
        end,
        forEachPackage=function(fn)for _,p in ipairs(a.packages)do fn(p)end end,
        startPackage=function(p)assert(localSelf==a);a.packages[#a.packages+1]=p end,
    }}
    local runtime=dofile('scripts/Requiem/conjuration_summon_ai.lua');localScripts[a]=runtime
    if saved then locally(a,runtime.engineHandlers.onLoad,saved)end
    return runtime
end
local function drain()
    while #queue>0 do
        local e=table.remove(queue,1)
        if e.actor then
            if e.actor:isValid() and e.name=='RequiemConjurationBindOwner' then
                local runtime=localScripts[e.actor] or installLocal(e.actor)
                locally(e.actor,runtime.eventHandlers[e.name],e.data)
            end
        else
            assert(script.eventHandlers[e.name],e.name)(e.data)
        end
    end
end
script=install()
script.engineHandlers.onInit()
local function spawn(s,id,caster,tier)
    script=s
    s.eventHandlers.RequiemConjurationSpawn({instanceId=id,spellId='requiem_conj_summon_scamp',
        caster=caster,variantTier=tier,spawnX=10,spawnY=20,spawnZ=30})
    drain()
end
local function eventCount(a,name)
    local count=0;for _,e in ipairs(a.events)do if e.name==name then count=count+1 end end
    return count
end
local function lastEvent(a,name)
    for i=#a.events,1,-1 do if a.events[i].name==name then return a.events[i]end end
end
-- Model serialization while retaining the engine's original GameObject refs.
local function snapshot(value,seen)
    if type(value)~='table' or value.gameObject then return value end
    seen=seen or {};if seen[value]then return seen[value]end
    local copy={};seen[value]=copy
    for key,entry in pairs(value)do copy[key]=snapshot(entry,seen)end
    return copy
end
local function reload(s)
    local saved=snapshot(s.engineHandlers.onSave())
    local loaded=install();loaded.engineHandlers.onLoad(saved)
    for a,runtime in pairs(localScripts)do
        local state=snapshot(locally(a,runtime.engineHandlers.onSave))
        installLocal(a,state)
    end
    script=loaded
    return loaded,saved
end

spawn(script,'one',owner,'potent')
local original=actors['summon:1']
assert(creates==1 and recordCreates==2)
assert(original.health.base==require('scripts.Requiem.balance_config').creatures.daedraBalance.families.scamp.potent.health
    and original.health.modifier==0,'covered Daedra use the approved absolute Health once')
script.engineHandlers.onUpdate(.05)
script.engineHandlers.onUpdate(.01)
local healthModifier, eventsBefore=original.health.modifier,#original.events
local followBefore=eventCount(original,'StartAIPackage')
local restored,saved=reload(script)
assert(saved.summons.one.actor==original and saved.summons.one.owner==owner)
assert(saved.summons.one.followPending and math.abs(saved.summons.one.followDelay-.03)<.00001)
assert(creates==1 and recordCreates==2 and #original.events==eventsBefore,
    'load must neither respawn nor rebind an original summon')
assert(original.health.modifier==healthModifier,'load reapplied variant buffs')
spawn(restored,'one',owner,'potent')
assert(creates==1,'duplicate restored instance spawned again')
restored.engineHandlers.onUpdate(.04)
drain()
assert(eventCount(original,'StartAIPackage')==followBefore+1,
    'restored pending follow or accumulated update time was lost')
restored.engineHandlers.onUpdate(.1)
drain()
assert(eventCount(original,'StartAIPackage')==followBefore+1,
    'restored follow was reasserted repeatedly')
restored.eventHandlers.RequiemConjurationDespawn({instanceId='one',reason='duration-expired'})
assert(not original.valid and objectRemoves==1 and eventCount(owner,'RequiemConjurationSummonGone')==0)
spawn(restored,'two',owner,'potent')
assert(creates==2 and recordCreates==2,'generated record caches were lost on load')
assert(actors['summon:2'].recordId==original.recordId)

-- Invalid restored actor notifies its still-valid owner; invalid owner removes
-- the original summon. A stale engine object whose validity query throws is safe.
restored=reload(restored)
actors['summon:2'].throwValidity=true
restored.engineHandlers.onUpdate(.05)
assert(restored.engineHandlers.onSave().summons.two==nil)
assert(lastEvent(owner,'RequiemConjurationSummonGone').data.instanceId=='two')
spawn(restored,'npc-owned',npc,nil)
local npcSummon=actors['summon:3']
restored=reload(restored)
npc.valid=false
restored.engineHandlers.onUpdate(.05)
assert(not npcSummon.valid and restored.engineHandlers.onSave().summons['npc-owned']==nil)
spawn(restored,'dead',owner,nil)
restored=reload(restored)
actors['summon:4'].health.current=0
restored.engineHandlers.onUpdate(.05)
assert(not actors['summon:4'].valid and lastEvent(owner,'RequiemConjurationSummonGone').data.reason=='dead')

-- Command Daedra is not a new scroll, but its current saved owner handoff and
-- remaining timer must not disappear while preserving global summon authority.
spawn(restored,'commanded',owner,nil)
local commanded=actors['summon:5']
restored.eventHandlers.RequiemCommandDaedra({actor=commanded,owner=commander,duration=.3,power=30})
drain()
restored.engineHandlers.onUpdate(.1)
drain()
local commandEvents=#commanded.events
restored,saved=reload(restored)
assert(saved.summons.commanded.actor==commanded and saved.summons.commanded.owner==commander)
assert(saved.daedraCommands[commanded.id].originalOwner==owner)
assert(math.abs(saved.daedraCommands[commanded.id].remaining-.2)<.00001)
assert(#commanded.events==commandEvents,'load restarted a Command Daedra handoff')
restored.engineHandlers.onUpdate(.1)
drain()
assert(restored.engineHandlers.onSave().summons.commanded.owner==commander)
restored.engineHandlers.onUpdate(.11)
drain()
assert(restored.engineHandlers.onSave().summons.commanded.owner==owner)
assert(restored.engineHandlers.onSave().daedraCommands[commanded.id]==nil)
assert(lastEvent(commanded,'StartAIPackage').data.target==owner)

-- Commanding a world creature also restores its original AI after reload.
local worldDaedra=actor('world-daedra')
local fightBase,fightModifier=worldDaedra.ai.fight.base,worldDaedra.ai.fight.modifier
restored.eventHandlers.RequiemCommandDaedra({actor=worldDaedra,owner=commander,duration=.15,power=30})
drain()
assert(worldDaedra.ai.fight.base==0)
restored=reload(restored)
restored.engineHandlers.onUpdate(.16)
assert(worldDaedra.ai.fight.base==fightBase and worldDaedra.ai.fight.modifier==fightModifier)
assert(restored.engineHandlers.onSave().daedraCommands[worldDaedra.id]==nil)
restored.eventHandlers.RequiemBanishSummonedActor({actor=commanded,power=30})
assert(not commanded.valid and lastEvent(owner,'RequiemConjurationSummonGone').data.reason=='banished')
restored.engineHandlers.onLoad(nil)
assert(next(restored.engineHandlers.onSave().summons)==nil)
assert(creates==5 and recordCreates==2,'load or cleanup spawned a replacement object/record')
report('PASS: current global summon refs/caches/follow resume without respawn or rebuff; invalid/owner/death/expiry cleanup; Command Daedra timer/owner/AI restoration')
