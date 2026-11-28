-- Actual victim receivers -> full shared GLOBAL Ward registry -> actual victim
-- damage/control consumers. Only native engine surfaces are modeled, no AI.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local prefix=assert(read('tools/test_illusion_control_actor.lua'):match('^(.-)\nlocal f=fixture%(%)'))
local factory=assert(loadstring(prefix..'\nreturn fixture'))()
local balance=require('scripts.Requiem.balance_config')
local wardProfiles=require('scripts.Requiem.ward_profiles')
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local mentalId='requiem_illusion_calm_target'
for _,kind in ipairs({'npc','creature'})do
    local f=factory({kind=kind,nativeType='humanoid',spellId=mentalId})
    local core=package.loaded['openmw.core'];local types=package.loaded['openmw.types'];local I=f.interfaces
    local victim,attacker=f.victim,f.player
    for _,a in ipairs({victim,attacker})do
        a.health.base=100;a.health.modifier=0;a.health.current=100
        a.magicka.base=100;a.magicka.modifier=0;a.magicka.current=100
        a.fatigue.base=100;a.fatigue.modifier=0;a.fatigue.current=100
        a.equipment={};a.ATTACK_TYPE={NoAttack=0}
        a.rotation=setmetatable({getYaw=function()return 0 end},{__mul=function(_,v)return f.actorUtil.vector3(v.x,v.y,v.z)end})
    end
    f.commitFatigue()
    local originalCreatureRecord=types.Creature.record
    types.Creature.record=function(a)local record=originalCreatureRecord(a);record.isBiped=a==victim and kind=='creature'and not a.forceAnimal;return record end
    types.Actor.EQUIPMENT_SLOT={CarriedRight=1,CarriedLeft=2,LeftRing=3,RightRing=4}
    types.Actor.getEquipment=function(a,slot)return slot and a.equipment[slot]or a.equipment end
    types.Actor.getStance=function()return types.Actor.STANCE.Weapon end
    types.Weapon={TYPE={}};types.Static={record=function()return nil end}
    core.l10n=function()return function(key)return key end end
    core.magic.RANGE={Self=0,Touch=1,Target=2};core.magic.ENCHANTMENT_TYPE={CastOnStrike=1,ConstantEffect=3}
    core.magic.effects={records={}};core.magic.enchantments={records={}}
    core.sound={playSound3d=function()end,isSoundPlaying=function()return false end,stopSound3d=function()end}
    I.MagExp={addTargetFilter=function()end}
    package.loaded['openmw.world']={activeActors={},vfx={spawn=function()end,remove=function()end}}
    balance.reflectChannel.debugLogging=false;balance.reflectChannel.testBootstrap.enabled=false
    balance.reflectChannel.testBootstrap.autoIncomingProjectile=false
    balance.reflectChannel.visuals={enabled=false,sustainAura=false,firstPersonAura=false,thirdPersonAura=false}
    package.loaded['scripts.Requiem.ward_actor_rules']=nil
    package.loaded['scripts.Requiem.ward_power']=nil
    package.loaded['scripts.Requiem.blocking_ward_sources']=nil
    local currentActor
    local elemental={}
    I.Combat.onHit=function(attack)
        assert(currentActor,'Combat.onHit must execute in actual victim context')
        assert(attack.requiemResolvedElemental or attack.requiemResolvedSun)
        local a=currentActor
        a.health.current=a.health.current-attack.damage.health
        a.fatigue.current=a.fatigue.current-attack.damage.fatigue
        a.magicka.current=a.magicka.current-attack.damage.magicka
    end
    for _,a in ipairs({victim,attacker})do
        package.loaded['openmw.self']=a
        elemental[a]=dofile('scripts/Requiem/elemental_stream_actor.lua')
    end
    local g=dofile('scripts/Requiem/reflect_channel_global.lua');g.engineHandlers.onInit()
    local hud,mentalReturns,checkedHits={}, {},0
    for _,a in ipairs({victim,attacker})do
        local previous=a.sendEvent
        a.sendEvent=function(who,name,data)
            if name=='RequiemWardPowerHudState'then hud[who]=data
            elseif name=='RequiemReflectWardBreak'then f.breaks=(f.breaks or 0)+1
            elseif name=='RequiemWardMagickaRefund'then error('This fixture uses no refund perk')
            elseif name=='RequiemElementalStreamHit'then
                assert(data.wardChecked==true or data.reflected==true,'GLOBAL returned an unaudited payload')
                if data.wardChecked then checkedHits=checkedHits+1 end
                currentActor=who;elemental[who].eventHandlers[name](data)
            elseif name=='RequiemIllusionControlHit'then
                if who==victim then f.owner.eventHandlers[name](data)
                else mentalReturns[#mentalReturns+1]=data end
            else previous(who,name,data)end
        end
    end
    local processed,wardRequests=0,0
    local function drain()
        local limit=0
        while processed<#f.globals do
            processed=processed+1;limit=limit+1;assert(limit<100,'Ward handshake loop')
            local e=f.globals[processed]
            if e.event=='RequiemElementalStreamWardCheck'or e.event=='RequiemIllusionControlWardCheck'then
                wardRequests=wardRequests+1;g.eventHandlers[e.event](e.data)
            elseif e.event=='RequiemElementalStreamVisualCollision'then
                -- Cosmetic native impact transport only.
            else
                assert(e.event~='RequiemTargetedProjectileWardCheck','Unexpected targeted launch in victim-only fixture')
            end
        end
        f.flush();f.commitFatigue()
    end
    local function state(a,provider,enabled)
        g.eventHandlers.RequiemReflectChannelState({actor=a,player=a,active=enabled~=false,
            provider=provider,snapshot=wardProfiles.snapshot(provider,0,false,false),
            origin=a.position+f.actorUtil.vector3(0,0,105),direction=f.actorUtil.vector3(0,1,0)})
    end
    local function full(a,provider)
        state(a,provider,false);state(a,provider,true);g.engineHandlers.onUpdate(1);drain()
    end
    local function power(a)return hud[a]and hud[a].current or 0 end
    local sequence=0
    local function elementalHit(a,from,id,health,resource,flags)
        sequence=sequence+1
        local data={hitId='actual-victim:'..kind..':'..sequence,spellId=id,attacker=from,
            damage=health,resourceDamage=resource or 0,absorptionMagicka=10}
        for k,v in pairs(flags or{})do data[k]=v end
        currentActor=a;elemental[a].eventHandlers.RequiemElementalStreamHit(data);drain();return data
    end
    local frost='requiem_icy_shard_bolt';local shock='requiem_lightning_bolt_bolt'
    full(victim,'ward2')
    local blocked=elementalHit(victim,attacker,frost,10,10)
    near(power(victim),40);near(victim.health.current,100);near(victim.fatigue.current,100)
    local requests=wardRequests
    currentActor=victim;elemental[victim].eventHandlers.RequiemElementalStreamHit(blocked);drain()
    near(power(victim),40);near(victim.health.current,100);assert(wardRequests==requests+1,'Actual victim must reach GLOBAL dedup')
    -- Independent actual receivers let the second Ward block a Mirror return.
    full(victim,'reflect');full(attacker,'ward2')
    elementalHit(victim,attacker,shock,10,10)
    near(power(victim),180);near(power(attacker),40)
    near(victim.health.current,100);near(attacker.health.current,100);near(attacker.magicka.current,100)
    state(attacker,'ward2',false);full(victim,'reflect')
    elementalHit(victim,attacker,shock,10,10)
    near(power(victim),180);near(attacker.health.current,90);near(attacker.magicka.current,90)
    -- Stop and retire a successful block owner; old delivery still cannot leak.
    state(victim,'reflect',false);g.engineHandlers.onUpdate(1)
    currentActor=victim;elemental[victim].eventHandlers.RequiemElementalStreamHit(blocked);drain()
    near(victim.health.current,100)
    -- Breaking a Ward forwards exactly one checked native-resolved payload.
    full(victim,'ward');local checked=checkedHits
    local broken=elementalHit(victim,attacker,frost,30,30)
    near(victim.health.current,70);near(victim.fatigue.current,70);assert(checkedHits==checked+1)
    currentActor=victim;elemental[victim].eventHandlers.RequiemElementalStreamHit(broken);drain()
    near(victim.health.current,70)
    g.engineHandlers.onUpdate(balance.reflectChannel.wardPower.breakLockoutSeconds)
    -- Sun reaches the same actual-victim handshake on its valid target category.
    victim.effects.vampirism=1;victim.nativeType='daedra'
    full(victim,'ward2');local before=victim.health.current
    elementalHit(victim,attacker,'requiem_rest_sunfire_bolt',5,0)
    near(victim.health.current,before);near(power(victim),55)
    victim.effects.vampirism=nil;victim.nativeType='humanoid'
    -- Weapon contacts stay outside magical interception even on an NPC Mirror.
    full(victim,'reflect');requests=wardRequests
    local gold=balance.enchantingMvp.weaponOnStrike.goldbrand
    before=victim.health.current;elementalHit(victim,attacker,gold.hitSpellId,gold.damage,0)
    near(victim.health.current,before-gold.damage);near(power(victim),200);assert(wardRequests==requests)
    -- Already checked payloads apply once without another GLOBAL request.
    requests=wardRequests;before=victim.health.current
    local checkedData=elementalHit(victim,attacker,shock,1,0,{wardChecked=true})
    near(victim.health.current,before-1);assert(wardRequests==requests)
    currentActor=victim;elemental[victim].eventHandlers.RequiemElementalStreamHit(checkedData);drain();near(victim.health.current,before-1)
    -- Actual mental receiver already has the actor-symmetric handshake.
    full(victim,'ward2');local adds=f.adds
    f.cast(25,'actual-mental-block',false,mentalId,30);drain()
    near(power(victim),40);assert(f.adds==adds and not f.calmed)
    state(victim,'ward2',false)
    f.cast(25,'actual-mental-pass',false,mentalId,30);drain();f.step(.01)
    assert(f.adds==adds+1 and f.calmed and f.owner.interface.isCalmed())
    f.owner.interface.onResolvedDamage({successful=true,damage={health=1}});f.flush();f.commitFatigue()
    full(victim,'reflect');adds=f.adds
    f.cast(25,'actual-mental-reflect',false,mentalId,30);drain()
    near(power(victim),180);assert(f.adds==adds and#mentalReturns==1)
    assert(mentalReturns[1].attacker==victim and mentalReturns[1].reflected==true)
    assert(wardRequests>0 and checkedHits>0)
    if kind=='creature'then
        victim.forceAnimal=true;g.engineHandlers.onUpdate(.1)
        local queries=wardRequests;local hp=victim.health.current
        elementalHit(victim,attacker,shock,1,0)
        near(victim.health.current,hp-1);assert(wardRequests==queries,'Animal entered Ward handshake')
    end
    f.close()
end
report('PASS: actual NPC/biped victim elemental/Sun/mental receiver -> full per-actor GLOBAL Ward -> actual victim damage/control, block/break/Mirror/second-Ward/no-loop, source isolation, stopped-owner dedup, animal exclusion, contact bypass and checked-once delivery')
