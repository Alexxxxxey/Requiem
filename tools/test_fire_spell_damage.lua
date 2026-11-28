-- Real caster/profile, paid scroll transport, victim/Burning and Ward owners.
-- Reuse the existing projectile fixture setup without executing its scenarios.
local report=print
print=function()end
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local source=read('tools/test_destruction_scroll_projectiles.lua')
local boundary=assert(source:find('-- Every source follows',1,true))
local fixture=assert(loadstring(source:sub(1,boundary-1)..[[
return {balance=balance,types=types,core=core,I=I,player=player,vec=vec,
    victim=victim,setup=setup,step=step,cast=cast,allPerks=allPerks,transport=transport,
    setSkill=function(value)skill=value end,
    setWard=function(handler)wardHandler=handler end,
    updateVictim=function(v,dt)currentVictim=v;v.api.engineHandlers.onUpdate(dt)end,
    getXp=function()return xp end,getReflected=function()return reflectedHits end}
]]))()
local f=fixture
local balance=f.balance
local effect=assert(balance.pureBonuses.effects.fireSpellDamage).id
local pure=require('scripts.Requiem.pure_bonuses')
local caster=require('scripts.Requiem.elemental_caster_profile')
local rules=require('scripts.Requiem.destruction_perk_rules')
local catalog=require('scripts.Requiem.spell_catalog')
local function bonus(value)f.player.effects={[effect]=value}end
bonus(10)
near(pure.effectMagnitude(f.player,'fireSpellDamage'),10)
f.allPerks(true);f.setSkill(100)
for _,meta in ipairs(catalog.spells)do
    if meta.school=='destruction' then
        local damage,resource,profile=caster.payload(meta.id,40,20)
        near(damage,meta.tags.element=='fire' and 57.2 or 52)
        near(resource,26) -- Fire item power must never multiply resources.
        near(rules.powerMultiplier(profile),1.3)
        assert(profile.fireSpellDamagePercent==(meta.tags.element=='fire' and 10 or nil))
        local empty=rules.profile(meta.tags.element,100,function()return false end)
        assert(rules.controlUnlocked(profile,meta.rank)==rules.controlUnlocked(
            rules.profile(meta.tags.element,100,function()return true end),meta.rank))
        near(rules.costMultiplier(profile),.9)
        near(rules.healthPowerMultiplier(empty),1)
    end
end
local a,b,p=caster.payload('not-a-fire-spell',40,20)
near(a,40);near(b,20);assert(p==nil)
f.allPerks(false)
a,b,p=caster.payload('requiem_firebolt',40,20)
near(a,44);near(b,20);assert(not rules.controlUnlocked(p,'apprentice'))
local snapshot=p
bonus(0)
a,b,p=caster.payload('requiem_firebolt',40,20,nil,snapshot)
near(a,44);near(b,20);near(p.fireSpellDamagePercent,10)
near(caster.payload('requiem_firebolt',40,0),40)

-- A paid scroll snapshots only worn Fire power. Virtual skill25 and the
-- existing live perk policy survive source finish and delayed collision.
bonus(10);f.allPerks(false)
local v=f.victim('snapshot',0,100,{resistfire=50})
f.setup(v);f.cast('requiem_firebolt')
bonus(0);f.allPerks(true);f.setSkill(175);f.step(.05)
near(v.hits[1].damage,25*1.1125*1.1)
near(v.hits[1].elementalProfile.baseSkill,25)
near(v.hits[1].elementalProfile.fireSpellDamagePercent,10)
near(1000-v.health.current,25*1.1125*1.1*.5)
local burning=assert(v.api.engineHandlers.onSave().burning)
near(burning.dps,5*1.1125*1.1*.5)
local before=v.health.current
f.updateVictim(v,1)
near(before-v.health.current,burning.dps)
near(v.api.engineHandlers.onSave().burning.remaining,2)
-- Current-version Burning saves retain accepted damage, without re-reading
-- caster equipment or multiplying it a second time after load.
local saved=v.api.engineHandlers.onSave()
v.api.engineHandlers.onLoad(saved)
before=v.health.current;f.updateVictim(v,1)
near(before-v.health.current,burning.dps)

-- Ordinary/Empowered, release nova/Master Storm, moving streams and hitscan
-- all use the same live caster reader and unchanged victim defense owner.
bonus(10);f.setSkill(100);f.allPerks(true)
for _,empowered in ipairs({false,true})do
    v=f.victim('ordinary-'..tostring(empowered),0,100)
    f.setup(v)
    assert(f.transport.emitBolt('requiem_firebolt',f.vec(0,0,105),f.vec(0,1,0),
        'ordinary-'..tostring(empowered),empowered))
    bonus(0);f.step(.05)
    near(v.hits[1].damage,25*(empowered and 2 or 1)*1.3*1.1)
    bonus(10)
end
for _,id in ipairs({'requiem_firenova','requiem_fire_storm'})do
    v=f.victim(id,0,100);f.setup(v)
    assert(f.transport.emitNova(id,id,false))
    near(v.hits[1].damage,(id=='requiem_firenova' and 40 or 150)*1.3*1.1)
end
v=f.victim('stream',0,100);f.setup(v)
f.transport.emit('requiem_firesparks',f.vec(0,0,105),f.vec(0,1,0),1,'stream',false)
bonus(0);f.step(.1)
near(v.hits[1].damage,balance.destructionStreams.dps*balance.destructionStreams.tickInterval*1.3*1.1)
bonus(10)
v=f.victim('hitscan',0,100);f.setup(v)
f.transport.emitHitscan('requiem_fireshock',f.vec(0,0,105),f.vec(0,1,0),1,'hitscan',false)
near(v.hits[1].damage,4*1.3*1.1)

