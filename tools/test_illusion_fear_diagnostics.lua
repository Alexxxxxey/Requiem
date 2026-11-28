-- Exercise real Fear owner and legality bridge with the existing async-native
-- fixture. Diagnostic content must describe actual callback outcomes, not
-- invent crime confirmation or change the accepted eligibility rules.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=read('tools/test_illusion_control_actor.lua')
local prefix=assert(source:match('^(.-)\nlocal f=fixture%(%)'))
local baseFixture=assert(loadstring(prefix..'\nreturn fixture'))()
local fear,calm='requiem_illusion_fear_touch','requiem_illusion_calm_touch'
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function fixture(options)
    options=options or {};options.spellId=options.spellId or fear
    local f=baseFixture(options)
    f.messages={};f.debugEnabled=options.debugEnabled~=false
    package.loaded['scripts.Requiem.debug_log']={
        enabled=function()return f.debugEnabled end,
        print=function(message)f.messages[#f.messages+1]=message end}
    package.loaded['scripts.Requiem.illusion_crime_actor']=nil
    f.owner=dofile('scripts/Requiem/illusion_control_actor.lua')
    f.interfaces.RequiemIllusionControl=f.owner.interface
    f.owner.engineHandlers.onInit()
    f.messages={}
    f.packages={{type='Travel'}};f.victim.fight.base=30
    return f
end
local function matching(f,fragment)
    local found={}
    for _,message in ipairs(f.messages) do
        if message:find(fragment,1,true) then found[#found+1]=message end
    end
    return found
end
local function single(f,fragment)
    local messages=matching(f,fragment)
    assert(#messages==1,'expected one '..fragment..', got '..#messages)
    return messages[1]
end
local function numberField(message,key)
    local value=message:match('| '..key..'=([%d%.eE%+%-]+)')
    return assert(tonumber(value),'missing numeric '..key..' in '..message)
end

-- Installed Morrowind.esm targets from the failed live attempt: guard level20,
-- Dralas level10 / Willpower87. Effective aggregate MR is modeled here; the
-- real resolver still owns the comparison and actual SPENT callback.
for _,case in ipairs({{recordId='imperial guard',level=20,resistance=5.5901699437495},
    {recordId='dralas gilu',level=10,resistance=17.139136501002}}) do
    local f=fixture({recordId=case.recordId})
    f.victim.level.current=case.level;f.victim.effects.resistmagicka=case.resistance
    f.cast(10,'requiem:illusion:diagnostic-resisted')
    local callback=f.result()
    assert(callback and callback.result=='SPENT' and callback.reason=='resisted')
    assert(f.adds==0 and #f.xp==0 and f.aiStarts==0)
    local message=single(f,'RESULT | source=requiem:illusion:diagnostic-resisted')
    assert(message:find('| spell='..fear,1,true) and message:find('| victim='..case.recordId,1,true))
    assert(message:find('| result=SPENT',1,true) and message:find('| reason=resisted',1,true))
    near(numberField(message,'rawPower'),10)
    near(numberField(message,'effectivePower'),10*(1-case.resistance/100))
    near(numberField(message,'targetLevel'),case.level)
    local before=#f.messages
    f.cast(10,'requiem:illusion:diagnostic-resisted')
    assert(#f.messages==before and #matching(f,'RESULT | source=requiem:illusion:diagnostic-resisted')==1,
        'repeated consumed source must not repeat result diagnostics')
    assert(f.adds==0 and #f.xp==0);f.close()
end

local f=fixture()
f.packages={{type='Combat',target=f.player}}
f.cast(10,'requiem:illusion:diagnostic-combat')
assert(f.result().result=='APPLIED','combat legality must not prevent Fear effect')
local message=single(f,'CRIME_ELIGIBILITY | source=requiem:illusion:diagnostic-combat')
assert(message:find('| eligible=false',1,true) and message:find('| reason=existing-combat',1,true))
assert(f.owner.engineHandlers.onSave().state.crimeEligible==false)
f.step(.1)
local confirmations=0
for _,event in ipairs(f.globals) do
    if event.event=='RequiemIllusionCrimeConfirmed' then
        confirmations=confirmations+1;assert(event.data.eligible==false)
    end
end
assert(confirmations==1 and f.aiStarts==0)
f.close()

-- The same bridge supplies one explicit refusal reason for each existing gate.
for _,case in ipairs({{reason='peaceful'}, {reason='existing-combat',package='Combat'},
    {reason='existing-pursue',package='Pursue'}, {reason='werewolf',werewolf=true},
    {reason='hostile-fight',fight=90}, {reason='unavailable-ai',noAI=true},
    {reason='invalid-victim',dead=true}}) do
    f=fixture();f.victim.werewolf=case.werewolf;f.victim.dead=case.dead
    if case.package then f.packages={{type=case.package,target=f.player}} end
    if case.fight then f.victim.fight.base=case.fight end
    if case.noAI then f.interfaces.AI=nil end
    local eligible,reason=require('scripts.Requiem.illusion_crime_actor').eligibleVictim(f.player)
    assert(eligible==(case.reason=='peaceful') and reason==case.reason,
        'unexpected legality diagnostic '..tostring(reason)..' for '..case.reason)
    f.close()
end

f=fixture()
f.cast(10,'requiem:illusion:diagnostic-origin');f.step(.1)
assert(f.aiStarts==1 and f.owner.engineHandlers.onSave().state.crimeEligible)
f.cast(10,'requiem:illusion:diagnostic-refresh')
message=single(f,'CRIME_ELIGIBILITY | source=requiem:illusion:diagnostic-refresh')
assert(message:find('| eligible=true',1,true) and message:find('| reason=active-fear-origin',1,true))
single(f,'RESULT | source=requiem:illusion:diagnostic-refresh')
local before=#f.messages
f.cast(10,'requiem:illusion:diagnostic-refresh')
assert(#f.messages==before,'refresh source duplicate must remain silent')
f.close()

-- Reproduce the reported full pipeline sequence, retaining the user's rule:
-- after unseen Fear expires, ANY remaining Combat still exempts the next cast.
-- Adding a positive independent witness does not override existing hostility.
source=read('tools/test_illusion_fear_crime.lua')
prefix=assert(source:match('^(.-)\n%-%- Victim%-only'))
local crimeFixture=assert(loadstring(prefix..'\nreturn fixture'))()
f=crimeFixture()
f.messages={}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return true end,
    print=function(value)f.messages[#f.messages+1]=value end}
package.loaded['openmw.self']=f.victim
package.loaded['openmw.interfaces']=f.victimInterfaces
package.loaded['scripts.Requiem.illusion_crime_actor']=nil
f.owner=dofile('scripts/Requiem/illusion_control_actor.lua')
f.victimInterfaces.RequiemIllusionControl=f.owner.interface
f.owner.engineHandlers.onInit();f.messages={}
f.release(false,'unseen-first');f.tick(.01)
assert(f.result().result=='APPLIED' and f.owner.interface.isFeared())
assert(f.owner.engineHandlers.onSave().state.crimeEligible and #f.crimes==0 and f.aiStarts==1)
f.tick(31)
assert(not f.owner.interface.isControlled() and f.owner.engineHandlers.onSave().state==nil)
assert(#f.packages==1 and f.packages[1].type=='Combat' and f.packages[1].target==f.player)
local witness=f.addActor('visible-guard-after-expiry')
assert(witness.visible and #f.crimes==0)
f.release(false,'seen-after-expiry');f.tick(.01)
assert(f.result().result=='APPLIED' and f.owner.interface.isFeared())
assert(not f.owner.engineHandlers.onSave().state.crimeEligible and #f.crimes==0 and f.aiStarts==1)
message=single(f,'CRIME_ELIGIBILITY | source=requiem:illusion:2')
assert(message:find('| eligible=false',1,true) and message:find('| reason=existing-combat',1,true))
local testimony=false
for _,event in ipairs(f.globals) do
    if event.event=='RequiemIllusionCrimeWitness' and event.data.sourceId=='requiem:illusion:2'
        and event.data.actor==witness and event.data.candidate==true then testimony=true end
end
assert(testimony,'new independent witness must actually supply positive testimony')
f.tick(3);assert(#f.crimes==0,'existing Combat remains exempt despite successful witnessed Fear')
f.close()

-- Debug settings suppress diagnostics while preserving the real callback.
f=fixture({debugEnabled=false});f.victim.level.current=20
f.cast();assert(f.result().result=='SPENT' and f.result().reason=='resisted' and #f.messages==0)
f.close()
-- These additions belong to Fear only; Calm keeps its existing output contract.
f=fixture({spellId=calm});f.victim.level.current=20
f.cast();assert(f.result().result=='SPENT' and f.result().reason=='resisted')
assert(#matching(f,'RESULT |')==0 and #matching(f,'CRIME_ELIGIBILITY |')==0)
f.close()
report('PASS: actual Fear diagnostics, guard/Dralas thresholds, reported expiry/Combat/witness sequence, debug/Calm gates and source dedup')
