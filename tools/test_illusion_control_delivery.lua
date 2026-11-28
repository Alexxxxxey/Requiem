-- Actual shared Touch client/global transport and Ward owner, mocked engine.
-- The victim's timed state/defense/XP tests live in its separate fixture.
local report=print
local function near(a,b)assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b))end
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local V={};V.__index=V
local function vec(x,y,z)return setmetatable({x=x or 0,y=y or 0,z=z or 0},V)end
function V.__add(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function V.__sub(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
function V.__mul(a,b)return vec(a.x*b,a.y*b,a.z*b)end
function V:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
function V:normalize()return self*(1/self:length())end
local cell={isInSameSpace=function(_,a)return a.sameSpace~=false end}
local function actor(id,kind,category,distance)
    return {id=id,recordId=id,kind=kind or 'npc',category=category or 'living',
        cell=cell,position=vec(0,distance or 100,0),events={},
        isValid=function(a)return a.valid~=false end,
        sendEvent=function(a,name,data)a.events[#a.events+1]={name=name,data=data}end}
end
local caster=actor('player','player','living',0)
caster.illusionBase=100;caster.illusionModified=900
local self={object=caster,position=caster.position}
local rays,globalEvents,messages,commits,refunds={},{},{},{},{}
local noise,xp,nativePayloads,projectiles=0,0,0,0
local ownedPerk=false
local I={RequiemActorPerks={isActive=function(id)
    return ownedPerk and id=='requiem.illusion.emotional_manipulation'
end},RequiemMagicCostTransaction={
    commitDirectReservation=function(token)commits[#commits+1]=token end,
    refundDirectReservation=function(token)refunds[#refunds+1]=token end,
},RequiemSpellNoise={emitCast=function()noise=noise+1 end},
    SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function()xp=xp+1 end}}
local function ref(a)return a.object or a end
local types={Weapon={TYPE={}},Actor={objectIsInstance=function(a)return a and ref(a).kind~=nil end,
    isDead=function(a)return ref(a).dead==true end,
    activeSpells=function()return {add=function()nativePayloads=nativePayloads+1 end}end},
    Player={objectIsInstance=function(a)return a and ref(a).kind=='player' end},
    NPC={objectIsInstance=function(a)return a and (ref(a).kind=='npc' or ref(a).kind=='player')end},
    Creature={objectIsInstance=function(a)return a and ref(a).kind=='creature'end},
    Static={record=function()return nil end}}
local core={isWorldPaused=function()return false end,
    l10n=function()return function(k)return k end end,magic={effects={records={}}},
    sendGlobalEvent=function(name,data)globalEvents[#globalEvents+1]={name=name,data=data}end}
package.loaded['openmw.core']=core;package.loaded['openmw.self']=self
package.loaded['openmw.types']=types;package.loaded['openmw.interfaces']=I
package.loaded['openmw.util']={vector2=function()return {}end}
package.loaded['openmw.camera']={getPosition=function()return vec(0,-30,100)end,
    viewportToWorldVector=function()return vec(0,1,0)end}
package.loaded['openmw.nearby']={asyncCastRenderingRay=function(callback,from,to)
    rays[#rays+1]={callback=callback,from=from,to=to}
end}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
package.loaded['openmw.ui']={showMessage=function(k)messages[#messages+1]=k end}
package.loaded['openmw.world']={vfx={spawn=function()end}}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.elemental_stream_player']={reset=function()end,update=function()end}
package.loaded['scripts.Requiem.elemental_projectile_aim']={}
package.loaded['scripts.Requiem.restoration_perks']={healingSpell=function()return false end}
package.loaded['scripts.Requiem.channel_scroll_rules']={byRecord=function()return nil end,
    restorationDefinition=function()return nil end}
package.loaded['scripts.Requiem.knock']={}
package.loaded['scripts.Requiem.mobility_spells']={update=function()end,reset=function()end}
package.loaded['scripts.Requiem.projectile_delivery']={launch=function()projectiles=projectiles+1 end,
    collision=function()end,expired=function()end,update=function()end,reset=function()end}
package.loaded['scripts.Requiem.restoration_healing']={canReceiveHealing=function(a)return a.category=='living'end}
package.loaded['scripts.Requiem.restoration_aura_state']={}
package.loaded['scripts.Requiem.detection_actor']={classify=function(a)return ref(a).category end}
-- The real control rules build the snapshot; only the common maintained
-- module's base-skill accessor is isolated from unrelated cost interfaces.
package.loaded['scripts.Requiem.illusion_rules']={baseSkill=function(a)return ref(a).illusionBase or 0 end}
local rules=require('scripts.Requiem.illusion_control_rules')
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local id='requiem_illusion_calm_touch'
assert(profiles.get(id).effectTimeXp and profiles.get(id).targetEffect=='mental-control')
local client=dofile('scripts/Requiem/targeted_spells_player.lua')
local server=dofile('scripts/Requiem/targeted_spells_global.lua')
local function reply(data)
    caster.events[#caster.events+1]={name='RequiemTargetedSpellResult',data=data}
    client.eventHandlers.RequiemTargetedSpellResult(data)
end
caster.sendEvent=function(_,name,data)
    assert(name=='RequiemTargetedSpellResult');reply(data)
end
local function release(target,empowered,reservation)
    local prior=#globalEvents
    client.interface.release(id,empowered,reservation)
    assert(#globalEvents==prior,'touch must wait for the release ray')
    rays[#rays].callback({hitObject=target,hitPos=target and target.position})
    assert(#globalEvents==prior+1 and globalEvents[#globalEvents].name=='RequiemTargetedSpellCast')
    local data=globalEvents[#globalEvents].data
    server.eventHandlers.RequiemTargetedSpellCast(data)
    return data
end
local target=actor('eligible')
local data=release(target,false,'normal')
assert(#target.events==1 and target.events[1].name=='RequiemIllusionControlHit')
local hit=target.events[1].data
assert(hit.attacker==caster and hit.spellId==id and hit.sourceId=='requiem:illusion:1')
near(hit.power,10);near(hit.durationSeconds,30);near(hit.wardPower,20);near(hit.absorptionMagicka,20)
assert(hit.token==data.token and hit.wardChecked==nil and hit.reflected==nil)
assert(#commits==0 and #refunds==0 and xp==0)
assert(nativePayloads==0 and projectiles==0,'owned Touch must not add another native/SFP payload')
reply({token=data.token,spellId=id,result='APPLIED'})
reply({token=data.token,spellId=id,result='APPLIED'})
assert(#commits==1 and commits[1]=='normal' and xp==0,'timed Illusion has no cast/duplicate XP')

-- Snapshot is actor-local and fixed at release, including the family perk;
-- global interfaces cannot query another actor's local perk interface.
ownedPerk=true
client.interface.release(id,true,'empowered')
ownedPerk=false;caster.illusionBase=0
rays[#rays].callback({hitObject=target,hitPos=target.position})
data=globalEvents[#globalEvents].data
server.eventHandlers.RequiemTargetedSpellCast(data)
hit=target.events[#target.events].data
near(hit.power,40);near(hit.wardPower,30);near(hit.absorptionMagicka,30)
assert(hit.sourceId=='requiem:illusion:2')
reply({token=data.token,result='SPENT',reason='resisted'})
assert(commits[2]=='empowered' and #refunds==0 and xp==0)
assert(messages[#messages]=='IllusionControlResisted','spent resistance must show the profile-specific reason')
for _,reason in ipairs({'absorbed','too-weak','ward-blocked'})do
    data=release(target,false,'spent-'..reason)
    reply({token=data.token,result='SPENT',reason=reason})
    assert(commits[#commits]=='spent-'..reason and #refunds==0 and xp==0)
end

-- Aim ray retains its ordinary first-hit authority; shared Touch permits the
-- expanded reach, including the exact boundary, while rejecting range+1 below.
assert(balance.magicCasting.touchRange==320)
for _,distance in ipairs({300,balance.magicCasting.touchRange})do
    local reached=actor('touch-edge-'..distance,'creature','living',distance)
    local accepted=release(reached,false,'edge-'..distance)
    assert(#reached.events==1 and reached.events[1].name=='RequiemIllusionControlHit')
    reply({token=accepted.token,result='APPLIED'})
    assert(commits[#commits]=='edge-'..distance and #refunds==0 and xp==0)
end
local sequence=server.engineHandlers.onSave().illusionSourceSequence
for _,case in ipairs({
    {target=nil,result='INVALID_TARGET'},
    {target=caster,result='INVALID_TARGET'},
    {target=actor('foreign-player','player'),result='INVALID_TARGET'},
    {target=actor('dead'),dead=true,result='INVALID_TARGET'},
    {target=actor('undead','creature','undead'),result='INVALID_CATEGORY'},
    {target=actor('construct','creature','construct'),result='INVALID_CATEGORY'},
    {target=actor('daedra','creature','daedra'),result='INVALID_CATEGORY'},
    {target=actor('far','npc','living',balance.magicCasting.touchRange+1),result='OUT_OF_RANGE'},
    {target=actor('other-space'),sameSpace=false,result='INVALID_TARGET'},
    {target=actor('invalid'),valid=false,result='INVALID_TARGET'},
})do
    if case.target then
        if case.dead then case.target.dead=true end
        if case.sameSpace~=nil then case.target.sameSpace=case.sameSpace end
        if case.valid~=nil then case.target.valid=case.valid end
    end
    local before=#refunds
    local beforeMessages=#messages
    release(case.target,false,'reject-'..case.result)
    assert(caster.events[#caster.events].data.result==case.result)
    assert(#refunds==before+1 and xp==0)
    assert(#messages==beforeMessages+1)
    assert(messages[#messages]==({INVALID_TARGET='TargetedSpellActorRequired',
        INVALID_CATEGORY='IllusionControlLivingOnly',OUT_OF_RANGE='IllusionControlOutOfRange'})[case.result],
        'Calm must never show the Knock-only target hint')
    assert(not case.target or #case.target.events==0 or case.target==caster,
        'invalid target must never reach victim defenses')
    assert(server.engineHandlers.onSave().illusionSourceSequence==sequence)
end
local livingCreature=actor('rat','creature','living')
data=release(livingCreature,false,'creature')
assert(#livingCreature.events==1 and livingCreature.events[1].data.sourceId=='requiem:illusion:'..(sequence+1))
reply({token=data.token,result='SPENT'})

-- Current save keeps unique identities; loading does not cast/apply/award.
local saved=server.engineHandlers.onSave()
local beforeNative,beforeXp,beforeTarget=#target.events,xp,nativePayloads
server.engineHandlers.onLoad(saved)
assert(#target.events==beforeNative and xp==beforeXp and nativePayloads==beforeTarget)
data=release(target,false,'after-load')
assert(target.events[#target.events].data.sourceId=='requiem:illusion:'..(saved.illusionSourceSequence+1))
reply({token=data.token,result='SPENT'})
data=release(target,false,'pending-load')
client.engineHandlers.onLoad()
assert(refunds[#refunds]=='pending-load')
reply({token=data.token,result='APPLIED'});assert(xp==0)
-- Invalid snapshots fail before source allocation or dispatch.
local beforeEvents=#target.events
server.eventHandlers.RequiemTargetedSpellCast({actor=caster,target=target,spellId=id,
    token=-1,illusionControlPower={power=0/0,durationSeconds=30,wardPower=20}})
assert(#target.events==beforeEvents and caster.events[#caster.events].data.result=='ERROR')
report('PASS: actual Calm shared Touch ray, actor-local frozen power, category/range checks before victim, native/SFP payload exclusion, unique saved source counter, SPENT payment, no cast/load/duplicate XP')

-- Reuse the actual owned-hit Ward function, rather than a second defense
-- owner. The real victim remains responsible for absorption and MR.
local source=read('scripts/Requiem/reflect_channel_global.lua')
local body=assert(source:match('(local function handleOwnedElementalWardCheck%b().-)\nlocal function handleMagicHit'))
local wardSpell='requiem_illusion_silence_target'
local defender=actor('ward-player','player')
local attacker=actor('ward-caster')
local provider,block,consumed='ward',true,0
types.Actor.activeEffects=function()error('Ward must leave absorption/MR to the victim')end
local env=setmetatable({balance=balance,types=types,
    state={active=true,player=defender},cfg={debugLogging=false},
    handledOwnedElemental={},handledOwnedElementalOrder={},
    sameObject=function(a,b)return a==b end,
    providerName=function()return provider end,
    consumeWardPowerForSpell=function(spell,power)
        assert(spell==wardSpell and power.attacker==attacker and power.requiemOwnedMagicPower==20)
        assert(power.requiemOwnedElementalPower==nil)
        consumed=consumed+1;return block,20,10,0
    end,
},{__index=_G})
local compile=assert(loadstring(body..'\nreturn handleOwnedElementalWardCheck'))
setfenv(compile,env);local ward=compile()
local function request(sourceId,token)
    return {target=defender,attacker=attacker,spellId=wardSpell,sourceId=sourceId,
        power=10,durationSeconds=30,wardPower=20,token=token,absorptionMagicka=20}
end
ward(request('requiem:illusion:ward-1',100));ward(request('requiem:illusion:ward-1',100))
assert(consumed==1 and #defender.events==0 and #attacker.events==1)
assert(attacker.events[1].name=='RequiemTargetedSpellResult'
    and attacker.events[1].data.result=='SPENT' and attacker.events[1].data.token==100)
provider='reflect'
ward(request('requiem:illusion:ward-2',101))
assert(consumed==2 and #defender.events==0 and #attacker.events==3)
local reflected=attacker.events[2]
assert(reflected.name=='RequiemIllusionControlHit' and reflected.data.reflected==true)
assert(reflected.data.attacker==defender and reflected.data.sourceId=='requiem:illusion:ward-2:ward-return')
near(reflected.data.absorptionMagicka,20);near(reflected.data.power,10);near(reflected.data.durationSeconds,30)
assert(reflected.data.token==nil and attacker.events[3].data.result=='SPENT')
assert(rules.eligible(defender,attacker,rules.definition(wardSpell)))
assert(not rules.eligible(defender,attacker,rules.definition(id)))
block=false
ward(request('requiem:illusion:ward-3',102))
assert(consumed==3 and #defender.events==1 and #attacker.events==3)
local passed=defender.events[1]
assert(passed.name=='RequiemIllusionControlHit' and passed.data.wardChecked and passed.data.wardBroke)
near(passed.data.absorptionMagicka,20);near(passed.data.power,10);near(passed.data.durationSeconds,30);near(passed.data.wardPower,20)
assert(passed.data.sourceId=='requiem:illusion:ward-3' and passed.data.token==102)
env.state.active=false
ward(request('requiem:illusion:ward-4',103))
assert(consumed==3 and #defender.events==2 and defender.events[2].data.wardChecked)
assert(defender.events[2].data.wardBroke==false)
env.state.active=true;block=true
local returned=request('requiem:illusion:ward-5',104);returned.reflected=true
ward(returned)
assert(consumed==4 and #attacker.events==4 and attacker.events[4].data.result=='SPENT',
    'an already reflected typed payload cannot bounce again')
local unknown=request('unknown',105);unknown.spellId='requiem_illusion_unknown';ward(unknown)
assert(consumed==4 and #defender.events==2 and nativePayloads==0)
-- Recipients without an active Ward share the same typed handshake.
for _,kind in ipairs({'npc','creature'})do
    local recipient=actor('passthrough-'..kind,kind)
    local nonplayer=request('requiem:illusion:passthrough-'..kind,106)
    nonplayer.target=recipient;ward(nonplayer)
    assert(consumed==4 and #recipient.events==1)
    assert(recipient.events[1].name=='RequiemIllusionControlHit'
        and recipient.events[1].data.wardChecked and recipient.events[1].data.wardBroke==false)
    near(recipient.events[1].data.power,10)
end
local ownedEnabled=balance.destructionStreams.ownedDelivery.enabled
balance.destructionStreams.ownedDelivery.enabled=false
local independent=actor('independent-illusion','npc')
local withoutDestruction=request('requiem:illusion:independent',107)
withoutDestruction.target=independent;ward(withoutDestruction)
assert(#independent.events==1 and independent.events[1].data.wardChecked and consumed==4,
    'disabling Destruction transport must not drop the independent Illusion handshake')
local beforeDefender=#defender.events
ward({target=defender,attacker=attacker,hitId='disabled-elemental',
    spellId='requiem_icewind_segment',damage=2})
assert(consumed==4 and #defender.events==beforeDefender,
    'the existing disabled elemental transport guard is preserved')
balance.destructionStreams.ownedDelivery.enabled=ownedEnabled
-- Public dispatcher registration is exercised by test_actor_wards.lua.
report('PASS: actual shared Ward typed mental payload, explicit power, block/SPENT, Mirror return once, full break/pass, inactive forward, dedup, unknown rejection, no victim defense/native payload inside Ward')

local serialSave=client.engineHandlers.onSave()
assert(serialSave.sequence>0)
local recreated=dofile('scripts/Requiem/targeted_spells_player.lua')
recreated.engineHandlers.onLoad(serialSave)
assert(recreated.engineHandlers.onSave().sequence==serialSave.sequence)
print('PASS release correlation counter survives recreated local context/current save')
