-- Exercise the actual Illusion registration, requirements and save lifecycle.
local function read(path)
    local f=assert(io.open(path));local s=f:read('*a');f:close();return s
end
local src=read('scripts/Requiem/perk_framework_integration.lua')
local balance=require('scripts.Requiem.balance_config')
assert(balance.perks.illusion and balance.perks.illusion.enabled~=false)
local function between(first,last)
    return assert(src:match('('..first..'.-)\n'..last))
end
local function noop()end
local actor={baseIllusion=0,modifiedIllusion=200}
local env=setmetatable({
    balance=balance,cfg=balance.perks,DEBUG=false,
    I={},self=actor,NPC={stats={skills={illusion=function(a)
        return {base=a.baseIllusion,modified=a.modifiedIllusion}
    end}}},
    number=function(v,f)return tonumber(v)or f or 0 end,
    normalizeState=noop,applyExistingSaveMigration=noop,publishAlchemyPerkCap=noop,
    installSmithingRecipeGate=noop,syncMysticBanishmentMarker=noop,
    smithingCommon={groups={},byPerkId={}},smithingGate={syncAll=noop},
    FOCUS_TIER1_DEFS={},FOCUS_TIER2_DEFS={},FOCUS_TIER3_DEFS={},
    stateData={funding={},smithingKnowledge={}},
    perkRegistry=require('scripts.Requiem.perk_registry'),
    l10n=function(key,values)return {key=key,values=values}end,
},{__index=_G})
env.markFundingOnAdd=function(id)env.stateData.funding[id]='requiem'end
env.markFundingOnRemove=function(id)env.stateData.funding[id]=nil end

local activeChunk=assert(src:match('(local active = %b{})'))
local ownership=assert(src:match('isActive = (registry%.isOwned),'))
local parts={
    activeChunk,
    assert(src:match('(local restorationPerkSuffix=%b{})')),
    between('local function copyTable%b()','local function normalizeState'),
    between('local registry = perkRegistry.new','local function frameworkRequirements'),
    between('local function getBaseSkill%b()','local function hasSmithingKnowledge'),
    between('local function ownedPerkRequirement%b()','local function minimumBaseSkillRequirement'),
    between('local function minimumBaseSkillRequirement%b()','local function grantPoints'),
    between('local function setIllusionActive%b()','local function setArmorCastingActive'),
    between('local function hasMagicMastery%b()','local function armorCastingPenaltyMultipliers'),
    between('local function restoreActiveFromFunding%b()','local function onInit'),
    between('local function onInit%b()','local function onLoad'),
    between('local function onLoad%b()','local function onUpdate'),
    assert(src:match('(local function onSave%b().-)\n\nreturn {')),
    'local isActive='..ownership,
    'return {active=active,getBaseSkill=getBaseSkill,ownedPerkRequirement=ownedPerkRequirement,',
    'minimumBaseSkillRequirement=minimumBaseSkillRequirement,setIllusionActive=setIllusionActive,',
    'registerPerk=registry.registerPerk,getPerk=registry.getPerk,',
    'hasMagicMastery=hasMagicMastery,isActive=isActive,onInit=onInit,onLoad=onLoad,onSave=onSave}',
}
local compiled=assert(loadstring(table.concat(parts,'\n')))
setfenv(compiled,env)
local api=compiled()
env.minimumBaseSkillRequirement=api.minimumBaseSkillRequirement
env.ownedPerkRequirement=api.ownedPerkRequirement
env.setIllusionActive=api.setIllusionActive

