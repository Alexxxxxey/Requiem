-- Actual lockpick selector, keyboard callback and existing selection transaction.
-- Engine rendering is mocked. Any event other than tool selection is rejected.
local report=print
local function vector2(x,y) return {x=x,y=y} end
local input={KEY={W=26,S=22,UpArrow=82,DownArrow=81}}
local mode='Interface'
local I={MWUI={templates={textNormal={},textHeader={}}},UI={getMode=function() return mode end}}
local ui={TYPE={Image='Image',Text='Text',Container='Container',Flex='Flex',Widget='Widget'},
    ALIGNMENT={Start='Start',Center='Center',End='End'},content=function(v)
        return setmetatable(v,{__index={add=table.insert}})
    end,
    texture=function(v) return v end}
local util={vector2=vector2,color={rgb=function(r,g,b) return {r=r,g=g,b=b} end}}
local style={flatPanelTemplate=function(opts) return opts end,flatPanelAlpha=function() return 0.68 end}
local stored={}
local mocks={['openmw.async']={callback=function(_,fn) return fn end},
    ['openmw.storage']={playerSection=function() return {
        getCopy=function(_,key) return stored[key] end,set=function(_,key,val) stored[key]=val end} end},
    ['openmw.core']={l10n=function() return function(key) return key end end},
    ['openmw.interfaces']=I,['openmw.self']={},['openmw.types']={Actor={},Item={},Weapon={},Armor={}},
    ['openmw.ui']=ui,['openmw.util']=util,['openmw.input']=input,
    ['scripts.Requiem.debug_log']={print=function() end,enabled=function() return false end},
    ['scripts.Requiem.ui_style']=style,['scripts.Requiem.equipment_stats']={}}
for name,value in pairs(mocks) do package.loaded[name]=value end
local picker=dofile('scripts/Requiem/item_picker_ui.lua')
local file=assert(io.open('scripts/Requiem/security_lockpicking_player.lua','r'))
local source=file:read('*a');file:close()
local function closure(pattern,name,env)
    local chunk=assert(loadstring(assert(source:match(pattern))..'\nreturn '..name))
    setfenv(chunk,setmetatable(env,{__index=_G}))
    return chunk()
