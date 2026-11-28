-- Actual optional/core owners: separation, effect isolation and current load.
local report = print
-- OpenMW adds the Lua5.2 __pairs protocol to LuaJIT (luastate.cpp).
-- The bare-library runner does not install the engine's environment helpers.
local rawPairs = pairs
pairs = function(value)
    local mt = getmetatable(value)
    if type(mt) == 'table' and mt.__pairs then return mt.__pairs(value) end
    return rawPairs(value)
end
package.path = 'optional/requiem_suns_dusk/?.lua;' .. package.path
local cfg = require('scripts.RequiemSunsDusk.balance_config')
local I, refreshes, registrations, opens = {}, 0, 0, 0
local originalMagic = {{id='vanilla_disease'}, {id='requiem_food'}, {id='native_potion'}}
local mutations = 0
setmetatable(originalMagic, {__index = {
    add=function(owner) assert(owner==originalMagic);mutations=mutations+1 end,
    remove=function(owner,id)
        assert(owner==originalMagic);mutations=mutations+1
        for n,s in ipairs(owner) do if s.id==id then table.remove(owner,n);break end end
    end,
    read=function(owner) assert(owner==originalMagic);return owner[1].id end,
}})
local stats = {health={current=70,base=100},magicka={current=20,base=50},fatigue={current=80,base=100}}
local function statsHandles() return {health=stats.health,magicka=stats.magicka,fatigue=stats.fatigue} end
local station={recordId='in_nord_fireplace_01',kind='Static'}
local classifierCalls, foodCalls = 0, 0
local function classifier(o,t) classifierCalls=classifierCalls+1;return o==station and t=='Static' end
local food={foodValue=.2,drinkValue=.4,wakeValue=.5,warmthValue=8,isToxic=true,
    consumeCategory='Raw Meat',primaryEffect='restorehealth',shortBuff=true,dynamicEffects={1}}
local g={
    typesActorSpellsSelf=originalMagic, typesActorActiveSpellsSelf=originalMagic,
    typesPlayerStatsSelf=statsHandles(),
    G_onLoadJobs={},G_settingsChangedJobs={},G_onFrameJobsSluggish={onFrameCookingJobs=function()end},
    G_worldInteractions={cooking={},well={},bathBasin={}}, G_isCookingActivator=classifier,
    dbConsumables={raw_meat=food,ore={foodValue=.3},native_potion={drinkValue=.2}},
    G_getFoodValue=function(item) foodCalls=foodCalls+1;return item.recordId=='raw_meat' and .2 or .1 end,
    NEEDS_HUNGER=true,NEEDS_THIRST=true,NEEDS_TIREDNESS=true,NEEDS_TEMP=true,NEEDS_CLEAN=true,
    NEEDS_HUNGER_BUFFS_DEBUFFS='Buffs and debuffs', DEATH_BY_STARVATION=true,
    saveData={registeredConsumables={},m_hunger={hunger=.8},m_sleep={tiredness=.7}},
}
local function isFood(id) return id=='raw_meat' or id=='cooked_meat' end
local types={Actor={spells=function()return originalMagic end},Ingredient={records={raw_meat={},ore={}}}}
for _,name in ipairs({'Static','Light','Activator'}) do
    types[name]={objectIsInstance=function(o)return o.kind==name end}
end
package.loaded['openmw.interfaces']=I;package.loaded['openmw.types']=types;package.loaded['openmw.self']={}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.cooking_data']={recipes={{createResult=true,resultId='cooked_meat',ingredients={{recordId='raw_meat'}}}}}
package.loaded['scripts.Requiem.ingredient_database']={isFood=isFood}
local attached,frames,resets=0,0,0
local prompts={getPrompts=function()return 'world-rows'end,setActive=function()end,hasPrimaryAction=function()return true end,
    attach=function(value,version)assert(value==g and version==6);attached=attached+1;return true end,
    update=function()frames=frames+1 end,release=function()end,reset=function()resets=resets+1 end}
