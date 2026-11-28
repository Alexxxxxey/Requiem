-- Real receiver/Aura/healing modules: idle actors must not retain full balance.
local report=print
local paused=false
local balanceLoads,allowBalance=0,false
package.preload['scripts.Requiem.balance_config']=function()
    assert(allowBalance,'inactive healing receiver imported the full balance config')
    balanceLoads=balanceLoads+1
    return assert(loadfile('scripts/Requiem/balance_config.lua'))()
end
package.loaded['openmw.core']={isWorldPaused=function()return paused end,
    magic={effects={records={restorehealth={hitStatic='restore_fixture',particle='heal.dds'}}}}}
local Actor={isDead=function(a)return a.dead==true end,
    activeEffects=function(a)return {getEffect=function(_,id)
        if id=='vampirism' then return {magnitude=a.vampire and 1 or 0} end
    end}end,
    spells=function()return {} end,
    activeSpells=function(a)a.sourceReads=a.sourceReads+1;return a.active end,
    stats={dynamic={health=function(a)return a.health end,fatigue=function(a)return a.fatigue end}}}
local types={Actor=Actor,
    Player={objectIsInstance=function(a)return a.kind=='player' end},
    NPC={objectIsInstance=function(a)return a.kind=='npc' or a.kind=='player' end,
        record=function()return {class='commoner'} end},
    Creature={TYPE={Undead=1,Daedra=2,Humanoid=3},
        objectIsInstance=function(a)return a.kind=='creature' end,
        record=function(a)return {type=a.creatureType or 0,model=''} end},
    Static={record=function(id)assert(id=='restore_fixture');return {model='restore.nif'} end}}
