---@omw-context player
-- Native ActionRead owns reading/skill effects; this reader owns presentation
-- and Take. Use the original book/scroll artwork, never a native Take action.
local core=require('openmw.core')
local self=require('openmw.self')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local ui=require('openmw.ui')
local util=require('openmw.util')
local input=require('openmw.input')
local async=require('openmw.async')
local ambient=require('openmw.ambient')
local vfs=require('openmw.vfs')
local picker=require('scripts.Requiem.item_picker_ui')
local typography=require('scripts.Requiem.perk_text_layout')
local markup=require('scripts.Requiem.book_markup')
local policy=require('scripts.Requiem.chest_rules')
local bookReadRules=require('scripts.Requiem.book_read_rules')
local placement=require('scripts.Requiem.window_placement')
local pollKeys=require('scripts.Requiem.poll_menu_keys')
local actionHints=require('scripts.Requiem.loadout_action_hints')
local hints=actionHints.new()
local quantity=require('scripts.Requiem.stack_quantity').new()
local L=core.l10n('RequiemChest')
local v2=util.vector2
local ink=util.color.rgb(0,0,0)
local element,state,queued,hidden,registered,serial=nil,nil,nil,false,false,0
local owner='book-reader'
local held={}
local polled={'E','A','D'}
local keyPress
local rebuild
local function valid(o)return o and o:isValid()end
local function active()return element~=nil and picker.keyboardAllowed(owner)end
local geometry=placement.new('RequiemBookReader',function()return element end,active)
local function hide()
    quantity.close()
    hints.destroy()
    held={}
    geometry.finish();picker.unregisterKeyboardMenu(owner)
    if element then element:destroy();element=nil end
end
local function leave()
    if state then I.UI.removeMode(state.mode)end
    hide();state=nil
end
local function canTake()
    if not state or not valid(state.book) or state.book.count<=0 or state.pending or quantity.isOpen()
        or types.NPC.isWerewolf(self) then return false end
    local source=state.book.parentContainer
    return source~=self.object and (not source or policy.canInspect(source) and policy.isAccessible(source))
end
local function takeLabel()
    local source=state.book.parentContainer or state.book
    local permission=state.permission
    local released=permission and permission.source==source and permission.released
    return L(policy.takingIsTheft(self,source,released)and 'Steal'or 'Take')
end
local function take(event)
    if not active() or not canTake() then return end
    local selected,expected=state,state.book.count
    quantity.choose({quantity=expected},types.Book.record(selected.book).name,event,function(count)
        if state~=selected or not active()then return end
        state.pending=true
        core.sendGlobalEvent('RequiemBookTake',{player=self.object,item=state.book,session=state.id,
            count=count,expected=expected})
        rebuild()
    end)
    if quantity.isOpen()then hints.visible(false)end
