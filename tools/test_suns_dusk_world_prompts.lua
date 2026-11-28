-- Actual optional adapter and shared layouts; no third-party module dependency.
local report=print
local clock,mode,hud,paused=0,nil,true,false
local created,fail={},false
local function v(x,y)return {x=x,y=y}end
local function hasKeycap(node)
 if node.name=='requiemInteractionKey' then return true end
 for _,child in ipairs(node.content or {})do if hasKeycap(child)then return true end end
 return false
end
local I={UI={getMode=function()return mode end,isHudVisible=function()return hud end},MWUI={templates={textNormal={},textHeader={}}}}
local core={getRealTime=function()return clock end,isWorldPaused=function()return paused end,
 getGMST=function()return '200 180 130'end,l10n=function()return function(key,args)return key..(args and ':'..args.price or '')end end}
local ui={TYPE={Widget='Widget',Flex='Flex',Text='Text',Image='Image'},ALIGNMENT={Start=0,Center=1},
 content=function(a)return a end,texture=function(a)return a end,create=function(layout)
 if fail then error('renderer failed')end
 local e={layout=layout};function e:update()end;function e:destroy()self.destroyed=true end
 created[#created+1]=e;return e end}
package.loaded['openmw.core']=core;package.loaded['openmw.interfaces']=I;package.loaded['openmw.ui']=ui
package.loaded['openmw.input']={KEY={F=1,R=2,Space=3},getKeyName=function(n)return ({'F','R','Space'})[n]end}
package.loaded['openmw.util']={vector2=v,color={rgb=function()return {}end}}
package.loaded['openmw.async']={callback=function(_,f)return f end}
package.loaded['scripts.Requiem.ui_style']={};package.loaded['scripts.Requiem.item_picker_ui']={}
local module=require('scripts.Requiem.suns_dusk_world_prompts')
assert(module.getPrompts()==nil and not module.hasPrimaryAction())
module.update();module.release();assert(#created==0,'absent mod should be inert')
local object={enabled=true,isValid=function()return true end}
local other={enabled=true,isValid=function()return true end}
local calls,executed,refresh=0,0,0
local action={label='Consume Potion (40g)',preferred='ToggleWeapon',disabled=false,handler=function()executed=executed+1 end}
local eligible=true
local provider={canInteract=function(o,typ)assert(typ=='Potion');return eligible end,
 getActions=function(o,typ)assert(typ=='Potion');calls=calls+1;return {action}end}
local g={G_worldInteractions={consumable=provider},TOOLTIP_RELATIVE_X=50,
 G_raycastResultType='Potion',G_raycastResult={hitObject=object}}
g.G_refreshTooltips=function()
 refresh=refresh+1
 for _,p in pairs(g.G_worldInteractions)do
  if p.canInteract(object,g.G_raycastResultType)then p.getActions(object,g.G_raycastResultType)end
 end
end
assert(not module.attach(g,7),'unreviewed API version must retain original HUD')
assert(module.attach(g,6));assert(module.attach(g,6))
g.G_refreshTooltips();assert(calls==1,'wrapper nesting queried actions twice')
local rows=module.getPrompts(object)
assert(#rows==1 and rows[1].key=='F' and rows[1].action=='SDConsume' and rows[1].detail=='SDPurchasePrice:40')
assert(not module.getPrompts(other) and module.hasPrimaryAction() and not module.hasPrimaryAction(other))
for _=1,10 do module.getPrompts();module.hasPrimaryAction()end
assert(calls==1 and executed==0,'presentation invoked mechanics or provider again')
module.update();assert(g.TOOLTIP_RELATIVE_X==-1000 and #created==1 and calls==2)
assert(created[1].layout.name=='requiemSurvivalPrompts')
module.setActive(true);module.update();assert(created[1].destroyed and #created==1)
clock=.21;module.update();assert(#created==2,'expired companion lease did not restore standalone HUD')
mode='Inventory';module.update();assert(g.TOOLTIP_RELATIVE_X==50 and created[2].destroyed)
assert(not module.hasPrimaryAction());mode=nil
fail=true;local ok=pcall(module.update);assert(not ok);module.release();assert(g.TOOLTIP_RELATIVE_X==50)
fail=false;action.disabled=true;g.G_refreshTooltips()
rows=module.getPrompts();assert(rows[1].disabled and rows[1].detail=='SDPurchasePrice:40')
local originalAction=provider.getActions(object,'Potion')[1]
assert(originalAction==action and originalAction.handler==action.handler and originalAction.disabled)
action.handler();assert(executed==1,'original handler no longer works')
-- Unknown and custom actions keep all original UI, rather than hiding lost rows.
action.customContent=function()return {}end;module.update();assert(g.TOOLTIP_RELATIVE_X==50)
action.customContent=nil
g.G_worldInteractions.extra={canInteract=function()return false end,getActions=function()return {}end}
assert(not module.getPrompts(),'unobserved registry addition must fail open')
g.G_worldInteractions.extra=nil
-- Two competing F descriptors have no public resolved-key accessor: fail open.
g.G_worldInteractions.bathStatic={canInteract=function()return true end,getActions=function()return {{label='Bathe',preferred='ToggleWeapon'}}end}
module.attach(g,6);g.G_refreshTooltips();assert(not module.getPrompts())
assert(module.hasPrimaryAction(),'original SD F still needs protection from core context dispatch')
-- Distinct F/R bathing actions compose, with the native disabled reason retained.
g.G_worldInteractions.consumable=nil
g.G_worldInteractions.bathStatic=nil
g.G_worldInteractions.bathBasin={canInteract=function()return true end,getActions=function()return {
 {label='Get Wet',preferred='ToggleSpell'},
 {label='Bathe (improper clothing)',preferred='ToggleWeapon',disabled=true}}end}
module.attach(g,6);g.G_refreshTooltips();rows=module.getPrompts()
assert(#rows==2 and rows[1].key=='F' and rows[1].action=='SDBathe' and rows[1].detail=='SDRemoveArmor')
assert(rows[2].key=='R' and rows[2].action=='SDGetWet')
module.update();assert(g.TOOLTIP_RELATIVE_X==-1000)
eligible=false;g.G_raycastResultType=nil;module.update();assert(g.TOOLTIP_RELATIVE_X==50)
g.G_raycastResultType='Potion';g.saveData={playerInfo={isInWerewolfForm=true}}
assert(not module.getPrompts());g.saveData=nil
hud=false;assert(not module.getPrompts());hud=true
paused=true;assert(not module.getPrompts());paused=false
module.release()
module.reset();assert(not module.getPrompts(),'load retained a stale action closure')
g.G_refreshTooltips();assert(module.getPrompts(),'fresh owner evaluation did not restore current actions')
module.reset()
-- Wells use native Activate, not F. Observe each real evaluation once, keep
-- the original handler/descriptor and distinguish water quality in our HUD.
local wellCalls,wellDispatch=0,0
local wellAction={label='Refill Water',preferred='Activate',handler=function()wellDispatch=wellDispatch+1 end}
local well={canInteract=function(o,typ)assert(o==object and typ=='Static');return true end,
 getActions=function()wellCalls=wellCalls+1;return {wellAction}end}
g.G_worldInteractions={well=well};g.G_raycastResultType='Static'
module.attach(g,6)
for _,case in ipairs({{'Refill Water','SDRefillWater'},{'Refill water','SDRefillWater'},
 {'Refill Saltwater','SDRefillSaltwater'},{'Refill Suspicious Water','SDRefillSuspiciousWater'}})do
 wellAction.label=case[1];g.G_refreshTooltips()
 local before=wellCalls
 rows=module.getPrompts(object)
 assert(#rows==1 and rows[1].key==false and rows[1].binding=='Activate' and rows[1].action==case[2])
 assert(rows[1].title=='SDWaterSource')
 assert(not module.hasPrimaryAction(),'well claimed Requiem F')
 module.getPrompts();module.getPrompts();assert(wellCalls==before,'well provider evaluated again by presentation')
 module.update();assert(g.TOOLTIP_RELATIVE_X==-1000,'well kept original popup')
 assert(not hasKeycap(created[#created].layout),'Activate keycap remained in standalone prompt')
end
wellAction.preferred='ShiftActivate';g.G_refreshTooltips();rows=module.getPrompts()
assert(rows[1].key=='Shift' and rows[1].binding=='ShiftActivate','Shift modifier was lost')
wellAction.preferred='Activate';g.G_refreshTooltips();rows=module.getPrompts()
-- This is a binding-wide rule, not a special case for wells.
g.G_worldInteractions={tea={canInteract=function()return true end,
 getActions=function()return {{label='Brew Tea',preferred='Activate'}}end}}
module.attach(g,6);g.G_refreshTooltips()
assert(module.getPrompts()[1].key==false,'another Activate provider still displayed Space')
g.G_worldInteractions={well=well};wellAction.label='Refill Water';g.G_refreshTooltips();rows=module.getPrompts()
-- Real compact card model: unnamed well statics need a source caption, not a
-- second copy of the refill action, and must not invent a native Use offer.
package.loaded['openmw.types']={}
object.type={record=function()return {}end}
local cardModel=require('extras.requiem_engine_ui.scripts.RequiemEngineUI.world_card_model')
local card=cardModel.build(object,rows[1],{},true)
assert(card.title=='SDWaterSource' and card.action==nil)
object.type.record=function()return {name='Named well'}end
assert(cardModel.build(object,rows[1],{},true).title=='Named well','native source name was replaced')
local original=well.getActions(object,'Static')[1]
assert(original==wellAction and wellDispatch==0,'presentation mutated/invoked refill handler')
original.handler();assert(wellDispatch==1)
module.setActive(true);module.update();assert(created[#created].destroyed,'card lease did not replace standalone well HUD')
mode='Inventory';module.update();assert(g.TOOLTIP_RELATIVE_X==50);mode=nil
wellAction.disabled=true;g.G_refreshTooltips();rows=module.getPrompts()
assert(rows[1].disabled and rows[1].detail=='SDUnavailable')
wellAction.disabled=nil;wellAction.label='Refill Custom Liquid';g.G_refreshTooltips()
assert(not module.getPrompts());module.update();assert(g.TOOLTIP_RELATIVE_X==50,'custom liquid popup was lost')
wellAction.label='Refill Water';wellAction.customContent=function()return {}end;g.G_refreshTooltips()
assert(not module.getPrompts(),'custom well content was discarded');wellAction.customContent=nil
g.G_worldInteractions.otherWell={canInteract=function()return true end,
 getActions=function()return {{label='Refill Water',preferred='Activate'}}end}
module.attach(g,6);g.G_refreshTooltips();assert(not module.getPrompts(),'contested Activate key was guessed')
g.G_worldInteractions.otherWell=nil
module.reset();assert(not module.getPrompts(),'load retained stale well actions')
g.G_refreshTooltips();assert(module.getPrompts());module.reset()
-- The registered core adapter also loads/updates without Sun's Dusk present.
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.cooking_data']={recipes={}}
package.loaded['scripts.Requiem.ingredient_database']={isFood=function()return false end}
package.loaded['openmw.self']={};package.loaded['openmw.types']={}
package.loaded['scripts.Requiem.suns_dusk_world_prompts']=nil
local adapter=require('scripts.Requiem.suns_dusk_compat_player')
adapter.engineHandlers.onActive();adapter.engineHandlers.onUpdate(1);adapter.engineHandlers.onFrame()
assert(not adapter.interface.isActive() and adapter.interface.getApiVersion()==0)
assert(not adapter.interface.getWorldPrompts())
adapter.engineHandlers.onLoad();adapter.engineHandlers.onInactive()
local context=require('scripts.Requiem.context_ui')
assert(context.keycap('Shift + F',28).props.size.x>28,'long key label clipped')
assert(context.promptLayout('F','Consume').content[1].content[2].props.size.x==8,'key/action spacer missing')
local fkey,rkey=context.keycap('f'),context.keycap('R')
assert(fkey.props.size.x==rkey.props.size.x and fkey.props.size.y==24)
assert(fkey.content[1].props.resource.path==rkey.content[1].props.resource.path)
assert(fkey.content[2].props.text=='F' and rkey.content[2].props.text=='R')
assert(fkey.content[2].props.textSize==rkey.content[2].props.textSize and fkey.content[2].props.textSize<18)
report('PASS: optional Sun\'s Dusk descriptors, original dispatch, disabled states, leases, current-load reset, failure and standalone fallback')
