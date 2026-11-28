-- Mocked OpenMW starter test: the defense lineup appears after an explicit console request.
local balance=require('scripts.Requiem.balance_config')
local oldWeaponPoisonEnabled=balance.alchemyPoison.testFixture.enabled
balance.alchemyPoison.testFixture.enabled=false -- isolate the opt-in defense lineup
local cfg=balance.destructionStreams.ownedDelivery
local test=cfg.testHarness
assert(cfg.enabled and test.enabled and test.autoSpawn==false)
-- Test explicit opt-in provisioning; the shipped startup no longer auto-spawns these NPCs.
local oldAutoSpawn=test.autoSpawn
test.autoSpawn=true
local scriptsFile=assert(io.open('Requiem.omwscripts','r'))
local registered=scriptsFile:read('*a')
scriptsFile:close()
assert(registered:find('CUSTOM: scripts/Requiem/icewind_test_actor.lua',1,true),
    'OpenMW requires CUSTOM registration before actor:addScript')
local boot=balance.magic.alteration.testBootstrap
local oldCharge,oldPoints=boot.chargeTest.enabled,boot.grantPerkPoints
boot.chargeTest.enabled=false
boot.grantPerkPoints=0

local mt={}
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},mt)end
mt.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
local player={id='player',recordId='player',cell='test exterior',position=vec(0,0,0),
    rotation=setmetatable({}, {__mul=function(_,v)return v end}),events={}}
