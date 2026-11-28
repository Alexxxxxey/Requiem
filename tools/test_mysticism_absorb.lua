-- Real shared transport and victim-local receiver with cached Self stat writes.
-- Engine APIs are modeled; this does not certify native gameplay or visuals.
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.mysticismAbsorbMagicka
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local meta=assert(catalog.get(cfg.spellId))
assert(meta.school=='mysticism' and meta.rank=='expert' and meta.lifetime=='channelled')
assert(not catalog.get(cfg.staffSpellId),'artifact payload must not be learnable')
local profile=profiles.get(cfg.spellId)
assert(profile.channel.stream and profile.quickCast.enabled and profile.channelEmpowered)
assert(profiles.empoweredDefinition(profile).requiredPerk=='requiem.mysticism.empowered_casting')
assert(not profiles.empoweredDefinition(profiles.get(cfg.staffSpellId)))
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
near(profiles.prepareTime(profile,true),cfg.prepareTime)
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
-- Execute the actual shared stream LOAD registration for the new public spell.
local native={id='absorbmagicka',school='mysticism',harmful=true}
local content={magicEffects={records={absorbmagicka=native}},
    spells={records={},TYPE={Spell=1}},RANGE={Self=0}}
local source=read('scripts/Requiem/content.lua')
local body=assert(source:match("(    for _,spell in ipairs%(spellCatalog.implemented%(%)%)do.-)\n    local conjRegistered"))
local load=assert(loadstring(body))
setfenv(load,setmetatable({content=content,balance=balance,
    spellCatalog={implemented=function()return {meta}end},LPreferred=function(k)return k end},{__index=_G}))
load()
local spell=assert(content.spells.records[cfg.spellId])
assert(spell.cost==0 and spell.alwaysSucceedFlag and #spell.effects==1)
local selector=assert(content.magicEffects.records[spell.effects[1].id])
assert(selector.school=='mysticism' and not selector.harmful and not selector.hasMagnitude
    and not selector.hasDuration and selector.onSelf and not selector.onTarget)
assert(content.magicEffects.records.absorbmagicka==native)

local mt={}
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},mt)end
mt.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
mt.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
mt.__mul=function(a,b)return vec(a.x*b,a.y*b,a.z*b)end
mt.__index={length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end,
    normalize=function(a)return a*(1/a:length())end}