end
local events={}
local choices={
    {recordId='third',name='C',condition=5,maxCondition=10,quality=1,count=2},
    {recordId='first',name='A',condition=8,maxCondition=10,quality=2,count=1},
    {recordId='second',name='B',condition=9,maxCondition=10,quality=3,count=1},
}
local env={ui=ui,util=util,I=I,uiStyle=style,async=mocks['openmw.async'],
    itemPicker=picker,session={recordId='third',token=17,tier=1},overlayElement={},
    closing=false,selectionPending=false,controlsHelpActive=false,turning=false,
    pickAnimationPhase=nil,successPending=false,sceneReady=true,lockAngle=0,
    selectorRowsByRecord={},selectorChoices={},WHITE_TEXTURE={},cfg={debugLogging=false},
    self={object={id='player'}},
    core={sendGlobalEvent=function(name,data)
        assert(name=='RequiemSecurityMinigameSelectTool','navigation attempted lock/wear action: '..tostring(name))
        events[#events+1]=data
    end},
    number=function(v,fallback) return tonumber(v) or fallback or 0 end,
    localized=function(_,_,fallback) return fallback end,
    availableLockpickChoices=function(tier) assert(tier==1);return choices end,
    screenSize=function() return vector2(1920,1080) end,
    textureForLockpickIcon=function(path) return path end,
    show=function() end,
}
env.lockWindow=require('scripts.Requiem.window_placement').new('Selector',
    function()return env.overlayElement end,function()return picker.keyboardAllowed('security-lockpick-selector') end)
env.requestLockpickSelection=closure('(local function requestLockpickSelection.-)\nlocal function screenSize',
    'requestLockpickSelection',env)
env.selectorConditionText=closure('(local function selectorConditionText.-)\nlocal function refreshActiveSelectorCondition',
    'selectorConditionText',env)
local buildSelector=closure('(local function buildLockpickSelector.-)\nlocal function refreshWrenchTuneLabels',
    'buildLockpickSelector',env)
local navigate=closure('(local function onKeyPress.-)\nlocal function onFrame','onKeyPress',env)
picker.registerKeyboardMenu('security-lockpick-selector',function() return env.overlayElement~=nil and env.session~=nil end)
local layout=buildSelector()
assert(env.selectorChoices==choices and #layout.content==5,
    'keyboard catalogue differs from production selector rows')
local listArea=layout.content[1]
assert(listArea.name=='lockpickChoiceList'
    and listArea.template.alpha==require('scripts.Requiem.balance_config').uiPresentation.itemPickerAreaAlpha
    and listArea.template.padding==0 and listArea.props.position.x==8 and listArea.props.position.y==34
    and listArea.props.size.x==288 and listArea.props.size.y==156 and listArea.props.propagateEvents,
    'lockpick list surface changed row coordinates or pointer propagation')
assert(#listArea.content==0 and layout.content[2].content==nil and layout.content[2].props.position.y==6,
    'lockpick title/rows must remain at their original absolute coordinates')
local function key(name)
    return {code=assert(input.KEY[name]),symbol=(name=='W' or name=='S') and name:lower() or ''}
end
local function reset(id)
    env.session={recordId=id or 'third',token=17,tier=1}
    env.overlayElement={};env.closing=false;env.selectionPending=false;env.controlsHelpActive=false
    env.turning=false;env.pickAnimationPhase=nil;env.successPending=false;env.sceneReady=true;env.lockAngle=0
    mode='Interface'
end
navigate(key('S'))
assert(#events==1 and events[1].recordId=='first' and events[1].token==17
    and events[1].player==env.self.object and env.selectionPending==true,
    'keyboard did not reuse the authenticated existing selection transaction')
assert(env.session.recordId=='third','keyboard changed the active tool before GLOBAL acknowledgement')
navigate(key('DownArrow'))
assert(#events==1,'pending tool selection issued another request')
reset('first');navigate(key('DownArrow'))
assert(#events==2 and events[2].recordId=='second','arrow selection ignored displayed order')
reset('second');navigate(key('DownArrow'))
assert(#events==2,'last tool wrapped to first')
reset('third');navigate(key('W'));navigate(key('UpArrow'))
assert(#events==2,'first tool wrapped to last')
reset('first');navigate(key('UpArrow'))
assert(#events==3 and events[3].recordId=='third')

for _,gate in ipairs({'closed','no-session','closing','pending','help','turning','animation','success','not-ready','returning','other-mode','overlay'}) do
    reset('first')
    if gate=='closed' then env.overlayElement=nil
    elseif gate=='no-session' then env.session=nil
    elseif gate=='closing' then env.closing=true
    elseif gate=='pending' then env.selectionPending=true
    elseif gate=='help' then env.controlsHelpActive=true
    elseif gate=='turning' then env.turning=true
    elseif gate=='animation' then env.pickAnimationPhase='insert'
    elseif gate=='success' then env.successPending=true
    elseif gate=='not-ready' then env.sceneReady=false
    elseif gate=='returning' then env.lockAngle=math.rad(2)
    elseif gate=='other-mode' then mode='Console'
    elseif gate=='overlay' then picker.registerKeyboardMenu('fixture-modal',function() return true end)
    end
    local before=#events
    navigate(key('S'))
    assert(#events==before,'keyboard ignored tool-selection '..gate..' gate')
    picker.unregisterKeyboardMenu('fixture-modal')
end
reset('first')
navigate({code=input.KEY.S,symbol='s',withCtrl=true})
navigate({code=999,symbol=''})
assert(#events==3,'modifier/unrelated key changed tool')
-- Mouse selection still calls the exact same ordinary transaction.
layout=buildSelector()
layout.content[5].events.mouseClick()
assert(#events==4 and events[4].recordId=='second' and env.selectionPending==true)
env.selectorChoices={};reset('first');navigate(key('S'))
assert(#events==4,'empty selector sent a tool request')
-- Rebuild the real overlay on a held corner. Pointer hit testing for lock
-- tension uses the same bounds as the moved and resized tool selector.
env.rules={tierNameKey=function()return 'Tier' end}
env.buildLockpickSelector=buildSelector
env.makeOverlay=closure('(local function makeOverlay.-)\nlocal function lockUiViewportSize','makeOverlay',env)
env.pointInsideSelector=closure('(local function pointInsideSelector.-\nend)','pointInsideSelector',env)
reset('second')
env.overlayElement.update=function()end
env.makeOverlay(env.session)
local function panel()return env.overlayElement.layout.content[2] end
local function mouse(handle,event,x,y)handle.events[event]{button=1,position=vector2(x,y)}end
local function grip()return panel().content[#panel().content] end
local x,y=env.selectorRect.x,env.selectorRect.y
assert(grip().name=='resizeGrip' and env.selectorRect.w==304 and env.selectorRect.h==200)
mouse(grip(),'mousePress',x+300,y+196)
mouse(grip(),'mouseMove',x+240,y+92)
mouse(grip(),'mouseRelease',x+240,y+92)
assert(stored.Selector.width==244 and stored.Selector.height==96 and env.lockWindow.offset==2)
assert(env.selectorRowsByRecord.second and not env.selectorRowsByRecord.third)
assert(env.pointInsideSelector(vector2(x+1,y+1)) and not env.pointInsideSelector(vector2(x+270,y+1)))
mouse(panel().content[2],'mousePress',x+10,y+10)
mouse(panel().content[2],'mouseRelease',x-190,y-90)
assert(env.pointInsideSelector(vector2(x-199,y-99)) and not env.pointInsideSelector(vector2(x+1,y+1)))
assert(#events==4,'moving a tool panel triggered a gameplay transaction')
report('PASS: actual lockpick selector rows, shared W/S/arrows/top focus, no-wrap order, existing authenticated tool transaction, pending/tension/animation/help/success/host gates, unchanged mouse selection, no lock/wear action')