player.isValid=function()return true end
player.sendEvent=function(self,name,data)self.events[#self.events+1]={name=name,data=data}end
local types={Player={isCharGenFinished=function()return true end}}
local effectIds={resist50='resistfrost',resist90='resistfrost',weak50='weaknesstofrost',
    absorb80='requiem_spell_absorption'}
types.Actor={
    spells=function(o)return o.spells end,
    activeEffects=function(o)return {getEffect=function(_,id)
        local magnitude=id=='spellabsorption' and math.min(80,o.effects.requiem_spell_absorption or 0)
            or (o.effects[id] or 0)
        return {magnitude=magnitude}
    end}end,
    stats={dynamic={health=function(o)return o.health end,
        fatigue=function(o)return o.fatigue end,magicka=function(o)return o.magicka end},
        ai={fight=function(o)assert(o.localContext,'AI write outside local actor');return o.fight end,
            flee=function(o)assert(o.localContext,'AI write outside local actor');return o.flee end}},
}
package.loaded['openmw.types']=types
package.loaded['openmw.util']={vector3=vec}
package.loaded['openmw.core']={isWorldPaused=function()return false end,
    l10n=function() return function(key) return key end end}
package.loaded['openmw.interfaces']={}
local actors={}
local function createActor(recordId)
    assert(recordId==test.recordId)
    local actor={id='icewind-'..(#actors+1),recordId=recordId,effects={},
        health={base=10,current=10},fatigue={base=10,current=10},
        magicka={base=10,current=10},fight={base=90},flee={base=0}}
    actor.object=actor
    actor.isValid=function(o)return not o.removed end
    actor.remove=function(o)o.removed=true end
    actor.teleport=function(o,cell,position)o.cell=cell;o.position=position end
    actor.spells=setmetatable({offensive_spell=true},{__index=function(t,key)
        if key=='clear' then return function()for spell in pairs(t)do rawset(t,spell,nil)end end end
        if key=='add' then return function(_,spell)
            rawset(t,spell,true)
            local scenario=spell:match('^requiem_icewind_test_(.+)$')
            actor.effects[effectIds[scenario]]=test.defenses[scenario]
        end end
        if key=='remove' then return function(_,spell)
            rawset(t,spell,nil)
            local scenario=spell:match('^requiem_icewind_test_(.+)$')
            actor.effects[effectIds[scenario]]=nil
        end end
    end})
    actor.addScript=function(o,path)
        assert(path=='scripts/Requiem/icewind_test_actor.lua')
        package.loaded['openmw.self']=o
        o.api=dofile(path)
        o.localContext=true
        o.api.engineHandlers.onInit()
        o.localContext=false
    end
    actor.sendEvent=function(o,name,data)
        if name=='RequiemElementalStreamDiagnosticReset' then o.resets=(o.resets or 0)+1
        else
            o.localContext=true
            o.api.eventHandlers[name](data)
            o.localContext=false
        end
    end
    actors[#actors+1]=actor
    return actor
end
package.loaded['openmw.world']={players={player},createObject=function(recordId,count)
    assert(count==1)
    return createActor(recordId)
end}
-- The one hostile caster is tested by its own startup model.
package.loaded['scripts.Requiem.npc_magic_test_starter_global']={
    setup=function()end,update=function()end,ready=function()end,
    save=function()return{}end,load=function()end,newGame=function()end,
}
package.loaded['scripts.Requiem.channel_scroll_test_setup']={
    setup=function()end,save=function()return{}end,load=function()end,newGame=function()end,
}
package.loaded['scripts.Requiem.potion_catalog_test_setup']={
    setup=function()end,save=function()return{}end,load=function()end,newGame=function()end,
}
dofile('tools/fixtures/cumulative_test_isolation.lua')(balance)
local starter=dofile('scripts/Requiem/alteration_test_starter_global.lua')
starter.eventHandlers.RequiemDeveloperTestGrant({actor=player})
starter.engineHandlers.onUpdate(1)
assert(#actors==#test.scenarios)
assert(actors[1].resets==nil)
starter.engineHandlers.onUpdate(test.configureDelay)
for index,scenario in ipairs(test.scenarios)do
    local actor=actors[index]
    local side=(index-(#test.scenarios+1)/2)*test.spawnSideSpacing
    assert(actor.position.x==side and actor.position.y==test.spawnForward)
    assert(actor.health.current==(scenario=='fragile' and test.killHealth or test.health))
    assert(actor.fatigue.current==test.fatigue and actor.magicka.current==test.magicka)
    assert(actor.fight.base==test.fight and actor.flee.base==test.flee)
    assert(not actor.spells.offensive_spell and actor.resets==1)
    if test.defenses[scenario]then
        assert(actor.effects[effectIds[scenario]]==test.defenses[scenario])
    end
    actor.api.engineHandlers.onUpdate(.2)
end
local saved=starter.engineHandlers.onSave()
assert(#saved.icewindActors==#test.scenarios)
assert(#saved.icewindPending==0)
for index,actor in ipairs(actors)do
    local actorSave=actor.api.engineHandlers.onSave()
    assert(actorSave.scenario==test.scenarios[index])
    actor.localContext=true
    actor.api.engineHandlers.onLoad(actorSave)
    actor.localContext=false
    actor.api.engineHandlers.onUpdate(.2)
end
starter.engineHandlers.onLoad(saved)
starter.eventHandlers.RequiemDeveloperTestGrant({actor=player})
starter.engineHandlers.onUpdate(1)
assert(#actors==#test.scenarios) -- no duplicate lineup after current-version load

local core=package.loaded['openmw.core']
core.l10n=function()return function(key)return key end end
local content={magicEffects={records={resistfrost={},weaknesstofrost={},
    spellabsorption={},requiem_spell_absorption={},reflect={}}},spells={records={},TYPE={Ability='ability'}},
    RANGE={Self='self'}}
package.loaded['openmw.content']=content
local contentScript=dofile('scripts/Requiem/icewind_test_content.lua')
contentScript.engineHandlers.onContentFilesLoaded()
for scenario,magnitude in pairs(test.defenses)do
    local spell=content.spells.records['requiem_icewind_test_'..scenario]
    assert(spell and spell.type=='ability' and spell.effects[1].magnitudeMin==magnitude)
    if scenario=='absorb80' then
        assert(spell.effects[1].id=='requiem_spell_absorption')
    end
end
boot.chargeTest.enabled=oldCharge
boot.grantPerkPoints=oldPoints
print('PASS Icewind explicit console fixture: six targets without native Reflect, local stats, save/load deduplication')

test.autoSpawn=oldAutoSpawn
balance.alchemyPoison.testFixture.enabled=oldWeaponPoisonEnabled