package.loaded['openmw.types']=types
package.loaded['openmw.animation']={addVfx=function(a,model,options)
    assert(model=='restore.nif' and options.loop)
    a.visuals[options.vfxId]=true
end,removeVfx=function(a,id)a.visuals[id]=nil end}
local function coldReceiver(kind)
    for _,name in ipairs({'balance_config','restoration_healing','restoration_aura_state'}) do
        package.loaded['scripts.Requiem.'..name]=nil
    end
    balanceLoads=0;allowBalance=false;paused=false
    local a={kind=kind or 'npc',recordId='restoration_lazy_fixture',sourceReads=0,
        health={current=40,base=100,modifier=0},fatigue={current=10,base=100,modifier=0},
        active={},visuals={},removed={}}
    a.object=a
    setmetatable(a.active,{__index={remove=function(_,id)
        for index,entry in ipairs(a.active) do
            if entry.activeSpellId==id then
                a.removed[#a.removed+1]=id;table.remove(a.active,index);return
            end
        end
        error('attempt to remove a foreign/missing healing source')
    end}})
    package.loaded['openmw.self']=a
    local script=assert(loadfile('scripts/Requiem/restoration_healing_actor.lua'))()
    return a,script
end
local function near(value,expected)
    assert(math.abs(value-expected)<.000001,tostring(value)..' ~= '..tostring(expected))
end
local touchVfx='requiem_restoration_healing_touch_particles'
local auraVfx='requiem_restoration_healing_actor_particles'
local a,script=coldReceiver()
script.engineHandlers.onInit()
for _,dt in ipairs({0,.01,.25,1,1200}) do script.engineHandlers.onUpdate(dt) end
assert(balanceLoads==0 and a.sourceReads==0 and script.engineHandlers.onSave().state==nil)
script.engineHandlers.onLoad(nil)
script.engineHandlers.onLoad({})
script.engineHandlers.onInactive()
assert(balanceLoads==0 and next(a.visuals)==nil)

local acknowledgements=0
local caster={sendEvent=function(_,name,data)
    assert(name=='RequiemRestorationTouchApplied' and data.target==a)
    acknowledgements=acknowledgements+1
end}
script.eventHandlers.RequiemRestorationTouchTick({caster=caster,token=1,amount=5,respiteEnabled=false})
assert(a.health.current==45 and a.fatigue.current==10 and a.visuals[touchVfx])
script.eventHandlers.RequiemRestorationTouchTick({caster=caster,token=1,amount=5,respiteEnabled=false})
assert(a.health.current==50 and acknowledgements==1 and balanceLoads==0)
paused=true;script.engineHandlers.onUpdate(2)
assert(a.visuals[touchVfx])
paused=false;script.engineHandlers.onUpdate(.36)
assert(not a.visuals[touchVfx] and balanceLoads==0)
a.vampire=true
script.eventHandlers.RequiemRestorationTouchTick({caster=caster,token=2,amount=5,respiteEnabled=false})
assert(a.health.current==50 and not a.visuals[touchVfx] and balanceLoads==0)
a.vampire=false;a.health.current=100
allowBalance=true
script.eventHandlers.RequiemRestorationTouchTick({caster=caster,token=3,amount=15,respiteEnabled=true})
local balance=require('scripts.Requiem.balance_config')
assert(balanceLoads==1 and a.health.current==100)
near(a.fatigue.current,10+15*balance.restorationPerks.respite.staminaToHealingRatio)
assert(acknowledgements==2,'Respite at full Health must still confirm actual Stamina restoration')
script.eventHandlers.RequiemRestorationTouchStop({caster=caster,token=3})
assert(not a.visuals[touchVfx])
local fatigue=a.fatigue.current
script.eventHandlers.RequiemRestorationTouchTick({caster=caster,token=3,amount=15,respiteEnabled=true})
assert(a.fatigue.current==fatigue,'stopped Touch token must not replay')

-- A valid Aura application loads its real definition immediately, before update.
a,script=coldReceiver('creature');script.engineHandlers.onInit()
allowBalance=true
local auraId='requiem_rest_healing_aura_1_touch'
a.active[1]={id=auraId,activeSpellId='owned-aura'}
script.eventHandlers.RequiemHealingAuraApplied({spellId=auraId,
    power={healingMultiplier=2,respiteEnabled=false}})
assert(balanceLoads==1 and a.visuals[auraVfx])
local saved=script.engineHandlers.onSave()
local def=require('scripts.Requiem.restoration_aura_state').definition(auraId)
near(saved.state.healthPerSecond,def.healthPerSecond*2)
assert(saved.state.remaining==def.durationSeconds and saved.state.strength==def.familyStrength)
script.engineHandlers.onUpdate(1)
near(a.health.current,40+saved.state.healthPerSecond)
assert(saved.state.remaining==def.durationSeconds-1)
paused=true;script.engineHandlers.onUpdate(10)
assert(saved.state.remaining==def.durationSeconds-1)
paused=false
local savedCopy={state={}}
for key,value in pairs(saved.state) do savedCopy.state[key]=value end
script.engineHandlers.onUpdate(def.durationSeconds)
assert(script.engineHandlers.onSave().state==nil and #a.active==0 and not a.visuals[auraVfx])
assert(a.removed[1]=='owned-aura')

-- A fresh current-save load resolves the same canonical family immediately.
a,script=coldReceiver();allowBalance=true
a.active[1]={id=auraId,activeSpellId='loaded-aura'}
script.engineHandlers.onLoad(savedCopy)
assert(balanceLoads==1 and not a.visuals[auraVfx])
local restored=script.engineHandlers.onSave().state
assert(restored and restored.remaining==savedCopy.state.remaining)
near(restored.healthPerSecond,savedCopy.state.healthPerSecond)
script.engineHandlers.onUpdate(1)
near(a.health.current,40+restored.healthPerSecond)
assert(a.visuals[auraVfx] and balanceLoads==1)
a.active[1]=nil -- native Dispel/source loss preserves the existing grace/cleanup.
script.engineHandlers.onUpdate(.01)
assert(script.engineHandlers.onSave().state==nil and not a.visuals[auraVfx])

a,script=coldReceiver();allowBalance=true
script.engineHandlers.onLoad(savedCopy)
local missingHealth=a.health.current
script.engineHandlers.onUpdate(.3)
assert(script.engineHandlers.onSave().state and a.health.current==missingHealth)
script.engineHandlers.onUpdate(.21)
assert(script.engineHandlers.onSave().state==nil and a.health.current==missingHealth)
assert(balanceLoads==1 and #a.removed==0)
report('PASS lazy healing receiver: idle/no-Respite import trap, Touch/Ack/timeout, Respite, Aura application/save/load/expiry/source loss')
