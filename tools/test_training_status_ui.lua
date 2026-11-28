-- Execute the real read-only training readout. Engine widgets are mocked;
-- mode ownership, transactions and input capture are deliberately unavailable.
local mode = 'Dialogue'
local nativeSize = {x=800,y=600}
local physicalSize = {x=1600,y=1200}
local elements, calls, alpha = {}, {}, .60
local function v2(x,y) return {x=x,y=y} end
local function forbid() error('training status attempted gameplay/input ownership') end
local ui = {
    TYPE={Container='Container',Text='Text'}, ALIGNMENT={Center='Center'},
    content=function(value) return value end,
    screenSize=function() return physicalSize end,
    layers={indexOf=function(name) assert(name=='Notification'); return 1 end},
    create=function(layout)
        local element={layout=layout,updates=0,destroys=0}
        function element:update() self.updates=self.updates+1 end
        function element:destroy() self.destroys=self.destroys+1 end
        elements[#elements+1]=element
        return element
    end,
    showMessage=forbid,
}
ui.layers[1]={size=nativeSize}
package.loaded['openmw.core']={l10n=function(domain)
    assert(domain=='Requiem')
    return function(key,args)
        assert(key=='TrainingLessonsRemaining')
        calls[#calls+1]={remaining=args.remaining,limit=args.limit}
        return 'Осталось уроков на этом уровне: '..args.remaining..' / '..args.limit
    end
end,pause=forbid,sendGlobalEvent=forbid}
package.loaded['openmw.interfaces']={
    UI={getMode=function() return mode end,addMode=forbid,removeMode=forbid,setMode=forbid},
    MWUI={templates={textNormal={}}},
    RequiemLeveling=setmetatable({},{__index=forbid}),
}
package.loaded['openmw.ui']=ui
package.loaded['openmw.util']={vector2=v2}
package.loaded['scripts.Requiem.ui_style']={
    flatPanelAlpha=function() return alpha end,
    flatPanelTemplate=function(opts) return {ownedFlatSurface=true,alpha=opts.alpha,padding=opts.padding} end,
}
local panel=dofile('scripts/Requiem/training_status_ui.lua')
local status={level=3,used=1,limit=5,remaining=4}
assert(not panel.show(status) and #elements==0, 'Readout must not appear outside Training')
mode='Training'
assert(panel.show(status) and #elements==1)
local element=elements[1]
local shell=element.layout
local text=shell.content[1]
assert(shell.layer=='Notification' and not shell.events and not text.events,
    'The readout must use the native non-picking layer and no input handlers')
assert(shell.template.ownedFlatSurface and shell.template.alpha==.60 and shell.props.alpha==nil)
assert(text.props.alpha==1 and text.props.multiline and text.props.wordWrap,
    'Text must wrap independently of the translucent background')
assert(shell.props.relativePosition.x==.5 and shell.props.relativePosition.y==0
    and shell.props.anchor.x==.5 and shell.props.position.y==24)
assert(shell.props.size.x==400 and shell.props.size.y==48)
assert(text.props.position.x+text.props.size.x<=shell.props.size.x
    and text.props.position.y+text.props.size.y<=shell.props.size.y)
assert(calls[#calls].remaining=='4' and calls[#calls].limit=='5')
for _=1,30 do assert(panel.update(status)) end
assert(element.updates==0 and #elements==1, 'Unchanged status rebuilt the UI every frame')
status.used=2;status.remaining=3
assert(panel.update(status) and element.updates==1 and #elements==1)
assert(element.layout.content[1].props.text:find('3 / 5',1,true))
-- Logical-layer sizing wins over Retina physical pixels and only resizes once.
nativeSize.x=320
assert(panel.update(status) and element.updates==2 and element.layout.props.size.x==288)
assert(panel.update(status) and element.updates==2)
alpha=.50
panel.update(status)
assert(element.updates==3 and element.layout.template.alpha==.50
    and element.layout.content[1].props.alpha==1)
status.remaining=0;status.used=5
panel.update(status)
assert(element.layout.content[1].props.text:find('0 / 5',1,true))
assert(status.level==3 and status.used==5 and status.remaining==0 and status.limit==5,
    'Presentation must not mutate the authoritative training status')
for _,otherMode in ipairs({'Dialogue','Console','Interface','TrainingWait'}) do
    mode=otherMode
    assert(not panel.update(status))
    assert(element.destroys==1)
end
panel.hide();panel.hide();assert(element.destroys==1,'Repeated cleanup destroyed a stale element')
mode='Training'
assert(panel.show({level=4,used=0,remaining=5,limit=5}) and #elements==2)
assert(elements[2].layout.content[1].props.text:find('5 / 5',1,true))
assert(not panel.update(nil) and elements[2].destroys==1)
assert(not panel.update({limit=5,remaining=0/0}) and #elements==2)
assert(not panel.update({limit=math.huge,remaining=2}) and #elements==2)
print('PASS: training readout, native-mode gate, logical sizing, wrapped opaque text, unchanged-frame reuse and idempotent cleanup without gameplay/input ownership')
