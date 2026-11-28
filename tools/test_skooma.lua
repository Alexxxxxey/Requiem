-- Actual LOAD, native queue/priority owner and shared pure reader. Game clocks,
-- active effects and inventory consumption are modeled; native gameplay is not.
local report=print
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.alchemyMvp.skooma
local rules=require('scripts.Requiem.skooma_rules')
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function copy(v)if type(v)~='table'then return v end;local r={};for k,x in pairs(v)do r[k]=copy(x)end;return r end
assert(cfg.euphoriaSeconds==300 and cfg.lethargySeconds==1800)
-- Both phases use ordinary effect seconds, including scaled native Wait/Rest.
for _,scale in ipairs({10,30,120})do
 local state=rules.start(0,0)
 state=rules.project(state,299*scale,299,scale);near(state.remaining,1)
 state=rules.project(state,300*scale,300,scale);assert(state.phase=='lethargy');near(state.remaining,1800)
 state=rules.project(state,300*scale+1799*scale,2099,scale);near(state.remaining,1)
 assert(not rules.project(state,300*scale+1800*scale,2100,scale))
 assert(not rules.project(rules.start(0,0),2100*scale,0,scale))
 local fresh=rules.start(0,0,10)
 local cuts=rules.transitions(fresh,scale);near(cuts[1].at,10);near(cuts[2].at,10+1800)
end
local game,sim,timeScale=0,0,30
local interfaces={}
package.loaded['openmw.interfaces']=interfaces
package.loaded['openmw.core']={magic={EFFECT_TYPE={},effects={records={}}},getGameTime=function()return game end,
 getSimulationTime=function()return sim end,getGameTimeScale=function()return timeScale end}
-- Export only the existing queued-native fixture, not its old test cases.
local prefix=assert(read('tools/test_potion_effect_priority.lua'):match('^(.-)\n%-%- Explicit special perfume'))
prefix=prefix:gsub('    return api\nend','    function api.owner()return script.interfaceName,script.interface end\n    function api.state()return script.interface.getSkoomaState()end\n    function api.statuses()return script.interface.getActiveStatuses()end\n    return api\nend',1)
local fixture=assert(loadstring(prefix..'\nreturn {scenario=scenario,records=records}'))()
local records=fixture.records
records[cfg.recordId]={id=cfg.recordId,name='Skooma',effects={{id=cfg.effectId,duration=300,
 magnitudeMin=1,magnitudeMax=1}}}
local function advance(p,real,skippedGame)
 game=game+real*timeScale+(skippedGame or 0);sim=sim+real
 local nativeElapsed=real+(skippedGame or 0)/timeScale
 for id,row in pairs(p.rows())do
  for _,effect in ipairs(row.effects)do
   effect.durationLeft=effect.durationLeft-nativeElapsed
   if effect.durationLeft<=0 then p.rows()[id]=nil end
  end
 end
 p.update(3)
