local model = require('scripts.Requiem.perk_constellation_model')
local prefix = 'requiem.destruction.'
local function id(key) return prefix .. key end
local function near(a, b) assert(math.abs(a - b) < 1e-9, tostring(a) .. ' ~= ' .. tostring(b)) end
local function find(snapshot, key)
    for _, node in ipairs(snapshot.nodes) do if node.id == id(key) then return node end end
    error('Missing node ' .. key)
end
local function same(actual, expected)
    assert(type(actual)==type(expected))
    if type(expected)~='table' then assert(actual==expected);return end
    for key,value in pairs(expected) do same(actual[key],value) end
    for key in pairs(actual) do assert(expected[key]~=nil) end
end

-- Public-object fixture: no framework internals or engine modules are loaded.
local owned, allowed, affordable = { [id('novice')] = true }, true, true
local requirements = { {name='Навык\f 25\nSkill 25\0',satisfied=true},
    {name='Hidden',satisfied=false,hidden=true} }
local positions = { [id('novice')]={x=.25,y=.8}, [id('apprentice')]={x=.4,y=.6} }
local objects = {}
local function object(key, parent, graph, treeId)
    local perkId = id(key)
    return {
        treeId=function() return treeId or 'destruction' end,
        name=function() return 'Разрушение\f\1\127\t' end,
        description=function() return 'Огонь\r\nFrost\nShock\rEnd' end,
        category=function() return {mod='Morrowind Requiem',type='Навыки',group='Разрушение'} end,
        graph=function() return graph end,
        active=function() return owned[perkId] == true end,
        evaluateRequirements=function() return {satisfied=allowed,requirements=requirements} end,
        dependencies=function() return parent and {id(parent),id(parent),perkId,'foreign.node',id('missing')} or {} end,
    }
end
objects[id('novice')] = object('novice')
objects[id('apprentice')] = object('apprentice','novice')
objects[id('custom')] = object('custom','apprentice',{x=-3,y=9})
objects[id('unplaced')] = object('unplaced',nil,{x=0/0,y=math.huge})
objects['requiem.restoration.novice'] = object('wrong',nil,nil,'restoration')
objects[id('other_tree')] = object('other_tree',nil,nil,'restoration')
objects['custom.alias'] = object('alias')
local originalIds = {id('custom'),id('unplaced'),'requiem.restoration.novice',id('apprentice'),
    id('novice'),id('apprentice'),id('missing'),id('other_tree'),'custom.alias'}
