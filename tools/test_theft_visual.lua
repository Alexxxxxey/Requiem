-- Registered actor event -> actual ordinary stealth evidence -> theft reply.
local file=assert(io.open('tools/test_visual_confirmation.lua'))
local source=file:read('*a');file:close()
local prefix=assert(source:match('^(.-)\nlocal pulse=sample%(false,false%)'))
local env=assert(loadstring(prefix..'\n'..[=[
return {rawPrint=rawPrint,sample=sample,fixture=fixture,observer=observer,types=types,actor=self,player=player,
    core=package.loaded['openmw.core'],I=package.loaded['openmw.interfaces']}
]=]))()
local types,I,core=env.types,env.I,env.core
I.RequiemStealthObserver=env.observer.interface
I.AI={getTargets=function()return {}end}
types.Actor.canMove=function()return not env.fixture.incapacitated end
types.Actor.stats.ai.alarm=function()return {base=100}end
types.NPC.isWerewolf=function()return false end
types.NPC.record=function()return {name='Bolyn Elval',class='merchant'}end
local gmst=core.getGMST
core.getGMST=function(id)if id=='fAlarmRadius' then return 2000 end;return gmst(id)end
local send=core.sendGlobalEvent
local reply
core.sendGlobalEvent=function(event,data)
    if event=='RequiemTheftWitness' then reply=data else send(event,data)end
end
local cfg=require('scripts.Requiem.balance_config').stealthPrototype
local step=0
local function check(sneak,invisible,expected)
    step=step+1
    reply=nil
    env.observer.eventHandlers.RequiemTheftWitnessCheck{id='action',player=env.player,observe=true,
        profile={version=1,sneaking=sneak,invisibilityActive=invisible,sneakMastery=true,
            visualDetectionMultiplier=sneak and .2 or 1}}
    local sight=I.RequiemStealthObserver.getWitnessVisualEvidence(env.player)
    assert(reply and reply.ready and reply.candidate==expected,
        'ordinary theft evidence step '..step..' expected '..tostring(expected)..' got '..tostring(reply and reply.candidate)
        ..' eligible='..tostring(reply and reply.eligible)..' score='..tostring(sight and sight.awarenessScore)
        ..' contact='..tostring(sight and sight.awarenessVisualContact)..' cached='..tostring(sight and sight.cachedAwarenessVisualContact)
        ..' age='..tostring(sight and sight.awarenessSampleAgeSeconds))
end
env.sample(false,false);check(false,false,true)
-- Changed geometry is read immediately, without another observer poll.
env.fixture.los=false;check(false,false,false);env.fixture.los=true
env.fixture.front=false;check(false,false,false);env.fixture.front=true
env.fixture.light=0;check(false,false,false);env.fixture.light=.30
check(false,true,false)
-- A partial eye in either stance cannot become an eyewitness to a quiet theft.
env.sample(true,false);check(true,false,false)
env.fixture.distance=cfg.proximityAutoConfirmDistance
check(true,false,true)
env.fixture.distance=1800
env.sample(false,false);check(false,false,false)
-- Readiness after load uses the fresh request profile, not a stale native skill.
env.observer.engineHandlers.onLoad()
env.fixture.distance=cfg.exposedAutoConfirmDistance
check(false,false,true)
I.RequiemIllusionControl={isBedSleeping=function()return true end,isCalmed=function()return false end}
local sight,available=env.observer.interface.getWitnessVisualEvidence(env.player)
assert(not sight and available==true,'sleep is an authoritative exclusion, not missing data')
check(false,false,false)
env.rawPrint('PASS: registered theft witness uses actual fresh observer LoS/cone/light/invisibility, ordinary full recognition in both stances, proximity, load/profile handshake and sleeping exclusion')