local current,queue,visuals,scene=nil,{},{},{}
local contacts,xp,wardChecks=0,0,0
local ward='pass'
local function actor(id,kind,y)
    local o={id=id,recordId=id,kind=kind,position=vec(0,y,0),effects={},
        health={current=100,base=100,modifier=0},magicka={current=100,base=100,modifier=0},
        fatigue={current=100,base=100,modifier=0}}
    o.object=o;o.isValid=function(s)return not s.invalid end
    o.cell={isInSameSpace=function()return true end}
    o.sendEvent=function(s,name,data)queue[#queue+1]={target=s,name=name,data=data}end
    return o
end
local player=actor('player','player',0)
local target=actor('target','npc',100)
local second=actor('second','creature',200)
local wall={id='wall',kind='wall',position=vec(0,300,0),isValid=function()return true end}
local types={Weapon={TYPE={}},Actor={objectIsInstance=function(o)return o.kind~='wall'end,
    isDead=function(o)return o.dead==true end,
    activeEffects=function(o)return {getEffect=function(_,id)return {magnitude=o.effects[id]or 0}end}end,
    stats={dynamic={health=function(o)return o.health end,fatigue=function(o)return o.fatigue end,
        magicka=function(o)assert(o==current,'must write/read own resource only');return o.magicka end}}},
    NPC={objectIsInstance=function(o)return o.kind=='npc'end},
    Creature={objectIsInstance=function(o)return o.kind=='creature'end},
    Player={objectIsInstance=function(o)return o.kind=='player'end},
    Static={record=function()return {model='absorb.nif'}end}}
package.loaded['openmw.types']=types
package.loaded['openmw.animation']={addVfx=function()end,removeVfx=function()end}
package.loaded['openmw.core']={isWorldPaused=function()return false end,
    magic={effects={records={absorbmagicka={particle='mysticism.dds'}}}},
    sendGlobalEvent=function(name,data)
        if name=='RequiemElementalStreamWardCheck' then
            if data.target==player then wardChecks=wardChecks+1 end
            if data.target~=player or ward=='pass' then data.wardChecked=true;data.target:sendEvent('RequiemElementalStreamHit',data)
            elseif ward=='mirror' then
                data.attacker:sendEvent('RequiemElementalStreamHit',{
                    hitId=data.hitId..':ward-return',attacker=data.target,damage=data.damage,
                    resourceDamage=data.resourceDamage,spellId=data.spellId,reflected=true})
            end
        else visuals[#visuals+1]={name=name,data=data}end
    end}
package.loaded['openmw.interfaces']={Combat={ATTACK_SOURCE_TYPES={Magic=1},onHit=function(attack)
    assert(attack.attacker and attack.successful and attack.requiemResolvedElemental)
    assert(attack.damage.health==0 and attack.damage.fatigue==0 and attack.damage.magicka==0,
        'transfer must never enqueue a second damage payload')
    contacts=contacts+1
end}}
for _,o in ipairs({player,target,second})do
    package.loaded['openmw.self']=o;current=o
    o.api=dofile('scripts/Requiem/elemental_stream_actor.lua')
end
local function flush()
    while #queue>0 do
        local e=table.remove(queue,1);current=e.target
        if e.name=='RequiemStreamHit' then assert(e.data.transferred);xp=xp+1
        else
            assert(e.target.api.eventHandlers[e.name],e.name)(e.data)
        end
    end
end
local n=0
local function hit(o,attacker,amount,id)
    n=n+1;current=o
    local data={hitId=id or 'direct-'..n,attacker=attacker,spellId=cfg.spellId..'_segment',
        damage=0,resourceDamage=amount,streamToken='channel'}
    o.api.eventHandlers.RequiemElementalStreamHit(data);flush();return data
end
player.magicka.current=10;target.magicka.current=7
local duplicate=hit(target,player,4);near(target.magicka.current,3);near(player.magicka.current,14)
current=target;target.api.eventHandlers.RequiemElementalStreamHit(duplicate);flush()
near(target.magicka.current,3);near(player.magicka.current,14)
hit(target,player,4);near(target.magicka.current,0);near(player.magicka.current,17)
local xpBefore=xp;hit(target,player,4);near(player.magicka.current,17);assert(xp==xpBefore)
target.magicka.current=30;player.magicka.current=99
hit(target,player,4);near(player.magicka.current,100);near(target.magicka.current,26)
player.magicka.current=110;hit(target,player,4);near(player.magicka.current,110)
player.magicka.current=0;target.effects.resistmagicka=75
hit(target,player,4);near(player.magicka.current,1)
target.effects.weaknesstomagicka=25;hit(target,player,4);near(player.magicka.current,3)
target.effects={spellabsorption=100};local before=target.magicka.current
hit(target,player,4);near(target.magicka.current,before);near(player.magicka.current,3)
target.effects={reflect=100};hit(target,player,4);near(player.magicka.current,7)
assert(target.health.current==100 and target.fatigue.current==100)
ward='block';before=player.magicka.current;hit(player,target,4);near(player.magicka.current,before)
ward='mirror';target.effects={};player.magicka.current=0;target.magicka.current=20
hit(player,target,4);near(player.magicka.current,4);near(target.magicka.current,16)
ward='pass';player.magicka.current=20;second.magicka.current=0
hit(player,second,4);near(player.magicka.current,16);near(second.magicka.current,4)
assert(wardChecks==3)
-- Current-save replay is rejected on both sides, without resuming a channel.
current=target;target.api.engineHandlers.onLoad(target.api.engineHandlers.onSave())
current=player;player.api.engineHandlers.onLoad(player.api.engineHandlers.onSave())
local pBefore,tBefore=player.magicka.current,target.magicka.current
current=target;target.api.eventHandlers.RequiemElementalStreamHit(duplicate);flush()
current=player;player.api.eventHandlers.RequiemMagickaTransferred({
    victim=target,hitId=duplicate.hitId,spellId=duplicate.spellId,amount=4});flush()
near(player.magicka.current,pBefore);near(target.magicka.current,tBefore)
-- Direct actor-local cached writes account for every same-frame paid segment.
target.magicka.current=7;player.magicka.current=0
for _=1,10 do hit(target,player,4)end
near(target.magicka.current,0);near(player.magicka.current,7)
print('PASS transfer: one defense outcome, cached depletion/cap, no Health/Fatigue/native Reflect, actor symmetry, hostile contact and current-save debit/credit deduplication')

package.loaded['openmw.nearby']={actors=scene,COLLISION_TYPE={World=1,Door=2,HeightMap=4},
    castRay=function(from,to,opts)
        local nearest
        for _,o in ipairs(scene)do
            local ignored=false
            for _,v in ipairs(opts.ignore or {})do if v==o then ignored=true end end
            if not ignored and (not opts.collisionType or o.kind=='wall')
                and o.position.y>=from.y and o.position.y<=to.y
                and (not nearest or o.position.y<nearest.position.y)then nearest=o end
        end
        return nearest and {hit=true,hitObject=nearest,hitPos=nearest.position}or {hit=false}
    end}
package.loaded['openmw.util']={vector3=vec}
package.loaded['openmw.camera']={}
package.loaded['openmw.self']=player
local transport=dofile('scripts/Requiem/elemental_stream_player.lua')
scene[1],scene[2],scene[3]=target,second,wall
target.magicka.current=100;second.magicka.current=100;player.magicka.current=0
transport.emitHitscan(cfg.spellId,vec(0,0,0),vec(0,1,0),0,'unpaid',false);flush()
near(target.magicka.current,100);near(player.magicka.current,0)
local visual=visuals[#visuals];assert(visual.name=='RequiemElementalBeamUpdate' and visual.data.endpoint==target.position)
transport.emitHitscan(cfg.spellId,vec(0,0,0),vec(0,1,0),1,'spell',false);flush()
near(target.magicka.current,96);near(second.magicka.current,100);near(player.magicka.current,4)
transport.emitHitscan(cfg.staffSpellId,vec(0,0,0),vec(0,1,0),1,'staff',false);flush()
near(target.magicka.current,81);near(player.magicka.current,19)
wall.position=vec(0,50,0)
transport.emitHitscan(cfg.staffSpellId,vec(0,0,0),vec(0,1,0),10,'wall',false);flush()
near(target.magicka.current,81);near(player.magicka.current,19)
wall.position=vec(0,4000,0);target.position=vec(0,4001,0);second.position=vec(0,4002,0)
transport.emitHitscan(cfg.staffSpellId,vec(0,0,0),vec(0,1,0),10,'range',false);flush()
near(target.magicka.current,81);near(player.magicka.current,19)
print('PASS actual shared hitscan: spell/staff power, no piercing, wall/range occlusion, beam endpoint and no unpaid visual-frame transfer; Expert content is inert')
-- Exercise the actual GLOBAL Ward handler as well as the victim-side route.
local wardSource=read('scripts/Requiem/reflect_channel_global.lua')
local wardChunk=assert(wardSource:match('(local function handleOwnedElementalWardCheck%b().-)\nlocal function handleMagicHit'))
local block,provider,consumed=true,'ward',0
local wardEnv=setmetatable({balance=balance,state={active=true,player=player},cfg={},types=types,
    sameObject=function(a,b)return a==b end,handledOwnedElemental={},handledOwnedElementalOrder={},
    providerName=function()return provider end,
    consumeWardPowerForSpell=function(id,data)
        near(data.requiemOwnedElementalPower,id==cfg.spellId..'_segment' and 4 or 15)
        consumed=consumed+1;return block
    end},{__index=_G})
local loader=assert(loadstring(wardChunk..'\nreturn handleOwnedElementalWardCheck'))
setfenv(loader,wardEnv);local checkWard=loader()
for _,id in ipairs({cfg.spellId,cfg.staffSpellId})do
    local function request(suffix)return {target=player,attacker=target,hitId=id..suffix,
        damage=0,resourceDamage=id==cfg.spellId and 4 or 15,spellId=id..'_segment',streamToken='correlation',absorptionMagicka=6}end
    queue={};block=true;provider='ward';local before=consumed
    local blocked=request('blocked');checkWard(blocked);checkWard(blocked)
    assert(consumed==before+1 and #queue==0)
    provider='reflect';checkWard(request('mirror'));assert(#queue==1)
    assert(queue[1].target==target and queue[1].data.reflected and queue[1].data.attacker==player
        and queue[1].data.streamToken=='correlation' and queue[1].data.absorptionMagicka==6)
    queue={};block=false;checkWard(request('broken'));assert(#queue==1)
    assert(queue[1].target==player and queue[1].data.wardChecked and queue[1].data.wardBroke
        and queue[1].data.streamToken=='correlation' and queue[1].data.absorptionMagicka==6)
end
print('PASS actual GLOBAL Ward/Mirror: one resource-power payment, block, reflected transfer, break pass-through and preserved correlation for both profiles')

queue={};wall.position=vec(0,4000,0);target.position=vec(0,100,0);second.position=vec(0,200,0)
target.effects={spellabsorption=100};target.magicka.current=10;player.magicka.current=20
package.loaded['openmw.self']=player;current=player
transport.emitHitscan(cfg.staffSpellId,vec(0,0,0),vec(0,1,0),1,'absorbed-magnus',false,
    {kind='staff',recordId=balance.staffTest.magnus.recordId});flush()
near(target.magicka.current,16);near(player.magicka.current,20)
print('PASS Magnus: absorbed paid staff segment returns six Magicka to victim and transfers none')

-- Exercise empowered resource power through the real transport and receiver;
-- no second scaling or native payload may enter after the shared hit.
target.effects={};target.magicka.current=100;player.magicka.current=0
local empoweredTick=cfg.magickaPerSecond*cfg.tickInterval*balance.destructionStreams.empoweredDamageMultiplier
transport.emitHitscan(cfg.spellId,vec(0,0,0),vec(0,1,0),1,'empowered',true);flush()
near(target.magicka.current,100-empoweredTick);near(player.magicka.current,empoweredTick)
near(second.magicka.current,100)
target.effects={resistmagicka=75}
transport.emitHitscan(cfg.spellId,vec(0,0,0),vec(0,1,0),1,'empowered-resisted',true);flush()
near(target.magicka.current,100-empoweredTick*1.25);near(player.magicka.current,empoweredTick*1.25)
target.effects={};target.magicka.current=3;player.magicka.current=0
transport.emitHitscan(cfg.spellId,vec(0,0,0),vec(0,1,0),1,'empowered-depleted',true);flush()
near(target.magicka.current,0);near(player.magicka.current,3)
assert(target.health.current==100 and target.fatigue.current==100)
print('PASS empowered transfer: shared multiplier exactly once, resistance, target reserves and single-target delivery')
