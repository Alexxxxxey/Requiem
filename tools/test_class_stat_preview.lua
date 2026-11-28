-- Actual leveling preview/application functions with independent actor/race state.
-- No OpenMW renderer is exercised; previews must never write actor/progression data.
local function read(path)
    local file=assert(io.open(path));local value=file:read('*a');file:close();return value
end
local source=read('scripts/Requiem/leveling.lua')
local function section(first,last)
    local a=assert(source:find(first,1,true));local b=assert(source:find(last,a+#first,true))
    return source:sub(a,b-1)
end
local function copy(value)
    if type(value)~='table' then return value end
    local out={};for key,item in pairs(value)do out[key]=copy(item)end;return out
end
local function equal(actual,expected)
    if type(actual)~='table' or type(expected)~='table' then assert(actual==expected);return end
    for key,value in pairs(expected)do equal(actual[key],value)end
    for key in pairs(actual)do assert(expected[key]~=nil,'Unexpected field '..tostring(key))end
end
local balance=require('scripts.Requiem.balance_config')
local attrs={'strength','intelligence','willpower','agility','speed','endurance','personality'}
local groups={
    combat={'block','armorer','mediumarmor','heavyarmor','bluntweapon','longblade','axe','spear','athletics'},
    magic={'enchant','destruction','alteration','illusion','conjuration','mysticism','restoration','alchemy','unarmored'},
    stealth={'security','sneak','acrobatics','lightarmor','shortblade','marksman','mercantile','speechcraft','handtohand'},
}
local records={}
for specialization,ids in pairs(groups)do for _,id in ipairs(ids)do
    local record={id=id,specialization=specialization}
    records[#records+1]=record;records[id]=record
end end
local weaponTypes={}
for index,name in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand','BluntOneHand',
    'BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand',
    'MarksmanBow','MarksmanCrossbow','MarksmanThrown','Arrow','Bolt'})do weaponTypes[name]=index end
package.loaded['openmw.types']={Weapon={TYPE=weaponTypes}}
package.loaded['openmw.core']={stats={Skill={records=records}}}
local skillModel=require('scripts.Requiem.skill_model')
assert(#skillModel.activeIds()==19)
local program=table.concat({
    section('local function clamp(', 'local function getEngineClassRecord('),
    section('local function getRaceRecord(', 'local function setClassProfile('),
    section('local interface = {', '\nreturn {\n    interfaceName'),
    '\nreturn {api=interface,apply=applyStartingClassStats}\n',
})
local function fixture()
    local stateData={virtualSkills={}}
    local writes,initializeCalls=0,0
    local actorSkills,actorAttributes={},{}
    local level={current=7}
    local race={attributes={},skills={shortblade=15,longblade=10,axe=9,bluntweapon=7,spear=3,
        lightarmor=7,unarmored=12,mediumarmor=8,heavyarmor=13,armorer=6,alchemy=10,marksman=8}}
    for index,id in ipairs(attrs)do
        race.attributes[id]={male=30+index,female=45+index}
        actorAttributes[id]={base=100+index}
    end
    for _,record in ipairs(records)do actorSkills[record.id]={base=123.5,progress=.75}end
    for id in pairs(skillModel.virtual)do stateData.virtualSkills[id]={base=77,progress=.25}end
    local npcRecord={race='fixture',isMale=true}
    local Actor={stats={attributes={},level=function()return level end}}
    local NPC={record=function()return npcRecord end,races={records={fixture=race}},stats={skills={}}}
    for _,id in ipairs(attrs)do Actor.stats.attributes[id]=function()return actorAttributes[id]end end
    for id in pairs(actorSkills)do NPC.stats.skills[id]=function()return actorSkills[id]end end
    local state={get=function(_,key)return stateData[key]end,
        getCopy=function(_,key)return copy(stateData[key])end,
        set=function(_,key,value)writes=writes+1;stateData[key]=copy(value)end}
    local env={self={},Actor=Actor,NPC=NPC,core={stats={Skill={records=records}}},skillModel=skillModel,
        state=state,ATTRIBUTE_IDS=attrs,SKILL_CAP=balance.leveling.skillCap,
        STARTING_SKILL_BASE=balance.chargen.skills.base,STARTING_MAJOR_BONUS=balance.chargen.skills.majorBonus,
        STARTING_MINOR_BONUS=balance.chargen.skills.minorBonus,
        STARTING_SPECIALIZATION_BONUS=balance.chargen.skills.specializationBonus,
        STARTING_FAVORED_ATTRIBUTE_BONUS=balance.chargen.favoredAttributeBonus,
        DEBUG_LOGGING=false,
        initializeState=function()initializeCalls=initializeCalls+1;return false end,
        saveHighestEverSkills=function(values)state:set('highestEverSkills',values)end,
        currentBaseAttributes=function()
            local values={};for id,stat in pairs(actorAttributes)do values[id]=stat.base end;return values
        end,
        startingResourceBasesFromAttributes=function(values)
            return {health=values.endurance,magicka=values.intelligence,fatigue=values.strength}
        end,
        STARTING_RESOURCE_STATE_KEYS={health='startingHealthBase',magicka='startingMagickaBase',fatigue='startingFatigueBase'},
        clearVanillaLevelContributions=function()end,syncDisplayedLevelProgress=function()end,
        applyResourceFormulas=function()end,
    }
    local chunk=assert(loadstring(program));setfenv(chunk,setmetatable(env,{__index=_G}))
    local result=chunk()
    local function snapshot()
        return {attributes=copy(actorAttributes),skills=copy(actorSkills),state=copy(stateData),level=copy(level),writes=writes}
    end
    return {api=result.api,apply=result.apply,actorAttributes=actorAttributes,actorSkills=actorSkills,
        race=race,npc=npcRecord,state=stateData,env=env,snapshot=snapshot,
        initializeCalls=function()return initializeCalls end}
end

local f=fixture()
assert(type(f.api.previewClassProfile)=='function')
assert(type(f.api.previewRaceProfile)=='function')
local before=f.snapshot()
local base=assert(f.api.previewClassProfile({}, {}, nil, {}, true))
assert(base.appliesStartingStats and base.attributes.strength==31 and base.attributes.personality==37)
assert(base.skills.onehanded==20 and base.skills.twohanded==15 and base.skills.armor==18
    and base.skills.evasion==17 and base.skills.pickpocket==5,
    'Virtual skills use the strongest racial source bonus, never a sum or transient engine stat')
assert(base.skills.armorer==11 and base.skills.alchemy==15 and base.skills.marksman==13)
equal(f.snapshot(),before)
assert(f.initializeCalls()==0,'Preview must be readable before native chargen finishes without initialization')

local major={'onehanded','armorer','block'}
local minor={'twohanded'}
local favored={'strength','intelligence'}
local preview=assert(f.api.previewClassProfile(major,minor,'combat',favored,true))
assert(preview.attributes.strength==36 and preview.attributes.intelligence==37 and preview.attributes.personality==37 and preview.attributes.luck==nil)
assert(preview.skills.onehanded==45 and preview.skills.twohanded==30 and preview.skills.armorer==36)
assert(preview.skills.marksman==18 and preview.skills.alchemy==15,
    'The preview must use Requiem specialization overrides, not native record categories')
equal(f.snapshot(),before)
local stealth=assert(f.api.previewClassProfile({}, {}, 'stealth', {}, true))
assert(stealth.skills.alchemy==20 and stealth.skills.evasion==22 and stealth.skills.pickpocket==10
    and stealth.skills.marksman==13)
equal(f.snapshot(),before)

f.npc.isMale=false
local female=assert(f.api.previewClassProfile(major,minor,'combat',favored))
assert(female.attributes.strength==51 and female.attributes.intelligence==52 and female.attributes.personality==52 and female.attributes.luck==nil)
equal(female.skills,preview.skills)
equal(f.snapshot(),before)
assert(f.apply(major,minor,favored,'combat'))
for id,value in pairs(female.attributes)do assert(f.actorAttributes[id].base==value)end
for id,value in pairs(female.skills)do
    local actual=skillModel.isVirtual(id) and f.state.virtualSkills[id] or f.actorSkills[id]
    assert(actual.base==value and actual.progress==0,'Commit differs from the displayed preview for '..id)
    assert(f.state.highestEverSkills[id]==value)
end
assert(f.state.startingStatsApplied and f.state.characterLevel==1 and f.state.levelXp==0)

local debug=fixture()
local debugBefore=debug.snapshot()
local current=assert(debug.api.previewClassProfile(major,minor,'combat',favored,false))
assert(not current.appliesStartingStats and current.attributes.strength==101
    and current.skills.onehanded==77 and current.skills.alchemy==123.5)
equal(debug.api.previewClassProfile({}, {}, 'magic', {}, false),current)
equal(debug.snapshot(),debugBefore)
assert(debug.initializeCalls()==0,'Profile-only preview must not initialize or reset progression')

local edge=fixture()
edge.race.skills.alchemy=500
edge.race.skills.armorer=1.9
local bounded=assert(edge.api.previewClassProfile({}, {}, nil, {}, true))
assert(bounded.skills.alchemy==100 and bounded.skills.armorer==6,'Preview and commit retain skill cap/floor rules')
edge.npc.isMale=false;edge.race.attributes.personality.female=nil
local partial=assert(edge.api.previewClassProfile({}, {}, nil, {'personality'}, true))
assert(partial.attributes.personality==nil,'A missing female field must not silently use the male value')
edge.npc.race='missing'
local missingBefore=edge.snapshot()
local missing,err=edge.api.previewClassProfile({}, {}, nil, {}, true)
assert(missing==nil and err=='player race is unavailable')
local ok,applyErr=edge.apply({}, {}, {}, nil)
assert(ok==false and applyErr==err)
equal(edge.snapshot(),missingBefore)
print('PASS: read-only race/sex class preview, shared application values, actual 19-skill model, virtual racial maxima, specialization overrides, draft bonuses, caps and truthful profile-only values')

-- Explicit selected-race previews must ignore the current player's race/sex
-- and remain available before native acceptance or class initialization.
do
    local f=fixture()
    local before=f.snapshot()
    local female=assert(f.api.previewRaceProfile('fixture',false))
    assert(female.attributes.strength==46 and female.skills.onehanded==20
        and female.skills.pickpocket==5 and female.skills.armorer==11)
    f.npc.race='unavailable-player-race'
    local male=assert(f.api.previewRaceProfile('fixture',true))
    assert(male.attributes.strength==31 and male.skills.onehanded==20)
    equal(f.snapshot(),before)
    assert(f.initializeCalls()==0)
    assert(not f.api.previewRaceProfile('missing',true))
    assert(not f.api.previewRaceProfile(nil,true))
end
print('PASS explicit race/sex baseline previews before native acceptance, same19skillcalculator and no progression/actor writes')

-- The actual native-profile reader supplies a complete seed to headless starts,
-- including classes whose old favored Luck choice is retired in Requiem.
do
    local engine={name='Native',specialization='stealth',majorSkills={'longblade','axe','spear','alchemy','marksman'},
        minorSkills={'security','sneak'},attributes={'luck','strength'}}
    local env=setmetatable({getEngineClassRecord=function()return engine end,
        CLASS_MAJOR_COUNT=balance.chargen.class.majorSkillCount,
        CLASS_MINOR_COUNT=balance.chargen.class.minorSkillCount,
        CLASS_FAVORED_COUNT=balance.chargen.class.favoredAttributeCount,ATTRIBUTE_IDS=attrs,
        skillModel=skillModel,allSkillIds=skillModel.activeIds},{__index=_G})
    local fn=assert(loadstring(section('local function normalizeProfileSkillLists(',
        'local function getClassProfile(')..'\nreturn getDefaultClassProfile'))
    setfenv(fn,env);local readDefault=fn()
    local profile=readDefault()
    assert(profile.className=='Native' and profile.specialization=='stealth')
    assert(#profile.majorSkills==env.CLASS_MAJOR_COUNT and #profile.minorSkills==env.CLASS_MINOR_COUNT)
    assert(#profile.favoredAttributes==env.CLASS_FAVORED_COUNT and profile.favoredAttributes[1]=='strength')
    for _,id in ipairs(profile.favoredAttributes)do assert(id~='luck')end
    engine.attributes={'agility','endurance'}
    profile=readDefault();equal(profile.favoredAttributes,{'agility','endurance'})
    engine=nil;profile=readDefault()
    assert(profile.specialization=='combat' and #profile.majorSkills==env.CLASS_MAJOR_COUNT
        and #profile.minorSkills==env.CLASS_MINOR_COUNT and #profile.favoredAttributes==env.CLASS_FAVORED_COUNT)
end
print('PASS: actual default native class seed stays complete for silent startup, preserving active favored choices and filling retired/missing choices without actor writes')
