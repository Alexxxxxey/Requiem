-- Actual contextual chooser closures, panel and shared picker. Instrument only
-- engine services and the pre-existing equip/inspection action boundary.
local report=print
local state={mode=nil,created={},equipped={},captured=false,probes={}}
local function vector2(x,y)return {x=x,y=y}end
local ui={TYPE={Image='Image',Text='Text',Container='Container',Flex='Flex',Widget='Widget'},
    ALIGNMENT={Start='Start',Center='Center',End='End'},content=function(v)return setmetatable(v,{__index={add=table.insert}}) end,
    texture=function(v)return v end,screenSize=function()return vector2(1920,1080)end}
function ui.create(layout)
    local element={layout=layout,updates=0}
    function element:update()self.updates=self.updates+1 end
    function element:destroy()self.destroyed=true end
    state.created[#state.created+1]=element
    return element
end
local I={UI={getMode=function()return state.mode end,addMode=function(mode)state.mode=mode end,
    removeMode=function()state.mode=nil end},MWUI={templates={textNormal={},textHeader={},box={}}}}
local input={KEY={W=17,S=31,UpArrow=200,DownArrow=208,Enter=28,NP_Enter=156}}
local modules={
    ['openmw.storage']={playerSection=function()
        local values={}
        return {getCopy=function(_,key)return values[key] end,set=function(_,key,value)values[key]=value end}
    end},
    ['openmw.async']={callback=function(_,fn)return fn end},
    ['openmw.core']={l10n=function()return function(k)return k end end,getGMST=function()return '210 180 125'end},
    ['openmw.input']=input,['openmw.interfaces']=I,['openmw.ui']=ui,['openmw.self']={},
    ['openmw.types']={Actor={},Item={},Weapon={},Armor={}},
    ['openmw.util']={vector2=vector2,color={rgb=function(r,g,b)return {r=r,g=g,b=b}end}},
    ['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end},
    ['scripts.Requiem.ui_style']={flatPanelTemplate=function(opts)return opts end,flatPanelAlpha=function()return .68 end},
    ['scripts.Requiem.equipment_stats']={},
}
for name,value in pairs(modules)do package.loaded[name]=value end
local picker=dofile('scripts/Requiem/item_picker_ui.lua')
package.loaded['scripts.Requiem.item_picker_ui']=picker
local contextUi=dofile('scripts/Requiem/context_ui.lua')
package.loaded['scripts.Requiem.context_ui']=contextUi
dofile('tools/fixtures/action_hints_ui.lua')
local originalRow=picker.itemRow
picker.itemRow=function(opts)
    local layout=originalRow(opts);layout.testRow=opts;return layout
end
local function read(path)local f=assert(io.open(path));local value=f:read('*a');f:close();return value end
local source=read('scripts/Requiem/context_actions_player.lua')
local env=setmetatable({itemPicker=picker,contextUi=contextUi,ui=ui,core=modules['openmw.core'],util=modules['openmw.util'],I=I,
    probeChoices={},probeChoiceOffset=0,PROBE_VISIBLE_ROWS=5,
    localized=function(key)return key end,
    validObject=function(object)return object and object.valid~=false end,
    availableProbes=function()return state.probes end,
    destroyPrompt=function()end,
    captureControls=function()state.captured=true end,
},{__index=_G})
env.placement=require('scripts.Requiem.window_placement')
env.probeWindow=env.placement.new('ProbeChoice',function()return env.choice end,function()return env.ownsInterfaceMode end)
local destroy=assert(source:match('(local function destroyChoice%b().-)\nlocal function captureControls'))
local chunk=assert(loadstring(destroy..'\nreturn destroyChoice'));setfenv(chunk,env)
env.destroyChoice=chunk()
env.closeChoice=function()env.destroyChoice();state.captured=false end
env.equipProbeAndInspect=function(row,target)
    state.equipped[#state.equipped+1]={row=row,target=target}
    env.closeChoice()
end
local chooser=assert(source:match('(local function rebuildProbeChoice%b().-)\nlocal function actionContainer'))
chunk=assert(loadstring(chooser..'\nreturn openProbeChoice,onKeyPress,onMouseWheel'));setfenv(chunk,env)
local open,key,wheel=chunk()
local keyHandler=key
key=function(event)
    if env.probeHints then env.probeHints.onFrame() end
    local result=keyHandler(event)
    if env.probeHints then env.probeHints.onFrame() end
    return result
end
assert(source:find('onKeyPress=onKeyPress',1,true) and source:find('onMouseWheel=onMouseWheel',1,true),
    'production key/wheel callbacks are not registered')
local function event(name)
    return {code=input.KEY[name],symbol=(name=='W' or name=='S') and name:lower() or ''}
end
local function walk(node,fn)
    if fn(node)then return node end
    for _,child in ipairs(node.content or {})do local found=walk(child,fn);if found then return found end end
end
local function rows()
    local out={}
    walk(env.choice.layout,function(node)if node.testRow then out[#out+1]=node.testRow end end)
    return out
end
local function text(value)
    return walk(env.choice.layout,function(node)return node.props and node.props.text==value end) or ui.findActionHint(value)
end
local function selected()
    local choice=env.probeChoices[env.probeChoiceIndex or 0]
    return choice and (choice.title or choice.label)or nil
end
local function fill(count)
    state.probes={}
    for i=1,count do state.probes[i]={id='probe_'..i,name='Probe '..i,condition=i,maxCondition=100,count=i,
        icon='probe.dds',item={id='item_'..i,valid=true}}end
end
local target={id='locked_container',valid=true}
assert(key(event('S'))==false and wheel(-1,0)==false)
fill(8);open(target)
assert(state.mode=='Interface' and env.ownsInterfaceMode and state.captured)
assert(#rows()==5 and rows()[1].title=='Probe 1' and env.probeChoiceIndex==nil)
walk(env.choice.layout,function(node)
    if node.testRow then
        assert(not node.events or not node.events.mouseMove,
            'Probe choices must not create item tooltips, including late hover after selection')
        assert(node.testRow.icon=='probe.dds' and node.testRow.detail and node.testRow.rightText,
            'Removing the popup must retain the inline icon, condition and count')
    end
end)
local listArea=assert(walk(env.choice.layout,function(node)return node.name=='contextChoiceList'end))
assert(listArea.template.alpha==require('scripts.Requiem.balance_config').uiPresentation.itemPickerAreaAlpha
    and listArea.template.padding==0 and listArea.props.size.x==298 and listArea.props.size.y==266,
    'probe list surface changed its fixed row/scrollbar geometry')
assert(not walk(listArea,function(node)return node.props and node.props.text=='ContextProbeChoiceTitle'end),
    'probe title belongs outside the list surface')
key(event('Enter'));assert(#state.equipped==0 and env.choice~=nil,'Enter without a choice activated a probe')
key(event('S'))
assert(selected()=='Probe 1' and rows()[1].selected)
for _=1,5 do key(event('DownArrow'))end
assert(selected()=='Probe 6' and env.probeChoiceOffset==1 and rows()[1].title=='Probe 2')
assert(#state.equipped==0,'navigation equipped a probe or started an inspection')
for _=1,20 do key(event('DownArrow'))end
assert(selected()=='Probe 8' and env.probeChoiceOffset==3)
assert(text('ContextCancel')and rows()[1].title=='Probe 4' and #rows()==5)
local updates=env.choice.updates
key(event('S'));assert(env.choice.updates==updates,'last choice wrapped/rebuilt')
key(event('UpArrow'));assert(selected()=='Probe 7' and #state.equipped==0)
key(event('DownArrow'));assert(selected()=='Probe 8')
picker.registerKeyboardMenu('overlay',function()return true end)
assert(key(event('W'))==false and key(event('Enter'))==false and selected()=='Probe 8')
picker.unregisterKeyboardMenu('overlay')
state.mode='Console';assert(key(event('S'))==false and key(event('Enter'))==false)
state.mode='Interface'
assert(key({code=input.KEY.S,symbol='s',withCtrl=true})==false)
assert(key({code=999,symbol='x'})==false)
assert(key(event('NP_Enter'))==true)
assert(#state.equipped==1 and state.equipped[1].row==state.probes[8] and state.equipped[1].target==target,
    'confirmation did not dispatch the exact existing selected probe callback')
assert(env.choice==nil and not env.ownsInterfaceMode and state.mode==nil)
assert(key(event('S'))==false and not picker.keyboardAllowed('context-probe'))
open(target);assert(env.probeChoiceIndex==nil and env.probeChoiceOffset==0)
key(event('UpArrow'));assert(selected()=='Probe 8','initial Up did not reach the last probe')
key(event('Escape'));assert(env.choice==nil and #state.equipped==1,'Cancel activated a probe')
open(target)
wheel(-1,0)
assert(env.probeChoiceOffset==3 and rows()[1].title=='Probe 4' and #state.equipped==1,'wheel performed an action')
key(event('S'));assert(selected()=='Probe 1' and env.probeChoiceOffset==0)
-- The shared scrollbar's own down button moves the real viewport without
-- recreating the root UI or losing the chooser's keyboard owner.
local element=env.choice
assert(text('v').events.mouseClick()==false)
assert(env.choice==element and env.probeChoiceOffset==1 and rows()[1].title=='Probe 2')
rows()[1].onClick()
assert(#state.equipped==2 and state.equipped[2].row==state.probes[2] and env.choice==nil,
    'existing mouse selection changed')
fill(1);open(target)
assert(#rows()==1 and text('ContextCancel')and not text('v'),'short probe list acquired a scrollbar')
picker.showTooltip('probe-fixture',vector2(100,100),{title='Probe tooltip',rows={}})
local tooltip=state.created[#state.created]
env.closeChoice()
assert(tooltip.destroyed,'closing the probe selector retained its tooltip')
fill(0);open(target)
assert(#rows()==0 and text('ContextProbeNoTools')and text('ContextCancel'))
key(event('S'));key(event('Enter'))
assert(env.choice~=nil and #state.equipped==2,'empty placeholder activated a probe')
key(event('S'));assert(selected()=='ContextProbeNoTools');key(event('Escape'))
assert(env.choice==nil and #state.equipped==2)
open({valid=false});assert(env.choice==nil,'invalid target opened a probe chooser')

fill(8);open(target)
local grip=assert(walk(env.choice.layout,function(node)return node.name=='resizeGrip'end))
grip.events.mousePress({button=1,position=vector2(100,100)})
grip.events.mouseRelease({button=1,position=vector2(175,208)})
assert(#rows()==7 and env.probePageRows==7 and env.probeChoiceOffset==0)
wheel(-1,0)
assert(env.probeChoiceOffset==1 and text('ContextCancel'))
env.closeChoice()

-- Optional pagination must not change the existing unpaginated service hubs.
local clicks=0
local panel=contextUi.choicePanel('Service',{{label='Repair',onClick=function()clicks=clicks+1 end},
    {label='Cancel',onClick=function()end}},{width=310})
local repair=assert(walk(panel,function(node)return node.props and node.props.text=='Repair'end))
local serviceList=assert(walk(panel,function(node)return node.name=='contextChoiceList'end))
assert(serviceList.props.size.x==258 and serviceList.props.size.y==58 and serviceList.template.padding==0,
    'unpaginated service list changed its row spacing')
local function parentOf(node,child)
    for _,entry in ipairs(node.content or {})do if entry==child then return node end;local found=parentOf(entry,child);if found then return found end end
end
assert(parentOf(panel,repair).events.mouseClick()==false and clicks==1)
assert(not walk(panel,function(node)return node.props and node.props.text=='v'end))
report('PASS: actual probe chooser/panel/shared input, adjacent highlight/scroll/bounds, Enter exact callback and Cancel, no arrow equipment/inspection, ownership/mode/modifier guards, wheel/scrollbar/mouse/empty lifecycle and unchanged unpaginated service choices')
