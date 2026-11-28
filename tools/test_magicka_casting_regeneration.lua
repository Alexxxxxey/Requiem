-- Actual percentage owner + the actual PLAYER ownership predicate. Native
-- Restore Magicka is an independent points/s input, not a negative correction.
local report=print
local balance=require('scripts.Requiem.balance_config')
local f=assert(io.open('scripts/Requiem/casting_controller_player.lua'));local source=f:read('*a');f:close()
local body=assert(source:match('local function blocksMagickaRegeneration%(%)\n(.-)\nend\n\nreturn {'))
local Player,NPC,Creature={},{},{}
Creature.record=function(actor)return {isBiped=actor.biped==true}end
local Actor={stats={dynamic={},attributes={}}}
Actor.stats.dynamic.health=function(actor)return actor.health end
Actor.stats.dynamic.magicka=function(actor)return actor.magicka end
Actor.stats.attributes.willpower=function(actor)return {modified=actor.willpower}end
Actor.isInActorsProcessingRange=function(actor)return actor.processing~=false end
Actor.activeEffects=function(actor)return {getEffect=function(_,id)return {magnitude=actor.effects[id]or 0}end}end
package.loaded['openmw.types']={Player=Player,NPC=NPC,Creature=Creature,Actor=Actor}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function predicate(env)
    local chunk=assert(loadstring('return function()\n'..body..'\nend'))
    setfenv(chunk,env);return chunk()
end
local function fixture(kind)
    local env={currentCastMode='none',quickReleasePending=false,readyReleasePending=false}
    local actor={type=kind or Player,biped=true,processing=true,willpower=80,effects={},
        health={current=100,base=100,modifier=0},magicka={current=40,base=300,modifier=50}}
    actor.effects[balance.magickaRegen.externalEffectId]=100
    local blocks=predicate(env)
    local interfaces={RequiemCastingController={blocksMagickaRegeneration=blocks},
        RequiemNpcCasting={isCasting=function()return actor.npcCasting==true end},
        RequiemResourceRegen={getMultiplier=function()return actor.multiplier or 2 end},
        RequiemPerks={isActive=function(id)return actor.focused and id=='requiem.restoration.focused_mind'end}}
    package.loaded['openmw.self']=actor;package.loaded['openmw.interfaces']=interfaces
    local owner=dofile('scripts/Requiem/magicka_regen.lua')
    return actor,env,owner,interfaces,blocks
end
local function reset(env)
    for key in pairs(env)do env[key]=nil end
    env.currentCastMode='none';env.quickReleasePending=false;env.readyReleasePending=false
end
local interval=balance.magickaRegen.updateIntervalSeconds
local cases={
    {currentCastMode='preparing',pressKind='profiled-release'},
    {currentCastMode='ready',pressKind='profiled-release'},
    {currentCastMode='ready-preparing',readyProfile={}},
    {currentCastMode='empowered-preparing',readyProfile={}},
    {currentCastMode='empowered-ready',readyProfile={}},
    {currentCastMode='quick-releasing',quickReleasePending=true},
    {currentCastMode='ready-releasing',readyReleasePending=true},
    {currentCastMode='channel'},
    {currentCastMode='preparing',channelPreparation={}},
    {currentCastMode='scroll-release-wait',pendingScrollRelease={}},
    {currentCastMode='power',pressKind='legacy-normal',pressSpellId='foreign-spell'},
}
for _,cast in ipairs(cases)do
    local actor,env,owner,_,blocks=fixture()
    actor.focused=true
    local natural=owner.interface.getBreakdown().finalPercentPerSecond
    local maximum=actor.magicka.base+actor.magicka.modifier
    owner.engineHandlers.onUpdate(interval*.75) -- an unfinished ordinary tick
    near(actor.magicka.current,40)
    for key,value in pairs(cast)do env[key]=value end
    assert(blocks())
    local snapshot=owner.interface.getBreakdown()
    assert(snapshot.castingSuppressed and snapshot.finalPercentPerSecond==0
        and snapshot.totalBonusPercent>0 and not snapshot.stuntedMagicka)
    near(owner.interface.getBreakdown(nil,nil,{resting=true}).finalPercentPerSecond,natural)
    local flat=0
    for i=1,40 do
        local dt=interval*.25
        actor.magicka.current=actor.magicka.current+7*dt -- separate native potion
        flat=flat+7*dt
        owner.engineHandlers.onUpdate(dt)
        near(actor.magicka.current,40+flat)
    end
    actor.magicka.current=actor.magicka.current+13 -- separate instant restore
    owner.engineHandlers.onUpdate(0);near(actor.magicka.current,53+flat)
    local current=actor.magicka.current
    for _=1,10 do assert(owner.interface.getBreakdown().castingSuppressed)end
    near(actor.magicka.current,current)
    reset(env);assert(not blocks())
    assert(not owner.interface.getBreakdown().castingSuppressed)
    owner.engineHandlers.onUpdate(interval*.25);near(actor.magicka.current,current)
    for _=1,3 do owner.engineHandlers.onUpdate(interval*.25)end
    near(actor.magicka.current,current+maximum*natural*interval/100)
end
-- Rejected/empty attempts and obsolete release labels are not an active cast.
for _,idle in ipairs({{rawQuickCast=true},{pressKind='blocked'},{pressKind='legacy-normal'},
    {currentCastMode='normal'},{currentCastMode='power'},{currentCastMode='empowered'}})do
    local actor,env,owner,_,blocks=fixture()
    for key,value in pairs(idle)do env[key]=value end
    assert(not blocks())
    local rate=owner.interface.getBreakdown().finalPercentPerSecond
    owner.engineHandlers.onUpdate(interval)
    near(actor.magicka.current,40+350*rate*interval/100)
end
-- The shared actor owner uses actual NPC cast ownership, not a new caster state.
for _,kind in ipairs({NPC,Creature})do
    local actor,_,owner=fixture(kind)
    actor.npcCasting=true
    assert(owner.interface.getBreakdown().castingSuppressed)
    actor.magicka.current=actor.magicka.current+5
    owner.engineHandlers.onUpdate(10);near(actor.magicka.current,45)
    actor.npcCasting=false
    local rate=owner.interface.getBreakdown().finalPercentPerSecond
    owner.engineHandlers.onUpdate(interval);near(actor.magicka.current,45+350*rate*interval/100)
end
-- Stunted Magicka remains its independent restriction after casting ends.
local actor,env,owner,interfaces=fixture()
actor.effects.stuntedmagicka=1;env.currentCastMode='channel'
assert(owner.interface.getBreakdown().stuntedMagicka and owner.interface.getBreakdown().castingSuppressed)
reset(env);owner.engineHandlers.onUpdate(10);near(actor.magicka.current,40)
assert(owner.interface.getBreakdown().stuntedMagicka and not owner.interface.getBreakdown().castingSuppressed)
actor.effects.stuntedmagicka=0
interfaces.RequiemCastingController=nil
assert(not owner.interface.getBreakdown().castingSuppressed,'Missing controller is not an invented cast')
report('PASS: actual percentage Magicka owner/PLAYER predicate, Quick/Prepared/Empowered READY/release/channels, point/instant potion restores, no blocked-time catch-up, rejected/empty attempts, independent Stunted and NPC/biped cast ownership')
