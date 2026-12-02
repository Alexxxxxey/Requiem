package.loaded['scripts.Requiem.stream_channel']={reset=function()end,start=function()end,update=function()end,stop=function()end,save=function()end,hit=function()end}
-- LuaJIT, repository root. Mocked engine contracts; not an in-game test.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local catalog=require('scripts.Requiem.spell_catalog')
local rules=require('scripts.Requiem.channel_rules')
local id='requiem_alt_levitation'
local def=rules.definition(id)
assert(catalog.get(id).rank=='adept' and catalog.get(id).school=='alteration')
assert(profiles.empoweredDefinition(profiles.get(id))==nil)
for _,row in ipairs({{-10,.6},{25,.6},{50,.6+.4/3},{75,.6+.8/3},{100,1},{200,1},{50.5,.6+.4*25.5/75}})do
 near(rules.speedMultiplier(def.movement,row[1]),row[2])
end
for _,dt in ipairs({1/144,1/60,1/30,.25,1,5})do
 local state={combat=false,grace=0};local total,elapsed=0,0
 while elapsed<5-1e-8 do
  local step=math.min(dt,5-elapsed)
  local cheap,dear=rules.upkeepWindow(state,true,step,3)
  total=total+cheap*2+dear*10;elapsed=elapsed+step
 end
 near(total,26)
 local cheap,dear=rules.upkeepWindow(state,false,1,3);near(cheap,1);near(dear,0)
end
local cheap,dear=rules.upkeepWindow({combat=true,grace=0},true,1,3);near(cheap,0);near(dear,1)
report('PASS: fractional skill/clamps; FPS-independent grace with boundary splitting; combat start/exit')

local magnitude={levitate=5} -- another source must survive our channel
local magicka={current=1000}
local skill={base=100}
local selected=id
local canMove=true
local paused=false
local combat=false
local animation=false
local noises,stops,refreshes=0,0,0
local costMultiplier=1
local effects={getEffect=function(_,key)return {magnitude=magnitude[key] or 0}end,
 modify=function(_,delta,key)magnitude[key]=(magnitude[key] or 0)+delta end}
local Actor={isDead=function()return false end,activeEffects=function()return effects end,canMove=function()return canMove end,
 getSelectedSpell=function()return {id=selected}end,stats={dynamic={magicka=function()return magicka end}}}
package.loaded['openmw.types']={Actor=Actor,NPC={stats={skills={alteration=function()return skill end}}}}
package.loaded['openmw.self']={}
package.loaded['openmw.camera']={}
package.loaded['openmw.nearby']={}
package.loaded['openmw.util']={}
local soundLive, soundStarts, soundStops = false, 0, 0
local failSound = false
package.loaded['openmw.core']={sound={
 playSound3d=function(sound,actor,options)
  if failSound then error('mock sound unavailable') end
  assert(sound=='alteration cast' and options.loop and not soundLive)
  soundLive=true; soundStarts=soundStarts+1
 end,
 stopSound3d=function(sound)assert(sound=='alteration cast');soundLive=false;soundStops=soundStops+1 end,
},isWorldPaused=function()return paused end,l10n=function()return function(k)return k end end}
package.loaded['openmw.ui']={showMessage=function()end}
local diagnostics={}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return true end,print=function(line)diagnostics[#diagnostics+1]=line end}
package.loaded['scripts.Requiem.casting_vfx']={update=function()end,release=function()end,start=function()end,stop=function()end,maintainHands=function()end}
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function(_,rate)return rate*costMultiplier end}
local I={RequiemThreat={isInCombat=function()return combat end,isEngineCombat=function()return false end},
 RequiemChannelAnimation={start=function()animation=true;return true end,stop=function()animation=false end,isActive=function()return animation end},
 RequiemSpellNoise={emitCast=function()noises=noises+1 end},RequiemMovement={refresh=function()refreshes=refreshes+1 end},
 RequiemCastingController={channelStopped=function()stops=stops+1 end}}
