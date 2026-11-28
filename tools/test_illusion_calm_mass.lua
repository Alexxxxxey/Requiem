-- Actual multi-victim impact relay -> shared Ward -> real owner and caster XP.
-- Each victim has its own OpenMW context/queues/resources; no resolver is copied.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local actorSource=assert(read('tools/test_illusion_control_actor.lua'):match('^(.-)\nlocal f=fixture%(%)'))
actorSource=actorSource:gsub('assert%(a==f%.victim%);return active',"assert(a==f.victim,debug.traceback('foreign activeSpells actor='..a.id..' owner='..f.victim.id));return active",1)
local factory=assert(loadstring(actorSource..'\nreturn fixture'))()
local balance=require('scripts.Requiem.balance_config')
local id='requiem_illusion_calm_mass'
local wardSource=read('scripts/Requiem/reflect_channel_global.lua')
local wardBody=assert(wardSource:match('(local function handleOwnedElementalWardCheck%b().-)\nlocal function handleMagicHit'))
local function state(owner)return owner.owner.engineHandlers.onSave().state end
local function count(owner)
    local n=0;for _,entry in pairs(owner.sources)do if type(entry)=='table' and entry.activeSpellId then n=n+1 end end;return n
end
local function fixture(options)
    options=options or {};local originalRandom=math.random
    local f={owners={},queue={},results={},launches={},hits={},wardCounts={},rawXp=0,castXp=0,commits={},refunds={},queries={}}
    local activeOwner
    for i,kind in ipairs(options.kinds or {'npc','creature'})do
        local owner=factory({spellId=id,kind=kind,recordId='mass-victim-'..i})
        owner.core=package.loaded['openmw.core'];owner.types=package.loaded['openmw.types']
        owner.victim.position=owner.actorUtil.vector3(0,40*i,0)
        owner.victim.fight.base=0
        f.owners[#f.owners+1]=owner
    end
    f.caster=f.owners[1].player;f.caster.illusionBase=100
    local mt=getmetatable(f.caster.position)
    mt.__index.normalize=function(v)return v*(1/v:length())end
    f.vec=f.owners[1].actorUtil.vector3
    local core,types=f.owners[#f.owners].core,f.owners[#f.owners].types
    types.Weapon=types.Weapon or {TYPE={}} -- Contact classifier is loaded by the shared Ward.
    core.l10n=function()return function(k)return k end end;core.magic.effects={records={}}
    core.sendGlobalEvent=function(event,data)f.queue[#f.queue+1]={event=event,data=data}end
    for _,owner in ipairs(f.owners)do owner.core.sendGlobalEvent=core.sendGlobalEvent end
    types.NPC.stats.skills.illusion=function(actor)return {base=actor.illusionBase or 0,modified=999}end
    types.Static={record=function()return nil end}
    local I={RequiemActorPerks={isActive=function(perk)
        return f.emotion and perk=='requiem.illusion.emotional_manipulation'
    end},RequiemLeveling={addSkillUseXp=function(skill,amount,source)
        assert(skill=='illusion' and source=='timed-illusion-control');f.rawXp=f.rawXp+amount
    end},RequiemMagicCostTransaction={
        commitDirectReservation=function(token)f.commits[#f.commits+1]=token end,
        refundDirectReservation=function(token)f.refunds[#f.refunds+1]=token end,
    },SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function()f.castXp=f.castXp+1 end},
    MagExp={launchSpell=function(data)f.launches[#f.launches+1]=data;return {id='mass-bolt-'..#f.launches}end}}
    package.loaded['openmw.core']=core;package.loaded['openmw.types']=types
    package.loaded['openmw.interfaces']=I;package.loaded['openmw.self']=f.caster
    package.loaded['openmw.util']={vector2=function()return {}end,vector3=f.vec}
    f.nearby={actors={f.caster},castRay=function()return {hit=false}end,COLLISION_TYPE={World=1,Door=2,HeightMap=4},
        asyncCastRenderingRay=function()error('mass projectile selected Touch recipient')end}
    for _,owner in ipairs(f.owners)do f.nearby.actors[#f.nearby.actors+1]=owner.victim end
    package.loaded['openmw.nearby']=f.nearby;package.loaded['openmw.camera']={}
    package.loaded['openmw.async']={callback=function(_,fn)return fn end};package.loaded['openmw.ui']={showMessage=function()end}
    package.loaded['openmw.world']={players={},vfx={spawn=function()error('mass duplicated native impact VFX')end}}
    package.loaded['scripts.Requiem.mobility_spells']={update=function()end,reset=function()end}
    package.loaded['scripts.Requiem.restoration_healing']={canReceiveHealing=function()return true end}
    package.loaded['scripts.Requiem.restoration_aura_state']={}
    package.loaded['scripts.Requiem.knock']={}
    package.loaded['scripts.Requiem.restoration_perks']={healingSpell=function()return false end}
    package.loaded['scripts.Requiem.channel_scroll_rules']={byRecord=function()return nil end,restorationDefinition=function()return nil end}
    package.loaded['scripts.Requiem.elemental_stream_player']={update=function()end,reset=function()end}
    package.loaded['scripts.Requiem.elemental_projectile_aim']={resolveBolt=function()return f.caster.position,f.vec(0,1,0)end}
    for _,module in ipairs({'area_targets','projectile_delivery','illusion_crime_global','illusion_control_rules'})do
        package.loaded['scripts.Requiem.'..module]=nil
    end
    f.xpReceiver=dofile('scripts/Requiem/illusion_effect_xp_player.lua');f.xpReceiver.engineHandlers.onInit()
    f.global=dofile('scripts/Requiem/targeted_spells_global.lua')
    f.client=dofile('scripts/Requiem/targeted_spells_player.lua')
    f.caster.sendEvent=function(_,event,data)
        if event=='RequiemTargetedSpellResult' then
            f.results[#f.results+1]=data;f.client.eventHandlers.RequiemTargetedSpellResult(data)
        elseif event=='RequiemTargetedAreaQuery' then
            f.queries[#f.queries+1]=data
            if not f.deferQuery then f.client.eventHandlers.RequiemTargetedAreaQuery(data)end
        elseif event=='RequiemIllusionEffectTimeXp' then f.xpReceiver.eventHandlers[event](data)
        else error('unexpected mass caster event '..event)end
    end
    for _,owner in ipairs(f.owners)do
        owner.player.sendEvent=f.caster.sendEvent
        owner.victim.sendEvent=function(_,event,data)
            if event=='RequiemIllusionControlHit' then
                owner.lastHit=data;f.hits[#f.hits+1]=data;activeOwner=owner
            end
            assert(owner.owner.eventHandlers[event],event);owner.owner.eventHandlers[event](data)
            activeOwner=nil
        end
    end
    math.random=function()
        assert(activeOwner,'defense roll outside actual victim');activeOwner.rolls=activeOwner.rolls+1
        return activeOwner.roll or .75
    end
    local env=setmetatable({balance=balance,types=types,state={active=false,player=f.caster},cfg={debugLogging=false},
        handledOwnedElemental={},handledOwnedElementalOrder={},sameObject=function(a,b)return a==b end,
        providerName=function()return 'ward'end,consumeWardPowerForSpell=function()error('Fixture victims have no active Ward')end,
    },{__index=_G})
    local make=assert(loadstring(wardBody..'\nreturn handleOwnedElementalWardCheck'));setfenv(make,env);local ward=make()
    local drained=0
    f.drain=function()
        while drained<#f.queue do
            drained=drained+1;local row=f.queue[drained]
            if row.event=='RequiemIllusionControlWardCheck' then
                local key=row.data.target.id;f.wardCounts[key]=(f.wardCounts[key] or 0)+1;ward(row.data)
            else assert(f.global.eventHandlers[row.event],row.event);f.global.eventHandlers[row.event](row.data)end
        end
    end
    f.launch=function(empowered,token)
        f.client.interface.release(id,empowered==true,token or 'mass-bank');f.drain()
        return 'mass-bolt-'..#f.launches
    end
    f.impact=function(bolt)
        f.global.eventHandlers.MagExp_ProjectileCollision({projectileId=bolt,hitPos=f.vec(0,0,0)});f.drain()
        assert(not next(f.global.engineHandlers.onSave().illusionCrime),'Calm created an Assault evidence source')
    end
    f.step=function(dt)
        for _,owner in ipairs(f.owners)do owner.step(dt)end
        f.drain();f.global.engineHandlers.onUpdate(dt);f.drain()
    end
    f.reload=function()
        local xpSave,globalSave=f.xpReceiver.engineHandlers.onSave(),f.global.engineHandlers.onSave()
        local adds={};for i,owner in ipairs(f.owners)do
            local saved=owner.owner.engineHandlers.onSave();adds[i]=owner.adds
            package.loaded['openmw.self'],package.loaded['openmw.interfaces']=owner.victim,owner.interfaces
            package.loaded['openmw.core'],package.loaded['openmw.types']=owner.core,owner.types
            package.loaded['openmw.nearby'],package.loaded['openmw.util']=owner.nearby,owner.actorUtil
            owner.owner=dofile('scripts/Requiem/illusion_control_actor.lua')
            owner.interfaces.RequiemIllusionControl=owner.owner.interface;owner.owner.engineHandlers.onLoad(saved)
            assert(owner.adds==adds[i])
        end
        f.xpReceiver.engineHandlers.onLoad(xpSave);f.global.engineHandlers.onLoad(globalSave)
    end
    f.close=function()math.random=originalRandom end
    f.finalCount=function()
        local n=0;for _,data in ipairs(f.results)do if data.result~='PROJECTILE_LAUNCHED' then n=n+1 end end;return n
    end
    return f
end

local f=fixture();local rules=require('scripts.Requiem.illusion_control_rules')
for _,base in ipairs({0,25,50,100,200})do
    f.caster.illusionBase=base;f.emotion=false
    near(rules.preview(f.caster,id,true,false).power,30)
    f.emotion=true
    near(rules.preview(f.caster,id,false,true).power,30*(1+math.min(base,100)/100))
    local preview=rules.preview(f.caster,id,true,true)
    near(preview.power,60*(1+math.min(base,100)/100));near(preview.durationSeconds,30);near(preview.wardPower,112.5)
end
f.caster.illusionBase=100;f.emotion=true
local a,b=f.owners[1],f.owners[2]
a.victim.effects.resistmagicka=50;a.victim.effects.spellabsorption=50
b.victim.effects.resistmagicka=25;b.victim.effects.spellabsorption=25
local bolt=f.launch(true,'frozen-mass');assert(#f.commits==1 and f.finalCount()==0 and #f.hits==0)
f.emotion=false;f.caster.illusionBase=0;f.impact(bolt)
assert(f.finalCount()==1 and #f.refunds==0 and f.rawXp==0 and f.castXp==0)
for _,owner in ipairs({a,b})do
    assert(owner.adds==1 and owner.rolls==1 and f.wardCounts[owner.victim.id]==1
        and owner.lastHit.token==nil and owner.lastHit.wardChecked)
    near(owner.lastHit.power,120);near(owner.lastHit.wardPower,112.5)
    assert(owner.lastAdd.ignoreResistances and owner.lastAdd.ignoreSpellAbsorption and owner.lastAdd.ignoreReflect)
end
near(state(a).power,60);near(state(b).power,90)
assert(state(a).sourceId~=state(b).sourceId and a.lastAdd.id==balance.illusion.controls[id].humanoidPayloadId
    and b.lastAdd.id==balance.illusion.controls[id].creaturePayloadId)
f.step(.25);near(f.rawXp,.05)
assert(a.owner.interface.isCalmed() and b.owner.interface.isCalmed() and a.aiStarts==0 and b.aiStarts==0
    and #a.aiRemoves==1 and #b.aiRemoves==1)
local xpSave=f.xpReceiver.engineHandlers.onSave()
assert(xpSave.latest[a.victim.id..':control'].sequence~=xpSave.latest[b.victim.id..':control'].sequence)
local firstA,firstB=state(a).sourceId,state(b).sourceId
f.reload();near(f.rawXp,.05);assert(a.adds==1 and b.adds==1)
f.step(.25);near(f.rawXp,.1)
f.caster:sendEvent('RequiemIllusionEffectTimeXp',{spellId=id,target=a.victim,sourceId=firstA,totalSeconds=.5})
f.caster:sendEvent('RequiemIllusionEffectTimeXp',{spellId=id,target=b.victim,sourceId=firstB,totalSeconds=.5})
near(f.rawXp,.1);f.impact(bolt);assert(f.finalCount()==1 and a.adds==1 and b.adds==1)
f.close()
report('PASS: real mass impact relay/frozen Emotion pervictim typed Ward+one MR/absorption, distinct NPC/Creature native ownership, nil victim payment tokens/one final cast reply, concurrent target-slot XP and current save without replay')

-- One target may resist while another receives Calm; none controls payment.
for _,mixed in ipairs({true,false})do
    f=fixture();a,b=f.owners[1],f.owners[2]
    a.victim.effects.spellabsorption=100;a.roll=0
    b.victim.effects.resistmagicka=mixed and 0 or 100
    f.impact(f.launch(false,'mixed'))
    assert(a.adds==0 and a.rolls==1 and b.adds==(mixed and 1 or 0) and b.rolls==0
        and f.finalCount()==1 and #f.commits==1 and #f.refunds==0 and f.rawXp==0)
    f.step(.5);near(f.rawXp,mixed and .05 or 0);f.close()
end
f=fixture();a,b=f.owners[1],f.owners[2]
a.cast(90,'requiem:illusion:500',true,'requiem_illusion_calm_target');a.step(.1)
local old=state(a).activeSpellId;local beforeFinal=f.finalCount()
f.impact(f.launch(false,'stronger'))
assert(state(a).spellId=='requiem_illusion_calm_target' and a.adds==1 and a.sources[old]
    and state(b).spellId==id and b.adds==1 and f.finalCount()==beforeFinal+1 and #f.refunds==0)
f.close()
f=fixture();f.impact(f.launch(false));f.step(.25);a,b=f.owners[1],f.owners[2]
local oldA,oldB=state(a).activeSpellId,state(b).activeSpellId
f.impact(f.launch(false,'refresh'));f.step(.1)
assert(a.adds==2 and b.adds==2 and count(a)==1 and count(b)==1 and not a.sources[oldA] and not b.sources[oldB])
local current=state(a).sourceId
local experience=f.rawXp
f.caster:sendEvent('RequiemIllusionEffectTimeXp',{spellId=id,target=a.victim,sourceId='requiem:illusion:1',totalSeconds=30})
near(f.rawXp,experience);f.reload();assert(count(a)==1 and count(b)==1 and state(a).sourceId==current);f.close()
report('PASS: independent mixed/all-resisted defenses never refund/double-pay/cast-XP; stronger single Calm survives, equal mass refresh removes exact own sources and late prior XP/current save cannot replay')

for _,ending in ipairs({'damage','dispel','death','inactive','expiry'})do
    f=fixture();a,b=f.owners[1],f.owners[2];f.impact(f.launch(false));f.step(.25)
    if ending=='damage' then assert(a.owner.interface.onResolvedDamage({successful=true,damage={health=1}}));a.flush()
    elseif ending=='dispel' then a.sources[state(a).activeSpellId]=nil;a.owner.engineHandlers.onUpdate(.1)
    elseif ending=='death' then a.victim.dead=true;a.step(.1)
    elseif ending=='inactive' then a.owner.engineHandlers.onInactive();a.flush()
    else f.step(29.75)end
    assert(not state(a) and count(a)==0 and f.finalCount()==1 and #f.commits==1 and #f.refunds==0 and f.castXp==0,ending)
    if ending~='expiry' then assert(b.owner.interface.isCalmed() and count(b)==1);near(f.rawXp,.05)
    else assert(not state(b) and count(b)==0);near(f.rawXp,6)end
    f.close()
end
f=fixture();f.impact(f.launch(false));f.step(.25)
for _,owner in ipairs(f.owners)do owner.paused=true end
f.step(100);near(f.rawXp,.05)
for _,owner in ipairs(f.owners)do owner.paused=false end
f.step(.25);near(f.rawXp,.1);f.close()
report('PASS: actual mass Calm victim-local damage/Dispel/death/inactive/30s expiry, independent survivor, pause and summed effect-time XP, no Assault or second payment/result')

-- A creature's area cast includes the player and an NPC in the same radius.
f=fixture({kinds={'player','npc'}})
f.caster.kind='creature'
f.impact(f.launch(false,'mixed-area'))
assert(f.owners[1].lastHit==nil and f.owners[1].adds==0)
assert(f.owners[2].adds==1 and f.finalCount()==1)
f.close()
