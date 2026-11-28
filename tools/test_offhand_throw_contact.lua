-- Actual GLOBAL owner: source transaction, SFP authentication, physical receipt,
-- one enchantment/XP/recovery delivery, and current-save boundaries.
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.offhandThrowTest
local function fixture(enchantId,actualDelivery)
    local f={spent=0,launches={},events={},magic={},loot={},surfaces={},cancelled={},selected=nil}
    local mt={__sub=function(a,b)return setmetatable({x=a.x-b.x,y=a.y-b.y,z=a.z-b.z},getmetatable(a))end}
    mt.__index={length=function(v)return math.sqrt(v.x*v.x+v.y*v.y+v.z*v.z)end}
    local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},mt)end
    local cell={id='test cell'};cell.isInSameSpace=function(_,other)return other.cell==cell end
    local function actor(id,player)
        return {id=id,actor=true,player=player,cell=cell,position=vec(0,0,0),
            isValid=function(o)return not o.invalid end,sendEvent=function(o,name,data)
                f.events[#f.events+1]={actor=o,name=name,data=data}
            end}
    end
    f.actor=actor('player',true);f.target=actor('victim',false)
    f.source={id='exact-stack',recordId='selected dart',count=3,parentContainer=f.actor,
        isValid=function(o)return not o.invalid and o.count>0 end,
        remove=function(o,n)assert(n==1);if f.removeFails then error('cannot remove')end
            o.count=o.count-n;f.spent=f.spent+n
        end}
    f.selected=f.source
    f.right={id='right-sword',recordId='wrong enchanted sword',isValid=function()return true end}
    local records={['selected dart']={id='selected dart',type=11,model='real_dart.nif',enchant=enchantId},
        ['wrong enchanted sword']={id='wrong enchanted sword',type=1,model='right.nif',enchant='wrong'}}
    local types={Actor={EQUIPMENT_SLOT={CarriedRight=1,CarriedLeft=2},STANCE={Nothing=0,Weapon=1},
        objectIsInstance=function(o)return o and o.actor==true end,
        getEquipment=function(_,slot)if slot==1 then return f.right end end,
        getStance=function()return 1 end,isDead=function(o)return o.dead==true end,
        inventory=function(o)return o end,activeSpells=function(target)
            assert(target==f.target)
            return {add=function(_,opts)f.magic[#f.magic+1]=opts end}
        end},
        Weapon={TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,BluntOneHand=3,
            BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
            MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13},
            record=function(o)return records[type(o)=='string' and o or o.recordId]end,
            objectIsInstance=function(o)return o and records[o.recordId]~=nil end},
        Player={objectIsInstance=function(o)return o and o.player==true end}}
    local core={isWorldPaused=function()return false end,getGMST=function(name)
        assert(name=='fProjectileThrownStoreChance');return 100
    end,magic={RANGE={Self=0,Touch=1,Target=2},ENCHANTMENT_TYPE={CastOnStrike=1},enchantments={records={
        elemental={type=1,effects={{id='shockdamage',range=1,area=0,duration=1,magnitudeMin=10,magnitudeMax=10}}},
        wrong={type=1,effects={{id='firedamage'}}}}}}}
    local I={MagExp={launchSpell=function(data)
        if f.launchFails then return nil end
        if f.launchThrows then error('SFP error')end
        assert(f.spent==#f.launches,'item consumed before flight was committed')
        assert(data.boltModel=='real_dart.nif' and data.isFree and data.unreflectable)
        assert(data.userData.suppressImpactVfx==true,'inert carrier regained a magic explosion')
        local projectile={id='flight'..(#f.launches+1),isValid=function(o)return not o.invalid end}
        f.launches[#f.launches+1]={data=data,object=projectile};return projectile
    end,cancelSpell=function(id)f.cancelled[#f.cancelled+1]=id end}}
    local selection={selected=function(a)assert(a==f.actor);return f.selected end,
        validate=function(a,item)return a==f.actor and item==f.source and item:isValid() and item.parentContainer==a end,
        select=function()end,save=function()return {item=f.selected}end,
        load=function(data)f.selected=data and data.item end,update=function()end}
    package.loaded['openmw.core']=core;package.loaded['openmw.types']=types
    package.loaded['openmw.interfaces']=I
    package.loaded['openmw.world']={createObject=function(recordId,count)
        assert(recordId=='selected dart' and count==1)
        return {moveInto=function(_,owner)f.loot[#f.loot+1]=owner end}
    end}
    package.loaded['scripts.Requiem.debug_log']={print=function()end}
    package.loaded['scripts.Requiem.offhand_throw_inventory_global']=selection
    package.loaded['scripts.Requiem.offhand_throw_arrow_stick']={surface=function(shot,data)
        f.surfaces[#f.surfaces+1]={shot=shot,data=data}
    end}
    if actualDelivery then
        package.loaded['scripts.Requiem.bow_enchantments_global']=nil
        package.loaded['scripts.Requiem.bow_enchantments']=nil
    else
        package.loaded['scripts.Requiem.bow_enchantments_global']={hit=function(data,receipt)
            f.magic[#f.magic+1]={data=data,receipt=receipt}
        end}
    end
    package.loaded['scripts.Requiem.offhand_throw_rules']=nil
    f.host=dofile('scripts/Requiem/offhand_throw_test_global.lua')
    f.request={actor=f.actor,item=f.source,recordId='selected dart',sequence=1,
        rightWeapon=f.right,stance=1,origin=vec(0,0,0),direction=vec(0,1,0)}
    function f.fire()f.host.eventHandlers.RequiemOffhandThrowLaunch(f.request)end
    function f.collide(extra)
        local launch=f.launches[#f.launches]
        local data={projectileId=launch.object.id,projectile=launch.object,
            attacker=f.actor,spellId=cfg.spellId,hitObject=f.target,hitPos=vec(0,30,20)}
        for k,v in pairs(extra or {})do data[k]=v end
        f.host.eventHandlers.MagExp_ProjectileCollision(data)
    end
    function f.hits()
        local rows={};for _,event in ipairs(f.events)do if event.name=='RequiemOffhandThrownHit' then rows[#rows+1]=event end end
        return rows
    end
    function f.resolve(landed,damage)
        local hit=assert(f.hits()[1]).data
        f.result={shotId=hit.shotId,attacker=f.actor,target=f.target,landed=landed,damage=damage}
        f.host.eventHandlers.RequiemOffhandThrownResolved(f.result)
    end
    function f.countEvent(name)
        local count=0;for _,event in ipairs(f.events)do if event.name==name then count=count+1 end end;return count
    end
    return f
end
local f=fixture('elemental');f.fire()
assert(f.spent==1 and f.source.count==2 and f.countEvent('RequiemOffhandThrownFired')==1)
f.fire();assert(f.spent==1 and #f.launches==1,'duplicate release spent another item')
f.collide({attacker=f.target});assert(#f.hits()==0,'foreign caster authenticated')
f.collide({spellId='other spell'});assert(#f.hits()==0,'foreign carrier spell authenticated')
f.collide();f.collide();assert(#f.hits()==1,'one projectile relayed physical contact twice')
local hit=f.hits()[1].data
assert(hit.recordId=='selected dart' and hit.strength==1 and hit.attacker==f.actor)
-- Resolution authenticates the original target and caster, not current equipment.
f.host.eventHandlers.RequiemOffhandThrownResolved({shotId=hit.shotId,attacker=f.actor,target=f.actor,landed=true})
assert(#f.magic==0)
f.right=nil;f.selected=nil;f.resolve(true,0) -- A fully blocking shield is still contact.
assert(#f.magic==1 and f.magic[1].receipt.recordId=='selected dart'
    and f.magic[1].receipt.enchantId=='elemental' and f.magic[1].receipt.weapon==f.source)
assert(f.countEvent('RequiemOffhandThrownHitConfirmed')==1 and #f.loot==0)
f.host.eventHandlers.RequiemOffhandThrownResolved(f.result)
assert(#f.magic==1 and f.countEvent('RequiemOffhandThrownHitConfirmed')==1,'receipt replayed magic/XP')
-- Avoidance rejects both physical-hit-dependent magic and XP.
f=fixture('elemental');f.fire();f.collide();f.resolve(false,0)
assert(#f.magic==0 and #f.loot==0 and f.countEvent('RequiemOffhandThrownHitConfirmed')==0)
-- Source depletion does not erase the exact record/enchantment snapshot.
f=fixture('elemental');f.source.count=1;f.fire();assert(not f.source:isValid())
f.collide();f.resolve(true,10);assert(#f.magic==1 and f.magic[1].receipt.weapon==nil)
-- Native unenchanted recovery is victim inventory only; misses have no loot.
f=fixture(nil);f.fire();f.collide();f.resolve(true,10);assert(#f.loot==1 and f.loot[1]==f.target and #f.magic==0)
f=fixture(nil);f.fire();f.collide({hitObject={isValid=function()return true end}})
f.collide();assert(#f.hits()==0 and #f.loot==0 and #f.surfaces==1)
assert(f.surfaces[1].shot.recordId=='selected dart' and f.surfaces[1].shot.origin==f.request.origin
    and f.surfaces[1].shot.direction==f.request.direction,'surface lost its exact shot identity')
f=fixture(nil);f.fire();f.target.dead=true;f.collide();assert(#f.surfaces==0 and #f.hits()==0)
f=fixture(nil);f.fire();f.actor.cell={};f.collide({hitObject={isValid=function()return true end}})
assert(#f.surfaces==0,'an old-cell collision placed loot in a new interior')
-- No expenditure on missing selection, stale/transferred source, source mismatch,
-- wrong right weapon, malformed geometry, or unavailable SFP.
for _,change in ipairs({function(x)x.selected=nil end,function(x)x.source.parentContainer=x.target end,
    function(x)x.request.recordId='wrong enchanted sword'end,function(x)x.request.rightWeapon=nil end,
    function(x)x.request.direction.x=math.huge end,function(x)x.launchFails=true end,
    function(x)x.launchThrows=true end})do
    f=fixture('elemental');change(f);f.fire();assert(f.spent==0)
end
f=fixture(nil);f.removeFails=true;f.fire()
assert(f.spent==0 and #f.cancelled==1 and f.countEvent('RequiemOffhandThrownFired')==0)
-- Current saves cancel unpersistable SFP flight without refund/relaunch, retain
-- sequences, and resend a contact only through the victim's saved receipt.
f=fixture('elemental');f.fire();local saved=f.host.engineHandlers.onSave()
f.host.engineHandlers.onLoad(saved);assert(f.spent==1 and #f.cancelled==2)
f.collide();assert(#f.hits()==0);f.fire();assert(#f.launches==1)
f=fixture('elemental');f.fire();f.collide();saved=f.host.engineHandlers.onSave()
f.host.engineHandlers.onLoad(saved);assert(#f.hits()==2 and f.hits()[1].data.shotId==f.hits()[2].data.shotId)
f.resolve(true,10);assert(#f.magic==1)
saved=f.host.engineHandlers.onSave();f.host.engineHandlers.onLoad(saved)
assert(#f.hits()==2 and #f.magic==1 and f.spent==1)
-- Actual shared enchantment owner: the consumed last item is optional, original
-- item record/zero-based effect index and one native defense boundary are not.
f=fixture('elemental',true);f.source.count=1;f.fire();f.collide();f.resolve(true,10)
local payload=assert(f.magic[1]);assert(#f.magic==1 and payload.id=='selected dart'
    and payload.item==nil and payload.caster==f.actor and payload.effects[1]==0
    and #payload.effects==1 and payload.ignoreReflect==true
    and payload.ignoreResistances==false and payload.ignoreSpellAbsorption==false)
local confirms=0
for _,event in ipairs(f.events)do if event.name=='RequiemOffhandThrownHitConfirmed' then
    confirms=confirms+1;assert(event.data.enchantmentApplied==true)
end end
assert(confirms==1)
print('offhand throw GLOBAL contact/receipt/current-save tests passed')
