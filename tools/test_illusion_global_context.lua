-- Fresh GLOBAL loader: no shared PLAYER cache and no openmw.self capability.
-- Exercise real rules/classification, Touch dispatch and shared Ward forwarding.
local function read(path)local f=assert(io.open(path));local text=f:read('*a');f:close();return text end
local V={};V.__index=V
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},V)end
function V.__sub(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
function V:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
local function actor(id,kind,distance)
    return {id=id,recordId=id,kind=kind,position=vec(0,distance or 0,0),events={},
        isValid=function()return true end,
        sendEvent=function(o,name,data)o.events[#o.events+1]={name=name,data=data}end}
end
local player=actor('player','player')
local crab=actor('mudcrab','creature',100)
local types={Weapon={TYPE={}},Actor={objectIsInstance=function(o)return o and o.kind~=nil end,
    isDead=function()return false end,
    activeEffects=function()return {getEffect=function()return {magnitude=0}end}end,
    stats={level=function()return {current=1}end},spells=function()return {}end},
    Player={objectIsInstance=function(o)return o and o.kind=='player'end},
    NPC={objectIsInstance=function(o)return o and o.kind=='npc'end,
        record=function()return {class='warrior'}end,
        stats={skills={illusion=function()return {base=25,modified=250}end}}},
    Creature={objectIsInstance=function(o)return o and o.kind=='creature'end,
        TYPE={Creature=0,Daedra=1,Undead=2,Humanoid=3},
        record=function()return {type=0,model='c\\Mudcrab.nif'}end}}
local allowed={['openmw.types']=types,['openmw.interfaces']={},['openmw.core']={}}
local loaded,imports={},{}
local globalRequire
local globalEnv=setmetatable({},{__index=_G})
globalRequire=function(name)
    imports[name]=(imports[name]or 0)+1
    if name=='openmw.self' then error('module not found: openmw.self (GLOBAL)',2)end
    if allowed[name] then return allowed[name] end
    if loaded[name] then return loaded[name] end
    assert(name:find('scripts.Requiem.',1,true)==1,'unsupported GLOBAL module '..name)
    local fn=assert(loadfile((name:gsub('%.','/'))..'.lua'))
    setfenv(fn,globalEnv)
    loaded[name]=fn()
    return loaded[name]
end
globalEnv.require=globalRequire
local rules=globalRequire('scripts.Requiem.illusion_control_rules')
local id='requiem_illusion_calm_touch'
assert(rules.definition(id) and rules.eligible(crab,player))
assert(rules.targetLevel(crab)==1 and rules.effectivePower(crab,10)==10)
assert(rules.preview(player,id,false,true).power==12.5)
assert(not imports['openmw.self'] and not imports['scripts.Requiem.magic_cost_rules'],
    'GLOBAL-safe rules must not eagerly import actor-local costs')
local balance=globalRequire('scripts.Requiem.balance_config')
local source=read('scripts/Requiem/targeted_spells_global.lua')
local body=assert(source:match("effects%['mental%-control'%]=(%b{})"))
local env=setmetatable({require=globalRequire,castingCfg=balance.magicCasting,illusionSourceSequence=0},
    {__index=_G})
local snapshot=assert(source:match('(local function controlSnapshot%b().-)\nlocal effects ='))
local compile=assert(loadstring(snapshot..'\nreturn '..body));setfenv(compile,env)
local apply=compile().apply
assert(apply(crab,id,false,{actor=player,token='mudcrab',
    illusionControlPower={power=10,durationSeconds=30,wardPower=20}}).result=='PENDING')
local event=crab.events[#crab.events]
assert(event.name=='RequiemIllusionControlHit' and event.data.sourceId=='requiem:illusion:1')
local request=event.data;request.target=crab
source=read('scripts/Requiem/reflect_channel_global.lua')
body=assert(source:match('(local function handleOwnedElementalWardCheck%b().-)\nlocal function handleMagicHit'))
local wardEnv=setmetatable({require=globalRequire,types=types,balance=balance,
    handledOwnedElemental={},handledOwnedElementalOrder={},state={active=false},cfg={},
    sameObject=function(a,b)return a==b end,
    consumeWardPowerForSpell=function()error('Fixture target has no active Ward')end}, {__index=_G})
compile=assert(loadstring(body..'\nreturn handleOwnedElementalWardCheck'));setfenv(compile,wardEnv)
compile()(request)
event=crab.events[#crab.events]
assert(event.name=='RequiemIllusionControlHit' and event.data.wardChecked==true)
assert(event.data.power==10 and event.data.durationSeconds==30)
assert(not imports['openmw.self'] and not imports['scripts.Requiem.magic_cost_rules'])
-- New hostile controls share a GLOBAL-safe crime classifier. Projectile hits
-- can select a living actor beyond Touch reach without importing local AI/costs.
assert(not rules.isCrimeControl(rules.definition(id)))
assert(not rules.isCrimeControl(rules.definition('requiem_illusion_courage_touch')))
local crimeBegins={}
env.illusionCrime={begin=function(sourceId,actor,target,spellId)
    crimeBegins[#crimeBegins+1]={sourceId=sourceId,actor=actor,target=target,spellId=spellId}
end}
crab.position=vec(0,750,0)
for _,spellId in ipairs({'requiem_illusion_fear_target','requiem_illusion_frenzy_target'})do
    local def=assert(rules.definition(spellId));assert(rules.isCrimeControl(def))
    assert(apply(crab,spellId,false,{actor=player,token=spellId,
        illusionControlPower={power=20,durationSeconds=30,wardPower=35}}).result=='PENDING')
    local hit=crab.events[#crab.events];local captured=crimeBegins[#crimeBegins]
    assert(hit.name=='RequiemIllusionControlHit' and hit.data.spellId==spellId)
    assert(captured.spellId==spellId and captured.target==crab and captured.actor==player
        and captured.sourceId==hit.data.sourceId)
end
assert(#crimeBegins==2 and not imports['openmw.self']
    and not imports['scripts.Requiem.magic_cost_rules'])
-- Only the local maintained-upkeep preview loads its actor-local cost module.
local costCalls=0
local localAllowed={['openmw.types']=types,['openmw.interfaces']={},
    ['scripts.Requiem.balance_config']=balance,
    ['scripts.Requiem.magic_cost_rules']={getChannelCost=function(spell,rate)
        costCalls=costCalls+1;assert(spell=='requiem_illusion_muffle');return rate*.5
    end}}
local localImports={}
local localEnv=setmetatable({require=function(name)
    localImports[name]=(localImports[name]or 0)+1
    return assert(localAllowed[name],name)
end},{__index=_G})
compile=assert(loadfile('scripts/Requiem/illusion_rules.lua'));setfenv(compile,localEnv)
local maintained=compile()
assert(not localImports['scripts.Requiem.magic_cost_rules'])
assert(maintained.preview(player,'requiem_illusion_muffle',false,false).upkeep==.5)
assert(costCalls==1 and localImports['scripts.Requiem.magic_cost_rules']==1)
print('PASS: fresh GLOBAL Calm/Fear/Frenzy living eligibility, Touch/Target750 crime and Ward dispatch without actor-local imports or PLAYER cache')
print('PASS: maintained local preview still applies common upkeep costs exactly once')