local registered,trees={},{}
env.skillsSection='Skills'
env.treeName=function(key)return key end
env.framework={registerConstellation=function(tree)trees[#trees+1]=tree end}
env.pointRequirement=function(id)return {id=id,check=function()return true end}end
env.registerTreePerk=function(_,perk,tree)
    registered[perk.id]={perk=perk,tree=tree}
    api.registerPerk(perk)
end
env.descriptionWithPoints=function(text)return text end
local block=assert(src:match('    %-%- Illusion base tree:.-\n(    do.-)    %-%- End Illusion base tree%.'))
local registration=assert(loadstring(block));setfenv(registration,env);registration()
local keys={'novice','apprentice','adept','visual_manipulation','acoustic_manipulation','emotional_manipulation','mind_manipulation','expert','pain_and_suffering'}
local parents={apprentice='novice',adept='apprentice',visual_manipulation='apprentice',acoustic_manipulation='apprentice',
    emotional_manipulation='apprentice',mind_manipulation='emotional_manipulation',expert='adept',pain_and_suffering='mind_manipulation'}
local count=0;for _ in pairs(registered)do count=count+1 end
assert(count==9 and #trees==1 and trees[1].group=='PerkTreeIllusionName')
assert(not registered['requiem.illusion.empowered_casting'])
local positions=trees[1].positions
-- The owned window maps normalized coordinates through the shared geometry;
-- historical Framework shapeSize is no longer the rendered graph size.
local layoutNodes={}
for id,position in pairs(positions)do
    layoutNodes[#layoutNodes+1]={id=id,x=position[1],y=position[2]}
end
local rendered=require('scripts.Requiem.perk_constellation_geometry').main({nodes=layoutNodes},nil,1)
for id,position in pairs(positions)do
    assert(position[1]>=0 and position[1]<=1 and position[2]>=0 and position[2]<=1)
    for other,otherPosition in pairs(positions)do
        if other~=id then
            local dx=rendered[id].x-rendered[other].x
            local dy=rendered[id].y-rendered[other].y
            assert(dx*dx+dy*dy>=80*80,'Illusion constellation nodes overlap: '..id..' / '..other)
        end
    end
end
for i,key in ipairs(keys)do
    local id='requiem.illusion.'..key
    local entry=assert(registered[id]);local perk=entry.perk
    assert(perk.cost==0 and trees[1].positions[id])
    assert(perk.requirements[1].requiemSkillRequirement)
    local minimum=assert(balance.perks.illusion[key]).minimumBaseSkill
    for _,base in ipairs({0,24,25,49,50,74,75,100})do
        actor.baseIllusion=base;actor.modifiedIllusion=999
        assert(perk.requirements[1].check()==(base>=minimum),key..' base skill gate')
    end
    if i>1 then
        local parent='requiem.illusion.'..parents[key]
        assert(entry.tree.parent==parent)
        assert(perk.requirements[2].graph.perkIds[1]==parent)
        env.stateData.funding={}
        assert(not perk.requirements[2].check())
        env.stateData.funding[parent]='requiem'
        assert(perk.requirements[2].check())
    else assert(entry.tree.parent==nil and #perk.requirements==2)end
    perk.onAdd();assert(api.isActive(id) and env.stateData.funding[id])
    perk.onRemove();assert(not api.isActive(id) and not env.stateData.funding[id])
    local name=perk.localizedName();local description=perk.localizedDescription()
    assert(name.key=='PerkIllusion'..({ 'Novice','Apprentice','Adept','VisualManipulation','AcousticManipulation','EmotionalManipulation','MindManipulation','Expert','PainAndSuffering' })[i]..'Name')
    if key=='emotional_manipulation' or key=='mind_manipulation' or key=='pain_and_suffering' then
        local family=balance.perks.illusion[key]
        assert(description.values.percent==family.powerBonusAtSkill100*100)
        assert(description.values.skill==family.scalingSkillCap)
    elseif key=='visual_manipulation' or key=='acoustic_manipulation' then
        assert(description.values.percent==25 and description.values.skill==100)
    else assert(description.values.percent==55)end
end
env.I.RequiemLeveling={getSkillBase=function(skill)assert(skill=='illusion');return 24 end}
assert(not registered['requiem.illusion.apprentice'].perk.requirements[1].check())
env.I.RequiemLeveling=nil
print('PASS: nine distinct Illusion nodes, Expert base75/Pain base50 and proper prerequisites, actual eight graph edges and ownership callbacks')

local stubL10n=env.l10n
for _,lang in ipairs({'ru','en'})do
    local strings={}
    for key,value in read('l10n/Requiem/'..lang..'.yaml'):gmatch('\n([%w_]+): "([^\n]*)"')do
        strings[key]=value:gsub('\\n','\n'):gsub('\\"','"')
    end
    env.l10n=function(key,params)
        return (assert(strings[key],lang..' missing '..key):gsub('{([%w_]+)}',function(parameter)
            return tostring(assert(params and params[parameter],key..' missing '..parameter))
        end))
    end
    for _,key in ipairs(keys)do
        local perk=registered['requiem.illusion.'..key].perk
        assert(type(perk.localizedName())=='string')
        local description=perk.localizedDescription()
        assert(not description:find('{[%w_]+}'))
        if key=='mind_manipulation' then
            assert(perk.localizedName()==(lang=='ru' and 'Искажение разума' or 'Mental Manipulation'))
            assert(description:find('100%',1,true) and description:find(lang=='ru' and 'навыке 100' or 'skill 100',1,true))
            assert(description:find(lang=='ru' and 'Ярости' or 'Frenzy',1,true))
        end
    end
end
env.l10n=stubL10n
print('PASS: actual RU/EN Illusion perk names and description parameters, including Mental +100% at base100')

api.onInit()
for _,key in ipairs(keys)do registered['requiem.illusion.'..key].perk.onAdd()end
local saved=api.onSave()
api.onInit()
for _,key in ipairs(keys)do assert(not api.isActive('requiem.illusion.'..key))end
api.onLoad(saved)
for _,key in ipairs(keys)do assert(api.isActive('requiem.illusion.'..key))end
assert(api.hasMagicMastery('illusion','novice') and api.hasMagicMastery('illusion','apprentice'))
assert(api.hasMagicMastery('illusion','adept') and api.hasMagicMastery('illusion','expert'))
for i=3,#keys do
    api.onLoad(saved)
    local removed='requiem.illusion.'..keys[i]
    registered[removed].perk.onRemove()
    assert(not api.isActive(removed))
    api.onLoad(api.onSave())
    for _,key in ipairs(keys)do
        local id='requiem.illusion.'..key
        assert(api.isActive(id)==(id~=removed))
    end
end
api.onLoad(nil)
for _,key in ipairs(keys)do assert(not api.isActive('requiem.illusion.'..key))end
print('PASS: actual init/save/load restore Illusion funding, mastery and respec without ownership leakage')

local controller=read('scripts/Requiem/casting_controller_player.lua')
local empowered=assert(controller:match('(local function empoweredForReady%b().-)\nlocal function channelSpellProvider'))
local readyChunk=assert(loadstring(empowered..'\nreturn empoweredForReady'))
setfenv(readyChunk,setmetatable({
    profiles=require('scripts.Requiem.spell_cast_profiles'),hasPerk=api.isActive,
},{__index=_G}))
local canEmpower=readyChunk()
local profiles=require('scripts.Requiem.spell_cast_profiles')
local invisProfile=assert(profiles.get('requiem_illusion_invisibility'))
assert(not canEmpower(invisProfile) and not profiles.empoweredDefinition(invisProfile))
local familyProfiles={
    {perkId='requiem.illusion.visual_manipulation',spellId='requiem_illusion_night_eye'},
    {perkId='requiem.illusion.visual_manipulation',spellId='requiem_illusion_blur'},
    {perkId='requiem.illusion.acoustic_manipulation',spellId='requiem_illusion_muffle'},
    {perkId='requiem.illusion.emotional_manipulation',spellId='requiem_illusion_calm_touch'},
    {perkId='requiem.illusion.emotional_manipulation',spellId='requiem_illusion_calm_target'},
    {perkId='requiem.illusion.emotional_manipulation',spellId='requiem_illusion_fear_touch'},
    {perkId='requiem.illusion.emotional_manipulation',spellId='requiem_illusion_fear_target'},
    {perkId='requiem.illusion.emotional_manipulation',spellId='requiem_illusion_courage_touch'},
    {perkId='requiem.illusion.mind_manipulation',spellId='requiem_illusion_frenzy_target'},
    {perkId='requiem.illusion.mind_manipulation',spellId='requiem_illusion_sleep_touch'},
    {perkId='requiem.illusion.mind_manipulation',spellId='requiem_illusion_sleep_mass'},
    {perkId='requiem.illusion.pain_and_suffering',spellId='requiem_illusion_nightmare'},
}
for _,entry in ipairs(familyProfiles)do
    entry.profile=assert(profiles.get(entry.spellId))
    assert(entry.profile.empowered.requiredPerk==entry.perkId)
end
-- An actual owned unrelated perk must not admit any Illusion family.
local unrelated='requiem.destruction.empowered_casting'
api.registerPerk({id=unrelated,requirements={},onAdd=noop,onRemove=noop})
env.stateData.funding[unrelated]='requiem';api.active.destruction.empoweredCasting=true
assert(api.isActive(unrelated))
for _,entry in ipairs(familyProfiles)do assert(not canEmpower(entry.profile))end
for _,owned in ipairs(familyProfiles)do
    registered[owned.perkId].perk.onAdd()
    assert(not canEmpower(invisProfile),'family perk empowered fixed Invisibility')
    for _,entry in ipairs(familyProfiles)do
        assert(canEmpower(entry.profile)==(entry.perkId==owned.perkId))
    end
    registered[owned.perkId].perk.onRemove()
    for _,entry in ipairs(familyProfiles)do assert(not canEmpower(entry.profile))end
end
print('PASS: actual Vision/Hearing/Emotion/Mind/Pain profiles gate Ready empowerment independently; predecessor perks never empower Nightmare')

local cost=read('scripts/Requiem/magic_cost_rules.lua')
local mastery=assert(cost:match('(local function masteryMultiplier%b().-)\nlocal function perkActive'))
local costEnv=setmetatable({balance=balance,number=env.number,hasMastery=api.hasMagicMastery,
    conjPerkCfg=balance.perks.conjuration,alterationPerkCfg=balance.perks.alteration},{__index=_G})
-- Adapt the actual player interface's school/rank arguments to the cost API.
costEnv.hasMastery=function(meta)return api.hasMagicMastery(meta.school,meta.rank)end
local costChunk=assert(loadstring(mastery..'\nreturn masteryMultiplier'));setfenv(costChunk,costEnv)
local multiplier=costChunk()
registered['requiem.illusion.novice'].perk.onAdd()
assert(multiplier({school='illusion',rank='novice'})==.45)
assert(multiplier({school='illusion',rank='apprentice'})==1)
registered['requiem.illusion.apprentice'].perk.onAdd()
assert(multiplier({school='illusion',rank='novice'})==.45)
assert(multiplier({school='illusion',rank='apprentice'})==.45)
assert(multiplier({school='illusion',rank='adept'})==1)
registered['requiem.illusion.adept'].perk.onAdd()
assert(multiplier({school='illusion',rank='adept'})==.45)
assert(multiplier({school='illusion',rank='apprentice'})==.45,'Adept stacked with Apprentice')
assert(multiplier({school='illusion',rank='expert'})==1)
registered['requiem.illusion.expert'].perk.onAdd()
assert(multiplier({school='illusion',rank='expert'})==.45 and multiplier({school='illusion',rank='adept'})==.45)
registered['requiem.illusion.expert'].perk.onRemove()
assert(multiplier({school='illusion',rank='expert'})==1)
local catalog=require('scripts.Requiem.spell_catalog')
local fearTarget='requiem_illusion_fear_target'
local fearMeta=assert(catalog.get(fearTarget))
local frenzyMeta=assert(catalog.get('requiem_illusion_frenzy_target'))
local sleepMeta=assert(catalog.get('requiem_illusion_sleep_touch'))
assert(fearMeta.rank=='apprentice' and fearMeta.school=='illusion')
assert(frenzyMeta.rank=='apprentice' and frenzyMeta.school=='illusion')
assert(sleepMeta.rank=='apprentice' and sleepMeta.school=='illusion')
assert(multiplier(fearMeta)==.45 and balance.illusion.controls[fearTarget].baseCost*.45==15.75)
assert(multiplier(frenzyMeta)==.45 and balance.illusion.controls[frenzyMeta.id].baseCost*.45==15.75)
assert(multiplier(sleepMeta)==.45 and balance.illusion.controls[sleepMeta.id].baseCost*.45==15.75)
local invisMeta=assert(catalog.get('requiem_illusion_invisibility'))
assert(invisMeta.school=='illusion' and invisMeta.rank=='adept' and multiplier(invisMeta)==.45)
registered['requiem.illusion.adept'].perk.onRemove()
assert(multiplier(invisMeta)==1 and not env.stateData.funding['requiem.illusion.adept'])
local withoutAdept=api.onSave();api.onLoad(withoutAdept)
assert(multiplier(invisMeta)==1 and multiplier(fearMeta)==.45,'Adept respec leaked mastery into current save')
registered['requiem.illusion.apprentice'].perk.onRemove()
assert(multiplier(fearMeta)==1,'Novice mastery discounted Apprentice Fear')
assert(multiplier(frenzyMeta)==1,'Novice mastery discounted Apprentice Frenzy')
assert(multiplier(sleepMeta)==1,'Novice mastery discounted Apprentice Sleep')
registered['requiem.illusion.apprentice'].perk.onAdd()
print('PASS: actual shared cost uses only matching Illusion mastery, with no stacked rank discounts')

package.loaded['openmw.types']={NPC=env.NPC}
package.loaded['openmw.interfaces']={}
local controlRules=require('scripts.Requiem.illusion_control_rules')
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
for _,base in ipairs({0,25,50,100,175})do
    actor.baseIllusion=base;actor.modifiedIllusion=200-base
    for _,owned in ipairs({{}, {'visual_manipulation'}, {'acoustic_manipulation'},
            {'emotional_manipulation'}, {'mind_manipulation'}, {'pain_and_suffering'},
            {'mind_manipulation','emotional_manipulation','pain_and_suffering'},
            {'emotional_manipulation','mind_manipulation','visual_manipulation','acoustic_manipulation'}})do
        for _,key in ipairs(owned)do registered['requiem.illusion.'..key].perk.onAdd()end
        for _,id in ipairs({'requiem_illusion_calm_touch','requiem_illusion_calm_target',
                'requiem_illusion_fear_touch',fearTarget,'requiem_illusion_courage_touch',frenzyMeta.id,sleepMeta.id,
                'requiem_illusion_sleep_mass','requiem_illusion_nightmare'})do
            local def=balance.illusion.controls[id]
            local available=api.isActive(def.requiredEmpowerPerk)
            local family=available and 1+math.min(base,100)/100 or 1
            for _,empowered in ipairs({false,true})do
                local value=assert(controlRules.preview(actor,id,empowered,api.isActive))
                local active=available and empowered
                assert(value.empoweredAvailable==available)
                near(value.familyMultiplier,family)
                near(value.xpPerSecond,.1)
                if def.durationScaling then
                    near(value.power,1)
                    near(value.durationSeconds,math.min(120,30*family*(active and 2 or 1)))
                else
                    near(value.power,def.basePower*family*(active and 2 or 1))
                    near(value.durationSeconds,def.durationSeconds)
                end
                near(value.wardPower,def.wardPower*(active and 1.5 or 1))
                if (id==fearTarget or id==frenzyMeta.id or id==sleepMeta.id) and base==100 and available then
                    near(value.power,empowered and 80 or 40)
                    near(value.wardPower,empowered and 52.5 or 35)
                end
            end
        end
        for _,key in ipairs(owned)do registered['requiem.illusion.'..key].perk.onRemove()end
    end
end
print('PASS: actual Emotion/Mind/Pain preview for nine controls at base0/25/50/100/175; no predecessor stacking, modified skill ignored, fixed hostile30s and Apprentice Fear/Frenzy/Sleep power40/80 at base100')
