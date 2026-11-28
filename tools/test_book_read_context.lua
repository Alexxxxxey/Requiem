-- Execute the actual world-target, prompt/control and input-ray closures with
-- the shared production read policy. Native ActionRead rendering is separate.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local src=read('scripts/Requiem/context_actions_player.lua')
local mt={}
local function point(x)return setmetatable({x=x},mt)end
mt.__sub=function(a,b)return {length=function()return math.abs(a.x-b.x)end}end
mt.__add=function(a,b)return point(a.x+b.x)end
mt.__mul=function(a,n)return point(a.x*n)end
mt.__index={length=function(a)return math.abs(a.x)end,normalize=function(a)return point(a.x<0 and -1 or 1)end}
local player={position=point(0)};player.object=player
local types={Book={},Item={},Actor={},NPC={}}
types.Book.objectIsInstance=function(o)return o.kind=='book'end
types.Book.record=function(o)return o.record end
types.Item.isCarriable=function(o)return not o.uncarriable end
types.Actor.isDead=function(o)return o.dead end
types.NPC.isWerewolf=function(o)return o.wolf end
package.loaded['openmw.types']=types
package.loaded['openmw.core']={}
local policy=require('scripts.Requiem.book_read_rules')
local function book(id)
    return {id=id,recordId=id,kind='book',record={},position=point(180),enabled=true,count=1,
        owner={recordId='foreign-owner'},isValid=function(o)return not o.invalid end}