end
local function turn(direction)
    if not active() or not state or state.mode~='Book' or quantity.isOpen()then return end
    local spread=math.max(0,math.min(math.floor((#state.pages-1)/2),state.spread+direction))
    if spread==state.spread then return end
    state.spread=spread
    ambient.playSound(direction<0 and 'book page' or 'book page2',{scale=false})
    rebuild()
end
local function label(text,x,y,w,h,size,center)
    local node=typography.paragraph{text=text,x=x,y=y,width=w,height=h,textSize=math.max(1,size),color=ink,
        center=center,shadow=false}
    return node
end
local function image(block,x,y,w,h)
    local path=block.path
    local dds=path:gsub('%.[^/.]+$','.dds')
    if vfs.fileExists(dds)then path=dds elseif not vfs.fileExists(path)then return end
    return {type=ui.TYPE.Image,props={position=v2(x,y),size=v2(w,h),resource=ui.texture{path=path}}}
end
local function pageContent(children,page,x,scale)
    for index,item in ipairs(page or {})do
        local node
        if item.kind=='image' then
            node=image(item.block,x+(250-item.width)*scale/2,(15+item.y)*scale,item.width*scale,item.height*scale)
        else
            node=typography.document(item.runs,{name='bookParagraph'..x..'_'..index,x=x,y=(15+item.y)*scale,
                width=250*scale,height=item.height*scale,textSize=math.max(1,16*scale),color=ink,center=item.align=='center'})
            node.props.textShadow=false
            if item.align=='right'then node.props.textAlignH=ui.ALIGNMENT.End end
        end
        if node then children[#children+1]=node end
    end
end
local function scrollDocument(width,height,scale)
    local blocks={}
    for index,block in ipairs(state.blocks)do
        local node
        if block.kind=='image'then
            local factor=math.min(1,width/math.max(1,block.width))
            node=image(block,0,0,math.max(1,block.width)*factor,math.max(1,block.height)*factor)
        elseif block.kind=='text'then
            node=typography.document(block.runs,{name='scrollParagraph'..index,width=width,height=1,
                textSize=math.max(1,16*scale),color=ink,center=block.align=='center'})
            node.props.autoSize=true;node.props.textShadow=false
            if block.align=='right'then node.props.textAlignH=ui.ALIGNMENT.End end
        end
        if node then blocks[#blocks+1]=node end
    end
    local fraction=state.scroll/1000
    local doc={type=ui.TYPE.Flex,props={size=v2(width,0),autoSize=true,horizontal=false,gap=8*scale,
        relativePosition=v2(0,fraction),anchor=v2(0,fraction)},content=ui.content(blocks)}
    local bar=picker.verticalScrollbar{width=18*scale,height=height,totalRows=1001,visibleRows=1,
        maxOffset=1000,offset=state.scroll,onOffsetChanged=function(n)state.scroll=n;rebuild()end}
    bar.props.position=v2(width,0)
    return {name='scrollViewport',type=ui.TYPE.Widget,props={position=v2(60*scale,84*scale),size=v2(width+18*scale,height)},
        content=ui.content{doc,bar},events={mouseWheel=async:callback(function(e)
            state.scroll=picker.wheelOffset(state.scroll,1000,e.vertical);rebuild();return false
        end)}}
end
function rebuild()
    if not state or not valid(state.book)then leave();return end
    local book=state.mode=='Book'
    local nativeW,nativeH=book and 728 or 512,book and 398 or 372
    local screen=placement.viewport()
    local actions={}
    if book then
        actions[#actions+1]={id='previous',keyLabel=actionHints.keyLabel('A'),label=L('PreviousPages'),
            enabled=state.spread>0,run=function()turn(-1)end}
        actions[#actions+1]={id='next',keyLabel=actionHints.keyLabel('D'),label=L('NextPages'),
            enabled=state.spread*2+2<#state.pages,run=function()turn(1)end}
    else
        actions[#actions+1]={id='scroll',keyLabel=L('MouseWheel'),label=L('ScrollBook')}
    end
    if state.book.parentContainer~=self.object then
        actions[#actions+1]={id='take',keyLabel=actionHints.keyLabel('E'),label=takeLabel(),enabled=canTake(),run=take}
    end
    actions[#actions+1]={id='close',keyLabel=actionHints.keyLabel('Escape'),label=L('CloseBook'),run=function()
        if active()and not quantity.isOpen()then leave()end
    end}
    local hintHeight=hints.update(screen,actions)
    local inset=math.max(0,math.min(hintHeight+actionHints.bottomMargin+8,screen.y-48))
    local w,h=geometry.size(screen,nativeW,nativeH,nativeW*.65,nativeH*.65,nil,screen.y-inset)
    local scale=math.min(w/nativeW,h/nativeH)
    local children={{name='bookPaper',type=ui.TYPE.Image,props={size=v2(nativeW*scale,nativeH*scale),
        resource=ui.texture{path=book and 'textures/tx_menubook.dds' or 'textures/scroll.dds'}},
        events={mouseWheel=async:callback(function(e)
            if book and active()and e.vertical~=0 then turn(e.vertical>0 and -1 or 1)end
            return false
        end)}}}
    if book then
        local first=state.spread*2+1
        pageContent(children,state.pages[first],101*scale,scale)
        pageContent(children,state.pages[first+1],381*scale,scale)
        children[#children+1]=label(tostring(first),101*scale,358*scale,250*scale,16*scale,14*scale,true)
        children[#children+1]=label(state.pages[first+1]and tostring(first+1)or '',381*scale,358*scale,250*scale,16*scale,14*scale,true)
    else
        children[#children+1]=scrollDocument(390*scale,235*scale,scale)
    end
    local drag={name='bookDragArea',type=ui.TYPE.Widget,props={position=v2(0,0),size=v2(nativeW*scale,12*scale)}}
    children[#children+1]=drag
    local layout={layer='Windows',type=ui.TYPE.Widget,props={size=v2(nativeW*scale,nativeH*scale),propagateEvents=false},content=ui.content(children)}
    layout=geometry.attach(layout,drag,screen,{resize=rebuild,bottomInset=inset})
    if element then element.layout=layout;element:update()else element=ui.create(layout)end
    hints.visible(active()and not quantity.isOpen())
end
local function install()
    if registered then return end
    if not I.UI or not I.UI.registerWindow or not I.UI.WINDOW.Book or not I.UI.WINDOW.Scroll then return end
    for _,mode in ipairs{'Book','Scroll'}do
        I.UI.registerWindow(mode,function(book)queued={book=book,mode=mode};hidden=false end,
            function()hidden=true;queued=nil end)
    end
    registered=true
    core.sendGlobalEvent('RequiemBookReaderReady',{player=self.object,ready=true})
end
keyPress=function(e)
    if not active()then return end
    if quantity.isOpen()then quantity.onKeyPress(e);return end
    if held[e.code]or e.withAlt or e.withSuper then return end
    for _,name in ipairs(polled)do if e.code==input.KEY[name]then held[e.code]=true end end
    if e.code==input.KEY.E or picker.isSelectionConfirmKey(e)then take(e)
    elseif e.withCtrl or e.withShift then return
    elseif e.code==input.KEY.Escape then leave()
    elseif e.code==input.KEY.LeftArrow or e.code==input.KEY.UpArrow or e.code==input.KEY.A then turn(-1)
    elseif e.code==input.KEY.RightArrow or e.code==input.KEY.DownArrow or e.code==input.KEY.D then turn(1)end
end
return {engineHandlers={
    onInit=install,
    onSave=function()return {serial=serial}end,
    onLoad=function(data)
        hide();state=nil;queued=nil;hidden=false;serial=data and data.serial or 0
        registered=false;install()
    end,
    onFrame=function()
        install()
        if hidden then hidden=false;hide()end
        if queued then
            local requested=queued;queued=nil
            local book=requested.book or state and state.book
            if not valid(book)or not types.Book.objectIsInstance(book)then return end
            if bookReadRules.isMagicScroll(book)then
                -- Also reject scripted/third-party native read admission;
                -- selecting a scroll for casting is a separate action.
                I.UI.removeMode(requested.mode)
                hide();state=nil
                return
            end
            if not state or state.book~=book then
                serial=serial+1
                local blocks=markup.parse(types.Book.record(book).text)
                state={book=book,id=serial,spread=0,scroll=0,pending=false,blocks=blocks,pages=markup.paginate(blocks,250,328,16)}
            end
            state.mode=requested.mode
            local source=book.parentContainer or book
            if source~=self.object and policy.needsTheftPermission(source)then
                -- Quest globals are GLOBAL-only; ordinary ownership/rank use
                -- the same shared policy immediately. This reply is UI only.
                core.sendGlobalEvent('RequiemBookPermission',{player=self.object,item=book,session=state.id})
            end
            -- The activation/confirmation which opened this page is never Take.
            for _,name in ipairs{'E','A','D','Enter','NP_Enter','Escape'}do
                local code=input.KEY[name]
                if code and input.isKeyPressed(code)then held[code]=true end
            end
            picker.registerKeyboardMenu(owner,function()return element~=nil end,state.mode)
            rebuild()
        end
        if state and element then
            local size=placement.viewport()
            if not state.screen or state.screen.x~=size.x or state.screen.y~=size.y then state.screen=size;rebuild()end
        end
        if active()then
            if quantity.isOpen()then quantity.onFrame()else pollKeys(polled,held,keyPress,active)end
        end
        hints.visible(active()and not quantity.isOpen())
        for code in pairs(held)do if not input.isKeyPressed(code)then held[code]=nil end end
    end,
    onKeyPress=keyPress,
    onKeyRelease=function(e)held[e.code]=nil end},eventHandlers={
        RequiemBookPermission=function(data)
            if state and data.item==state.book and data.session==state.id
                and valid(state.book) and (state.book.parentContainer or state.book)==data.source then
                state.permission=data
                if element then rebuild()end
            end
        end,
        RequiemTheftPickupResult=function(data)
            if state and data.bookSession==state.id then
                if data.reason=='Done'then leave()else state.pending=false;if element then rebuild()end end
            end
        end,
        UiModeChanged=function()
            for _,mode in ipairs(I.UI.modes)do if mode=='Book'or mode=='Scroll'then return end end
            hide();state=nil;queued=nil
        end,
    }}
