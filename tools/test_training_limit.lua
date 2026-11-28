-- Actual progression callback + current-save owner; native purchase UI is
-- covered separately by the dialogue service entry-gate fixture.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=read('scripts/Requiem/leveling.lua')
local function section(first,last)
    local a=assert(source:find(first,1,true));local b=assert(source:find(last,a+#first,true))
    return source:sub(a,b-1)
end
local enums={}
for i,key in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand','BluntOneHand',
    'BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand','MarksmanBow',
    'MarksmanCrossbow','MarksmanThrown','Arrow','Bolt'})do enums[key]=i end
local records={}
for _,id in ipairs({'security','destruction','speechcraft'})do records[id]={id=id}end
package.loaded['openmw.core']={stats={Skill={records=records}}}
package.loaded['openmw.types']={Weapon={TYPE=enums}}
package.loaded['scripts.Requiem.skill_model']=nil
local model=require('scripts.Requiem.skill_model')
local program=table.concat({
    'local stateData={}\n',
    section('local function deepCopy(', 'local l10n ='),
    section('local function getCharacterLevel(', 'local function syncDisplayedLevelProgress('),
    section('local function suppressVanillaLevelUpContributions(', 'local function applyVirtualSkillXp('),
    section('local function isGameplayReady(', 'local function onSkillUsed('),
    section('local function onSkillLevelUp(', 'local function normalizeRaceKey('),
    section('local function resetRuntimeFlags(', 'local function onUpdate('),
    '\nreturn {state=state,status=getTrainingStatus,skill=onSkillLevelUp,level=setCharacterLevel,',
    'onInit=onInit,onSave=onSave,onLoad=onLoad}\n',
})

local function fixture(limit)
    local stats={security={base=20,progress=0},destruction={base=20,progress=0},speechcraft={base=20,progress=0},
        onehanded={base=20,progress=0},twohanded={base=22,progress=0},armor={base=20,progress=0},evasion={base=20,progress=0}}
    local level={current=1}
    local fixed,awards={},{}
    local env={self={},balance={leveling={maxTrainingLessonsPerLevel=limit or 5}},SKILL_CAP=100,BOOK_SKILL_XP=20,
        DEBUG_LOGGING=false,skillModel=model,ready=false,
        I={SkillProgression={SKILL_INCREASE_SOURCES={Book='book',Trainer='trainer',Usage='usage',Jail='jail'}}},
        Actor={stats={level=function()return level end}},
        getSkillStat=function(id)return stats[id]end,getBaseSkill=function(id)return stats[id] and stats[id].base end,
        skillXpRequirement=function(base)return 100+base end,
        awardHistoricalSkillLevels=function(id,old,new,why)awards[#awards+1]={id,old,new,why}end,
        applyFixedSkillXp=function(id,amount,why)
            fixed[#fixed+1]={id,amount,why}
            if why:find('trainer',1,true)then stats[id].base=stats[id].base+1 end
        end,
    }
    env.isCharGenFinished=function()return env.ready end
    local chunk=assert(loadstring(program));setfenv(chunk,setmetatable(env,{__index=_G}))
    local host=chunk()
    host.onInit()
    host.state:set('characterLevel',1)
    local function gain(id,origin,increase)
        local options={skillIncreaseValue=increase==nil and 1 or increase,levelUpProgress=1,
            levelUpAttribute='strength',levelUpAttributeIncreaseValue=1,
            levelUpSpecialization='combat',levelUpSpecializationIncreaseValue=1}
        local accepted=host.skill(id,origin,options)
        if accepted~=false and stats[id] then
            stats[id].base=stats[id].base+(tonumber(options.skillIncreaseValue) or 0)
        end
        assert(options.levelUpProgress==nil or not stats[id])
        return accepted,options
    end
    return host,env,stats,gain,awards,fixed
end

local h,e,s,gain,awards,fixed=fixture()
assert(h.status()==nil and gain('security','trainer')==false)
assert(h.onSave().levelingState.trainingLessons==nil,'Unavailable gameplay cannot spend a lesson')
e.ready=true
for _=1,20 do
    local status=h.status();assert(status.level==1 and status.limit==5 and status.used==0 and status.remaining==5)
    status.remaining=0;status.used=999
end
assert(h.onSave().levelingState.trainingLessons==nil,'Opening/cancelling/status reads must be inert')
gain('security','usage');gain('security','book');gain('security','jail',-1)
assert(h.status().used==0,'Usage/books/jail are not paid lessons')

-- All native skills and canonicalized legacy trainer skills share one pool.
assert(gain('security','trainer')~=false)
assert(gain('longblade','trainer')==false and s.onehanded.base==21)
assert(gain('heavyarmor','trainer')==false and s.armor.base==21)
assert(gain('destruction','trainer')~=false)
assert(h.status().used==4 and h.status().remaining==1)
local saved=h.onSave();assert(saved.levelingState.trainingLessons.used==4)
h.onLoad(saved);saved.levelingState.trainingLessons.used=0
assert(h.status().used==4,'Current save must detach and retain the common ledger')
assert(gain('mercantile','trainer')==false and h.status().remaining==0)
local old,oldVirtual=s.security.base,s.onehanded.base
assert(gain('security','trainer')==false and s.security.base==old)
assert(gain('longblade','trainer')==false and s.onehanded.base==oldVirtual)
assert(h.status().used==5,'Blocked extra attempts must not consume/grant another lesson')

-- XP readiness does not refresh, nor does an ordinary native level drift.
h.state:set('levelXp',999999);e.Actor.stats.level().current=9
assert(h.status().level==1 and h.status().remaining==0)
local fullSave=h.onSave();h.onLoad(fullSave);assert(h.status().remaining==0)
h.level(2)
assert(h.status().level==2 and h.status().used==0 and h.status().remaining==5)
gain('security','trainer');assert(h.status().used==1)
h.level(4);assert(h.status().remaining==5,'Skipped levels do not bank unused lessons')
gain('security','trainer');assert(h.status().remaining==4)
h.level(3);assert(h.status().remaining==4,'Lowering level cannot refresh allowance')
gain('security','trainer');h.level(4);assert(h.status().remaining==3)
h.level(5);assert(h.status().remaining==5)

local new,ne=fixture();ne.ready=true
assert(new.status().remaining==5 and new.onSave().levelingState.trainingLessons==nil,'Different character must start fresh')
new.onLoad(h.onSave());assert(new.status().level==5 and new.status().remaining==5)
local limited,le,ls,lg=fixture(2);le.ready=true
lg('security','trainer');lg('destruction','trainer')
assert(limited.status().limit==2 and limited.status().remaining==0 and lg('security','trainer')==false)
-- The event denotes a paid native transaction. If a Requiem skill is capped or
-- disabled afterwards, the lesson still counts; failed native purchase checks
-- never emit the event (same inert path as opening/cancelling above).
local paid,pe,ps,pg=fixture();pe.ready=true
pg('security','trainer',0);assert(paid.status().used==1)
ps.destruction.base=100;assert(pg('destruction','trainer')==false and paid.status().used==2)
assert(pg('athletics','trainer')==false and paid.status().used==3)
assert(pg('handtohand','trainer')==false and paid.status().used==4)
pg('missing','trainer');assert(paid.status().used==5)
assert(pg('athletics','trainer')==false and paid.status().used==5)
assert(source:find('getTrainingStatus = getTrainingStatus',1,true),'Existing owner must expose the read-only status API')
report('PASS: paid Trainer-source allowance including capped/disabled gains, shared native/virtual pool, other-source exclusion, current-save isolation and actual-level refresh without banking')