package.loaded['scripts.Requiem.suns_dusk_world_prompts']=prompts
package.loaded['scripts.Requiem.world_focus']={installSharedRay=function()end}
local coreAdapter=require('scripts.Requiem.suns_dusk_compat_player')
coreAdapter.engineHandlers.onActive();coreAdapter.engineHandlers.onUpdate()
assert(not coreAdapter.interface.isActive() and attached==0)
I.SunsDusk={version=6,getGlobals=function()return g end,
    isConsumable=function(id)return g.saveData.registeredConsumables[id] or g.dbConsumables[id]end,
    addConsumable=function(id,value)registrations=registrations+1;g.saveData.registeredConsumables[id]=value end,
    refreshNeeds=function()refreshes=refreshes+1 end}
coreAdapter.engineHandlers.onActive();coreAdapter.engineHandlers.onFrame()
assert(attached==1 and frames==1 and not coreAdapter.interface.isActive())
assert(coreAdapter.interface.getWorldPrompts()=='world-rows' and coreAdapter.interface.hasWorldPrimaryAction())
assert(not coreAdapter.interface.isCookingTarget(station) and not coreAdapter.interface.getHungerRestore('raw_meat'))
assert(g.dbConsumables.ore and g.G_worldInteractions.cooking and g.DEATH_BY_STARVATION)
assert(g.typesActorSpellsSelf==originalMagic and registrations==0,'presentation changed gameplay without patch')
local player=require('scripts.RequiemSunsDusk.player')
I.RequiemSunsDuskGameplay=player.interface
player.engineHandlers.onActive()
assert(player.interface.isActive() and coreAdapter.interface.isActive())
assert(registrations==1 and refreshes==1)
assert(g.NEEDS_HUNGER_BUFFS_DEBUFFS=='Buffs and debuffs','old forced-debuff rule survived')
assert(not g.G_worldInteractions.cooking and not g.G_onFrameJobsSluggish.onFrameCookingJobs)
assert(g.G_worldInteractions.well and g.G_worldInteractions.bathBasin)
assert(g.G_isCookingActivator==classifier and coreAdapter.interface.isCookingTarget(station))
assert(classifierCalls==1 and not coreAdapter.interface.isCookingTarget({kind='Static',recordId='firewater'}))
assert(not g.dbConsumables.ore and g.dbConsumables.native_potion.drinkValue==.2)
assert(food.foodValue==.2 and food.drinkValue==0 and food.consumeCategory==nil and not food.isToxic)
local cooked=g.saveData.registeredConsumables.cooked_meat
assert(cooked.foodValue==.2 and cooked.isCookedMeal and cooked.primaryEffect==nil and cooked.dynamicEffects==nil)
assert(coreAdapter.interface.getHungerRestore('cooked_meat')==40)
assert(g.G_getFoodValue({recordId='ore'})==nil and foodCalls==0)
assert(g.G_getFoodValue({recordId='raw_meat'})==.2 and foodCalls==1)
assert(not g.DEATH_BY_STARVATION and g.WATER_DURABILITY_DAMAGE==0 and g.CLEAN_DISEASE_DAYS==math.huge)
-- Apply through the exact cached handles used by SD. Native disease rolls,
-- soap/house/need/backpack buffs and water reapplications never reach the actor.
local spellProxy=g.typesActorSpellsSelf
for _,id in ipairs({'vanilla_disease','sd_hunger_5','sd_c_sp_soap_01','sd_backpack_ab'})do
    g.typesActorSpellsSelf:add(id)
    g.typesActorActiveSpellsSelf:add({id=id,effects={0,1}})
