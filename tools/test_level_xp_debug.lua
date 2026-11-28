-- Actual progression/public interface plus the native-sleep/perk-menu bridge.
-- Engine stats and initialized character state are independent fixtures.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=read('scripts/Requiem/leveling.lua')
local function section(first,last)
    local a=assert(source:find(first,1,true));local b=assert(source:find(last,a+#first,true))
    return source:sub(a,b-1)
end
local balance=require('scripts.Requiem.balance_config')
local attrs={'strength','intelligence','willpower','agility','speed','endurance','personality'}
local program=table.concat({
    'local stateData=INITIAL_STATE\n',
    section('local function deepCopy(', 'local l10n ='),
    section('local function skillXpRequirement(', 'local function suppressVanillaLevelUpContributions('),
    section('local function spendAttributePoints(', 'local function getSkillProgress('),
    section('local function resetRuntimeFlags(', 'local function onUpdate('),
    section('local function debugAddLevelXp(', '\nreturn {\n    interfaceName'),
    '\nreturn {interface=interface,onSave=onSave,onLoad=onLoad,awardHistorical=awardHistoricalSkillLevels}\n',
})
local function fixture()
    local initial={schemaVersion=1,characterLevel=1,levelXp=0,pendingAttributePoints=0,pendingResourceChoices=0,
        classProfileConfirmed=true,highestEverSkills={alchemy=100},virtualSkills={onehanded={base=100,progress=0}}}
    local actor={alchemy={base=100,progress=.25}}
    local level={current=1,progress=0,skillIncreasesForAttribute={},skillIncreasesForSpecialization={}}
    local Actor={stats={attributes={},level=function()return level end}}
    for _,id in ipairs(attrs)do
        local stat={base=40};Actor.stats.attributes[id]=function()return stat end
    end
    local messages={}
    local env={balance=balance,points=100,INITIAL_STATE=initial,Actor=Actor,self=actor,ATTRIBUTE_IDS=attrs,SKILL_CAP=100,DEBUG=false,DEBUG_LOGGING=false,
        LEVEL_XP_CURVE_MULT=balance.leveling.levelXp.curveMultiplier,LEVEL_XP_BASE=balance.leveling.levelXp.base,
        LEVEL_XP_PER_LEVEL=balance.leveling.levelXp.perLevel,ATTRIBUTE_POINTS_PER_LEVEL=balance.leveling.attributePointsPerLevel,
        RESOURCE_CHOICES_PER_LEVEL=balance.leveling.resourceChoicesPerLevel,RESOURCE_POINTS_PER_INVESTMENT=balance.leveling.resourcePointsPerInvestment,
        clamp=function(v,a,b)return math.max(a,math.min(b,v))end,l10n=function(k)return k end,
        ui={showMessage=function(k)messages[#messages+1]=k end},canInitialize=true,
        getClassProfile=function()return {majorSkills={},minorSkills={},favoredAttributes={}}end,
        copyArray=function(t)local r={};for i,v in ipairs(t)do r[i]=v end;return r end,
        resourceTargets=function()return 100,100,100 end,getInvestment=function()return 0 end,
        requiemDebugEnabled=function()return false end}
    env.initializeState=function()return env.canInitialize end
    env.applyResourceFormulas=function()end
    env.I={RequiemPerks={grantPerkPoints=function(amount)env.points=env.points+amount;return amount,env.points end}}
    local chunk=assert(loadstring(program));setfenv(chunk,setmetatable(env,{__index=_G}))
    local host=chunk()
    return host,host.interface,env,actor,level,messages,initial
end
local host,api,env,actor,level,messages,initial=fixture()
assert(api.version==13 and type(api.debugAddLevelXp)=='function')
env.canInitialize=false;assert(api.debugAddLevelXp()==false);assert(initial.levelXp==0)
env.canInitialize=true;initial.classProfileConfirmed=false
assert(api.debugAddLevelXp()==false);initial.classProfileConfirmed=true
for _,bad in ipairs({-1,math.huge,-math.huge,0/0,'bad',false,{}})do
    assert(api.debugAddLevelXp(bad)==false)
end
assert(initial.levelXp==0 and #messages==0)
local ok,added,total,required=api.debugAddLevelXp(25.5)
assert(ok and added==25.5 and total==25.5 and required==150)
assert(not api.getState().levelReady and level.progress==1)
assert(api.commitReadyCharacterLevel()==false)
ok,added,total=api.debugAddLevelXp()
assert(ok and added==124.5 and total==150 and api.getState().levelReady and level.progress==10)
assert(#messages==1 and messages[1]=='LevelReadySleep')
ok,added=api.debugAddLevelXp();assert(ok and added==0 and #messages==1)
assert(api.getState().characterLevel==1 and api.getState().pendingAttributePoints==0)
assert(initial.highestEverSkills.alchemy==100 and initial.virtualSkills.onehanded.base==100)
assert(actor.alchemy.base==100 and actor.alchemy.progress==.25)
host.awardHistorical('alchemy',5,100,'model-lowered-skill')
assert(api.getState().levelXp==150,'test helper disabled historical-maximum protection')
local saved=host.onSave();assert(saved.levelingState.levelXp==150)
host.onLoad(saved);saved.levelingState.levelXp=999
assert(api.getState().levelXp==150,'current save was not copied')
local perkOwner=env.I.RequiemPerks;env.I.RequiemPerks=nil
assert(api.commitReadyCharacterLevel()==false and api.getState().characterLevel==1)
env.I.RequiemPerks=perkOwner
assert(api.commitReadyCharacterLevel() and env.points==101)
local state=api.getState()
assert(state.characterLevel==2 and state.levelXp==0 and state.pendingAttributePoints==2 and state.pendingResourceChoices==1)
assert(api.debugAddLevelXp('500'))
assert(api.commitReadyCharacterLevel()==false,'unspent reward transaction duplicated')
host.onLoad(host.onSave());state=api.getState()
assert(state.characterLevel==2 and state.levelXp==500 and state.pendingAttributePoints==2 and state.pendingResourceChoices==1)
assert(env.points==101,'load or blocked commit awarded a duplicate point')
report('PASS: debug XP validation/top-up, immediate native readiness, no skill/history mutation, one reward transaction and current-save round trip')

-- Incomplete/invalid/stale selections must leave the entire reward untouched.
assert(api.applyLevelRewards({strength=1,luck=1},{health=1},2)==false, 'Retired Luck is rejected by the owner, not only hidden in the renderer')
local pendingSave=host.onSave()
for _,draft in ipairs({{{strength=2},{health=1}},{{strength=1}, {health=1}},
    {{strength=1,personality=1},{health=1,magicka=1}},{{strength=1,personality=1},{invalid=1}},
    {{strength=1,invalid=1},{health=1}},{{strength=1.5,personality=.5},{health=1}}})do
    assert(api.applyLevelRewards(draft[1],draft[2],2)==false)
    assert(api.getState().pendingAttributePoints==2 and env.Actor.stats.attributes.strength(actor).base==40)
end
assert(api.applyLevelRewards({strength=1,personality=1},{health=1},1)==false)
assert(api.applyLevelRewards({strength=1,personality=1},{health=1},2))
assert(api.getState().characterLevel==3 and api.getState().levelXp==312.5 and env.points==102)
assert(api.getState().pendingAttributePoints==2 and api.getState().pendingResourceChoices==1,
    'One confirmation prepares exactly the next level, never a multi-level reward pool')
assert(env.Actor.stats.attributes.strength(actor).base==41 and env.Actor.stats.attributes.personality(actor).base==41)
assert(host.onSave().levelingState.healthInvestments==1)
assert(api.applyLevelRewards({strength=1,personality=1},{health=1},2)==false,'old-level draft spent a later reward')
assert(api.commitReadyCharacterLevel()==false and env.points==102)
host.onLoad(host.onSave())
assert(api.getState().characterLevel==3 and api.getState().pendingAttributePoints==2 and env.points==102)
assert(api.applyLevelRewards({strength=1,personality=1},{fatigue=1},3))
assert(api.getState().characterLevel==4 and api.getState().levelXp==87.5 and env.points==103)
assert(api.getState().pendingAttributePoints==2 and api.getState().pendingResourceChoices==1)
assert(api.applyLevelRewards({strength=1,personality=1},{health=1},4))
assert(api.getState().pendingAttributePoints==0 and api.getState().pendingResourceChoices==0)
assert(env.Actor.stats.attributes.strength(actor).base==43 and env.Actor.stats.attributes.personality(actor).base==43,
    'A stat can gain +1 again on each separate level, never +2 in a single window')
assert(host.onSave().levelingState.healthInvestments==2 and host.onSave().levelingState.fatigueInvestments==1)
assert(api.getState().characterLevel==4 and api.getState().levelXp==87.5 and env.points==103)
assert(api.applyLevelRewards({strength=1,personality=1},{health=1},4)==false and api.commitReadyCharacterLevel()==false)
local h2,a2,e2,_,_,_,initial2=fixture()
a2.debugAddLevelXp(340)
assert(not a2.applyLevelRewards({strength=1,personality=1},{health=1},1) and e2.points==100,
    'Ready XP alone cannot start the sequence without the first sleep/debug commit')
assert(a2.commitReadyCharacterLevel())
assert(a2.applyLevelRewards({strength=1,personality=1},{health=1},2))
assert(a2.getState().characterLevel==3 and e2.points==102)
assert(a2.applyLevelRewards({strength=1,personality=1},{health=1},3))
assert(a2.getState().levelXp==2.5 and a2.getState().pendingAttributePoints==0 and e2.points==102)
initial2.pendingAttributePoints=4;initial2.pendingResourceChoices=2
assert(not a2.applyLevelRewards({strength=2,personality=2},{health=2},3), 'Aggregated level rewards must not be accepted')
report('PASS: sequential one-level rewards after sleep/debug commit, one point per level, strict +1, stale drafts, surplus XP and mid-sequence current-save resume')

-- Both native sleep and explicit commit hand off to the sole perk window.
local function uiFixture(readOnly)
    local h,a,e,p,ls=fixture();local mode,show,opened,opens=nil,nil,false,0
    local windows={LevelUpDialog='LevelUpDialog',Inventory='Inventory'}
    if readOnly then
        -- util.makeStrictReadOnly exports userdata. OpenMW's sandbox pairs
        -- supports its __pairs iterator; stock LuaJIT's pairs does not.
        local values=windows;windows=newproxy(true)
        local mt=getmetatable(windows)
        mt.__index=function(_,key)return assert(values[key],'Unknown WINDOW: '..key)end
        mt.__newindex=function()error('Read-only WINDOW')end
        mt.__pairs=function()return pairs(values)end
        assert(type(windows)=='userdata')
    end
    local nativeDisabled=false
    local interfaces={RequiemLeveling=a,UI={WINDOW=windows,
        registerWindow=function(window,callback)
            assert(window=='LevelUpDialog');show=callback;nativeDisabled=true
        end,getMode=function()return mode end,
        removeMode=function(value)if mode==value then mode=nil end end}}
    interfaces.RequiemPerkMenu={isOpen=function()return opened end,show=function()
        assert(mode==nil);opened=true;opens=opens+1;mode='Interface';return true
    end}
    package.loaded['openmw.interfaces']=interfaces
    package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
    local function enginePairs(value)
        local mt=getmetatable(value)
        if mt and mt.__pairs then return mt.__pairs(value)end
        return pairs(value)
    end
    local chunk=assert(loadfile('scripts/Requiem/levelup_ui.lua'))
    setfenv(chunk,setmetatable({pairs=enginePairs},{__index=_G}))
    local bridge=chunk()
    assert(nativeDisabled and show,'Register the vanilla replacement during startup, before the first sleep/frame')
    local function tick()for _=1,20 do bridge.engineHandlers.onUpdate(.2)end end
    tick();assert(opens==0)
    a.debugAddLevelXp();tick();assert(opens==0 and ls.progress==10 and e.points==100)
    return a,tick,function()mode='LevelUp';show()end,
        function()return opened,mode,opens end,
        function(value)mode=value;if not value then opened=false end end,bridge,e
end
for _,readOnly in ipairs({true,false})do
for _,sleep in ipairs({true,false})do
    local a,tick,nativeSleep,view,setMode,bridge,e=uiFixture(readOnly)
    if sleep then
        nativeSleep()
        assert(e.points==100 and select(3,view())==0,'The native callback must only queue the handoff')
        bridge.engineHandlers.onUpdate(1/60)
        assert(select(3,view())==1 and e.points==101,'Registered handoff must bypass the .20s fallback delay')
    else
        setMode('Console');assert(a.commitReadyCharacterLevel());tick();assert(select(3,view())==0)
        setMode(nil)
    end
    tick()
    local opened,mode,opens=view()
    assert(opened and mode=='Interface' and opens==1 and e.points==101)
    assert(a.getState().characterLevel==2 and a.getState().pendingAttributePoints==2)
    setMode(nil);tick();assert(select(3,view())==1,'closing pending rewards caused a forced reopen loop')
    bridge.engineHandlers.onLoad();tick();assert(select(3,view())==2 and e.points==101)
end
end
report('PASS: table/read-only userdata startup override, first-frame sleep handoff, explicit commit waits for menu close, no forced reopen or duplicate points on current load')