package.loaded['openmw.interfaces']=I
local provider=dofile('scripts/Requiem/detect_channel_player.lua')
I.RequiemDetectChannel=provider.interface
local api=provider.interface
local function start()assert(api.setExternalActive(true,'test',id));assert(api.isActive() and animation);near(magnitude.levitate,6)end
local function stopped()assert(not api.isActive() and not animation and not soundLive);near(magnitude.levitate,5)end
start();provider.engineHandlers.onUpdate(1);near(magicka.current,998)
combat=true;provider.engineHandlers.onUpdate(2);near(magicka.current,994)
provider.engineHandlers.onUpdate(2);near(magicka.current,982) -- 1s grace + 1s combat
combat=false;provider.engineHandlers.onUpdate(1);near(magicka.current,980)
assert(noises==1 and soundStarts==0 and soundStops==0) -- provider remains silent
api.setExternalActive(false,'release');stopped()
assert(diagnostics[#diagnostics]:find('spent=20.000',1,true))
start();magicka.current=.1;provider.engineHandlers.onUpdate(1);stopped();near(magicka.current,0)
assert(stops==2)
assert(diagnostics[#diagnostics]:find('spent=0.100',1,true))
magicka.current=100;start();selected='other';provider.engineHandlers.onUpdate(.1);stopped();selected=id
start();canMove=false;provider.engineHandlers.onUpdate(.1);stopped();canMove=true
start();animation=false;provider.engineHandlers.onUpdate(.1);stopped()
start();local saved=provider.engineHandlers.onSave();assert(saved.nativeEffectId=='levitate' and saved.applied==1)
provider.engineHandlers.onLoad(saved);stopped()
start();provider.engineHandlers.onInactive();stopped()
start();paused=true;local before=magicka.current;provider.engineHandlers.onUpdate(100);near(magicka.current,before);paused=false
api.setExternalActive(false,'release');stopped()
-- Starting already in combat is expensive immediately; no recast grace exploit.
combat=true;costMultiplier=.45;magicka.current=100;start();provider.engineHandlers.onUpdate(1);near(magicka.current,95.5)
api.setExternalActive(false,'release');stopped()
near(api.getPreview(id).combat,4.5);near(api.getPreview(id).outOfCombat,.9)
-- Provider replacement retains the existing single active owner.
combat=false;start();selected=balance.detectLife.spellId
assert(api.setExternalActive(true,'switch','life'));near(magnitude.levitate,5)
api.setExternalActive(false,'release');assert(not api.isActive())
assert(not soundLive and soundStarts==soundStops)
failSound=true;selected=id;start();api.setExternalActive(false,'release');stopped();failSound=false
report('PASS: maintained provider never plays a sustain sound')
report('PASS: actual maintained provider; release/zero/death/selection/animation/load/inactive; other Levitate preserved; noise once; owner replacement')

-- Execute actual controller channel branches, including generic profile routing.
local src=read('scripts/Requiem/casting_controller_player.lua')
local function extract(name,nextName)
 return assert(src:match('(local function '..name..'%b().-)\nlocal function '..nextName))
end
local prepSound=false
local prepVfx=false
local prepAnimation=false
local env=setmetatable({castVfx={release=function()end},castingStatus={blocksMagic=function()return false end,magicAttempt=function()return true end,blocksSpell=function()return false end,castTimeMultiplier=function()return 1 end},selectedStaffEnchantment=function()return false end,empoweredForReady=function()return false end,profiles=profiles,I=I,Actor=Actor,self={},cfg={},lower=function(v)return string.lower(tostring(v or ''))end,
 selectedSpellId=function()return selected end,setCastMode=function(mode)envMode=mode end,
 stopPreparedAudio=function()prepSound=false end,stopCastingVfx=function()prepVfx=false end,
 startCastingVfx=function()prepVfx=true end,
 startPreparationAnimation=function()prepAnimation=true;animation=true;return true end,
 preparationAnimationReady=function()return animation end,
 stopPreparationAnimation=function()prepAnimation=false;animation=false end,
 startPreparedWindupSound=function()prepSound=true end,
 setRitualMovementLocked=function()end,
 L=function(k)return k end,ui={showMessage=function()end},number=function(v,d)return tonumber(v) or d end,
 requiemDebugEnabled=function()return false end,reflectCfg={},telekinesisCfg={},detectLifeCfg={},detectObjectsCfg={}}, {__index=_G})
local function install(name,nextName)
 local fn=assert(loadstring(extract(name,nextName)..'\nreturn '..name));setfenv(fn,env);env[name]=fn()
end
install('channelSpellProvider','channelInterface')
install('channelInterface','setChannel')
install('setChannel','startPreparationAnimation')
install('beginChannelPreparation','updateChannelPreparation')
install('updateChannelPreparation','resetPressState')
install('resetReadyState','beginReadyPress')
install('beginReadyPress','updateReadyHeld')
install('updateReadyHeld','endReadyPress')
install('endReadyPress','applyNativePulse')
install('resetPressState','beginPress')
install('beginPress','updateHeld')
install('updateHeld','endPress')
install('endPress','resetReadyState')
selected=id;magicka.current=100;costMultiplier=1
assert(env.channelSpellProvider(id)==id and env.channelInterface(id)==api)
env.beginReadyPress();assert(not api.isActive() and envMode=='preparing' and prepSound)
env.updateReadyHeld(.25);assert(not api.isActive() and prepSound)
env.updateReadyHeld(.25);assert(api.isActive() and envMode=='channel' and not prepSound and prepVfx and prepAnimation);assert(not env.readyEmpowered)
env.beginPress();assert(env.pressKind==nil) -- no second Quick owner during Ready
env.endReadyPress();stopped();assert(envMode=='none')
env.beginPress();assert(not api.isActive() and prepSound and env.pressKind=='channel')
env.updateHeld(.5);assert(api.isActive() and not prepSound)
env.beginReadyPress();assert(env.readyProfile==nil) -- no Ready owner during Quick
env.endPress();stopped();assert(envMode=='none')
for _,ready in ipairs({false,true}) do
 local begin=ready and env.beginReadyPress or env.beginPress
 local update=ready and env.updateReadyHeld or env.updateHeld
 local finish=ready and env.endReadyPress or env.endPress
 begin();update(.1);assert(not api.isActive() and prepSound);finish();stopped();assert(not prepSound and not prepVfx and not prepAnimation)
 begin();selected='other';update(.1);stopped();assert(not prepSound);selected=id
 begin();canMove=false;update(.1);stopped();assert(not prepSound);canMove=true
 begin();animation=false;update(.1);stopped();assert(not prepSound)
end
report('PASS: configurable channel preparation, early release/selection/death cancellation, silent sustain')
report('PASS: actual controller Quick/Ready routes, no release/native executor, mutual exclusion')

-- Actual owned movement adapter branch, native flight math, no sprint multiplier.
local moveSrc=read('scripts/Requiem/movement.lua')
local moveChunk=assert(moveSrc:match('(local function applyMovementSpeed.-)\nlocal function snapshotTrainingPosition'))
moveChunk=assert(moveSrc:match('(local function runDirectionMultiplier.-)\nlocal function npcRunDirectionMultiplier'))..'\n'..moveChunk
moveChunk=assert(moveSrc:match('(local function sprintDirectionAllowed.-)\nlocal function isPlayerSprintRequested'))..'\n'..moveChunk
local assignedSpeed
local ratio=.6
local controls={movement=1,sideMovement=0,run=true}
local gmst={fBaseRunMultiplier=1.6,fMinFlySpeed=100,fMaxFlySpeed=500,fEncumberedMoveEffect=0}
local menv=setmetatable({self={controls=controls},I=I,cfg={playerRunSpeedMultiplier=2.4,sprintSpeedMultiplier=1.35,movementInputThreshold=.05},dodgeCfg={},
 types={Creature={}},clamp=function(v,l,h)return math.max(l,math.min(h,v))end,
 number=function(v,d)return tonumber(v) or d end,isNpcActor=function()return false end,
 calculateMovementTarget=function()return 1,0,1,1,100,100 end,
 recoverPlayerMovementInput=function()return 1,0,'RAW'end,
 desiredModifiedSpeedForWalk=function()return 0 end,
 concentrationMovement=function()return {mode='levitation',multiplier=ratio}end,
 Actor={canMove=function()return true end,activeEffects=function()return {getEffect=function()return {magnitude=1}end}end,
 getCapacity=function()return 500 end,getEncumbrance=function()return 200 end},
 core={getGMST=function(k)return gmst[k]end},
 setPlayerSpeedAdapter=function(_,value)assignedSpeed=value;return 0,0 end},{__index=_G})
local loader=assert(loadstring(moveChunk..'\nreturn applyMovementSpeed'));setfenv(loader,menv);local apply=loader()
for _,r in ipairs({.6,.733333333,.866666667,1})do
 ratio=r;apply(50,0,true,true,false,.1)
 local nativeFlight=100+.01*(assignedSpeed+1)*400
 near(nativeFlight,240*r)
 assert(controls.movement==1 and controls.sideMovement==0)
end
report('PASS: real movement adapter native flight target equals 60–100% normal land run, excludes sprint/dodge')

-- LOAD registration is a zero-cost inert selector with no duration/magnitude.
local content={RANGE={Self=0},magicEffects={records={levitate={}}},spells={TYPE={Spell=0},records={}}}
local contentSrc=read('scripts/Requiem/content.lua')
local chunk=assert(contentSrc:match('(local function alterationSpellBalance.-)\nlocal function registerConjurationStatusSpells'))
local cenv=setmetatable({balance=balance,content=content,LPreferred=function(k)return k end},{__index=_G})
loader=assert(loadstring(chunk..'\nreturn registerCuratedAlterationSpell'));setfenv(loader,cenv);assert(loader()(catalog.get(id)))
local rec=content.spells.records[id];local fx=content.magicEffects.records[rec.effects[1].id]
assert(rec.cost==0 and rec.effects[1].id~='levitate' and rec.effects[1].duration==0)
assert(fx.hasDuration==false and fx.hasMagnitude==false and fx.allowsEnchanting==false and fx.allowsSpellmaking==false)

-- Actual MWE modifier removes fixed native effects and one-shot cost presentation.
local mweSrc=read('scripts/Requiem/magic_window_extender_integration.lua')
chunk=assert(mweSrc:match('(local function makeTooltipModifier.-)\nlocal function customPercentEffectIds'))
local layout={blocks={}}
local uenv=setmetatable({balance=balance,breakdown=function()return {rank='adept',baseCost=0,finalCost=0}end,
 findNamedLayout=function(l)return l end,rankLabel=function(v)return v end,rounded=tostring,
 number=function(v,d)return tonumber(v) or d end,l10n=function(k)return k end,
 textLine=function(_,name,text)return {name=name,text=text}end,
 channelPreview=function()return {outOfCombat=2,combat=10,grace=3,speed=1}end,
 alterationPerks=require('scripts.Requiem.alteration_perks'),hasAlterationPerk=function()return false end,
 spellCatalog=catalog,summonDurationPreview=function()end,boundDurationPreview=function()end,mageArmorDurationPreview=function()end,
 knock={definition=function()end},intervalV=function()return {}end,
 insertBeforeEffects=function(l,b)l.blocks[#l.blocks+1]=b end,removeNativeEffectsBlock=function(l)l.nativeRemoved=true end,
 ui={TYPE={Flex=1},ALIGNMENT={Start=1},content=function(v)return v end}},{__index=_G})
loader=assert(loadstring(chunk..'\nreturn makeTooltipModifier'));setfenv(loader,uenv)
loader()({Constants={Colors={}}})(id,layout)
local found={};for _,block in ipairs(layout.blocks)do for _,line in ipairs(block.content or {})do found[line.name]=line.text end end
assert(layout.nativeRemoved and found.requiemChannelUpkeep and found.requiemConcentration and found.requiemDescription)
assert(not found.requiemFinalCost and not found.requiemArmorDuration)
assert(found.requiemRank:find('adept'))
report('PASS: LOAD selector; MWE Adept/concentration/upkeep presentation with no native duration or upfront cost')

local stoppedSource=assert(src:match('channelStopped = (function%b().-)%,\n        getMode'))
loader=assert(loadstring('return '..stoppedSource));setfenv(loader,env)
I.RequiemCastingController.channelStopped=loader()
selected=id;magicka.current=10;env.beginReadyPress();env.updateReadyHeld(.5);assert(envMode=='channel')
magicka.current=0;provider.engineHandlers.onUpdate(.01);stopped()
assert(envMode=='none' and env.readyChannelProvider==nil and env.readyProfile==nil)
local useHandler
local bindEnv=setmetatable({selectedStaffEnchantment=function()return false end,profiles=profiles,I=I,cfg={},channelSpellProvider=env.channelSpellProvider,spellStance=function()return true end,
 selectedSpellId=function()return id end,input={bindAction=function(_,cb)useHandler=cb end},
 async={callback=function(_,cb)return cb end},requiemDebugEnabled=function()return false end},{__index=_G})
bindEnv.READY_USE_INPUT='RequiemPreparedUse'
bindEnv.gameplayInput=dofile('tools/gameplay_input_test_fixture.lua')(I,package.loaded['openmw.core'],bindEnv.input)
bindEnv.gameplayInput.registerPhysical(bindEnv.READY_USE_INPUT,function()return bindEnv.rawResolvedUse end)
loader=assert(loadstring(extract('bindReadyAction','setCastMode')..'\nreturn bindReadyAction'));setfenv(loader,bindEnv)
assert(loader()());assert(useHandler(nil,true)==false and bindEnv.rawReadyCast==true)
assert(useHandler(nil,false)==false and bindEnv.rawReadyCast==false)
report('PASS: actual Use binding suppresses native cast; zero Magicka clears controller ownership immediately')

-- Water Breathing uses the same real provider and controller helpers above.
local water='requiem_alt_water_breathing'
local stance='spell'
Actor.STANCE={Spell='spell'};Actor.getStance=function()return stance end
env.spellStance=function()return stance=='spell' end
selected=water;magicka.current=100;costMultiplier=1
magnitude.waterbreathing=1 -- unrelated racial/item effect must survive
assert(catalog.get(water).rank=='apprentice' and profiles.prepareTime(profiles.get(water),false)==2)
assert(not profiles.quickCastEnabled(profiles.get(water)) and not profiles.empoweredDefinition(profiles.get(water)))
env.beginPress();assert(env.pressKind=='blocked' and not api.isActive());env.endPress()
for _,reason in ipairs({'release','stance','spell','death','animation'})do
 env.beginReadyPress();env.updateReadyHeld(1.9)
 assert(not api.isActive() and magnitude.waterbreathing==1 and magicka.current==100)
 if reason=='release' then env.endReadyPress()
 else
  if reason=='stance' then stance='weapon' elseif reason=='spell' then selected=id
  elseif reason=='death' then canMove=false else animation=false end
  env.updateReadyHeld(.1);env.endReadyPress()
 end
 assert(not api.isActive() and not prepSound and magnitude.waterbreathing==1)
 stance='spell';selected=water;canMove=true
end
-- Fixed upkeep must not query the combat detector, even while in combat.
local oldThreat=I.RequiemThreat
I.RequiemThreat={isInCombat=function()error('flat channel queried combat')end}
for _,dt in ipairs({1/144,1/30,.25,1})do
 magicka.current=100;env.beginReadyPress();env.updateReadyHeld(2)
 assert(api.isActive() and magnitude.waterbreathing==2 and magicka.current==100 and not prepSound)
 local elapsed=0
 while elapsed<2-1e-8 do local step=math.min(dt,2-elapsed);provider.engineHandlers.onUpdate(step);elapsed=elapsed+step end
 near(magicka.current,94);env.endReadyPress();assert(magnitude.waterbreathing==1)
end
for _,reason in ipairs({'stance','spell','death','magicka','load','inactive'})do
 magicka.current=100;env.beginReadyPress();env.updateReadyHeld(2)
 if reason=='load' then provider.engineHandlers.onLoad(provider.engineHandlers.onSave())
 elseif reason=='inactive' then provider.engineHandlers.onInactive()
 else
  if reason=='stance' then stance='weapon' elseif reason=='spell' then selected=id
  elseif reason=='death' then canMove=false else magicka.current=.01 end
  provider.engineHandlers.onUpdate(.1)
 end
 assert(not api.isActive() and magnitude.waterbreathing==1 and envMode=='none')
 stance='spell';selected=water;canMove=true
end
I.RequiemThreat=oldThreat
stance='weapon';env.beginReadyPress();assert(not api.isActive() and not env.readyProfile)
assert(not api.setExternalActive(true,'test',water));stance='spell'
content.magicEffects.records.waterbreathing={}
local loadWater=assert(loadstring(assert(contentSrc:match('(local function alterationSpellBalance.-)\nlocal function registerConjurationStatusSpells'))..'\nreturn registerCuratedAlterationSpell'))
setfenv(loadWater,cenv);assert(loadWater()(catalog.get(water)))
assert(content.spells.records[water].cost==0 and content.spells.records[water].effects[1].id~= 'waterbreathing')
uenv.breakdown=function()return {rank='apprentice',baseCost=0,finalCost=0}end
uenv.channelPreview=function()return {upkeep=3,preparation=2}end
loader=assert(loadstring(chunk..'\nreturn makeTooltipModifier'));setfenv(loader,uenv)
local waterLayout={blocks={}};loader()({Constants={Colors={}}})(water,waterLayout)
assert(waterLayout.nativeRemoved)
local rows={};for _,block in ipairs(waterLayout.blocks)do for _,line in ipairs(block.content or {})do rows[line.name]=line.text end end
assert(rows.requiemRank:find('apprentice') and rows.requiemConcentration=='WaterBreathingMechanics' and rows.requiemChannelUpkeep=='ChannelFlatUpkeep')
-- Native OSSC action is blocked independently of Requiem Quick Cast.
local handlers={}
bindEnv.input.actions={OSSC_QuickCast={}}
bindEnv.input.bindAction=function(key,cb)handlers[key]=cb end
bindEnv.selectedSpellId=function()return water end
bindEnv.readyActionBound=false
loader=assert(loadstring(extract('bindReadyAction','setCastMode')..'\nreturn bindReadyAction'));setfenv(loader,bindEnv);loader()()
assert(handlers.OSSC_QuickCast(nil,true)==false)
bindEnv.selectedSpellId=function()return id end;assert(handlers.OSSC_QuickCast(nil,true)==true)
report('PASS: Water Breathing free 2s preparation, restrictions, native contribution cleanup, flat FPS-independent upkeep without combat queries, LOAD/MWE, OSSC opt-out')

local audioOptions
local audioEnv=setmetatable({stopPreparedWindupSound=function()end,
 preparationSoundConfig=function()return {soundBySchool={alteration='alteration cast'}}end,
 number=env.number,lower=env.lower,spellSchool=function()return 'alteration'end,cfg={},self={},
 core={sound={playSound3d=function(_,_,options)audioOptions=options end}}},{__index=_G})
local audioLoader=assert(loadstring(extract('startPreparedWindupSound','stopPreparedAudio')..'\nreturn startPreparedWindupSound'))
setfenv(audioLoader,audioEnv);local play=audioLoader()
assert(play(water,'ready-channel',2,false) and audioOptions.loop==false)
assert(play(id,'other-prepared',2) and audioOptions.loop==true)
report('PASS: concentration preparation sound is one-shot; other prepared audio retains its prior loop behavior')

-- Water Walking: common windup and animation-ready gate; shallow swimming allowed, deep water blocked.
local walking='requiem_alt_water_walking'
local swimming=false
local surfaceSwimming=false
local shallowDepth=120
local providerSelf=package.loaded['openmw.self']
providerSelf.cell={hasWater=true,waterLevel=0}
providerSelf.getBoundingBox=function()error("Depth guard must not use pose bounds")end
setmetatable(providerSelf,{__index=function(_,key)
 if key=='position' then return {z=swimming and (surfaceSwimming and -shallowDepth or -600) or 0} end
end})
package.loaded['openmw.core'].getGMST=function()error('Depth guard must not use swim-height GMST')end
Actor.isSwimming=function()return swimming end
local poseReady=true
env.preparationAnimationReady=function()return poseReady end
local function beginWalking()
 env.beginReadyPress();assert(not api.isActive())
 env.updateReadyHeld(balance.magicCasting.channelAnimation.windupSeconds)
end
env.cfg.channelAnimation=balance.magicCasting.channelAnimation
selected=walking;stance='spell';combat=false;magicka.current=100
magnitude.waterwalking=2
assert(catalog.get(walking).rank=='apprentice' and profiles.prepareTime(profiles.get(walking),false)==balance.magicCasting.channelAnimation.windupSeconds)
assert(not profiles.quickCastEnabled(profiles.get(walking)) and not profiles.empoweredDefinition(profiles.get(walking)))
env.beginPress();assert(env.pressKind=='blocked' and not api.isActive());env.endPress()
for _,dt in ipairs({1/144,1/30,.25,1})do
 magicka.current=100;combat=false;beginWalking()
 assert(api.isActive() and magnitude.waterwalking==3 and envMode=='channel')
 local elapsed=0
 while elapsed<1-1e-8 do local step=math.min(dt,1-elapsed);provider.engineHandlers.onUpdate(step);elapsed=elapsed+step end
 near(magicka.current,99)
 combat=true;provider.engineHandlers.onUpdate(.1);near(magicka.current,98.5) -- no grace
 combat=false;provider.engineHandlers.onUpdate(.1);near(magicka.current,98.4)
 env.endReadyPress();assert(magnitude.waterwalking==2 and not api.isActive() and not prepSound)
end
for _,reason in ipairs({'stance','spell','death','magicka','load','inactive','animation','swimming'})do
 selected=walking;stance='spell';canMove=true;magicka.current=100;swimming=false
 beginWalking();assert(api.isActive())
 if reason=='load' then provider.engineHandlers.onLoad(provider.engineHandlers.onSave())
 elseif reason=='inactive' then provider.engineHandlers.onInactive()
 else
  if reason=='stance' then stance='weapon' elseif reason=='spell' then selected=id
  elseif reason=='death' then canMove=false elseif reason=='animation' then animation=false elseif reason=='swimming' then swimming=true else magicka.current=.01 end
  provider.engineHandlers.onUpdate(.1)
 end
 assert(not api.isActive() and magnitude.waterwalking==2 and envMode=='none' and not prepSound)
end
stance='spell';selected=walking;canMove=true;magicka.current=100;swimming=false
combat=true;beginWalking();provider.engineHandlers.onUpdate(1);near(magicka.current,95)
env.beginPress();assert(env.pressKind==nil);env.endReadyPress()
local cheap,dear,transition=rules.upkeepWindow({combat=false,grace=0},true,.1,0)
near(cheap,0);near(dear,.1);assert(transition=='COMBAT_DRAIN')
content.magicEffects.records.waterwalking={};assert(loadWater()(catalog.get(walking)))
assert(content.spells.records[walking].effects[1].duration==0)
uenv.channelPreview=function()return api.getPreview(walking)end
loader=assert(loadstring(chunk..'\nreturn makeTooltipModifier'));setfenv(loader,uenv)
local walkingLayout={blocks={}};loader()({Constants={Colors={}}})(walking,walkingLayout)
assert(walkingLayout.nativeRemoved)
local walkingRows={};for _,block in ipairs(walkingLayout.blocks)do for _,line in ipairs(block.content or {})do walkingRows[line.name]=line.text end end
assert(walkingRows.requiemConcentration=='WaterWalkingMechanics' and walkingRows.requiemRank:find('apprentice'))
bindEnv.selectedSpellId=function()return walking end;assert(handlers.OSSC_QuickCast(nil,true)==false)
report('PASS: Water Walking prepared native channel, 1/5 upkeep without grace at multiple FPS, all cleanup paths, source preservation, exclusivity, Quick restrictions, LOAD/MWE')

-- Underwater rejection before preparation, on preparation completion, and upkeep.
combat=false;selected=walking;magicka.current=100;swimming=true
env.beginReadyPress();assert(not api.isActive() and not env.readyChannelProvider and not prepSound)
assert(not api.setExternalActive(true,'test',walking));assert(magnitude.waterwalking==2)
swimming=false;env.beginReadyPress();swimming=true;env.updateReadyHeld(.1)
assert(not api.isActive() and not prepSound and not env.readyChannelProvider and magicka.current==100)
swimming=false;poseReady=false;env.beginReadyPress()
env.updateReadyHeld(1);assert(not api.isActive() and magicka.current==100 and magnitude.waterwalking==2)
poseReady=true;env.updateReadyHeld(0);assert(api.isActive() and magnitude.waterwalking==3)
env.endReadyPress();assert(magnitude.waterwalking==2)
env.beginReadyPress();env.updateReadyHeld(.1);env.endReadyPress()
assert(not api.isActive() and magnitude.waterwalking==2 and magicka.current==100)
report('PASS: Water Walking waits for completed pose, rejects deep-water start/direct route, cancels on deep immersion during preparation/active, preserves unrelated effects')

-- Surface swimming stays legal irrespective of breathing effects/camera.
swimming=true;surfaceSwimming=true;selected=walking;magicka.current=100
assert(api.canStart(walking));beginWalking();assert(api.isActive())
provider.engineHandlers.onUpdate(.1);assert(api.isActive())
surfaceSwimming=false;provider.engineHandlers.onUpdate(.1);assert(not api.isActive())
assert(magnitude.waterwalking==2)
assert(not api.canStart(walking)) -- waterbreathing from unrelated source is still present
surfaceSwimming=true;providerSelf.cell.hasWater=false;assert(api.canStart(walking));providerSelf.cell.hasWater=true
local limit=profiles.get(walking).channel.maxWaterDepth
for _,depth in ipairs({120,200,limit}) do
 shallowDepth=depth;assert(api.canStart(walking));beginWalking();assert(api.isActive())
 provider.engineHandlers.onUpdate(.1);assert(api.isActive());env.endReadyPress()
end
shallowDepth=limit+.01;assert(not api.canStart(walking))
assert(rules.waterDepth(10,0)==0)
assert(rules.waterDepth(100,300)==200) -- nonzero cell water level
providerSelf.cell.waterLevel=nil;assert(not api.canStart(walking));providerSelf.cell.waterLevel=0
report('PASS: surface/shallow swimming and exact limit allowed, deep water rejected, invalid water data rejected, independent of pose/breathing/camera')

-- Emergency Slowfall uses the actual Quick channel with weapon stance.
local slow='requiem_alt_slowfall'
selected=slow;stance='weapon';canMove=true;swimming=false;magicka.current=100
magnitude.slowfall=3
assert(catalog.get(slow).rank=='novice' and profiles.quickCastEnabled(profiles.get(slow)))
assert(not profiles.empoweredDefinition(profiles.get(slow)))
local initialNoises=noises
for _,dt in ipairs({1/144,1/60,1/30,.25,1})do
 magicka.current=100;env.beginPress()
 assert(not api.isActive());env.updateHeld(.3)
 assert(api.isActive() and magnitude.slowfall==13 and env.pressKind=='channel')
 local elapsed=0
 while elapsed<1-1e-8 do
  local step=math.min(dt,1-elapsed);provider.engineHandlers.onUpdate(step);elapsed=elapsed+step
 end
 near(magicka.current,98);env.endPress();assert(not api.isActive() and magnitude.slowfall==3)
end
assert(noises==initialNoises+5)
env.beginPress();env.updateHeld(.3);magicka.current=.01;provider.engineHandlers.onUpdate(1)
assert(not api.isActive() and magnitude.slowfall==3);env.endPress()
selected=slow;magicka.current=100;env.beginPress();selected=walking
provider.engineHandlers.onUpdate(.1);assert(not api.isActive() and magnitude.slowfall==3);env.endPress()
content.magicEffects.records.slowfall={};assert(loadWater()(catalog.get(slow)))
assert(content.spells.records[slow].effects[1].duration==0)
assert(api.getPreview(slow).mechanicsKey=='SlowfallMechanics')
report('PASS: Slowfall actual Quick channel with weapon, 2/s at multiple FPS, one noise per activation, release/zero/selection cleanup, native source preservation and inert LOAD')

-- New tooltips use the common MWE modifier and remove vanilla effect rows.
uenv.balance=balance;uenv.types=package.loaded['openmw.types'];uenv.self=providerSelf
for _,spell in ipairs({slow,'requiem_alt_jump'})do
 uenv.channelPreview=function()return api.getPreview(spell)end
 local jumpLayout={blocks={}}
 loader=assert(loadstring(chunk..'\nreturn makeTooltipModifier'));setfenv(loader,uenv)
 loader()({Constants={Colors={}}})(spell,jumpLayout)
 assert(jumpLayout.nativeRemoved)
 local rows={};for _,block in ipairs(jumpLayout.blocks)do for _,line in ipairs(block.content or {})do rows[line.name]=line.text end end
 if spell==slow then assert(rows.requiemConcentration=='SlowfallMechanics')
 else assert(rows.requiemJumpCharge=='JumpChargeMechanics')end
end
report('PASS: Slowfall and Jump actual MWE mechanics sections, no native duration/magnitude rows')
for _,kind in ipairs({'feather','burden'})do
 local spell='requiem_alt_'..kind
 uenv.channelPreview=function()return nil end
 local layout={blocks={}}
 loader=assert(loadstring(chunk..'\nreturn makeTooltipModifier'));setfenv(loader,uenv)
 loader()({Constants={Colors={}}})(spell,layout)
 assert(layout.nativeRemoved)
 local found=false
 for _,block in ipairs(layout.blocks)do for _,line in ipairs(block.content or {})do
  if line.name=='requiemMobility' then assert(line.text==(kind=='feather' and 'FeatherMechanics' or 'BurdenMechanics'));found=true end
 end end
 assert(found)
end
report('PASS: Feather/Burden actual MWE mechanics block replaces native double payload/carry-point rows')

-- Every older maintained spell must own standard Use exactly like Quick.
local legacy={
 {'requiem_telekinesis','telekinesis'},
 {'requiem_firesparks','requiem_firesparks'},{'requiem_icewind','requiem_icewind'},{'requiem_lightning_sparks','requiem_lightning_sparks'},
 {'requiem_detect_life_spell','life'}, {'requiem_detect_key_spell','key'},
 {'requiem_detect_enchantment_spell','enchantment'}, {'requiem_detect_container_spell','container'},
 {'requiem_shalidors_mirror','reflect'}, {'requiem_arcane_ward_1','ward'},
}
local live, requestedProvider, starts=false,nil,0
local mock={canStart=function(p)assert(not p:find('detect-',1,true));return true end,
 setExternalActive=function(active,reason,p)live=active;requestedProvider=p;if active then starts=starts+1 end;return true end,
 isActive=function()return live end}
I.RequiemTelekinesis=mock;I.RequiemDetectChannel=mock;I.RequiemReflectChannel=mock
bindEnv.selectedSpellId=function()return selected end
env.spellStance=function()return true end;canMove=true
for _,entry in ipairs(legacy) do
 selected=entry[1];assert(profiles.get(selected).type=='channel')
 env.beginReadyPress();env.updateReadyHeld(.1);env.endReadyPress();assert(not live)
 env.beginPress();env.updateHeld(.1);assert(not live);env.endPress();assert(not live)
 env.beginPress();env.updateHeld(.35);assert(live);env.updateHeld(5);assert(live);env.endPress();assert(not live)

 assert(useHandler(nil,true)==false and bindEnv.rawReadyCast)
 local before=starts
 env.beginReadyPress();assert(not live and starts==before)
 env.updateReadyHeld(.1);assert(not live);env.updateReadyHeld(.25)
 assert(live and starts==before+1 and envMode=='channel')
 assert(requestedProvider==entry[2],'Legacy channel must retain its explicit provider alias')
 env.updateReadyHeld(.1);assert(live and starts==before+1 and not env.readyEmpowered)
 env.beginPress();assert(env.pressKind==nil)
 assert(useHandler(nil,false)==false);env.endReadyPress();assert(not live and envMode=='none')
 env.beginReadyPress();selected='other';env.updateReadyHeld(.1);assert(not live and env.readyProfile==nil)
 selected=entry[1];env.beginReadyPress();env.updateReadyHeld(.35);live=false;env.updateReadyHeld(.1);assert(envMode=='none' and env.readyProfile==nil)
 env.beginReadyPress();canMove=false;env.updateReadyHeld(.1);assert(not live and envMode=='none');canMove=true
end
selected='vanilla_spell';assert(useHandler(nil,true)==true)
report('PASS: seven legacy plus three Destruction channels intercept standard Use; correct providers; hold/release/recast/selection/death/provider stop; no native release or second owner')
