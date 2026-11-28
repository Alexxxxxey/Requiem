package.loaded['scripts.SunsDusk.lib.temp_water_sources']=true
util={vector3=function(x,y,z)return {x=x,y=y,z=z}end}
G_sluggishScheduler={{},{},{},{},{}};G_onFrameJobsSluggish={};G_onLoadJobs={};G_cellChangedJobs={};G_onFrameJobs={};G_raycastChangedJobs={};G_onMiscUsedJobs={};G_eventHandlers={};G_worldInteractions={}
types={Ingredient={records={}}};dbStatics={};saveData={};self={id='test-player'}
WATER_REFILL=true;WATER_CLEAN_WELLS=true;localizedLiquidNames={water='Water',susWater='Suspicious Water'}
local events={};core={sendGlobalEvent=function(name,data)events[#events+1]={name,data}end};log=function()end
assert(loadfile("/Users/aleksey/Downloads/Sun's Dusk/scripts/SunsDusk/player_modules/p_liquids.lua"))()
local keg={id='test-council-water-ref',recordId='furn_de_kegstand'}
local well=G_worldInteractions.well
assert(well.canInteract(keg,'Static'));assert(not well.canInteract(keg,'Container'))
WATER_REFILL=false;assert(not well.canInteract(keg,'Static'));WATER_REFILL=true
local a=well.getActions(keg,'Static')[1];assert(a.preferred=='Activate' and a.label=='Refill Water');a.handler(keg)
assert(events[1][1]=='SunsDusk_WaterBottles_refillBottlesWell' and events[1][2][1]==self and events[1][2][2]=='water')
a.handler(keg);assert(events[2][1]=='SunsDusk_WaterBottles_refillSpillables')
G_raycastChangedJobs[1]();WATER_CLEAN_WELLS=false
assert(well.getActions(keg,'Static')[1].label=='Refill Suspicious Water')
WATER_CLEAN_ALWAYS=true;assert(well.getActions(keg,'Static')[1].label=='Refill Water')
print('PASS unmodified installed Sun Dusk provider: exact Eight Plates base recognised, native Activate refill dispatch, repeated action, target reset, refill toggle and water-quality settings')
