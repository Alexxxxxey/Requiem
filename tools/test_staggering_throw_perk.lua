-- Actual Marksman registration, point funding and current-save ownership.
local function read(path)
    local f=assert(io.open(path));local s=f:read('*a');f:close();return s
end
local src=read('scripts/Requiem/perk_framework_integration.lua')
local balance=require('scripts.Requiem.balance_config')
local pcfg=assert(balance.perks.marksman.staggeringThrow)
assert(pcfg.minimumBaseSkill==20 and pcfg.staggerForceMultiplier==3)
local id='requiem.marksman.staggering_throw'
local root='requiem.marksman.ranged_combat_training'
local function section(first,last)
    local a=assert(src:find(first,1,true),first)
    local b=assert(src:find(last,a+#first,true),last)
    return src:sub(a,b-1)
end
local function compile(code,env)
    local fn=assert(loadstring(code));setfenv(fn,env);return fn()
end

-- Reuse the small actual-owner adapter; none of its Illusion test cases run.
local fixture=read('tools/test_illusion_perks.lua')
local cut=assert(fixture:find('\nlocal registered,trees={},{}',1,true))
local env,api,actor=assert(loadstring(fixture:sub(1,cut-1)..'\nreturn env,api,actor'))()
actor.baseMarksman=0;actor.modifiedMarksman=999
env.NPC.stats.skills.marksman=function(a)return {base=a.baseMarksman,modified=a.modifiedMarksman}end
env.active=api.active
env.getBaseSkill=api.getBaseSkill
env.int=function(v,f)return math.floor(tonumber(v)or f or 0)end
env.l10n=function(key)return key end

-- Use the real currency callbacks rather than the adapter's ownership stubs.
local funding=compile(section('local function markFundingOnAdd(id)',
    'local function descriptionWithPoints')..[[
return {add=markFundingOnAdd,remove=markFundingOnRemove,points=pointRequirement}
]],env)
env.markFundingOnAdd=funding.add;env.markFundingOnRemove=funding.remove
env.pointRequirement=funding.points
env.setMarksmanActive=compile(section('local function setMarksmanActive(',
    'local function setSpeechcraftActive(')..'\nreturn setMarksmanActive',env)
env.marksmanStatus=compile(section('local function marksmanStatus()',
    'local function attackDamageMultiplier(')..'\nreturn marksmanStatus',env)
local publicStatus=assert(src:match('getMarksmanStatus = (function%(%) return marksmanStatus%(%) end),'))
api.getMarksmanStatus=compile('return '..publicStatus,env)
local descriptions=compile(section('local function currentPoints()',
    'local function setActive(')..[[
return {withPoints=descriptionWithPoints,withRequirements=descriptionWithVisibleRequirements}
]],env)
env.descriptionWithPoints=descriptions.withPoints
env.descriptionWithVisibleRequirements=descriptions.withRequirements

local declaration=section('    local marksmanTrainingReq =',
    '    local speechcraftHagglingReq =')
local block=section('    if marksmanCfg.enabled ~= false then',
    '    -- v0.96z1: complete Requiem-style Sneak constellation.')
local parentHelper=section('    local function parentReq(id, nameKey)',
    '    local function setBlockActive(')
local prefix='local marksmanCfg=cfg.marksman\n'..declaration..parentHelper
local expectedPositions={
    ranged_combat_training={.50,.90},ranger={.16,.69},eagle_eye={.40,.69},
    marksman_focus={.40,.50},quick_shot={.24,.30},rapid_reload={.48,.30},
    power_shot={.36,.12},precise_aim={.78,.69},piercing_shot={.78,.46},
    penetrating_shot={.78,.20},stunning_precision={.61,.03},staggering_throw={.08,.66},
}
local parents={
    ranger={'ranged_combat_training'},eagle_eye={'ranged_combat_training'},
    marksman_focus={'eagle_eye'},quick_shot={'marksman_focus'},rapid_reload={'marksman_focus'},
    power_shot={'marksman_focus'},precise_aim={'ranged_combat_training'},
    piercing_shot={'precise_aim'},penetrating_shot={'piercing_shot'},
    stunning_precision={'power_shot','penetrating_shot'},staggering_throw={'ranged_combat_training'},
}
local registered
for _,hasFrameworkHelper in ipairs({true,false})do
    local trees,helperCalls={},0
    registered={}
    env.skillsSection='Skills';env.treeName=function(key)return key end
    env.framework={registerConstellation=function(tree)trees[#trees+1]=tree end}
    env.registerTreePerk=function(_,perk,tree)
        assert(not registered[perk.id],'duplicate Marksman registration')
        registered[perk.id]={perk=perk,tree=tree}
        -- The current public owner checks catalogue membership as well as
        -- funding. The two helper variants exercise the same registered IDs.
        if not api.getPerk(perk.id) then api.registerPerk(perk) end
    end
    env.R=hasFrameworkHelper and {hasPerk=function(parent)
        helperCalls=helperCalls+1
        return api.ownedPerkRequirement(parent,'fixture.parent')
    end}or nil
    compile(prefix..block,env)
    assert(#trees==1 and trees[1].group=='PerkTreeMarksmanName')
    assert(trees[1].shapeSize[1]==560 and trees[1].shapeSize[2]==700)
    local count,edgeCount=0,0
    for key,position in pairs(expectedPositions)do
        local full='requiem.marksman.'..key
        local entry=assert(registered[full],key)
        local actual=assert(trees[1].positions[full])
        assert(actual[1]==position[1] and actual[2]==position[2],key..' moved')
        local actualParents={}
        for _,requirement in ipairs(entry.perk.requirements)do
            if requirement.graph then
                local graph=requirement.graph
                assert(graph.kind=='perk' and graph.mode=='any' and #graph.perkIds==1)
                actualParents[#actualParents+1]=graph.perkIds[1]
            end
        end
        local expected=parents[key]or{}
        assert(#actualParents==#expected,key..' prerequisite edges changed')
        for i,parent in ipairs(expected)do
            assert(actualParents[i]=='requiem.marksman.'..parent,key..' wrong graph edge')
            edgeCount=edgeCount+1
        end
        assert(entry.tree.parent==(expected[1]and 'requiem.marksman.'..expected[1]or nil))
    end
    for _ in pairs(registered)do count=count+1 end
    assert(count==12 and edgeCount==12)
    assert(helperCalls==(hasFrameworkHelper and 11 or 0),'new edge used optional framework helper')
    local new=registered[id]
    assert(new.perk.cost==0 and new.tree.x==.08 and new.tree.y==.66)
    local req=new.perk.requirements[2]
    assert(req.id=='requiem.requirement.parent_perk.'..root)
    assert(req.graph.perkIds[1]==root)
    -- The framework prefers each perk's graph coordinates over constellation positions.
    for key in pairs(expectedPositions)do
        if key~='staggering_throw' then
            local position=registered['requiem.marksman.'..key].tree
            local dx=(position.x-.08)*560;local dy=(position.y-.66)*700
            assert(dx*dx+dy*dy>=80*80,'new node overlaps '..key)
        end
    end
end
print('PASS: actual twelve-node registration, preserved eleven positions/edges, visible training prerequisite with/without framework helper')

local perk=registered[id].perk
local training=registered[root].perk
local free=balance.perks.freeTestPerks
balance.perks.freeTestPerks=false
api.onInit()
assert(api.active.marksman.staggeringThrow==false)
assert(api.isActive(id)==false and api.getMarksmanStatus().staggeringThrow==false)
env.stateData.starterPoints=2
for _,base in ipairs({0,19,20,100})do
    actor.baseMarksman=base;actor.modifiedMarksman=999
    assert(perk.requirements[1].check()==(base>=20),'modified skill bypassed base gate')
end
actor.baseMarksman=100
env.I.RequiemLeveling={getSkillBase=function(skill)assert(skill=='marksman');return 19 end}
assert(not perk.requirements[1].check(),'native base bypassed authoritative Leveling base')
env.I.RequiemLeveling.getSkillBase=function()return 20 end
assert(perk.requirements[1].check())
env.I.RequiemLeveling=nil
actor.baseMarksman=20
assert(not perk.requirements[2].check(),'new perk admitted without training')
assert(perk.requirements[3].check())
training.onAdd()
assert(perk.requirements[2].check() and api.isActive(root))
assert(env.stateData.starterPoints==1 and env.stateData.funding[root]=='requiem')
perk.onAdd()
assert(api.isActive(id)==true and api.getMarksmanStatus().staggeringThrow==true)
assert(env.stateData.starterPoints==0 and env.stateData.funding[id]=='requiem')
assert(perk.requirements[3].check(),'paid owned perk rejected at zero remaining points')
perk.onAdd();assert(env.stateData.starterPoints==0,'duplicate add spent another point')
local saved=api.onSave()
assert(saved.requiemPerkState.funding[id]=='requiem' and saved.requiemPerkState.starterPoints==0)
api.onInit()
assert(not api.isActive(id) and not api.getMarksmanStatus().staggeringThrow)
api.onLoad(saved)
assert(api.isActive(root) and api.isActive(id) and api.getMarksmanStatus().staggeringThrow)
assert(env.stateData.starterPoints==0 and env.stateData.funding[id]=='requiem')
api.onLoad(api.onSave())
assert(api.isActive(id) and env.stateData.starterPoints==0,'current load spent/refunded points')
perk.onRemove()
assert(not api.isActive(id) and not api.getMarksmanStatus().staggeringThrow)
assert(api.isActive(root) and env.stateData.starterPoints==1 and not env.stateData.funding[id])
perk.onRemove();assert(env.stateData.starterPoints==1,'duplicate remove refunded twice')
assert(saved.requiemPerkState.funding[id]=='requiem','onSave returned mutable funding alias')
api.onLoad(api.onSave())
assert(not api.isActive(id) and api.isActive(root) and env.stateData.starterPoints==1)
perk.onAdd();assert(api.isActive(id) and env.stateData.starterPoints==0)
api.onLoad(nil)
assert(not api.isActive(id) and not api.isActive(root) and not api.getMarksmanStatus().staggeringThrow)
assert(not env.stateData.funding[id] and env.stateData.starterPoints==0)
assert(not perk.requirements[3].check(),'unowned zero-point perk admitted')
balance.perks.freeTestPerks=free
print('PASS: actual base20 gate, training ownership, paid add/remove, public status, current save/load and fresh-state clearing')

for _,lang in ipairs({'ru','en'})do
    local strings={}
    local yaml=read('l10n/Requiem/'..lang..'.yaml')
    for key,value in yaml:gmatch('\n([%w_]+): "([^\n]*)"')do
        strings[key]=value:gsub('\\n','\n'):gsub('\\"','"')
    end
    local points,description=yaml:match('\nPerkDescriptionWithPoints: |%-\n  ([^\n]*)\n\n  ([^\n]*)')
    strings.PerkDescriptionWithPoints=assert(points)..'\n\n'..assert(description)
    local descriptionMultiplier
    env.l10n=function(key,params)
        if key=='PerkMarksmanStaggeringThrowDescription' then descriptionMultiplier=assert(params.multiplier)end
        return (assert(strings[key],lang..' missing '..key):gsub('{([%w_]+)}',function(parameter)
            return tostring(assert(params and params[parameter],key..' missing '..parameter))
        end))
    end
    assert(perk.localizedName()==(lang=='ru'and 'Сокрушительный бросок'or 'Staggering Throw'))
    local description=perk.localizedDescription()
    assert(descriptionMultiplier==3 and description:find('3',1,true) and not description:find('{[%w_]+}'))
    pcfg.staggerForceMultiplier=4
    description=perk.localizedDescription()
    assert(descriptionMultiplier==4 and description:find('4',1,true),'description froze registration-time multiplier')
    pcfg.staggerForceMultiplier=3
end
print('PASS: actual RU/EN names and description read the central multiplier dynamically')
