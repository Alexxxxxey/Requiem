-- Real Touch client -> global -> existing Ward -> actual victim -> actual XP
-- receiver. Only the engine's per-context surfaces and queues are mocked.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local victimTest=read('tools/test_illusion_control_actor.lua')
local prefix=assert(victimTest:match('^(.-)\nlocal f=fixture%(%)'))
local factory=assert(loadstring(prefix..'\nreturn fixture'))()
local balance=require('scripts.Requiem.balance_config')
local id='requiem_illusion_calm_touch'
local def=balance.illusion.controls[id]
local wardSource=read('scripts/Requiem/reflect_channel_global.lua')
local wardBody=assert(wardSource:match('(local function handleOwnedElementalWardCheck%b().-)\nlocal function handleMagicHit'))
local function integrated(options)
    local id=options and options.spellId or id
    local def=balance.illusion.controls[id]
    local f=factory(options)
    local core=package.loaded['openmw.core']
    local types=package.loaded['openmw.types']
    -- The common Ward also identifies authored weapon-hit spell IDs. This
    -- spell-only fixture has no weapon objects, but exposes its native enum API.
    types.Weapon=types.Weapon or {TYPE={}}
    local victimInterfaces=f.interfaces
    core.magic.effects={records={}}
    core.l10n=function()return function(k)return k end end
    types.Static={record=function()return nil end}
    types.NPC.stats.skills.illusion=function(a)return {base=a.illusionBase or 0,modified=999}end
    f.player.illusionBase=100
    f.rawXp=0;f.castXp=0;f.commits={};f.refunds={};f.rays={};f.hasEmotion=false
    local playerInterfaces={RequiemActorPerks={isActive=function(perk)
        return f.hasEmotion and perk==def.requiredEmpowerPerk
    end},RequiemLeveling={addSkillUseXp=function(skill,amount,source)
        assert(skill=='illusion' and source=='timed-illusion-control')
        f.rawXp=f.rawXp+amount
    end},RequiemMagicCostTransaction={
        commitDirectReservation=function(token)f.commits[#f.commits+1]=token end,
        refundDirectReservation=function(token)f.refunds[#f.refunds+1]=token end,
    },SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function()f.castXp=f.castXp+1 end}}
    package.loaded['openmw.interfaces']=playerInterfaces
    f.xpReceiver=dofile('scripts/Requiem/illusion_effect_xp_player.lua')
    f.xpReceiver.engineHandlers.onInit()
    package.loaded['openmw.world']={players={},vfx={spawn=function()end}}
    package.loaded['scripts.Requiem.mobility_spells']={update=function()end,reset=function()end}
    package.loaded['scripts.Requiem.projectile_delivery']={launch=function()error('Touch launched projectile')end,
        collision=function()end,expired=function()end,update=function()end,reset=function()end}
    package.loaded['scripts.Requiem.restoration_healing']={canReceiveHealing=function()return true end}
    package.loaded['scripts.Requiem.restoration_aura_state']={}
    package.loaded['scripts.Requiem.knock']={}
    package.loaded['scripts.Requiem.restoration_perks']={healingSpell=function()return false end}
    package.loaded['scripts.Requiem.channel_scroll_rules']={byRecord=function()return nil end,
        restorationDefinition=function()return nil end}
    package.loaded['scripts.Requiem.elemental_stream_player']={update=function()end,reset=function()end}
    package.loaded['scripts.Requiem.elemental_projectile_aim']={}
    package.loaded['scripts.Requiem.illusion_crime_global']=nil
    f.global=dofile('scripts/Requiem/targeted_spells_global.lua')
    local v={};v.__index=v
    function v.__add(a,b)return setmetatable({x=a.x+b.x,y=a.y+b.y,z=a.z+b.z},v)end
    function v.__mul(a,b)return setmetatable({x=a.x*b,y=a.y*b,z=a.z*b},v)end
    function v:normalize()return self end
    local aim=setmetatable({x=0,y=1,z=0},v)
    package.loaded['openmw.self']=f.player
    package.loaded['openmw.util']={vector2=function()return {}end}
    package.loaded['openmw.camera']={getPosition=function()return setmetatable({x=0,y=0,z=50},v)end,
        viewportToWorldVector=function()return aim end}
    package.loaded['openmw.async']={callback=function(_,fn)return fn end}
    package.loaded['openmw.nearby']={asyncCastRenderingRay=function(callback)f.rays[#f.rays+1]=callback end}
    package.loaded['openmw.ui']={showMessage=function()end}
    f.client=dofile('scripts/Requiem/targeted_spells_player.lua')
    f.player.sendEvent=function(_,event,data)
        f.events[#f.events+1]={event=event,data=data}
        if event=='RequiemTargetedSpellResult' then f.client.eventHandlers.RequiemTargetedSpellResult(data)
        elseif event=='RequiemIllusionEffectTimeXp' then
            f.xpReceiver.eventHandlers.RequiemIllusionEffectTimeXp(data)
        else error('unexpected caster event: '..event) end
    end
    f.victim.sendEvent=function(_,event,data)
        assert(f.owner.eventHandlers[event],'unexpected victim event: '..event)
        if event=='RequiemIllusionControlHit' then f.lastHit=data end
        f.owner.eventHandlers[event](data)
    end
    local env=setmetatable({balance=balance,types=types,state={active=false,player=f.player},
        cfg={debugLogging=false},handledOwnedElemental={},handledOwnedElementalOrder={},
        sameObject=function(a,b)return a==b end,providerName=function()return 'ward'end,
        consumeWardPowerForSpell=function()error('NPC/Creature has no Ward owner')end,
    },{__index=_G})
    local make=assert(loadstring(wardBody..'\nreturn handleOwnedElementalWardCheck'))
    setfenv(make,env);local ward=make()
    local drained=0
    f.drain=function()
        while drained<#f.globals do
            drained=drained+1;local event=f.globals[drained]
            if event.event=='RequiemTargetedSpellCast' then
                f.global.eventHandlers.RequiemTargetedSpellCast(event.data)
            elseif event.event=='RequiemIllusionControlWardCheck' then ward(event.data)
            elseif f.global.eventHandlers[event.event] then f.global.eventHandlers[event.event](event.data)
            else error('unexpected global event: '..event.event) end
        end
    end
    f.release=function(empowered,reservation)
        f.client.interface.release(id,empowered,reservation)
        f.rays[#f.rays]({hitObject=f.victim,hitPos=f.victim.position})
        f.drain()
    end
    f.playerInterfaces=playerInterfaces;f.victimInterfaces=victimInterfaces
    return f
end

local f=integrated()
f.victim.effects.resistmagicka=50;f.victim.effects.spellabsorption=50;f.victim.effects.reflect=100
f.release(false,'normal')
assert(f.adds==1 and f.rolls==1 and f.lastHit.wardChecked)
assert(f.result().result=='APPLIED' and f.commits[1]=='normal' and #f.refunds==0)
assert(f.lastAdd.ignoreResistances and f.lastAdd.ignoreSpellAbsorption and f.lastAdd.ignoreReflect)
assert(f.lastHit.sourceId=='requiem:illusion:1' and f.rawXp==0 and f.castXp==0)
near(f.owner.engineHandlers.onSave().state.power,5)
local queued=f.lastHit
f.owner.eventHandlers.RequiemIllusionControlHit(queued)
assert(f.adds==1 and f.rolls==1,'actual duplicate typed hit cannot reroll/apply/pay')
f.step(1);near(f.rawXp,.1)
local ownerSave=f.owner.engineHandlers.onSave()
local xpSave=f.xpReceiver.engineHandlers.onSave()
local globalSave=f.global.engineHandlers.onSave()
local addCount=f.adds
f.global.engineHandlers.onLoad(globalSave);f.client.engineHandlers.onLoad()
f.owner.engineHandlers.onLoad(ownerSave);f.xpReceiver.engineHandlers.onLoad(xpSave)
assert(f.adds==addCount and f.rawXp==.1 and f.castXp==0)
f.xpReceiver.eventHandlers.RequiemIllusionEffectTimeXp({sourceId='requiem:illusion:1',
    spellId=id,target=f.victim,totalSeconds=1})
near(f.rawXp,.1)
f.step(1);near(f.rawXp,.2)
f.paused=true;f.step(10);near(f.rawXp,.2)
f.paused=false
f.owner.interface.onResolvedDamage({successful=true,damage={health=1}});f.flush()
assert(not f.owner.interface.isCalmed());near(f.rawXp,.2)
f.victim.effects.resistmagicka=0;f.victim.effects.spellabsorption=0;f.hasEmotion=true
f.release(true,'empowered-after-load')
assert(f.lastHit.sourceId=='requiem:illusion:2' and f.commits[2]=='empowered-after-load')
near(f.owner.engineHandlers.onSave().state.power,40);near(f.lastHit.wardPower,30)
f.step(1);near(f.rawXp,.3)
f.xpReceiver.eventHandlers.RequiemIllusionEffectTimeXp({sourceId='requiem:illusion:1',
    spellId=id,target=f.victim,totalSeconds=30})
near(f.rawXp,.3,'older replaced source cannot award late XP')
f.close()

for _,case in ipairs({{resistance=75,reason='resisted'},{absorption=100,reason='absorbed'}})do
    f=integrated();f.victim.effects.resistmagicka=case.resistance
    f.victim.effects.spellabsorption=case.absorption
    f.release(false,'spent-'..case.reason)
    assert(f.result().result=='SPENT' and f.result().reason==case.reason)
    assert(f.adds==0 and f.rawXp==0 and f.castXp==0 and #f.refunds==0 and #f.commits==1)
    f.close()
end
for _,fps in ipairs({30,60,144})do
    f=integrated({kind='creature'})
    f.release(false,'creature')
    assert(f.lastAdd.id==def.creaturePayloadId and f.lastHit.wardChecked)
    for frame=1,fps*30 do f.step(1/fps)end
    near(f.rawXp,3);assert(f.castXp==0 and not f.owner.interface.isCalmed())
    assert(#f.commits==1 and #f.refunds==0);f.close()
end
local ownedEnabled=balance.destructionStreams.ownedDelivery.enabled
balance.destructionStreams.ownedDelivery.enabled=false
f=integrated();f.release(false,'independent-illusion')
assert(f.adds==1 and f.lastHit.wardChecked and f.commits[1]=='independent-illusion'
    and #f.refunds==0,'disabled Destruction transport cannot leave Calm waiting for Ward')
f.step(1);near(f.rawXp,.1);f.close()
balance.destructionStreams.ownedDelivery.enabled=ownedEnabled
print('PASS: actual Touch/global/shared Ward/victim/XP receiver integration, NPC+Creature forwarding, single defense/no native Reflect, SPENT payment, current-save source+XP dedup, effect-time XP30/60/144FPS')