end
local object=book('world-book')
local mode,ray,hidden,captured=nil,nil,0,false
local cameraPosition=player.position
local lastRayFrom,lastRayTo
local events={}
local function noInstance()return false end
local env=setmetatable({contextCfg={},smithCfg={forgeDistance=320},CHOICE_TARGET_MAX_EXTRA=48,bookReadRules=policy,self=player,
    number=function(v,f)return tonumber(v)or f or 0 end,
    core={getGMST=function()return 192 end,sendGlobalEvent=function(name,data)events[#events+1]={name=name,data=data}end},
    camera={getPosition=function()return cameraPosition end,viewportToWorldVector=function()return point(1)end},
    util={vector2=function(x,y)return {x=x,y=y}end},
    require=function(name)
        if name=='scripts.Requiem.world_interaction_range' then return {limit=function()return 192 end}end
        if name=='scripts.Requiem.world_focus' then return {viewportPoint=function()return nil end,
            cameraDistance=function()return math.max(0,-cameraPosition.x)end,
            interactionDistance=function(p)return math.abs(p.x-cameraPosition.x)-math.max(0,-cameraPosition.x)end,
            rayEndpoints=function(reach)return cameraPosition,point(reach or 192)end}end
        return require(name)
    end,
    I={UI={getMode=function()return mode end}},
    Container={objectIsInstance=noInstance},Door={objectIsInstance=noInstance},Apparatus={objectIsInstance=noInstance},
    validObject=function(o)return o and o:isValid()end,lower=function(v)return v end,
    smithingStation=function()end,configuredContextTarget=function()end,
    localized=function(key)return key end,
    input={KEY={F='F'},getKeyName=function(key)return key end},
    captureControls=function()captured=true end,releaseControls=function()captured=false end,
    destroyPrompt=function()hidden=hidden+1 end,survivalOwnsPrimary=function()return false end,
    rayEndpoints=function()return point(0),point(320)end,
    nearby={asyncCastRenderingRay=function(callback,from,to,options)
        assert(options.ignore==player);ray=callback;lastRayFrom,lastRayTo=from,to
    end},
    async={callback=function(_,fn)return fn end},
},{__index=_G})
env.setTarget=function(t)env.target=t end
local function install(name,nextName)
    local source=assert(src:match('(local function '..name..'%b().-)\nlocal function '..nextName))
    local fn=assert(loadstring(source..'\nreturn '..name));setfenv(fn,env);return fn()
end
env.withinContextUseDistance=install('withinContextUseDistance','settingEnabled')
env.withinBookReadDistance=install('withinBookReadDistance','targetFromRayResult')
local target=install('targetFromRayResult','rayEndpoints');env.targetFromRayResult=target
local labels=install('promptLabels','showPrompt')
local refresh=install('refreshControls','playerRecordId')
local runSrc=assert(src:match('(local function runContextAction%b().-)\ninput.registerTriggerHandler'))
local fn=assert(loadstring(runSrc..'\nreturn runContextAction'));setfenv(fn,env);local run=fn()
local function aim(o)
    env.target=target({hitObject=o,hitPos=o.position})
    return env.target
end
local t=aim(object)
assert(t and t.kind=='book-read' and labels(t)=='ContextBookReadAction')
refresh();assert(captured,'F read must suppress the same native weapon-draw input')
run();assert(ray and #events==0)
ray{hitObject=object,hitPos=object.position}
assert(#events==1 and events[1].name=='RequiemBookRead' and events[1].data.item==object
    and events[1].data.player==player and events[1].data.reach==180 and hidden==1)
assert(src:find("input.registerTriggerHandler('ToggleWeapon'",1,true),'read must reuse the existing F action owner')
-- No read from an old prompt when the ray changes, the UI opens or the book
-- moves beyond normal Activate reach before the input callback returns.
aim(object);run();ray{hitObject=book('other'),hitPos=object.position};assert(not env.target and #events==1)
aim(object);run();mode='Inventory';ray{hitObject=object,hitPos=object.position};assert(#events==1);mode=nil
aim(object);run();object.position=point(193);ray{hitObject=object,hitPos=object.position};assert(#events==1)
assert(not aim(object),'books must not inherit the extra crafting reach');object.position=point(180)
-- Native reach can admit the surface from the camera while the feet/reference
-- origins are farther apart. Relay exactly that already validated separation.
env.target=target({hitObject=object,hitPos=point(180)});object.position=point(205)
run();ray{hitObject=object,hitPos=point(180)}
assert(#events==2 and events[2].data.reach==205);object.position=point(180)
local function denied(set,reset)set();assert(not policy.canReadWorld(object,player));reset()end
denied(function()object.parentContainer=player end,function()object.parentContainer=nil end)
denied(function()object.record.mwscript='quest' end,function()object.record.mwscript=nil end)
denied(function()object.globalVariable='quest' end,function()object.globalVariable=nil end)
object.record.isScroll=true;object.record.enchant='scroll-enchantment'
assert(policy.isMagicScroll(object) and not policy.canReadWorld(object,player))
assert(not aim(object),'enchanted scrolls must not advertise world F Read')
object.record.enchant=''
assert(not policy.isMagicScroll(object) and policy.canReadWorld(object,player),'ordinary notes remain readable')
object.record.isScroll=nil;object.record.enchant=nil
denied(function()object.invalid=true end,function()object.invalid=nil end)
denied(function()object.count=0 end,function()object.count=1 end)
denied(function()object.uncarriable=true end,function()object.uncarriable=nil end)
denied(function()object.enabled=false end,function()object.enabled=true end)
denied(function()player.wolf=true end,function()player.wolf=nil end)
denied(function()player.dead=true end,function()player.dead=nil end)
assert(aim(object),'foreign ownership must not prohibit reading')
-- Temporary physics/instance availability must never change activation type;
-- the alternate Read remains independently and conservatively gated.
object.enabled=nil
assert(not policy.isOrdinaryWorldBook(object) and not policy.hasSpecialActivation(object))
object.enabled=true;object.count=0
assert(not policy.isOrdinaryWorldBook(object) and not policy.hasSpecialActivation(object))
object.count=1;object.record.mwscript='quest'
assert(policy.hasSpecialActivation(object) and not policy.canReadWorld(object,player))
object.record.mwscript=nil;object.globalVariable='quest'
assert(policy.hasSpecialActivation(object) and not policy.canReadWorld(object,player))
object.globalVariable=nil
env.contextCfg.enabled=false
env.lockDetail=function()end
assert(not aim(object));run();assert(#events==2)
-- Trace from the actual camera far enough to reach a normally reachable book
-- in third person, while keeping the same ordinary Read admission distance.
env.contextCfg.enabled=true
env.rayEndpoints=install('rayEndpoints','targetSame')
cameraPosition=point(-500)
local from,to=env.rayEndpoints()
assert(to.x>=object.position.x,'third-person camera offset truncated the book interaction ray')
assert(aim(object));run()
assert(lastRayFrom.x==-500 and lastRayTo.x>=object.position.x,'F revalidation retained the short camera ray')
ray{hitObject=object,hitPos=object.position}
assert(#events==3 and events[3].data.item==object)
object.position=point(193);assert(not aim(object),'longer trace extended the ordinary Read reach')
object.position=point(180)
local station={recordId='far-anvil',position=object.position,isValid=function()return true end}
env.smithingStation=function(o)if o==station then return {kind='smithing',object=o}end end
assert(target{hitObject=station,hitPos=station.position},'general camera compensation did not reach the station')
station.position=point(193)
assert(not target{hitObject=station,hitPos=station.position},'camera compensation extended station reach')
local preview=target({hitObject=station,hitPos=station.position},true)
assert(preview and preview.disabled and preview.outOfRange,'station range preview disappeared')
cameraPosition=point(0)
from,to=env.rayEndpoints();assert(to.x-from.x==192,'first-person search differed from ordinary activation reach')
print('PASS: owned F read prompt/control capture, fresh exact-object ray, normal reach and UI/state rechecks; shared quest/actor/world policy')
-- A passive-script notice is now an ordinary F Read target, while its native
-- visibility script and any later activation rewrite retain their authority.
local notice=book('notice');notice.recordId='bk_nerevarinenotice';notice.type=types.Book
notice.record.mwscript='enablenotice'
local source=dofile('tools/fixtures/passive_pickup_scripts.lua').enablenotice
local core=require('openmw.core');core.mwscripts={records={enablenotice={text=source}}}
assert(aim(notice)and labels(env.target)=='ContextBookReadAction')
local before=#events;run();ray{hitObject=notice,hitPos=notice.position}
assert(#events==before+1 and events[#events].data.item==notice)
notice.enabled=false;assert(not aim(notice));notice.enabled=true
core.mwscripts.records.enablenotice.text=source..'\nActivate\n'
assert(not aim(notice),'changed notice bypassed its activation owner')
print('PASS: passive notice F Read prompt/ray, native visibility and changed-source exclusion')

do
    local order,issued='follow',nil
    env.I.RequiemPackGuar={describe=function(o)
        if o==object then return 'Inspect packs',order=='follow' and 'Wait here' or 'Follow me',order end
    end,command=function(o,wanted)assert(o==object and wanted==order);issued=wanted end}
    object.position=point(100)
    local guar=aim(object);assert(guar.kind=='pack-guar' and labels(guar)=='Wait here')
    refresh();assert(captured);run();order='wait';ray{hitObject=object,hitPos=object.position}
    assert(not issued,'an obsolete displayed order must never reverse a newer command')
    assert(labels(aim(object))=='Follow me');run();ray{hitObject=object,hitPos=object.position}
    assert(issued=='wait')
    object.position=point(230);assert(not aim(object))
end
print('PASS companion order on fresh F target, stale order and reach')
