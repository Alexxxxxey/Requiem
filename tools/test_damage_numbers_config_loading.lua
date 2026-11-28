-- Real local sampler with a cold full-config import trap. This is a bounded
-- dependency regression, not a native memory/FPS or HUD rendering test.
local report=print
local configName='scripts.Requiem.balance_config'
local sectionName='scripts.Requiem.balance_config_damage_numbers'
package.loaded[configName]=nil
package.loaded[sectionName]=nil
local allowConfig,configLoads,sectionLoads=false,0,0
package.preload[configName]=function()
    assert(allowConfig,'Health-number actor imported the complete balance config')
    configLoads=configLoads+1
    return assert(loadfile('scripts/Requiem/balance_config.lua'))()
end
package.preload[sectionName]=function()
    sectionLoads=sectionLoads+1
    return assert(loadfile('scripts/Requiem/balance_config_damage_numbers.lua'))()
end

local actor={recordId='test_actor',health={current=100,base=100,modifier=0}}
actor.object=actor
local sent={}
package.loaded['openmw.self']=actor
package.loaded['openmw.core']={sendGlobalEvent=function(name,data)
    assert(name=='RequiemDamageNumber' and data.target==actor)
    sent[#sent+1]=data
end}
package.loaded['openmw.types']={Actor={
    stats={dynamic={health=function(self) return self.health end}},
    isInActorsProcessingRange=function() return true end,
    isDead=function() return false end,
}}
package.loaded['scripts.Requiem.debug_log']={print=function() end}

local function loadActor()
    return dofile('scripts/Requiem/damage_numbers_actor.lua')
end
local script=loadActor()
assert(sectionLoads==1 and configLoads==0)
local cfg=require(sectionName)
script.engineHandlers.onInit()
for _=1,100 do script.engineHandlers.onUpdate(.1) end
assert(#sent==0 and configLoads==0,
    'ordinary updates must retain no full config or fabricate Health changes')
actor.health.current=90
script.engineHandlers.onUpdate(cfg.aggregateSeconds)
assert(#sent==1 and sent[1].kind=='damage' and sent[1].amount==10)
actor.health.current=89
script.engineHandlers.onUpdate(cfg.aggregateSeconds/2)
script.engineHandlers.onLoad()
script.engineHandlers.onUpdate(cfg.aggregateSeconds)
assert(#sent==1 and sectionLoads==1 and configLoads==0,
    'current load must clear pending numbers without importing more config')

-- The complete public config still contains an ordinary raw section key.
-- Both routes share exactly one mutable table through the normal require cache;
-- no proxy, second numeric definition, or value-copy facade is involved.
allowConfig=true
local full=require(configName)
assert(configLoads==1 and sectionLoads==1)
assert(full.damageNumbers==cfg and rawget(full,'damageNumbers')==cfg)
assert(getmetatable(full)==nil and getmetatable(cfg)==nil)
local found=false
for key,value in pairs(full) do
    if key=='damageNumbers' then assert(value==cfg);found=true end
end
assert(found,'ordinary pairs must expose damageNumbers before any special getter')
for key,value in pairs(cfg) do
    assert(type(value)~='table' and full.damageNumbers[key]==value,key)
end

-- A config edit through the canonical entry point is immediately authoritative
-- for the actual local sampler and the existing enabled gate.
local duration,enabled=cfg.aggregateSeconds,cfg.enabled
full.damageNumbers.aggregateSeconds=duration/2
script.engineHandlers.onLoad()
actor.health.current=85
script.engineHandlers.onUpdate(duration/2)
assert(#sent==2 and sent[2].amount==4 and sent[2].kind=='damage')
full.damageNumbers.enabled=false
assert(next(loadActor())==nil)
cfg.aggregateSeconds,cfg.enabled=duration,enabled
assert(sectionLoads==1 and configLoads==1)
report('PASS: cold actor import/update/load, actual Health events, raw config exports, shared section identity and canonical tuning')
