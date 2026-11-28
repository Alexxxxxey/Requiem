-- Execute both actual regeneration owners for the shared Player/NPC/biped
-- anatomy contract. Engine effect aggregation and live ordering remain native QA.
local report=print
local balance=require('scripts.Requiem.balance_config')
local derived=require('scripts.Requiem.derived_attributes')
local Player,NPC,Creature={},{},{}
Creature.record=function(actor)return {isBiped=actor.biped==true}end
local Actor={stats={dynamic={},attributes={}}}
for _,key in ipairs({'health','magicka'})do
    local stat=key;Actor.stats.dynamic[stat]=function(actor)return actor.resources[stat]end
end
Actor.stats.attributes.willpower=function(actor)return {modified=actor.willpower}end
Actor.isInActorsProcessingRange=function(actor)return actor.processing~=false end
Actor.activeEffects=function(actor)return {getEffect=function(_,id)
    return {magnitude=actor.effects[id]or 0}
end}end
package.loaded['openmw.types']={Player=Player,NPC=NPC,Creature=Creature,Actor=Actor}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function make(kind,biped)
    local actor={type=kind,biped=biped,willpower=50,processing=true,effects={},
        resources={health={base=200,modifier=0,current=50},magicka={base=200,modifier=0,current=50}}}
    package.loaded['openmw.self']=actor
    package.loaded['openmw.interfaces']={RequiemResourceRegen={getMultiplier=function()return 2 end}}
    actor.hp=dofile('scripts/Requiem/health_regen.lua')
    actor.mp=dofile('scripts/Requiem/magicka_regen.lua')
    return actor
end
local defs=balance.pureBonuses.effects
for _,kind in ipairs({Player,NPC,Creature})do
    local actor=make(kind,true)
    local rest=kind==Player and 2 or 1
    local base=balance.magickaRegen.basePercentMaxMagickaPerSecond
    local will=derived.willpowerMagickaRegenBonusPercent(50)
    local mpBase=200*base*(1+will/100)*rest/100
    near(actor.hp.interface.getBreakdown().finalPointsPerSecond,0)
    near(actor.mp.interface.getBreakdown().resourceMultiplier,rest)
    actor.effects[defs.healthRegeneration.id]=100
    actor.effects[defs.magickaRegeneration.id]=50
    local mpWithItem=200*base*(1+(will+50)/100)*rest/100
    actor.hp.engineHandlers.onUpdate(1);actor.mp.engineHandlers.onUpdate(1)
    near(actor.resources.health.current,50.4)
    near(actor.resources.magicka.current,50+mpWithItem)
    -- Unequip removes only the percentage carrier, with no refill/reapplication.
    actor.effects[defs.healthRegeneration.id]=0
    actor.effects[defs.magickaRegeneration.id]=0
    actor.hp.engineHandlers.onUpdate(1);actor.mp.engineHandlers.onUpdate(1)
    near(actor.resources.health.current,50.4)
    near(actor.resources.magicka.current,50+mpWithItem+mpBase)
    actor.effects[defs.healthRegeneration.id]=100
    actor.effects[defs.healthRegenerationPenalty.id]=50
    -- Reloading the stateless owner must neither restore health nor cache an item.
    package.loaded['openmw.self']=actor
    actor.hp=dofile('scripts/Requiem/health_regen.lua')
    near(actor.resources.health.current,50.4)
    actor.hp.engineHandlers.onUpdate(1);near(actor.resources.health.current,50.6)
    if kind~=Player then
        actor.processing=false
        local hp,mp=actor.resources.health.current,actor.resources.magicka.current
        actor.hp.engineHandlers.onUpdate(1);actor.mp.engineHandlers.onUpdate(1)
        near(actor.resources.health.current,hp);near(actor.resources.magicka.current,mp)
        actor.processing=true
    end
    actor.resources.health.current=0
    local mp=actor.resources.magicka.current
    actor.hp.engineHandlers.onUpdate(1);actor.mp.engineHandlers.onUpdate(1)
    near(actor.resources.health.current,0);near(actor.resources.magicka.current,mp)
end
local beast=make(Creature,false)
assert(next(beast.hp)==nil and next(beast.mp)==nil,'nonbiped creatures must retain existing balance')
local f=assert(io.open('Requiem.omwscripts'));local registrations=f:read('*a');f:close()
for _,owner in ipairs({'health_regen','magicka_regen'})do
    assert(registrations:find('PLAYER, NPC, CREATURE: scripts/Requiem/'..owner..'.lua',1,true))
end
report('PASS: actual Health/Magicka owners Player/NPC/biped, item equip/remove/current-load, units/rest, death/range and nonbiped exclusion')
