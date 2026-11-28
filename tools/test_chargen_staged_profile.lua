-- Exercise the actual leveling owner during native chargen: one saved profile,
-- projected purchase requirements, one paper-stage commit and live tutorial XP.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=read('scripts/Requiem/leveling.lua')
local function section(first,last)
    local a=assert(source:find(first,1,true));local b=assert(source:find(last,a+#first,true));return source:sub(a,b-1)
end
local function copy(value)
    if type(value)~='table' then return value end
    local result={};for k,v in pairs(value)do result[k]=copy(v)end;return result
end
local balance=require('scripts.Requiem.balance_config')
local attrs={'strength','intelligence','willpower','agility','speed','endurance','personality'}
local records={}
for specialization,ids in pairs({combat={'block','armorer','mediumarmor','heavyarmor','bluntweapon','longblade','axe','spear','athletics'},
    magic={'enchant','destruction','alteration','illusion','conjuration','mysticism','restoration','alchemy','unarmored'},
    stealth={'security','sneak','acrobatics','lightarmor','shortblade','marksman','mercantile','speechcraft','handtohand'}})do
    for _,id in ipairs(ids)do local row={id=id,specialization=specialization};records[id]=row;records[#records+1]=row end
end
local weaponTypes={}
for i,id in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand','BluntOneHand','BluntTwoClose','BluntTwoWide',
    'SpearTwoWide','AxeOneHand','AxeTwoHand','MarksmanBow','MarksmanCrossbow','MarksmanThrown','Arrow','Bolt'})do weaponTypes[id]=i end
package.loaded['openmw.types']={Weapon={TYPE=weaponTypes}}
package.loaded['openmw.core']={stats={Skill={records=records}}}
local skills=require('scripts.Requiem.skill_model')
local program=table.concat({
    'local initializedThisContext=false; local stateData={}\n',
    section('local function deepCopy(', 'local l10n ='),
    section('local function clamp(', 'local function getEngineClassRecord('),
    section('local function skillXpRequirement(', 'local function isCharGenFinished('),
    section('local function isGameplayReady(', 'local function normalizeRaceKey('),
    section('local function initializeState(', 'local function getRaceRecord('),
    section('local function getRaceRecord(', 'local function setTemporaryChargenClassProfile('),
    section('local function getStateSnapshot(', 'local function onConvertedContactSkillUse('),
    section('local function resetRuntimeFlags(', 'local function onUpdate('),
    section('local interface = {', '\nreturn {\n    interfaceName'),
    '\nreturn {api=interface,onSave=onSave,onLoad=onLoad,state=state,initialize=initializeState,onSkillUsed=onSkillUsed,onSkillLevelUp=onSkillLevelUp}\n',
})
local function fixture()
    local nativeWrites=0
    local nativeFault={enabled=false}
    local function nativeStat(values)
        return setmetatable({}, {__index=values,__newindex=function(_,key,value)
            if nativeFault.enabled then error('fixture native write rejected')end
            nativeWrites=nativeWrites+1;values[key]=value
        end})
    end
    local actorSkills,actorAttrs={},{}
    for _,row in ipairs(records)do actorSkills[row.id]=nativeStat{base=99,progress=.75}end
    for _,id in ipairs(attrs)do actorAttrs[id]=nativeStat{base=77}end
    local level=nativeStat{current=8,progress=5}
    local race={attributes={},skills={security=10,shortblade=15}}
    for _,id in ipairs(attrs)do race.attributes[id]={male=40,female=40}end
    local permissions={inventory=false,papers=0}
    local Actor={stats={attributes={},level=function()return level end},inventory=function()
        return {countOf=function(_,id)assert(id=='chargen statssheet');return permissions.papers end}
    end}
    local NPC={record=function()return {race='fixture',isMale=true}end,races={records={fixture=race}},stats={skills={}}}
    for id in pairs(actorAttrs)do Actor.stats.attributes[id]=function()return actorAttrs[id]end end
    for id in pairs(actorSkills)do NPC.stats.skills[id]=function()return actorSkills[id]end end
    local env={self={sendEvent=function()end},Actor=Actor,NPC=NPC,core={stats={Skill={records=records}}},skillModel=skills,
        ATTRIBUTE_IDS=attrs,SKILL_CAP=100,CLASS_MAJOR_COUNT=balance.chargen.class.majorSkillCount,
        CLASS_MINOR_COUNT=balance.chargen.class.minorSkillCount,CLASS_FAVORED_COUNT=balance.chargen.class.favoredAttributeCount,
        STARTING_SKILL_BASE=balance.chargen.skills.base,STARTING_MAJOR_BONUS=balance.chargen.skills.majorBonus,
        STARTING_MINOR_BONUS=balance.chargen.skills.minorBonus,STARTING_SPECIALIZATION_BONUS=balance.chargen.skills.specializationBonus,
        STARTING_FAVORED_ATTRIBUTE_BONUS=balance.chargen.favoredAttributeBonus,STATE_SCHEMA_VERSION=1,
        DEBUG=false,DEBUG_LOGGING=false,BOOK_SKILL_XP=20,finished=false,nativeFault=nativeFault,
        allSkillIds=function()return skills.activeIds()end,
        LEVEL_XP_CURVE_MULT=balance.leveling.levelXp.curveMultiplier,LEVEL_XP_BASE=balance.leveling.levelXp.base,
        LEVEL_XP_PER_LEVEL=balance.leveling.levelXp.perLevel,
        STARTING_RESOURCE_STATE_KEYS={health='startingHealthBase',magicka='startingMagickaBase',fatigue='startingFatigueBase'},
        startingResourceBasesFromAttributes=function(a)return {health=a.endurance,magicka=a.intelligence,fatigue=a.strength}end,
        getLearningMultiplier=function()return 1,'Major','combat','combat' end,
        getInvestment=function()return 0 end,clearVanillaLevelContributions=function()end,
        syncDisplayedLevelProgress=function()end,applyResourceFormulas=function()end,
        ensureSkillModelMigration=function()end,setCharacterLevel=function()end,
        reportExistingSkillOverflow=function()end,getDefaultClassProfile=function()error('Native placeholder class must not seed state')end,
        ui={showMessage=function()end},l10n=function(k)return k end,
        I={UI={WINDOW={Inventory='Inventory'},getWindowsForMode=function()return {Inventory=permissions.inventory}end},
            SkillProgression={getSkillProgressRequirement=function()return 100 end,
                SKILL_USE_TYPES={},SKILL_INCREASE_SOURCES={Book='Book',Trainer='Trainer'}}}}
    env.isCharGenFinished=function()return env.finished end
    local chunk=assert(loadstring(program));setfenv(chunk,setmetatable(env,{__index=_G}));local host=chunk()
    env.getClassProfile=function()
        return {majorSkills=host.state:getCopy('majorSkills'),minorSkills=host.state:getCopy('minorSkills'),
            favoredAttributes=host.state:getCopy('favoredAttributes'),specialization=host.state:get('specialization'),className=host.state:get('className')}
    end
    env.getCharacterLevel=function()return host.state:get('characterLevel')end
    env.resourceTargets=function()return host.state:get('startingHealthBase'),host.state:get('startingMagickaBase'),host.state:get('startingFatigueBase')end
    env.saveHighestEverSkills=function(values)host.state:set('highestEverSkills',values)end
    env.currentBaseAttributes=function()local r={};for id,stat in pairs(actorAttrs)do r[id]=stat.base end;return r end
    return host,env,function()return nativeWrites end,actorSkills,actorAttrs,permissions
end
local h,e,w,native,attributes,permissions=fixture();local api=h.api
local major={'onehanded','armorer','block'};local minor={'twohanded'};local favored={'strength','intelligence'}
assert(api.version==13 and type(api.stageClassProfile)=='function')
assert(type(api.isGameplayReady)=='function' and type(api.finalizeStartingProfileAtPapers)=='function')
assert(not api.isGameplayReady() and not api.finalizeStartingProfileAtPapers())
assert(api.getState()==nil and api.getSkillBase('security')==nil and not h.initialize())
assert(not api.stageClassProfile({},minor,'combat',favored,'Test'))
assert(not api.stageClassProfile(major,minor,'combat',{'strength','luck'},'Test'),
    'The profile owner must reject retired Luck, even when a caller bypasses the menu')
assert(h.state:get('schemaVersion')==nil and w()==0,'Invalid draft must be inert')
assert(api.stageClassProfile(major,minor,'combat',favored,'Test'))
local staged=assert(api.getState())
assert(staged.classProfileConfirmed and not staged.startingStatsApplied and staged.characterLevel==1)
assert(staged.className=='Test' and staged.pendingAttributePoints==0 and staged.levelXp==0)
assert(api.getSkillBase('security')==15 and api.getSkillBase('onehanded')==45,
    'Early perk requirements use chosen Requiem class, not native placeholder99')
assert(api.getSkillProgress('onehanded').base==45 and api.getSkillProgress('security').progress==0)
assert(not h.initialize() and not api.addSkillXp('security',10) and not api.addSkillUseXp('security',10),
    'Ordinary initialization and XP must stay unavailable before taking papers')
local use={skillGain=1,useType=0};assert(h.onSkillUsed('security',use)==false and use.skillGain==1)
local increase={skillIncreaseValue=1,levelUpProgress=1}
assert(h.onSkillLevelUp('security','Trainer',increase)==false and increase.levelUpProgress==nil)
assert(not api.setClassProfile(major,minor,'combat',favored,true,'Test'))
assert(w()==0 and native.security.base==99 and attributes.strength.base==77,
    'Staging/read interfaces must not rewrite native stats, level, progress or mirrors')
local saved=h.onSave();saved.levelingState.className='Detached';assert(api.getState().className=='Test')
saved=h.onSave();h.onLoad(saved);saved.levelingState.majorSkills[1]='security'
assert(api.getState().majorSkills[1]=='onehanded' and api.getSkillBase('security')==15 and w()==0,
    'Current-stage save/load retains a detached confirmed profile without native initialization')
assert(api.stageClassProfile({'security','armorer','block'},minor,'stealth',favored,'Changed'))
assert(api.getSkillBase('security')==40 and api.getState().className=='Changed' and w()==0)

-- Merely reading/activating the paper unlocks Inventory, but is not pickup.
permissions.inventory=true
assert(not api.finalizeStartingProfileAtPapers() and not api.isGameplayReady() and w()==0)
permissions.inventory=false;permissions.papers=1
assert(not api.finalizeStartingProfileAtPapers() and not api.isGameplayReady() and w()==0)
permissions.inventory=true
local resourceApplies=0
e.applyResourceFormulas=function()
    resourceApplies=resourceApplies+1
    assert(not api.isGameplayReady(),'The paper marker must follow the complete resource write')
end
assert(api.finalizeStartingProfileAtPapers() and not e.finished)
assert(api.isGameplayReady() and resourceApplies==1)
e.applyResourceFormulas=function()resourceApplies=resourceApplies+1 end
assert(api.getState().startingStatsApplied and native.security.base==40 and attributes.strength.base==45)
assert(api.isGameplayReady() and api.getSkillBase('security')==40 and api.getState().levelXp==0)
assert(h.initialize() and not api.stageClassProfile(major,minor,'combat',favored,'Late'))
local committedWrites=w()
assert(api.finalizeStartingProfileAtPapers() and w()==committedWrites,
    'Repeated paper confirmation must not reapply stats')

-- Both native handlers and public gameplay awards become available now, while
-- CharGenState still describes the interior tutorial. The initial values stop
-- masking actual progress in the read interfaces.
use={skillGain=1,useType=0};assert(h.onSkillUsed('security',use)~=false and use.skillGain==2.5)
assert(api.addSkillUseXp('security',40,'tutorial-lock'))
assert(native.security.base==41 and api.getState().levelXp==41)
assert(api.addSkillXp('onehanded',25) and api.getSkillBase('onehanded')==21)
assert(api.getSkillProgress('onehanded').base==21 and api.getSkillProgress('onehanded').progress>0,
    'After paper commit, saved live skill progress replaces the projected initial skill')
local book={skillIncreaseValue=1,levelUpProgress=1}
assert(h.onSkillLevelUp('security','Book',book)==false and native.security.progress>0)
assert(book.levelUpProgress==nil)
local earned=api.getState().levelXp
assert(earned>41 and h.onSave().levelingState.highestEverSkills.security==41)

-- Paper removal and a current-save round trip retain the same readiness and
-- earned progress; exterior completion is only the native tutorial boundary.
permissions.papers=0;permissions.inventory=false
local liveBase,liveProgress=native.security.base,native.security.progress
local strength=attributes.strength.base
local savedLive=h.onSave()
h.onLoad(savedLive)
local beforeReadyRead=w();assert(api.isGameplayReady() and w()==beforeReadyRead,
    'Readiness after load must not perform native stat initialization')
assert(api.getState().levelXp==earned and api.getSkillBase('security')==liveBase)
assert(native.security.progress==liveProgress and attributes.strength.base==strength)
assert(api.finalizeStartingProfileAtPapers() and api.getState().levelXp==earned)
local beforeExit=w();e.finished=true
assert(h.initialize() and api.finalizeStartingProfileAtPapers())
assert(w()==beforeExit and native.security.base==liveBase and native.security.progress==liveProgress)
assert(api.getState().levelXp==earned and attributes.strength.base==strength)
assert(not api.stageClassProfile(major,minor,'combat',favored,'Late'))

-- A failed resource/native setter must never publish readiness. Retry uses
-- the same stored profile, with no chance to earn XP between partial writes.
local failed,fe,fw,fn,fa,fp=fixture()
assert(failed.api.stageClassProfile(major,minor,'combat',favored,'Retry'))
fp.inventory=true;fp.papers=1
failed.state:set('majorSkills',{})
assert(not failed.api.finalizeStartingProfileAtPapers() and fw()==0,
    'A damaged confirmed draft must not fall back to the native placeholder class')
assert(failed.api.stageClassProfile(major,minor,'combat',favored,'Retry'))
fe.nativeFault.enabled=true
local applied,err=failed.api.finalizeStartingProfileAtPapers()
assert(not applied and tostring(err):find('fixture native write rejected',1,true) and fw()==0)
assert(not failed.api.isGameplayReady() and not failed.state:get('startingStatsApplied'))
fe.nativeFault.enabled=false
fe.applyResourceFormulas=function()error('fixture resource write rejected')end
applied,err=failed.api.finalizeStartingProfileAtPapers()
assert(not applied and tostring(err):find('fixture resource write rejected',1,true))
assert(not failed.api.isGameplayReady() and not failed.state:get('startingStatsApplied'))
assert(not failed.api.addSkillXp('security',100) and not failed.initialize())
fe.applyResourceFormulas=function()assert(not failed.api.isGameplayReady())end
assert(failed.api.finalizeStartingProfileAtPapers() and failed.api.isGameplayReady())
fe.applyResourceFormulas=function()end
assert(fn.security.base==15 and fa.strength.base==45 and failed.api.getState().levelXp==0)
report('PASS actual leveling staged profile: inert previews, actual-paper commit once, native/public tutorial XP, saved readiness/live progress, failure retry and no exterior reset')