end
g.typesActorSpellsSelf:remove('requiem_food');g.typesActorActiveSpellsSelf:remove('native_potion')
assert(mutations==0 and #originalMagic==3)
assert(g.typesActorSpellsSelf:read()=='vanilla_disease')
local readCount=0
for _,spell in pairs(g.typesActorActiveSpellsSelf) do assert(spell.id);readCount=readCount+1 end
assert(readCount==3,'SD can no longer iterate the engine spell collection')
-- Direct starvation/lava/food/corprus/sleep/resource writes are source-local.
for name,stat in pairs(stats) do
    local before=stat.current
    g.typesPlayerStatsSelf[name].current=0
    g.typesPlayerStatsSelf[name].current=999
    assert(stat.current==before)
    stat.current=before-5 -- Native damage / Requiem regeneration remains possible.
    assert(g.typesPlayerStatsSelf[name].current==before-5)
end
originalMagic:add('requiem_food');assert(mutations==1,'another owner lost engine access')
-- UI remains the same interface, layouts and source descriptors with the patch.
coreAdapter.engineHandlers.onFrame();assert(frames==2 and attached==1)
assert(g.NEEDS_HUNGER and g.NEEDS_THIRST and g.NEEDS_TIREDNESS and g.NEEDS_TEMP and g.NEEDS_CLEAN)
assert(g.saveData.m_hunger.hunger==.8 and g.saveData.m_sleep.tiredness==.7)
-- Settings imports cannot undo the gameplay rule, and repeated attachment does
-- not nest wrappers or change persisted need values.
g.DEATH_BY_STARVATION=true;g.G_preventAddingAnyBuffs=false
for _,fn in pairs(g.G_settingsChangedJobs)do fn('settings','DEATH_BY_STARVATION',false)end
assert(not g.DEATH_BY_STARVATION and g.G_preventAddingAnyBuffs and g.typesActorSpellsSelf==spellProxy)
assert(#g.G_settingsChangedJobs==1 and #g.G_onLoadJobs==1)
local saved={registeredConsumables={},m_hunger={hunger=.3},m_sleep={tiredness=.4}}
g.saveData=saved
g.typesActorSpellsSelf=originalMagic;g.typesActorActiveSpellsSelf=originalMagic;g.typesPlayerStatsSelf=statsHandles()
for _,fn in pairs(g.G_onLoadJobs)do fn('onLoad')end
player.engineHandlers.onLoad();player.engineHandlers.onActive()
assert(g.saveData==saved and saved.m_hunger.hunger==.3 and saved.registeredConsumables.cooked_meat)
assert(#g.G_onLoadJobs==1 and g.typesActorSpellsSelf~=originalMagic)
g.typesPlayerStatsSelf.health.current=1;assert(stats.health.current==65)
I.RequiemCooking={open=function(args)assert(args.source=='suns-dusk-innkeeper');opens=opens+1 end}
originalMagic[#originalMagic+1]={id='startcooking_dummy'}
player.engineHandlers.onUpdate(1);player.engineHandlers.onUpdate(1)
assert(opens==1,'innkeeper marker was not redirected exactly once')
-- Disabling/removing the optional interface leaves presentation usable.
I.RequiemSunsDuskGameplay=nil
assert(not coreAdapter.interface.isActive() and not coreAdapter.interface.getFoodData('raw_meat'))
coreAdapter.engineHandlers.onLoad();coreAdapter.engineHandlers.onFrame()
assert(resets==1 and frames==3)
-- Absent / unreviewed SD cannot start the gameplay adapter.
package.loaded['scripts.RequiemSunsDusk.player']=nil;I.SunsDusk=nil
local absent=require('scripts.RequiemSunsDusk.player');absent.engineHandlers.onActive();absent.engineHandlers.onUpdate(1)
assert(not absent.interface.isActive())
package.loaded['scripts.RequiemSunsDusk.player']=nil;I.SunsDusk={version=7,getGlobals=function()error('unreviewed API accessed')end}
local future=require('scripts.RequiemSunsDusk.player');future.engineHandlers.onActive();assert(not future.interface.isActive())
report('PASS: independent world UI, optional food/cooking, source-local magic/resources, settings and current-save lifecycle')
