-- Execute the actual lock-session presenter and shared hint renderer. Mouse/
-- keyboard input still belongs to the minigame and its existing selector.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function v2(x,y)return {x=x,y=y}end
local function find(node,name)
 if node.name==name then return node end
 for _,child in ipairs(node.content or {})do local r=find(child,name);if r then return r end end
end
local created,updated,destroyed=0,0,0
local mode,allowed='Interface',true
local size=v2(1920,1080)
local key={W=1,S=2,Escape=3}
local input={KEY=key,getKeyName=function(code)return ({'W','S','Esc'})[code]end}
local ui={TYPE={Widget='Widget',Image='Image',Text='Text',TextEdit='TextEdit'},ALIGNMENT={Center='Center'},
 content=function(value)return value end,layers={indexOf=function()return 1 end},create=function(layout)
  created=created+1
  return {layout=layout,update=function()updated=updated+1 end,destroy=function()destroyed=destroyed+1 end}
 end}
local labels
local picker={selectedTextColor='normal',disabledTextColor='disabled',keyboardAllowed=function()return allowed end,
 unregisterKeyboardMenu=function()end}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
package.loaded['openmw.input']=input;package.loaded['openmw.ui']=ui
package.loaded['openmw.util']={vector2=v2}
package.loaded['openmw.storage']={playerSection=function()return {}end}
package.loaded['openmw.core']={l10n=function()return function(k)return assert(labels[k],k)end end}
package.loaded['scripts.Requiem.guard_common']={}
package.loaded['scripts.Requiem.item_picker_ui']=picker
package.loaded['scripts.Requiem.context_ui']={keycap=function(label)
 local width=math.max(24,utf8 and utf8.len(label)*8+12 or #label*8+12)
 return {type='Widget',props={size=v2(width,24),propagateEvents=true},content={
  {type='Image',props={propagateEvents=true}},
  {type='Text',props={text=label,size=v2(width,24),propagateEvents=true}}}}
end}
local source=read('scripts/Requiem/security_lockpicking_player.lua')
local function closure(pattern,env,suffix)
 local fn=assert(loadstring(assert(source:match(pattern))..(suffix or '')))
 setfenv(fn,setmetatable(env,{__index=_G}));return fn()
end
local state={controlHints={},I={UI={getMode=function()return mode end}},itemPicker=picker,
 session={},overlayElement={},closing=false,controlsHelpActive=false,sceneReady=true,
 replacementPauseRemaining=0,pickAnimationPhase=nil,selectionPending=false,successPending=false,
 turning=false,lockAngle=0,selectorChoices={{},{}},screenSize=function()return size end,
 L=function(k)return assert(labels[k],k)end}
closure('(function controlHints.destroy%b().-)\nlocal function destroyOverlay',state)
closure('(function controlHints.update%b().-)\nlocal function onKeyPress',state)
local function root()return assert(state.controlHints.surface).element().layout end
local function inspect(node)
 assert(node.type~='TextEdit','passive hints created a focusable editor')
 assert(not node.events,'passive hints installed a mouse/key callback')
 if node.props then assert(node.props.propagateEvents==true,'hint consumed minigame input')end
 for _,child in ipairs(node.content or {})do inspect(child)end
end
for _,locale in ipairs({'ru','en'})do
 labels={}
 for line in io.lines('l10n/Requiem/'..locale..'.yaml')do
  local k,value=line:match('^(%w+): "(.-)"$')
  if k then labels[k]=value end
 end
 for _,dimensions in ipairs({{1920,1080},{960,540},{640,480},{320,240}})do
  size=v2(dimensions[1],dimensions[2]);state.controlHints.update()
  local layout=root();assert(#layout.content==4);inspect(layout)
  assert(layout.props.relativePosition.y==1 and layout.props.anchor.y==1,'strip is not at the screen bottom')
  assert(layout.props.size.x<=size.x and layout.props.size.y<size.y)
  for _,row in ipairs(layout.content)do
   assert(row.props.position.x>=0 and row.props.position.y>=0)
   assert(row.props.position.x+row.props.size.x<=layout.props.size.x+.001)
   assert(row.props.position.y+row.props.size.y<=layout.props.size.y+.001)
  end
  assert(find(layout,'hint.lockAngle.label').props.text==labels.SecurityMinigameAngleAction)
  assert(find(layout,'hint.lockTension.key').content[2].props.text==labels.SettingsBindingMouseLeft)
  assert(find(layout,'hint.lockTool.key').content[2].props.text=='W/S')
  assert(find(layout,'hint.lockExit.key').content[2].props.text=='Esc')
  assert(find(layout,'hint.lockExit.label').props.text==labels.SecurityMinigameExitAction)
  local oldCreated,oldUpdated=created,updated;state.controlHints.update()
  assert(created==oldCreated and updated==oldUpdated,'stable session rebuilt hints each frame')
 end
 for _,gate in ipairs({'tension','return','insert','pending','success','not-ready','no-spare'})do
  state.turning=gate=='tension';state.lockAngle=gate=='return' and math.rad(2) or 0
  state.pickAnimationPhase=gate=='insert' and 'insert' or nil
  state.selectionPending=gate=='pending';state.successPending=gate=='success';state.sceneReady=gate~='not-ready'
  state.selectorChoices=gate=='no-spare' and {{}} or {{},{}}
  state.controlHints.update();local layout=root()
  assert(find(layout,'hint.lockTool.label').props.textColor=='disabled','tool hint ignored '..gate)
  if gate=='tension'then
   assert(find(layout,'hint.lockAngle.label').props.textColor=='disabled')
   assert(find(layout,'hint.lockTension.label').props.textColor=='normal','holding tension hid its release guidance')
  end
  assert(find(layout,'hint.lockExit.label').props.textColor=='normal')
 end
 state.turning=false;state.lockAngle=0;state.pickAnimationPhase=nil;state.selectionPending=false
 state.successPending=false;state.sceneReady=true;state.selectorChoices={{},{}}
 for _,gate in ipairs({'closing','help','foreign','other-owner','no-session','no-overlay'})do
  state.controlHints.update();local old=destroyed
  state.closing=gate=='closing';state.controlsHelpActive=gate=='help';mode=gate=='foreign' and 'Console' or 'Interface'
  allowed=gate~='other-owner';state.session=gate~='no-session' and {} or nil
  state.overlayElement=gate~='no-overlay' and {} or nil
  state.controlHints.update();assert(destroyed==old+1 and not state.controlHints.surface,'strip outlived '..gate)
  state.controlHints.update();assert(destroyed==old+1)
  state.closing=false;state.controlsHelpActive=false;mode='Interface';allowed=true;state.session={};state.overlayElement={}
 end
 state.controlHints.destroy()
end
-- The ordinary overlay cleanup calls this same destroy method, including
-- replacement, reset/load, cancellation and session completion.
state.lockWindow={finish=function()end};state.destroyHelpOverlay=function()end
state.controlHints.update();local old=destroyed
local destroyOverlay=closure('(local function destroyOverlay%b().-)\nlocal function resetLocalState',state,'\nreturn destroyOverlay')
destroyOverlay();assert(destroyed==old+1 and state.overlayElement==nil)
assert(source:find('local function onFrame()\n    controlHints.update()',1,true),'session frame does not refresh its controls')
print('PASS: lock controls use the shared passive strip; RU/EN, four viewport sizes, state gates, stable cache, no editor/input capture and ordinary overlay cleanup')
