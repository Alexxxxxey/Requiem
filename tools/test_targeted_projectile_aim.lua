-- Actual targeted release adapter and shared Fireball aim, with mocked OpenMW.
-- Covers every registered flying Target profile, not just a synthetic profile.
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local scrollRules=require('scripts.Requiem.channel_scroll_rules')
local V={};V.__index=V
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},V)end
function V.__add(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function V.__sub(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
function V.__mul(a,b)return vec(a.x*b,a.y*b,a.z*b)end
function V:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
function V:dot(b)return self.x*b.x+self.y*b.y+self.z*b.z end
function V:normalize()return self*(1/self:length())end
local function same(a,b)
    assert(a and b and (a-b):length()<1e-6,'different launch geometry')
end
local actor={id='player',position=vec(5,7,9),isValid=function()return true end}
local facing=vec(-.6,-.8,0)
local player={object=actor,position=actor.position,
    getBoundingBox=function()return {halfSize=vec(20,20,70)}end,
    rotation=setmetatable({},{__mul=function()return facing end})}
local viewEye=vec(31,-18,155)
local reportedEye=vec(-15,25,130)
local forward=vec(.2,.9,.3):normalize()
local mode,blocked,throwView=1,false,false
local rays,events,owned,refunds,consumes={},{},{},{},0
local activeSource
local camera={MODE={FirstPerson=1},getMode=function()return mode end,
    getPosition=function()return reportedEye end,
    getViewTransform=function()
        if throwView then error('view unavailable')end
        return {inverse=function()return setmetatable({},{__mul=function(_,point)
            return viewEye+forward*-point.z+vec(point.x,0,point.y)
        end})end}
    end,
    viewportToWorldVector=function()return (viewEye+forward-reportedEye):normalize()end}
local I={RequiemMagicCostTransaction={refundDirectReservation=function(token,reason)
    refunds[#refunds+1]={token=token,reason=reason}
end},RequiemChannelScrolls={
    isActiveSource=function(source)return source==activeSource end,
    consumeRelease=function(source,spellId)
        assert(source==activeSource and not source.consumed and source.spellId==spellId)
        source.consumed=true;consumes=consumes+1;return true
    end}}
package.loaded['openmw.core']={l10n=function()return function(key)return key end end,
    sendGlobalEvent=function(name,data)
        assert(name=='RequiemTargetedSpellCast');events[#events+1]=data
    end}
package.loaded['openmw.self']=player
package.loaded['openmw.interfaces']=I
package.loaded['openmw.camera']=camera
package.loaded['openmw.util']={vector2=function(x,y)return {x=x,y=y}end,vector3=vec}
package.loaded['openmw.types']={}
package.loaded['openmw.animation']={}
local rendering
package.loaded['openmw.nearby']={actors={},COLLISION_TYPE={Default=15,Water=32,World=1,Door=2,HeightMap=4},
    castRay=function(from,to,options)
        assert(options.ignore==actor);rays[#rays+1]={from=from,to=to};return {hit=blocked}
    end,
    asyncCastRenderingRay=function(callback,from,to,options)
        rendering={callback=callback,from=from,to=to,options=options}
    end}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
package.loaded['openmw.ui']={showMessage=function()end}
-- Only effect-power acquisition is outside this aim model. The live release
-- adapter still validates actual profile/category/scroll delivery and sources.
package.loaded['scripts.Requiem.illusion_control_rules']={preview=function()return {power=20}end}
package.loaded['scripts.Requiem.elemental_stream_player']={
    emitBolt=function(id,origin,direction,token,empowered)
        owned[#owned+1]={spellId=id,origin=origin,direction=direction,token=token,empowered=empowered}
        return true
    end,update=function()end,reset=function()end}
local aim=require('scripts.Requiem.elemental_projectile_aim')
local client=dofile('scripts/Requiem/targeted_spells_player.lua')
local ids={}
for id in pairs(balance.magicCasting.spells)do
    local profile=profiles.get(id)
    if profiles.releaseExecutor(profile)=='targeted-direct'
        and (profile.delivery=='projectile' or profile.ownedProjectile) then
        ids[#ids+1]=id
    end
end
table.sort(ids)
local sawBanish,sawCommand,sawBurden,sawFireball=false,false,false,false
for _,id in ipairs(ids)do
    local profile=profiles.get(id)
    sawBanish=sawBanish or id=='requiem_conj_banish_daedra'
    sawCommand=sawCommand or id=='requiem_conj_command_daedra'
    sawBurden=sawBurden or id=='requiem_alt_burden'
    sawFireball=sawFireball or id=='requiem_fireball'
    for _,viewMode in ipairs({1,0})do
        mode=viewMode;rays={};rendering=nil
        local eventCount,ownedCount=#events,#owned
        client.interface.release(id,false)
        local row
        if profile.ownedProjectile then
            assert(#owned==ownedCount+1 and #events==eventCount)
            row=owned[#owned]
        else
            assert(#events==eventCount+1 and #owned==ownedCount)
            row=events[#events]
        end
        assert(row.spellId==id and not row.empowered and not row.target)
        assert(not rendering,'projectiles must not preselect an actor or use a remote touch ray')
        local before=#rays
        local expectedOrigin,expectedDirection=aim.resolveBolt(false,profile,false)
        same(row.origin,expectedOrigin);same(row.direction,expectedDirection)
        assert(before==2,'hand safety and reticle convergence rays')
        if mode==1 then same(rays[1].from,viewEye) end
    end
end
assert(#ids>10 and sawBanish and sawCommand and sawBurden and sawFireball)
mode=1;blocked=true
client.interface.release('requiem_alt_light_target',false)
same(events[#events].origin,viewEye)
blocked=false

-- Ordinary/empowered Burden and Banish use the exact same rendered ray even
-- when the animation-displaced camera helper disagrees with that visible ray.
mode=1;rays={}
assert((camera.viewportToWorldVector()-forward):length()>.1)
for _,id in ipairs({'requiem_alt_burden','requiem_conj_banish_daedra'})do
    client.interface.release(id,true)
    local row=events[#events]
    local expectedOrigin,expectedDirection=aim.resolveBolt(false,profiles.get(id),row.empowered)
    same(row.origin,expectedOrigin);same(row.direction,expectedDirection)
    assert(row.empowered==(profiles.empoweredDefinition(profiles.get(id))~=nil))
end

-- Obstruction and unavailable view data abort before payload dispatch and refund
-- a reserved ordinary cast. No fallback native cast may fire with missing aim.
for _,failure in ipairs({'blocked','unavailable'})do
    blocked=failure=='blocked';throwView=failure=='unavailable'
    for _,id in ipairs({'requiem_alt_burden','requiem_conj_banish_daedra'})do
        local count,returned=#events,#refunds
        client.interface.release(id,false,'reservation-'..id)
        assert(#events==count and #refunds==returned+1)
        assert(refunds[#refunds].token=='reservation-'..id)
    end
end
blocked=false;throwView=false

-- Every generic projectile scroll preflights the same aim before spending its
-- final copy. Missing aim never consumes, and a successful dispatch consumes once.
local scrollCount=0
for _,def in ipairs(scrollRules.recordDefinitions())do
    local profile=profiles.get(def.spellId)
    if profile and profiles.releaseExecutor(profile)=='targeted-direct'
        and profile.delivery=='projectile' and not profile.ownedProjectile then
        local source={kind='scroll',token='scroll-'..scrollCount,
            recordId=def.recordId,spellId=def.spellId}
        activeSource=source;blocked=true
        local beforeCount,beforeCopies=#events,consumes
        assert(client.interface.release(def.spellId,false,nil,source)==false)
        assert(#events==beforeCount and consumes==beforeCopies)
        blocked=false
        assert(client.interface.release(def.spellId,false,nil,source)==true)
        assert(#events==beforeCount+1 and consumes==beforeCopies+1)
        local expectedOrigin,expectedDirection=aim.resolveBolt(false,profile,false)
        same(events[#events].origin,expectedOrigin);same(events[#events].direction,expectedDirection)
        assert(events[#events].castSource.recordId==def.recordId and not events[#events].empowered)
        scrollCount=scrollCount+1
    end
end
assert(scrollCount>1)
activeSource=nil

-- Self still targets the caster immediately; Touch still selects via its own
-- rendering ray. Neither borrows a flying projectile or a new aim algorithm.
local count=#events
client.interface.release('requiem_alt_feather',false)
assert(#events==count+1 and events[#events].target==actor and not events[#events].origin)
rendering=nil;count=#events
client.interface.release('requiem_illusion_calm_touch',false)
assert(rendering and #events==count and rendering.options.ignore==actor)
same(rendering.from,reportedEye)
local target={id='touch-target'}
rendering.callback({hitObject=target,hitPos=vec(0,50,100)})
assert(#events==count+1 and events[#events].target==target and not events[#events].origin)
print(string.format('PASS %d live projectile profiles and %d generic scrolls share Fireball aim; first/third person, prepared-view displacement, failure refunds, Self/Touch routes',#ids,scrollCount))