local trees = {
    {id='destruction',name='Разрушение\f',order=2,layoutOrder='destruction',metadata={theme='magic'}},
    {id='restoration',name='Restoration',order=2,layoutOrder='restoration'},
}
local fw = {
    getPerkIDs=function() return originalIds end,
    getPerkTrees=function() return trees end,
    getPerk=function(perkId) return objects[perkId] end,
    getConstellation=function(modName,typeName,groupName)
        assert(modName=='Morrowind Requiem' and typeName=='Навыки' and groupName=='Разрушение')
        return {positions=positions}
    end,
    canAffordPerk=function() return affordable end,
    grantPerk=function() error('Preview must never purchase') end,
}
local currency = {getPerkPoints=function() return 7 end}
local snapshot = model.snapshot(fw,currency)
assert(#snapshot.nodes==5 and #snapshot.edges==2 and snapshot.points==7 and not snapshot.unavailable)
assert(snapshot.nodes[1].id=='custom.alias' and snapshot.nodes[2].id==id('apprentice') and originalIds[1]==id('custom'))
assert(snapshot.treeId=='destruction' and snapshot.treeName=='Разрушение' and #snapshot.trees==2)
local restoration=model.snapshot(fw,currency,'restoration')
assert(restoration.treeId=='restoration' and restoration.treeName=='Restoration'
    and #restoration.nodes==2 and #restoration.edges==0)
assert(restoration.nodes[1].id==id('other_tree') and restoration.nodes[2].id=='requiem.restoration.novice',
    'Tree membership follows metadata even when its perk ID uses another prefix')
local unknownTree=model.snapshot(fw,currency,'missing')
assert(#unknownTree.nodes==0 and #unknownTree.edges==0 and unknownTree.treeId=='missing'
    and unknownTree.treeName==nil and #unknownTree.trees==2 and not unknownTree.unavailable)
local novice, apprentice, custom = find(snapshot,'novice'),find(snapshot,'apprentice'),find(snapshot,'custom')
assert(novice.owned and not novice.available and apprentice.available and not apprentice.owned)
near(novice.x,.25);near(novice.y,.8);near(apprentice.x,.4)
near(custom.x,0);near(custom.y,1)
near(find(snapshot,'unplaced').x,.5);near(find(snapshot,'unplaced').y,.5)
assert(apprentice.name=='Разрушение' and apprentice.description=='Огонь\nFrost\nShock\nEnd')
assert(#apprentice.requirements==1 and apprentice.requirements[1].name=='Навык 25\nSkill 25')
assert(snapshot.edges[2].from==id('novice') and snapshot.edges[2].to==id('apprentice'))
assert(snapshot.edges[2].available and not snapshot.edges[2].owned)
assert(not snapshot.edges[1].available and not snapshot.edges[1].owned)

-- Overview batches the same public sources once, including alias IDs and
-- multiple trees. It must retain precisely the selected-tree view semantics.
local reads={catalogue=0,ids=0,perks=0,constellations=0}
local counted={}
for key,value in pairs(fw) do counted[key]=value end
counted.getPerkTrees=function() reads.catalogue=reads.catalogue+1;return fw.getPerkTrees() end
counted.getPerkIDs=function() reads.ids=reads.ids+1;return fw.getPerkIDs() end
counted.getPerk=function(perkId) reads.perks=reads.perks+1;return fw.getPerk(perkId) end
counted.getConstellation=function(...)
    reads.constellations=reads.constellations+1;return fw.getConstellation(...)
end
local overview=model.overview(counted,currency)
assert(overview.points==7 and not overview.unavailable and #overview.trees==2)
assert(reads.catalogue==1 and reads.ids==1 and reads.perks==8,
    'Batch overview must look up each unique registered ID once')
assert(reads.constellations==1,'Batch overview must reuse shared constellation definitions')
local overviewCount=0
for index,row in ipairs(overview.trees) do
    local selected=model.snapshot(fw,currency,row.id)
    same(row.nodes,selected.nodes);same(row.edges,selected.edges)
    assert(row.name==selected.treeName and row.order==trees[index].order
        and row.layoutOrder==trees[index].layoutOrder and row.totalCount==#row.nodes)
    assert(row.ownedCount==(row.id=='destruction' and 1 or 0))
    overviewCount=overviewCount+row.totalCount
end
assert(overviewCount==7)
overview.trees[1].name='Changed';overview.trees[1].metadata.theme='Changed'
overview.trees[1].nodes[1].name='Changed';overview.trees[1].edges[1].from='Changed'
overview.trees[1].nodes[1].requirements[1].name='Changed'
local freshOverview=model.overview(fw,currency)
assert(trees[1].name=='Разрушение\f' and trees[1].metadata.theme=='magic')
assert(freshOverview.trees[1].name=='Разрушение' and freshOverview.trees[1].metadata.theme=='magic'
    and freshOverview.trees[1].nodes[1].name~='Changed'
    and freshOverview.trees[1].edges[1].from~='Changed'
    and freshOverview.trees[1].nodes[1].requirements[1].name~='Changed')
-- Caller edits cannot mutate live API objects or shared registration metadata.
apprentice.requirements[1].name='Changed';apprentice.x=1;snapshot.edges[2].from='Changed'
snapshot.trees[1].name='Changed';snapshot.trees[1].metadata.theme='Changed';snapshot.trees[2]=nil
assert(requirements[1].name=='Навык\f 25\nSkill 25\0' and positions[id('apprentice')].x==.4)
assert(trees[1].name=='Разрушение\f' and trees[1].metadata.theme=='magic' and #trees==2)
assert(model.snapshot(fw,currency).trees[1].metadata.theme=='magic',
    'Mutating a snapshot must not poison the live catalogue or future snapshots')
allowed=false;assert(not find(model.snapshot(fw,currency),'apprentice').available)
allowed=true;affordable=false;assert(not find(model.snapshot(fw,currency),'apprentice').available)
affordable=true;owned[id('apprentice')]=true
snapshot=model.snapshot(fw,currency)
assert(find(snapshot,'apprentice').owned and not find(snapshot,'apprentice').available)
assert(snapshot.edges[2].owned and not snapshot.edges[2].available)
objects[id('custom')].evaluateRequirements=function() error('Unavailable evaluator') end
assert(not find(model.snapshot(fw,currency),'custom').available)
fw.canAffordPerk=nil
assert(not find(model.snapshot(fw,currency),'custom').available)
assert(model.snapshot(nil,currency).unavailable and #model.snapshot({},currency).nodes==0)
assert(model.snapshot(nil).unavailable and model.snapshot(nil).points==0
    and model.snapshot(nil).treeId=='destruction' and #model.snapshot(nil).trees==0)
assert(model.snapshot({getPerkIDs=function() error('not ready') end},{}).unavailable)
assert(model.snapshot(nil,{getPerkPoints=function() return 0/0 end}).points==0)
assert(model.overview(nil,currency).unavailable and model.overview(nil,currency).points==7
    and #model.overview(nil,currency).trees==0)
assert(model.overview(nil).unavailable and model.overview(nil).points==0)
assert(model.overview({getPerkIDs=function() error('not ready') end},{}).unavailable)
assert(model.overview(nil,{getPerkPoints=function() return math.huge end}).points==0)

-- Exercise the owned registry with the actual Destruction registration and
-- central requirements, rather than recreating public wrapper behavior.
local function read(path)
    local file=assert(io.open(path));local value=file:read('*a');file:close();return value
end
local source=read('scripts/Requiem/perk_framework_integration.lua')
local ownedRequirement=assert(source:match('(local function ownedPerkRequirement%b().-)\nlocal function minimumBaseSkillRequirement'))
local skillRequirement=assert(source:match('(local function minimumBaseSkillRequirement%b().-)\nlocal function grantPoints'))
local pointRequirement=assert(source:match('(local function pointRequirement%b().-)\nlocal function descriptionWithPoints'))
local registration=assert(source:match('    %-%- Destruction base tree:.-\n(    do.-)    %-%- End Destruction base tree%.'))
local balance=require('scripts.Requiem.balance_config')
package.preload['openmw.core']=function() return {stats={Skill={records={
    destruction={id='destruction',specialization='magic',attribute='willpower'},
}}}} end
package.preload['openmw.types']=function() return {Weapon={TYPE={
    ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,AxeOneHand=3,AxeTwoHand=4,
    BluntOneHand=5,BluntTwoClose=6,BluntTwoWide=7,SpearTwoWide=8,
    MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,
}}} end
local treeUi=require('scripts.Requiem.perk_tree_ui')
local records={}
local skill=100
local state={funding={},starterPoints=4}
local registry=require('scripts.Requiem.perk_registry').new {
    isOwned=function(perkId) return state.funding[perkId]~=nil end,
    capture=function() error('Read-only snapshot must not begin a transaction') end,
    restore=function() error('Read-only snapshot must not restore character state') end,
}
registry.getPerkPoints=function() return state.starterPoints end
local env=setmetatable({balance=balance,cfg=balance.perks,skillsSection='Skills',
    framework=registry,treeName=function(key) return key end,
    normalizeState=function() end,stateData=state,smithingCommon={byPerkId={}},
    number=function(value,fallback) return tonumber(value) or fallback end,
    l10n=function(key) return key end,descriptionWithPoints=function(value) return value end,
    setDestructionActive=function() error('Read-only snapshot must not apply perks') end,
    getBaseSkill=function(skillId) assert(skillId=='destruction');return skill end,
    currentPoints=function() return state.starterPoints end,
    registerTreePerk=function(owner,perk,tree)
        local record=treeUi.withTree(perk,tree)
        records[perk.id]=record
        owner.registerPerk(record)
    end,
},{__index=_G})
local loader=assert(loadstring(ownedRequirement..'\n'..skillRequirement..'\n'..pointRequirement..'\n'..registration))
setfenv(loader,env);loader()
snapshot=model.snapshot(registry)
assert(#snapshot.nodes==15 and #snapshot.edges==14 and snapshot.points==4)
assert(snapshot.treeId=='destruction' and snapshot.treeName=='PerkTreeDestructionName'
    and #snapshot.trees==1 and snapshot.trees[1].id=='destruction')
assert(find(snapshot,'novice').available and not find(snapshot,'apprentice').available)
local function noPointRequirement(view)
    for _,node in ipairs(view.nodes) do
        for _,requirement in ipairs(node.requirements) do
            assert(not requirement.name:find('PerkRequirementRequiemPoint',1,true),
                'The implicit point gate must never enter the visible requirement card')
        end
    end
end
noPointRequirement(snapshot)
state.funding[id('novice')]='requiem';state.funding[id('apprentice')]='requiem'
snapshot=model.snapshot(registry)
assert(find(snapshot,'adept').available and find(snapshot,'pyromancy').available)
assert(find(snapshot,'cryomancy').available and find(snapshot,'electromancy').available)
assert(find(snapshot,'empowered_casting').available and not find(snapshot,'master').available)
near(find(snapshot,'fire_mastery').x,.02);near(find(snapshot,'frost_mastery').x,.26)
near(find(snapshot,'lightning_mastery').x,.98);near(find(snapshot,'master').y,.11)
state.starterPoints=0;snapshot=model.snapshot(registry)
for _,node in ipairs(snapshot.nodes) do assert(not node.available) end
noPointRequirement(snapshot)
assert(find(snapshot,'apprentice').owned and #snapshot.edges==14)
skill=0;state.starterPoints=4;snapshot=model.snapshot(registry)
assert(not find(snapshot,'pyromancy').available)

-- Additional skill trees intentionally use IDs unrelated to their metadata.
-- The selected tree always includes every member and excludes every outsider.
local additional={
    {id='combat.legacy_alias',treeId='onehanded',group='One Handed'},
    {id=id('not_destruction'),treeId='restoration',group='Restoration'},
}
for _,definition in ipairs(additional) do
    registry.registerPerk(treeUi.withTree({id=definition.id,requirements={},
        localizedName=definition.group,localizedDescription='Other tree.',
        onAdd=function() error('Preview must not purchase') end,
        onRemove=function() error('Preview must not refund') end,
    },{id=definition.treeId,group=definition.group}))
end
local allCount=0
for _,tree in ipairs(registry.getPerkTrees()) do
    local treeSnapshot=model.snapshot(registry,nil,tree.id)
    assert(treeSnapshot.treeId==tree.id and treeSnapshot.treeName==tree.name and #treeSnapshot.trees==3)
    for _,node in ipairs(treeSnapshot.nodes) do
        assert(registry.getPerk(node.id):treeId()==tree.id)
    end
    if tree.id=='destruction' then assert(#treeSnapshot.nodes==15 and #treeSnapshot.edges==14)
    else assert(#treeSnapshot.nodes==1 and #treeSnapshot.edges==0) end
    allCount=allCount+#treeSnapshot.nodes
end
assert(allCount==#registry.getPerkIDs(),'Every registered perk must appear in exactly its declared tree')
local registryReads=0
local batched={}
for key,value in pairs(registry) do batched[key]=value end
batched.getPerk=function(perkId) registryReads=registryReads+1;return registry.getPerk(perkId) end
overview=model.overview(batched)
assert(overview.points==4 and #overview.trees==3 and registryReads==17)
local overviewNodes,overviewEdges,overviewOwned=0,0,0
for _,row in ipairs(overview.trees) do
    local selected=model.snapshot(registry,nil,row.id)
    same(row.nodes,selected.nodes);same(row.edges,selected.edges)
    assert(row.totalCount==#row.nodes and row.ownedCount==(row.id=='destruction' and 2 or 0))
    overviewNodes=overviewNodes+row.totalCount
    overviewEdges=overviewEdges+#row.edges
    overviewOwned=overviewOwned+row.ownedCount
    noPointRequirement(row)
end
assert(overviewNodes==17 and overviewEdges==14 and overviewOwned==2)
snapshot=model.snapshot(registry)
snapshot.trees[1].name='Injected name';snapshot.trees[1].id='Injected tree'
snapshot.nodes[1].requirements[1].name='Injected requirement';snapshot.nodes[1].name='Injected perk'
snapshot.edges[1].from='Injected dependency'
local clean=model.snapshot(registry)
assert(clean.treeName=='PerkTreeDestructionName' and #clean.nodes==15 and #clean.edges==14)
assert(clean.nodes[1].name~='Injected perk' and clean.nodes[1].requirements[1].name~='Injected requirement'
    and clean.edges[1].from~='Injected dependency')
for _,tree in ipairs(clean.trees) do assert(tree.id~='Injected tree' and tree.name~='Injected name') end
assert(records[id('novice')].treeId=='destruction' and registry.getPerk(id('novice')):treeId()=='destruction')
print('PASS owned constellation registry: actual 15-node/14-edge Destruction registration and requirements, all-tree filtering, points, metadata, safe text, isolated read-only snapshots')