end
for _,returnsId in ipairs({true,false})do
 for _,enabled in ipairs({true,false})do
  balance.alchemyMvp.potionEffectPriority.enabled=enabled
  local p=fixture.scenario(returnsId)
  local ownerName,owner=p.owner();assert(ownerName=='RequiemPotionPriority')
  interfaces[ownerName]=owner
  local reload=p.reload
  p.reload=function(data)
   reload(data)
   local name,api=p.owner();assert(name==ownerName)
   interfaces[name]=api
  end
  p.consume(cfg.recordId);p.consume(cfg.recordId)
  local beforeNormalization=dofile('scripts/Requiem/pure_bonuses.lua')
  near(beforeNormalization.get(package.loaded['openmw.self'],'maxHealth').maxHealth,50)
  p.update(8)
  assert(p.state().phase=='euphoria');near(p.state().remaining,300)
  assert(interfaces[ownerName].isEffectActive('skooma'))
  local projected,masked=require('scripts.Requiem.scripted_magic_effects').collect()
  assert(#projected==5 and masked['effect:'..cfg.effectId])
  local unique={}
  for _,row in ipairs(projected)do
   assert(row.effectId and row.sourceKey=='Potion' and row.power>0 and row.duration==300)
   assert(not unique[row.icon]);unique[row.icon]=true
  end
  local hud=dofile('optional/requiem_hud/scripts/RequiemHUD/effect_rows.lua')
  local hudRows=hud();assert(#hudRows==5,'Five benefits, no sixth native marker icon')
  for _,row in ipairs(hudRows)do assert(#row==1 and not row.harmful and row[1].fraction==1)end
  local pure=dofile('scripts/Requiem/pure_bonuses.lua')
  local actor=package.loaded['openmw.self']
  local b=pure.get(actor)
  near(b.movementSpeedPercent,25);near(b.attackSpeedPercent,25)
  near(b.handToHandDamage,50);near(b.maxHealth,50);near(b.maxFatigue,500)
  p.rows().foreign={id='foreign',temporary=false,effects={
   {id=balance.pureBonuses.effects.movementSpeed.id,magnitudeThisFrame=10,durationLeft=1000},
   {id=balance.pureBonuses.effects.movementSpeedPenalty.id,magnitudeThisFrame=5,durationLeft=1000}}}
  near(pure.get(actor,'movementSpeedPercent').movementSpeedPercent,30)
  p.rows().foreign=nil
  local count=0;for _,row in pairs(p.rows())do if row.id==cfg.recordId then count=count+1 end end;assert(count==1)
  advance(p,100);p.consume(cfg.recordId);p.update(8);near(p.state().remaining,300)
  local saved=p.save();p.reload(saved);p.update(3);near(p.state().remaining,300)
  assert(#hud()==5,'Current save restores five projected effects through the registered owner')
  advance(p,300);assert(p.state().phase=='lethargy');near(p.state().remaining,1800)
  local withdrawal=hud();assert(#withdrawal==1 and withdrawal[1].harmful)
  near(p.state().penaltyPercent,100);near(pure.get(actor).maxFatigue,0)
  local status=p.statuses()[1];assert(status.clock==nil and status.sourceKey=='Potion')
  near(status.remaining,1800);near(status.duration,1800)
  local savedLethargy=p.save();p.reload(savedLethargy);near(p.state().remaining,1800)
  assert(#hud()==1)
  package.loaded['openmw.types'].NPC={record=function()return {race='khajiit'}end}
  near(p.state().penaltyPercent,50)
  if returnsId then advance(p,1799) else advance(p,0,1799*timeScale)end;near(p.state().remaining,1)
  advance(p,1);assert(p.state().phase=='none' and #p.statuses()==0)
  assert(#hud()==0,'No stale euphoria or withdrawal after expiry')
  p.consume(cfg.recordId);p.update(8);advance(p,300)
  p.consume(cfg.recordId);p.update(8);assert(p.state().phase=='euphoria') -- no accumulated debt
  -- Dispel/native source removal starts the finite withdrawal, not free cleansing.
  for id in pairs(p.rows())do p.rows()[id]=nil end
  p.update(4);assert(p.state().phase=='lethargy');near(p.state().remaining,1800)
 end
end
balance.alchemyMvp.potionEffectPriority.enabled=true
-- Native LOAD source preservation and localized, inert one-marker bottle.
local store=assert(read('tools/test_bug_musk_content.lua'):match('(local function store%b().-)\nlocal source='))
local make=assert(loadstring('local function copy(v)if type(v)~=\'table\'then return v end;local r={};for k,x in pairs(v)do r[k]=copy(x)end;return r end\n'..store..'\nreturn store'))()
for _,locale in ipairs({'ru','en'})do
 local strings={};for k,v in read('l10n/Requiem/'..locale..'.yaml'):gmatch('\n([%w_]+): "([^\n]*)"')do strings[k]=v end
 local function L(key,params)return (assert(strings[key],key):gsub('{([%w_]+)}',function(k)return tostring(assert(params[k],k))end))end
 local original={id=cfg.recordId,name='Native Skooma',model='skooma.nif',icon='skooma.dds',value=500,weight=.5,
  mwscript='',effects={{id='fortifyattribute',affectedAttribute='strength',magnitudeMin=20,magnitudeMax=20}}}
 local potions,rows=make({[cfg.recordId]=original,foreign={id='foreign',value=75}})
 local magic,effects=make({fortifyfatigue={id='fortifyfatigue'}})
 package.loaded['openmw.core']={l10n=function()return L end}
 package.loaded['openmw.content']={RANGE={Self=0},potions={records=potions},magicEffects={records=magic}}
 balance.alchemyMvp.enabled=false
 dofile('scripts/Requiem/potion_catalog_content.lua').engineHandlers.onContentFilesLoaded()
 balance.alchemyMvp.enabled=true
 local bottle=rows[cfg.recordId];assert(bottle.name==original.name and bottle.model==original.model and bottle.icon==original.icon)
 assert(bottle.value==500 and bottle.weight==.5 and #bottle.effects==1 and bottle.mwscript=='')
 assert(bottle.effects[1].id==cfg.effectId and bottle.effects[1].duration==300)
 local effect=effects[cfg.effectId];assert(not effect.hasAttribute and not effect.harmful and not effect.hasSkill)
 assert(not effect.allowsEnchanting and not effect.allowsSpellmaking and effect.unreflectable)
 assert(not effect.description:find('{',1,true) and effect.description:find('500',1,true))
 assert(original.effects[1].id=='fortifyattribute' and rows.foreign.value==75)
end
report('PASS Skooma: exact native LOAD RU/EN, fixed bonuses, nonstacking/refresh and nil/returned native queue, ordinary-priority toggle, five HUD effects from actual interface; euphoria300s then1800effect-seconds, wait/sleep/clock projection, Khajiit50%, current saves, re-dose/Dispel and source preservation')
