-- Exercise action hint labels, native text bounds and lifecycle independently
-- of the inventory view; late native releases must never use a newer row.
local binding,created,updated,destroyed=nil,0,0,0
local function v2(x,y)return {x=x,y=y}end
local function find(node,name)
    if node.name==name then return node end
    for _,child in ipairs(node.content or {}) do local result=find(child,name);if result then return result end end
end
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
local input={KEY={E=1,R=2,H=3,Escape=4,F=5},CONTROLLER_BUTTON={A=0,B=1}}
function input.getKeyName(code)
    return ({[1]='E',[2]='R',[3]='H',[4]='Escape',[5]='F',[9]='K'})[code]
end
package.loaded['openmw.input']=input
package.loaded['openmw.util']={vector2=v2}
package.loaded['openmw.core']={l10n=function(context)
    assert(context=='Requiem');return function(key)assert(key=='SettingsMarkFavoriteName');return 'Отметить в избранном'end
end}
package.loaded['openmw.storage']={playerSection=function(name)
    assert(name=='OMWInputBindings');return {get=function(_,key)assert(key=='favorite');return binding end}
end}
package.loaded['scripts.Requiem.guard_common']={markFavoriteBindingSettingKey='favorite'}
package.loaded['scripts.Requiem.item_picker_ui']={disabledTextColor='disabled',selectedTextColor='normal'}
package.loaded['scripts.Requiem.context_ui']={keycap=function(label)
    local width=math.max(24,#label*8+12)
    return {type='Widget',props={size=v2(width,24)},content={{type='Image',props={}},
        {type='Text',template={type='Text'},props={text=label,textSize=16,textShadow=true,size=v2(width,24)}}}}
end}
package.loaded['openmw.ui']={TYPE={Widget='Widget',Text='Text',TextEdit='TextEdit'},ALIGNMENT={Center='Center'},
    content=function(value)return value end,create=function(layout)
        created=created+1
        return {layout=layout,update=function()updated=updated+1 end,destroy=function()destroyed=destroyed+1 end}
    end}
local hints=require('scripts.Requiem.loadout_action_hints')
assert(hints.keyLabel('E')=='E' and hints.keyLabel('NP_Enter')=='Enter')
assert(hints.favoriteLabel()=='Отметить в избранном','missing favorite binding must not invent F')
assert(hints.favoriteHintLabel()==false,'an unassigned action is not a physical shortcut')
binding={device='keyboard',button=9};assert(hints.favoriteLabel()=='K')
assert(not hints.favoriteKeyConflict('E') and hints.favoriteHintLabel()=='K')
binding={device='keyboard',button=input.KEY.E};assert(hints.favoriteKeyConflict('E') and not hints.favoriteKeyConflict('R'))
binding={device='mouse',button=2};assert(hints.favoriteLabel()=='Mouse Middle')
assert(hints.favoriteHintLabel()=='Mouse Middle')
binding={device='mouse',button=1};assert(hints.favoriteHintLabel()==false,'row clicks must not masquerade as a global Mouse Left shortcut')
assert(not hints.favoriteKeyConflict('E'))
binding={device='controller',button=0};assert(hints.favoriteLabel()=='Controller A')
binding={device='controller',button=99};assert(hints.favoriteLabel()=='Отметить в избранном')
binding={device='keyboard',button=99};assert(hints.favoriteLabel()=='Отметить в избранном')
local api=hints.new()
assert(created==0 and api.element()==nil,'construction must not create UI before first update')
local called,lastEvent=0,nil
local function action(id,label,key,enabled)
    return {id=id,label=label,keyLabel=key,enabled=enabled,run=function(e)called=called+1;lastEvent=e end}
end
local entries={action('use','Надеть','E'),action('favorite','В избранное','F'),
    action('drop','Выбросить','R'),action('close','Закрыть','Escape')}
local function check(screen)
    local height=api.update(screen,entries)
    local root=api.element().layout
    assert(root.props.relativePosition.x==.5 and root.props.relativePosition.y==1)
    assert(root.props.anchor.x==.5 and root.props.anchor.y==1 and root.props.position.y<=0)
    assert(root.props.size.x<=screen.x and height<=screen.y*.45 and root.props.size.y==height)
    assert(height-hints.bottomMargin<screen.y and root.props.visible)
    for _,node in ipairs(root.content) do
        assert(node.props.position.x>=0 and node.props.position.y>=0)
        assert(node.props.position.x+node.props.size.x<=root.props.size.x+.001)
        assert(node.props.position.y+node.props.size.y<=root.props.size.y+.001)
        for _,part in ipairs(node.content) do
            assert(part.props.position.x>=0 and part.props.position.y>=0)
            assert(part.props.position.x+part.props.size.x<=node.props.size.x+.001)
            assert(part.props.position.y+part.props.size.y<=node.props.size.y+.001)
        end
        local label=find(node,node.name..'.label')
        assert(label.props.wordWrap and label.props.multiline and label.props.textSize==16)
        local key=find(node,node.name..'.key').content[2]
        if screen.x<560 then
            assert(label.type=='TextEdit' and label.props.readOnly and label.props.textShadow==nil)
            assert(key.type=='TextEdit' and key.template==nil,'TextEdit must not retain a TYPE.Text template')
            assert(key.props.textShadow==nil and key.props.readOnly)
        else
            assert(label.type=='Text' and label.props.textShadow and not label.props.readOnly)
            assert(key.type=='Text' and key.template.type=='Text' and key.props.textShadow)
        end
    end
end
for _,screen in ipairs({v2(1400,1000),v2(640,480),v2(320,240),v2(213,133),v2(180,124)}) do check(screen) end
entries={action('use','Select off-hand','E'),action('favorite','Remove from favorites','Toggle favorite'),
    action('drop','Drop','R'),action('close','Close','Escape')}
check(v2(320,240))
local old=find(api.element().layout,'hint.use').events.mouseRelease
local event={button=1,withCtrl=true,withShift=true}
old(event);assert(called==1 and lastEvent==event,'mouse modifiers must survive the hint')
api.update(v2(1200,800),entries)
old(event);assert(called==1,'stale hint activated the current selection')
local current=find(api.element().layout,'hint.use').events.mouseRelease
current{button=2};assert(called==1)
current(event);assert(called==2)
api.visible(false);current(event);assert(called==2 and not api.element().layout.props.visible)
api.visible(true);current(event);assert(called==3 and api.element().layout.props.visible)
entries[1].enabled=false;api.update(v2(1200,800),entries)
find(api.element().layout,'hint.use').events.mouseRelease(event);assert(called==3)
assert(find(api.element().layout,'hint.use.label').props.textColor=='disabled')
api.update(v2(1200,800),{});assert(not api.element().layout.props.visible)
api.destroy();api.destroy();assert(destroyed==1 and api.element()==nil)
current(event);assert(called==3)
entries[1].enabled=true
assert(api.update(v2(1200,800),entries)>0 and created==2 and api.element().layout.props.visible)
current(event);assert(called==3,'reopening must invalidate previous-surface callbacks')
find(api.element().layout,'hint.use').events.mouseRelease(event);assert(called==4)
api.destroy();assert(destroyed==2)
print('PASS: screen action hints, physical/fallback labels, native wrapped bounds, modifiers, disabled/stale guards and lifecycle')

-- Other menus use the same strip with owned keyboard edges. A held opening
-- key must not buy/craft/confirm, including after focus returns from a modal.
local pressed,focused,commits={},true,0
input.isKeyPressed=function(code)return pressed[code]==true end
local ui=package.loaded['openmw.ui']
local layers,insertions={Windows=true},0
ui.layers={indexOf=function(name)return layers[name] end,insertAfter=function(after,name,options)
    assert(after=='Windows' and options.interactive==true)
    layers[name]=true;insertions=insertions+1
end}
local menu=hints.newMenu(function()return focused end)
local oneRow=hints.newMenu(function()return true end,{singleRow=true})
for _,labels in ipairs({{'WASD / стрелки — выбор созвездия','Открыть','Персонаж','Закрыть'},
    {'WASD / arrows — choose a constellation','Open','Character','Close'}})do
    for _,size in ipairs({v2(1774,1000),v2(1280,720),v2(640,480),v2(320,240)})do
        oneRow.update(size,{{id='navigation',label=labels[1],keyLabel=false,width=350},
            {id='open',label=labels[2],key='E'},{id='character',label=labels[3],key='F'},
            {id='close',label=labels[4],key='Escape'}})
        local root=oneRow.element().layout
        for _,cell in ipairs(root.content)do
            assert(cell.props.position.y==0 and cell.props.position.x+cell.props.size.x<=root.props.size.x+.001)
            for _,part in ipairs(cell.content)do
                assert(part.props.position.y+part.props.size.y<=cell.props.size.y+.001)
            end
            local label=find(cell,cell.name..'.label')
            assert(label.props.multiline==false and label.props.wordWrap==false)
        end
    end
end
oneRow.destroy()
local screen=v2(1200,800)
local primary={id='create',label='Create',key='E',run=function()commits=commits+1 end}
pressed[input.KEY.E]=true
local inset=menu.update(screen,{primary})
assert(inset>0 and menu.element().layout.layer=='RequiemActionHints' and insertions==1)
menu.onFrame();assert(commits==0)
assert(menu.onKeyPress{code=input.KEY.E} and commits==0)
pressed[input.KEY.E]=false;menu.onFrame()
assert(not menu.onKeyPress{code=input.KEY.E,withCtrl=true})
pressed[input.KEY.E]=true
assert(menu.onKeyPress{code=input.KEY.E} and commits==1)
menu.onFrame();assert(commits==1,'held menu command repeated')
local stale=find(menu.element().layout,'hint.create').events.mouseRelease
menu.update(screen,{{id='create',label='Confirm',key='E',run=function()commits=commits+10 end}})
stale{button=1};assert(commits==1)
menu.onFrame();assert(commits==1,'state change accepted the same held press')
focused=false;menu.onFrame();assert(not menu.element().layout.props.visible)
focused=true;menu.onFrame();assert(commits==1 and menu.element().layout.props.visible)
pressed[input.KEY.E]=false;menu.onFrame()
pressed[input.KEY.E]=true;menu.onFrame();assert(commits==11)
menu.update(screen,{{id='blocked',label='Blocked',key='H',enabled=false,run=function()error('disabled command')end}})
assert(menu.onKeyPress{code=input.KEY.H})
menu.destroy();assert(not menu.element())
menu.update(screen,{primary});assert(insertions==1)
menu.destroy()
local custom=hints.newMenu(function()return true end,{layer='ChargenActions'})
custom.update(screen,{primary});assert(custom.element().layout.layer=='ChargenActions' and insertions==1)
custom.destroy()
local stage=hints.newMenu(function()return true end)
stage.update(screen,{{id='back',label='Back',key='Escape',run=function()end}})
pressed[input.KEY.R]=true
stage.update(screen,{{id='reset',label='Reset',key='R',run=function()commits=commits+100 end}})
stage.onFrame();assert(commits==11,'a newly introduced command accepted an already-held key')
pressed[input.KEY.R]=false;stage.onFrame()
pressed[input.KEY.R]=true;stage.onFrame();assert(commits==111)
stage.destroy()
local unbound=hints.newMenu(function()return true end)
unbound.update(screen,{{id='plain',label='Unassigned action',run=function()commits=commits+1 end}})
assert(not find(unbound.element().layout,'hint.plain.key'),'a click-only action must not display a fake Mouse Left keycap')
assert(not unbound.onKeyPress{code=input.KEY.E})
unbound.destroy()
-- Placeholder and final actions can rebuild twice before native UI actions
-- flush. Queue one layer insertion, followed by each element creation/update.
layers.RequiemActionHints=nil
ui.layers.insertAfter=function(after,name,options)
    assert(after=='Windows' and name=='RequiemActionHints' and options.interactive)
    insertions=insertions+1
end
local queuedA,queuedB=hints.new(),hints.new()
queuedA.update(screen,entries);queuedB.update(screen,entries)
assert(insertions==2,'the same asynchronous layer was queued more than once')
layers.RequiemActionHints=true
queuedA.destroy();queuedB.destroy()
print('PASS: shared menu hints, held opener/state transitions, modifiers, polling, focus, disabled commands and custom overlay layer')

-- Furniture reuses the actual strip as a non-picking HUD. It presents native
-- action names without claiming a guessed binding or a second input owner.
do
    local mode,paused,hudVisible,ready=nil,false,true,false
    local size={x=1280,y=720}
    local core=package.loaded['openmw.core']
    package.loaded['openmw.interfaces']={UI={getMode=function()return mode end,isHudVisible=function()return hudVisible end}}
    core.isWorldPaused=function()return paused end
    ui.layers=setmetatable({indexOf=function(name)assert(name=='Notification');return 1 end},
        {__index=function(_,index)assert(index==1);return {size=size}end})
    ui.screenSize=function()return v2(size.x*2,size.y*2)end
    local create,last=ui.create
    ui.create=function(layout)last=create(layout);return last end
    local function inspect(root)
        for _,cell in ipairs(root.content)do
            assert(cell.props.position.y==0 and cell.props.position.x+cell.props.size.x<=root.props.size.x+.001)
            for _,part in ipairs(cell.content)do
                assert(part.props.position.x+part.props.size.x<=cell.props.size.x+.001
                    and part.props.position.y+part.props.size.y<=cell.props.size.y+.001)
            end
        end
    end
    for _,locale in ipairs({'ru','en'})do
        local labels={}
        for line in io.lines('l10n/Requiem/'..locale..'.yaml')do
            local key,value=line:match('^(Furniture%w+): "(.*)"$')
            if key then labels[key]=value end
        end
        core.l10n=function()return function(key)return assert(labels[key],key)end end
        local factory=dofile('scripts/Requiem/furniture_hints.lua')
        for _,kind in ipairs({'bed','chair'})do
            local furniture=factory.new(kind,function()return ready end)
            ready=false;local before=created;furniture.update();assert(created==before)
            ready=true
            for _,dimensions in ipairs({{1280,720},{640,480},{320,240}})do
                size=v2(dimensions[1],dimensions[2]);furniture.update()
                local root=last.layout
                assert(root.layer=='Notification' and #root.content==3)
                assert(find(root,'hint.furnitureStand.key').content[2].props.text==labels.FurnitureStandControl)
                assert(find(root,'hint.furnitureStand.label').props.text==labels.FurnitureStandAction)
                assert(find(root,'hint.furnitureOrbit.label').props.text==labels.FurnitureOrbitHint)
                assert(find(root,'hint.furnitureSleep.key').content[2].props.text==labels.FurnitureWaitControl)
                assert(find(root,'hint.furnitureSleep.label').props.text==
                    (kind=='bed' and labels.FurnitureSleepAction or labels.FurnitureWaitAction))
                inspect(root)
                local previous=updated;furniture.update();assert(updated==previous,'Stable furniture must not rebuild its HUD every frame')
                previous=commits
                find(root,'hint.furnitureStand').events.mouseRelease{button=1}
                assert(commits==previous,'Furniture hints do not dispatch input or mutate a scene')
            end
            for _,reason in ipairs({'Rest','Inventory','Console','paused','hidden'})do
                local beforeDestroy=destroyed
                if reason=='paused'then paused=true elseif reason=='hidden'then hudVisible=false else mode=reason end
                furniture.update();assert(destroyed==beforeDestroy+1,'Clear the strip for '..reason)
                furniture.update();assert(destroyed==beforeDestroy+1)
                mode=nil;paused=false;hudVisible=true;furniture.update()
            end
            ready=false;local beforeDestroy=destroyed;furniture.update();assert(destroyed==beforeDestroy+1)
            furniture.destroy();furniture.destroy();assert(destroyed==beforeDestroy+1)
        end
    end
end
print('PASS furniture hints: actual shared Notification strip, all RU/EN controls, 1280/640/320 logical bounds, native-input isolation, stable cache, menu/pause/HUD/lifecycle cleanup')
