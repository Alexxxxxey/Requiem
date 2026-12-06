-- Actual developer command owner: normal starts/loads never provision a test kit.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function loadModule(path,modules)
    local env=setmetatable({require=function(name)return assert(modules[name],name)end},{__index=_G})
    local chunk=assert(loadstring(read(path),'@'..path));setfenv(chunk,env);return chunk()
end
local finished=false
local skillCalls,spellsAdded=0,0
local printed,events={},{}
local cfg={enabled=true,setAlterationSkill=100,setMysticismSkill=100,setAllSkills=100,
    grantAllImplementedSpells=true,additionalSpellIds={'utility'},chargeTest={enabled=false}}
local skill={base=5}
local known={}
function known:add(record)spellsAdded=spellsAdded+1;self[record.id]=record end
local player={object={id='player'}}
local core={l10n=function()return function(key)return key end end,
    magic={spells={records={spell={id='spell'},utility={id='utility'}}}},
    sendGlobalEvent=function(name,data)events[#events+1]={name=name,data=data}end}
local modules={
    ['openmw.core']=core,['openmw.self']=player,
    ['openmw.types']={Actor={spells=function()return known end},
        Player={isCharGenFinished=function(actor)assert(actor==player);return finished end},
        NPC={stats={skills={alteration=function()return skill end,mysticism=function()return skill end}}}},
    ['openmw.interfaces']={RequiemLeveling={debugSetSkillBase=function(_,value)
        assert(value==100);skillCalls=skillCalls+1;return true end}},
    ['openmw.ui']={CONSOLE_COLOR={Info=1},printToConsole=function(message)printed[#printed+1]=message end},
    ['scripts.Requiem.balance_config']={magic={alteration={testBootstrap=cfg}}},
    ['scripts.Requiem.spell_catalog']={implemented=function()return {{id='spell'}}end},
    ['scripts.Requiem.skill_model']={activeIds=function()return {'alteration','mysticism'}end},
}
local api=loadModule('scripts/Requiem/alteration_test_starter_player.lua',modules)
assert(api.interfaceName=='RequiemDeveloperTests' and not api.interface.isActive())
assert(api.engineHandlers.onInit==nil,'No initialization callback may issue developer gear')
api.eventHandlers.RequiemAlterationMageArmorTestSetup();api.engineHandlers.onUpdate(100)
assert(skill.base==5 and spellsAdded==0 and skillCalls==0 and #events==0)
api.engineHandlers.onConsoleCommand('lua','other-command')
assert(#events==0 and #printed==0)
api.engineHandlers.onConsoleCommand('lua','requiemtest')
assert(not api.interface.isActive() and #events==0 and printed[1]=='DeveloperTestGrantFinishChargen',
    'Early test setup must not overwrite the pending class profile')
finished=true
api.engineHandlers.onConsoleCommand('lua',' lua RequiemTest ')
assert(api.interface.isActive() and #events==1 and events[1].name=='RequiemDeveloperTestGrant'
    and events[1].data.actor==player.object and printed[2]=='DeveloperTestGrantRequested')
-- GLOBAL owns inventory and dispatches this pre-existing setup only after its
-- ordinary unpaused/finished-character gate. This test delivers that reply.
api.eventHandlers.RequiemAlterationMageArmorTestSetup();api.engineHandlers.onUpdate(1)
assert(skill.base==100 and spellsAdded==2 and skillCalls==2)
api.eventHandlers.RequiemAlterationMageArmorTestSetup();api.engineHandlers.onUpdate(1)
assert(spellsAdded==2 and skillCalls==2,'A repeated setup reply does not repeat local grants')
api.engineHandlers.onConsoleCommand('lua','rqtest')
api.eventHandlers.RequiemAlterationMageArmorTestSetup();api.engineHandlers.onUpdate(1)
assert(#events==2 and spellsAdded==2 and skillCalls==4,'Another explicit command may repeat developer setup')
local saved=api.engineHandlers.onSave()
assert(saved.testsActive==true)
api.engineHandlers.onLoad(saved);api.engineHandlers.onUpdate(100)
assert(api.interface.isActive() and #events==2 and skillCalls==4 and spellsAdded==2,
    'A current activated save retains carry permission without issuing another kit')
api.engineHandlers.onLoad(nil);api.engineHandlers.onUpdate(100)
assert(not api.interface.isActive() and #events==2 and skillCalls==4,
    'A fresh character has no test activation')

finished=false
api.engineHandlers.onConsoleCommand('', 'lua rqclothes')
assert(#events==2 and printed[#printed]=='DeveloperTestGrantFinishChargen')
assert(not api.interface.isCarryBonusActive())
finished=true
for _, name in ipairs({'lua RequiemClothes', 'rqclothes'}) do
    api.engineHandlers.onConsoleCommand('', name)
    local request=events[#events]
    assert(request.name=='RequiemClothingTestGrant' and request.data.actor==player.object)
    api.engineHandlers.onUpdate(1)
    assert(api.interface.isCarryBonusActive() and not api.interface.isActive() and skillCalls==4 and spellsAdded==2)
end
assert(#events==4, 'Each explicit wardrobe command requests only the fitting clothes')

-- Execute the actual debug-carry branch independently of the unrelated native
-- stat application below it. Config enablement alone must not supply headroom.
local body=assert(read('scripts/Requiem/attribute_effects.lua'):match(
    'local function collectBonuses%(%)\n(.-)\n        local perks = I.RequiemPerks'))
local env={self={type='player'},Player='player',I={},pure={get=function()return {}end},
    balance={magic={alteration={testBootstrap={enabled=true,debugCarryWeightBonus=50000}}}},
    number=function(value,default)return tonumber(value)or default end}
setmetatable(env,{__index=_G})
local chunk=assert(loadstring('return function()\n'..body..'\n    end\n    return bonuses\nend'))
setfenv(chunk,env);local collect=chunk()
assert(collect().carryWeight==nil,'Fresh normal gameplay cannot receive test carry weight')
env.I.RequiemDeveloperTests=api.interface
local fittingSave=api.engineHandlers.onSave()
api.engineHandlers.onLoad(nil)
assert(collect().carryWeight==nil)
api.engineHandlers.onLoad(fittingSave)
assert(not api.interface.isActive() and #events==4)
assert(collect().carryWeight==50000 and collect().debugCarryWeight==50000)
api.engineHandlers.onConsoleCommand('lua','rqtest')
assert(api.interface.isActive() and collect().carryWeight==50000, 'Both commands share a single carry allowance')
api.engineHandlers.onLoad(saved)
assert(collect().carryWeight==50000 and collect().debugCarryWeight==50000)
env.self.type='npc';assert(collect().carryWeight==nil,'NPCs never inherit developer player headroom')

-- The separate developer cell cannot refill a chest just because the player
-- enters/re-enters. Its existing batch processor runs only an explicit fill.
local filled,stock=0,0
local inventory={countOf=function()return stock end}
local chest={isValid=function()return true end}
local actor={isValid=function()return true end,
    cell={name='Character Stuff Wonderland',getAll=function()return {chest}end}}
local chestApi=loadModule('scripts/Requiem/developer_test_chest_global.lua',{
    ['openmw.world']={createObject=function(id,count)
        assert(id=='test_weapon' and count==1)
        return {moveInto=function(_,inv)assert(inv==inventory);filled=filled+1;stock=stock+1 end}
    end},
    ['openmw.types']={Container={objectIsInstance=function(value)return value==chest end,
        record=function()return {name='Requiem Test Chest'}end,inventory=function()return inventory end},
        Weapon={records={test_weapon={}}},Armor={records={}},Ingredient={records={}},Potion={records={}}},
    ['openmw.util']={},
    ['scripts.Requiem.balance_config']={developerTestChest={enabled=true}},
    ['scripts.Requiem.developer_test_chest_catalog']={targets={{id='test_weapon',count=1}}},
    ['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end},
})
chestApi.engineHandlers.onPlayerAdded(actor);chestApi.engineHandlers.onUpdate()
assert(filled==0,'Entering the developer cell cannot autonomously supply test items')
chestApi.eventHandlers.RequiemDeveloperTestGrant({actor=actor});chestApi.engineHandlers.onUpdate()
assert(filled==1)
stock=0;actor.cell.name='Another cell';chestApi.engineHandlers.onUpdate()
actor.cell.name='Character Stuff Wonderland';chestApi.engineHandlers.onUpdate()
assert(filled==1,'Re-entering cannot refill previously taken test items')
chestApi.eventHandlers.RequiemDeveloperTestGrant({actor=actor});chestApi.engineHandlers.onUpdate()
assert(filled==2,'An explicit repeat command may refill the developer chest')
print('PASS: explicit console-only test activation, chargen guard, cumulative setup, repeat command, current-save carry opt-in without load grants and normal unboosted player')