-- Icy fragments/linked resources, Shock and weapon Fire never inherit it.
for _,id in ipairs({'requiem_icy_shard','requiem_lightning_bolt'})do
    v=f.victim(id,0,100);f.setup(v);f.cast(id);f.step(.05)
    near(v.hits[1].damage,(id=='requiem_icy_shard' and 15 or 25)*1.1125)
    near(v.hits[1].physicalDamage,id=='requiem_icy_shard' and 15 or 0)
end
v=f.victim('on-hit',0,100);f.setup(v)
local gold=balance.enchantingMvp.weaponOnStrike.goldbrand
v:sendEvent('RequiemElementalStreamHit',{hitId='on-hit',attacker=f.player,
    spellId=gold.hitSpellId,damage=gold.damage})
near(1000-v.health.current,gold.damage)
assert(v.api.engineHandlers.onSave().burning==nil)

-- Ward budgets exactly the same boosted direct+Burning magnitude and Mirror
-- returns that original profile; a defender's equipment never rescales it.
local wardSource=read('scripts/Requiem/reflect_channel_global.lua')
local wardChunk=assert(wardSource:match('(local function handleOwnedElementalWardCheck%b().-)\nlocal function handleMagicHit'))
local wardPower=require('scripts.Requiem.ward_power')
local measured
local env=setmetatable({balance=balance,types=f.types,cfg={},state={},
    handledOwnedElemental={},handledOwnedElementalOrder={},
    sameObject=function(x,y)return x==y end,providerName=function()return 'ward'end,
    consumeWardPowerForSpell=function(id,data)
        measured=wardPower.sourcePower(id,data,{incomingPowerScale=1});return true
    end},{__index=_G})
local fn=assert(loadstring(wardChunk..'\nreturn handleOwnedElementalWardCheck'))
setfenv(fn,env);f.setWard(fn())
v=f.victim('ward',0,100);v.playerTarget=true;f.setup(v)
env.state={active=true,player=v}
f.cast('requiem_firebolt');f.step(.05)
near(measured,(25+5)*1.1125*1.1)
near(v.health.current,1000);assert(v.api.engineHandlers.onSave().burning==nil)
env.providerName=function()return 'reflect'end
v=f.victim('mirror',0,100,{[effect]=90});v.playerTarget=true;f.setup(v)
env.state={active=true,player=v};f.cast('requiem_firebolt');f.step(.05)
local returned=assert(f.getReflected()[1])
near(returned.damage,25*1.1125*1.1)
near(returned.elementalProfile.fireSpellDamagePercent,10)
near(v.health.current,1000)

-- The ordinary spell tooltip uses the same live profile/helper, so its total
-- Fire Health bonus includes equipment while cost/control remain perk-owned.
local uiSource=read('scripts/Requiem/magic_window_extender_integration.lua')
local uiBlock=assert(uiSource:match('(        local entry = spellCatalog.get%(spellId%).-)\n        if entry and entry.tags and entry.tags.masterRitual then'))
local uiEnv=setmetatable({spellCatalog=catalog,spellId='requiem_firebolt',lines={},
    MagicWindow={},textLine=function(_,name,text)return {name=name,text=text}end,
    l10n=function(key,params)return {key=key,params=params}end},{__index=_G})
local uiFn=assert(loadstring(uiBlock));setfenv(uiFn,uiEnv)
f.setSkill(100);uiFn()
assert(uiEnv.lines[1].text.params.power=='43.00')
bonus(0);uiEnv.lines={};uiFn()
assert(uiEnv.lines[1].text.params.power=='30.00')
bonus(10)

-- Timed Cloaks read equipment once per paid offensive tick, retain their
-- existing defensive resistance/duration, and do not snapshot an item forever.
local active={{id='requiem_fire_cloak'}}
f.types.Actor.activeSpells=function()return active end
f.core.magic.effects.records.fireshield={hitStatic='fire',particle='fire'}
package.loaded['openmw.nearby'].actors={}
local target={id='cloak-target',position=f.vec(0,100,105),isValid=function()return true end,
    kind='actor',sendEvent=function(_,_,data)measured=data end}
package.loaded['openmw.nearby'].actors={target}
local cloak=dofile('scripts/Requiem/elemental_cloak_player.lua')
assert(cloak.interface.applied('requiem_fire_cloak',false))
cloak.engineHandlers.onUpdate(.25);near(measured.damage,2*1.3*1.1)
local cloakSave=cloak.engineHandlers.onSave()
near(cloakSave.state.remaining,59.75)
bonus(0);cloak.engineHandlers.onLoad(cloakSave)
cloak.engineHandlers.onUpdate(.25);near(measured.damage,2*1.3)
near(balance.destructionCloaks.spells.requiem_fire_cloak.defensiveBonus,10)
assert(f.getXp()==0,'item power must not add scroll XP')

-- NPC casters read their own aggregate through the identical adapter, without
-- borrowing player equipment. No new player-only damage branch is involved.
local npc={id='npc-caster',kind='actor',effects={[effect]=10}}
package.loaded['openmw.self']=npc
package.loaded['scripts.Requiem.elemental_caster_profile']=nil
local npcCaster=require('scripts.Requiem.elemental_caster_profile')
near(npcCaster.payload('requiem_firebolt',40,0),57.2)
npc.effects={};near(npcCaster.payload('requiem_firebolt',40,0),52)
report('PASS: Fire-only spell Health/Burning bonus; real pure reader, player/NPC/virtual25/ordinary/Empowered/projectile/stream/hitscan/nova/Master/Cloak owners; launch equipment snapshot, live perks, resources/physical/on-hit isolation, Ward/Mirror/MWE and current Burning/Cloak saves')
