local balance=require('scripts.Requiem.balance_config')
local events,spawns,cleared,added={},0,false,nil
local function valid()return true end
local vec=setmetatable({},{__add=function(a)return a end})
local player={isValid=valid,cell={},position=vec,rotation=setmetatable({},{__mul=function()return vec end}),sendEvent=function()end}
local stats={health={},magicka={},fight={},flee={}}
local actor={addScript=function(_,p)assert(p=='scripts/Requiem/ward_test_actor.lua')end,isValid=valid,teleport=function(_,cell,_,opts)assert(cell==player.cell and opts.onGround)end,
 sendEvent=function(_,name,data)events[#events+1]={name,data}end}
local types={Player={isCharGenFinished=function()return true end},Weapon={objectIsInstance=function()return false end},Actor={
 inventory=function()return{getAll=function()return{}end}end,
 spells=function()return{clear=function()cleared=true end,add=function(_,s)added=s end}end,
 stats={dynamic={health=function()return stats.health end,magicka=function()return stats.magicka end},
 ai={fight=function()return stats.fight end,flee=function()return stats.flee end}}}}
local paused=true
package.loaded['openmw.core']={isWorldPaused=function()return paused end}
package.loaded['openmw.types']=types
package.loaded['openmw.util']={vector3=function()return vec end}
package.loaded['openmw.world']={players={player},createObject=function(id)assert(id==balance.reflectChannel.enemyTest.recordId);spawns=spawns+1;return actor end}
local oldEnemy=balance.reflectChannel.enemyTest.enabled
balance.reflectChannel.enemyTest.enabled=true
local oldIcewind=balance.destructionStreams.ownedDelivery.testHarness.autoSpawn
balance.destructionStreams.ownedDelivery.testHarness.autoSpawn=false
local old=balance.magic.alteration.testBootstrap.chargeTest
balance.magic.alteration.testBootstrap.chargeTest={enabled=false}
-- The hostile caster helper has its own full startup model.
package.loaded['scripts.Requiem.npc_magic_test_starter_global']={
 setup=function()end,update=function()end,ready=function()end,
 save=function()return{}end,load=function()end,newGame=function()end,
}
package.loaded['scripts.Requiem.channel_scroll_test_setup']={
 setup=function()end,save=function()return{}end,load=function()end,newGame=function()end,
}
package.loaded['scripts.Requiem.weapon_poison_test_setup']={
 setup=function()end,update=function()end,ready=function()end,
 save=function()return{}end,load=function()end,newGame=function()end,
}
package.loaded['scripts.Requiem.potion_catalog_test_setup']={
 setup=function()end,save=function()return{}end,load=function()end,newGame=function()end,
}
dofile('tools/fixtures/cumulative_test_isolation.lua')(balance)
local script=dofile('scripts/Requiem/alteration_test_starter_global.lua')
script.eventHandlers.RequiemDeveloperTestGrant({actor=player});script.engineHandlers.onUpdate(1);assert(spawns==0);paused=false;script.engineHandlers.onUpdate(1)
assert(spawns==1 and #events==0 and cleared and added==balance.reflectChannel.testBoltSpellId)
script.engineHandlers.onUpdate(balance.reflectChannel.enemyTest.activationDelay)
assert(#events==1 and events[1][1]=='RequiemWardTestStart' and events[1][2].target==player)
script.engineHandlers.onUpdate(10);assert(spawns==1 and #events==1)
local saved=script.engineHandlers.onSave();script.engineHandlers.onLoad(saved)
script.eventHandlers.RequiemDeveloperTestGrant({actor=player});script.engineHandlers.onUpdate(1);assert(spawns==1)
balance.magic.alteration.testBootstrap.chargeTest=old
balance.reflectChannel.enemyTest.enabled=oldEnemy
balance.destructionStreams.ownedDelivery.testHarness.autoSpawn=oldIcewind
print('PASS: ward enemy startup once, isolated copy, spell loadout, delayed Combat targeting player')
