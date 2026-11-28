-- Actual teleport menu + shared selection/focus helpers. Movement only selects;
-- the existing explicit confirmation still owns the committed teleport choice.
local report=print
local mode,element
local sent={}
local actor={}
local I={MWUI={templates={textNormal={},textHeader={}}},
    UI={getMode=function()return mode end,addMode=function()mode='Interface'end,
        removeMode=function()mode=nil end}}
local function vector(x,y)return{x=x,y=y}end
local ui={TYPE={Text=1,Flex=2,Image=3,Container=4},ALIGNMENT={Start=1,Center=2},
    content=function(v)return v end,texture=function(v)return v end,showMessage=function()end}
ui.create=function(layout)
    element={layout=layout,update=function()end,destroy=function()end}
    return element
end
local keys={W=26,S=22,UpArrow=82,DownArrow=81,Enter=40,NP_Enter=88}
package.loaded['openmw.input']={KEY=keys}
package.loaded['openmw.interfaces']=I
package.loaded['openmw.ui']=ui
package.loaded['openmw.self']={object=actor}
package.loaded['openmw.types']={Actor={isDead=function()return false end},Item={},Weapon={},Armor={}}
package.loaded['openmw.util']={vector2=vector,color={rgb=function(...)return{...}end}}
package.loaded['openmw.async']={callback=function(_,f)return f end}
package.loaded['openmw.core']={l10n=function()return function(key)return key end end,
    sendGlobalEvent=function(name,data)sent[#sent+1]={name=name,data=data}end}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.ui_style']={flatPanelTemplate=function(opts)return opts end,
    flatPanelAlpha=function()return 0.68 end}
package.loaded['scripts.Requiem.equipment_stats']={}
package.loaded['scripts.Requiem.item_picker_ui']=nil
dofile('tools/fixtures/floating_window_ui.lua')
local picker=require('scripts.Requiem.item_picker_ui')
local menu=dofile('scripts/Requiem/mysticism_teleport_player.lua')
local function find(text,node)
    local root=node==nil
    node=node or element.layout
    if node.props and node.props.text==text then return node end
    for _,child in ipairs(node.content or{})do local out=find(text,child);if out then return out end end
    if root then return ui.findActionHint(text)end
end
local function findNamed(name,node)
    node=node or element.layout
    if node.name==name then return node end
    for _,child in ipairs(node.content or{})do local out=findNamed(name,child);if out then return out end end
end
local names={'I — One','II — Two','III — Three'}
local function selected(index)
    for i,name in ipairs(names)do
        assert((find(name).props.textColor==picker.selectedTextColor)==(i==index))
    end
end
local function key(code)menu.engineHandlers.onKeyPress({code=code,symbol=''})end
local function open()
    assert(menu.interface.release('mark',true))
    local token=sent[#sent].data.token
    menu.eventHandlers.RequiemMysticismTeleportResult({token=token,result='CHOICE',action='mark',
        empowered=true,options={{slot=1,point={name='One'}},{slot=2,point={name='Two'}},
            {slot=3,point={name='Three'}}}})
    return token
end
open();selected(nil)
local listArea=assert(findNamed('teleportChoiceList'))
assert(listArea.template.alpha==require('scripts.Requiem.balance_config').uiPresentation.itemPickerAreaAlpha
    and listArea.template.padding==0 and listArea.props.size.x==500 and listArea.props.size.y==156,
    'teleport list must use the shared surface without changing row spacing')
assert(#listArea.content[1].content==3 and listArea.content[1].props.gap==12
    and not find('TeleportConfirm',listArea) and not find('TeleportMarkChoose',listArea),
    'teleport surface must contain only choices')
key(keys.S);selected(nil) -- deferred host has not opened yet
menu.engineHandlers.onFrame();menu.engineHandlers.onFrame();assert(mode=='Interface')
local count=#sent
key(keys.W);selected(3);key(keys.S);selected(3)
key(keys.UpArrow);selected(2);key(keys.UpArrow);selected(1);key(keys.W);selected(1)
key(keys.DownArrow);selected(2)
assert(#sent==count,'navigation must not dispatch teleport/choice/payment')
key(keys.Enter);assert(#sent==count,'confirmation remains an explicit menu action')
local above=true
picker.registerKeyboardMenu('another-menu',function()return above end)
key(keys.S);selected(2)
above=false;mode='Console';key(keys.S);selected(2)
mode='Interface';key(keys.S);selected(3)
local grip=assert(findNamed('resizeGrip'))
grip.events.mousePress({button=1,position=vector(0,0)})
grip.events.mouseRelease({button=1,position=vector(90,60)})
local resized=assert(findNamed('teleportChoiceList')).props.size
assert(resized.x==590 and resized.y==216 and #sent==count)
selected(3)
local oldConfirm=find('TeleportConfirm').events.mouseClick
key(keys.E)
oldConfirm()
assert(#sent==count+1 and sent[#sent].data.index==3 and mode==nil)
assert(not picker.keyboardAllowed('teleport-choice'))
key(keys.S);assert(#sent==count+1)
menu.engineHandlers.onLoad();open();selected(nil)
assert(findNamed('teleportChoiceList').props.size.x==590,'reopening keeps chosen width')
ui.screenSize=function() return vector(280,188) end
menu.engineHandlers.onFrame()
assert(element.layout.props.size.x==280 and element.layout.props.size.y<=188)
assert(findNamed('teleportChoiceList').props.size.x<280 and find('TeleportCancel').props.size.y>0)

menu.engineHandlers.onFrame();menu.engineHandlers.onFrame();key(keys.S);selected(1)
menu.engineHandlers.onLoad();assert(mode==nil and not picker.keyboardAllowed('teleport-choice'))
report('PASS: actual teleport-choice keyboard selection/clamps, shared modal focus/deferred host, no Enter/arrow teleport, explicit confirmation and reset cleanup')
