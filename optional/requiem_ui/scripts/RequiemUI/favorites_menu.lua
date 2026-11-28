---@omw-context player
-- Requiem owns this presentation only. The controller validates catalogue
-- membership, key conflicts and gameplay actions again when a callback runs.
local async = require('openmw.async')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local input = require('openmw.input')
local ui = require('openmw.ui')
local util = require('openmw.util')
local textLayout = require('scripts.Requiem.perk_text_layout')
local picker = require('scripts.Requiem.item_picker_ui')
local categoryIcon = require('scripts.Requiem.loadout_columns').categoryIcon
local uiStyle = require('scripts.Requiem.ui_style')
local actionHints = require('scripts.Requiem.loadout_action_hints')
local L = core.l10n('RequiemUI')
local inventoryText,loadoutText=core.l10n('RequiemInventory'),core.l10n('RequiemLoadout')
local v2 = util.vector2
local M = {}
local OWNER = 'RequiemFavorites'
local MODE = 'QuickKeysMenu'
local MIN_ROWS, MAX_ROWS, ROW_HEIGHT = 4, 13, 34
local WIDTH, LIST_TOP, BOTTOM_MARGIN = 560, 84, 16
local ivory, muted = util.color.rgb(.91,.91,.88), util.color.rgb(.58,.60,.61)
local gold, charcoal = util.color.rgb(.87,.78,.58), util.color.rgb(.025,.029,.033)
local white = util.color.rgb(1,1,1)
local textures = {white=ui.texture{path='white'}}
local categories = {
    {id='all', label=L('FavoritesAll'), icon=categoryIcon('all')},
    {id='weapon', label=L('FavoritesWeapons'), icon=categoryIcon('weapons')},
    {id='apparel', label=L('FavoritesApparel'), icon=categoryIcon('apparel')},
    {id='magic', label=L('FavoritesMagic'), icon=categoryIcon('spells')},
    {id='consumable', label=L('FavoritesConsumables'), icon=categoryIcon('potions')},
}
local callbacks, element, ownsMode, registered
local entries, visible, sources = {}, {}, {}
local rowViews = {}
local selected, pointerRow
local category, offset, generation, screenX, screenY = 1, 0, 0, 0, 0
local pageRows = MAX_ROWS
local observedKey
local rebuild, close, hide

local function viewportSize()
    -- MyGUI uses logical Windows-layer coordinates, including on Retina.
    local index=ui.layers and ui.layers.indexOf and ui.layers.indexOf('Windows')
    local layer=index and ui.layers[index]
    if layer and layer.size and layer.size.x>0 and layer.size.y>0 then return layer.size end
    return ui.screenSize()
end
local function active(token)
    return element~=nil and ownsMode and (token==nil or token==generation)
        and I.UI and I.UI.getMode()==MODE and picker.keyboardAllowed(OWNER)
end
local hints=actionHints.newMenu(function()return active()==true end)
local placement = require('scripts.Requiem.window_placement').new(OWNER, function() return element end, active)
local function plain(event)
    return not (event.withShift or event.withCtrl or event.withAlt or event.withSuper)
end
local function current()
    for index,entry in ipairs(visible) do if entry.id==selected then return entry,index end end
end
local function sourceIssue(availability)
    if availability.inventory==false and availability.magic==false then return 'FavoritesSourceUnavailable' end
    if availability.inventory==false then return 'FavoritesInventoryUnavailable' end
    if availability.magic==false then return 'FavoritesMagicUnavailable' end
end
local function entryCategory(entry)
    local kind=entry.category
    if kind=='weapons' then return 'weapon' end
    if kind=='consumables' then return 'consumable' end
    return kind
end
local function filter(keepViewport)
    visible={}
    local desired=categories[category].id
    for _,entry in ipairs(entries) do
        local kind=entryCategory(entry)
        if desired=='all' or kind==desired then visible[#visible+1]=entry end
    end
    offset=math.max(0,math.min(offset,math.max(0,#visible-pageRows)))
    if keepViewport and pointerRow and visible[offset+pointerRow] then
        selected=visible[offset+pointerRow].id
    end
    local _,index=current()
    if not index then
        index=keepViewport and offset+1 or 1
        selected=visible[index] and visible[index].id
    end
    if not keepViewport then
        if index<=offset then offset=index-1 elseif index>offset+pageRows then offset=index-pageRows end
    end
end
local function catalogueKey(value)
    -- Compare display values, not table identity: source modules may mutate a
    -- reused record. Length prefixes keep localized names and key labels safe.
    local parts={}
    local function add(item)
        local text=type(item)..':'..tostring(item)
        parts[#parts+1]=#text..':'..text
    end
    for _,entry in ipairs(value.entries or {}) do
        for _,key in ipairs({'id','kind','name','icon','count','category','selected','equipped'}) do add(entry[key]) end
        if entry.effectIcons then add(table.concat(entry.effectIcons,'|')) end
        add(callbacks.bindingLabel(entry.id))
    end
    add((value.sources or {}).inventory);add((value.sources or {}).magic)
    return table.concat(parts)
end
local function takeSnapshot()
    local value=callbacks.snapshot()
    local key=catalogueKey(value)
    if key==observedKey then return false end
    local previousIssue=sourceIssue(sources)
    entries,sources=value.entries or {},value.sources or {}
    local present={all=#entries>0}
    for _,entry in ipairs(entries) do
        local kind=entryCategory(entry)
        if kind then present[kind]=true end
    end
    for _,tab in ipairs(categories) do tab.enabled=present[tab.id]==true end
    if not categories[category].enabled then category,offset,pointerRow=1,0,nil end
    observedKey=key;filter(true)
    local issue=sourceIssue(sources)
    if issue and issue~=previousIssue and #entries>0 then ui.showMessage(L(issue)) end
    return true
end
local function image(resource,x,y,w,h,color,alpha)
    return {type=ui.TYPE.Image,props={position=v2(x,y),size=v2(w,h),resource=resource,
        color=color or white,alpha=alpha or 1,propagateEvents=true}}
end
local function line(x,y,w,color,alpha)
    return image(textures.white,x,y,w,1,color or muted,alpha or .3)
end
local function label(text,x,y,w,h,size,color,center,name)
    local value=textLayout.paragraph{text=text,x=x,y=y,width=w,height=h,
        textSize=size,color=color or ivory,center=center,name=name}
    value.props.textAlignV=ui.ALIGNMENT.Center
    return value
end
local function click(name,x,y,w,h,token,fn,content)
    return {type=ui.TYPE.Widget,name=name,props={position=v2(x,y),size=v2(w,h)},
        events={mouseRelease=async:callback(function(event)
            if event.button~=1 then return end
            if active(token) then fn() end
            return true
        end)},content=ui.content(content or {})}
end
local function activate()
    if not active() then return end
    local entry=current()
    if entry then
        callbacks.activate(entry.id)
        -- Keep this view, but invalidate the callback which just used a row.
        -- Queued native count/equipment changes arrive through normal refresh.
        rebuild()
    end
end
local function changeCategory(index)
    if index==category or not categories[index].enabled then return end
    category=index;offset=0;pointerRow=nil
    filter();rebuild()
end
local function nextCategory(step)
    for n=1,#categories-1 do
        local index=(category-1+n*step)%#categories+1
        if categories[index].enabled then changeCategory(index);return end
    end
end
local function scroll(nextOffset)
    if not active() then return end
    offset=math.max(0,math.min(nextOffset,math.max(0,#visible-pageRows)))
    if pointerRow and visible[offset+pointerRow] then selected=visible[offset+pointerRow].id end
    rebuild()
end
local function iconFor(path)
    if type(path)~='string' or path=='' then return nil end
    if not textures[path] then textures[path]=ui.texture{path=path} end
    return textures[path]
end
local function tintRow(view,focused)
    view.highlight.props.visible=focused
    view.name.props.textColor=focused and ivory or muted
    view.binding.props.textColor=focused and gold or muted
end
local function hover(id,row,token)
    if not active(token) then return end
    pointerRow=row
    if selected==id then return end
    if rowViews[selected] then tintRow(rowViews[selected],false) end
    selected=id
    tintRow(rowViews[id],true)
    -- Keep the row's release callback valid when the pointer moves just before a click.
    local ok,err=pcall(function() element:update() end)
    if not ok then close();print('[Requiem:Favorites] UPDATE FAILED | '..tostring(err)) end
end
local function layout()
    generation=generation+1
    local token=generation
    local screen=viewportSize()
    if screen.x~=screenX or screen.y~=screenY then pointerRow=nil end
    screenX,screenY=screen.x,screen.y
    local entry=current()
    local inset=hints.update(screen,{
        {id='favoritesUse',label=inventoryText('Use'),key='E',enabled=entry~=nil,run=activate},
        {id='favoritesClearBinding',label=L('FavoritesClearBinding'),key='Backspace',enabled=entry~=nil,
            run=function()local selectedEntry=current();if selectedEntry then callbacks.unbind(selectedEntry.id);rebuild() end end},
        {id='favoritesClose',label=loadoutText('Close'),key='Escape',run=function()close()end},
    })
    -- Fit whole rows at the normal text size before shrinking for a short viewport.
    local widthScale=math.min(1,math.max(1,screen.x-24)/WIDTH)
    local availableHeight=math.max(1,screen.y-inset-24)
    local fittingRows=math.floor((availableHeight/widthScale-LIST_TOP-BOTTOM_MARGIN)/ROW_HEIGHT)
    local defaultRows=math.max(MIN_ROWS,math.min(MAX_ROWS,fittingRows))
    local defaultHeight=LIST_TOP+defaultRows*ROW_HEIGHT+BOTTOM_MARGIN
    local s=math.min(widthScale,availableHeight/defaultHeight)
    local w,h=placement.size(screen,WIDTH*s,defaultHeight*s,450*s,(LIST_TOP+MIN_ROWS*ROW_HEIGHT+BOTTOM_MARGIN)*s,nil,screen.y-inset)
    local rows=math.max(1,math.floor(((h/s-LIST_TOP-BOTTOM_MARGIN)/ROW_HEIGHT)+.00001))
    if rows~=pageRows then
        pageRows=rows
        filter(rowViews[selected]==nil) -- keep a previously visible selection in view
    end
    local listHeight=(h/s-LIST_TOP-BOTTOM_MARGIN)
    local width=w/s
    local listWidth=width-32
    local rowWidth=listWidth-20
    local bindingWidth=math.min(142,rowWidth*.30)
    local bindingX=rowWidth-bindingWidth-6
    local x=math.max(0,math.min(screen.x*.085,screen.x-w-12*s))
    local listArea=image(textures.white,16*s,LIST_TOP*s,listWidth*s,listHeight*s,
        util.color.rgb(0,0,0),picker.selectionAreaAlpha())
    listArea.name='favoritesListArea'
    local titleWidth=math.min(178,listWidth*.39)
    local countWidth=math.min(128,listWidth*.25)
    local title=label(L('FavoritesTitle'),16*s,12*s,titleWidth*s,30*s,24*s,ivory,false,'favoritesTitle')
    local categoryLabel=label(categories[category].label,(20+titleWidth)*s,12*s,
        (listWidth-titleWidth-countWidth-8)*s,30*s,14*s,gold,true,'favoritesCategoryLabel')
    local body={image(textures.white,0,0,w,h,charcoal,uiStyle.flatPanelAlpha()),
        line(0,0,w,gold,.58),line(0,h-1,w,gold,.42),title,categoryLabel,listArea}
    local navigation=picker.sectionTabs{name='favoritesCategory',tabs=categories,
        active=categories[category].id,width=listWidth*s,height=36*s,gap=4*s,showAll=true,icons=true,
        onHover=function(_,over,caption)
            if not active(token) then return end
            local previous=categoryLabel.props.text
            local nextLabel=over and caption or categories[category].label
            if previous==nextLabel or (not over and previous~=caption) then return end
            categoryLabel.props.text=nextLabel
            element:update()
        end,
        onSelect=function(id)
            if not active(token) then return end
            for index,tab in ipairs(categories) do
                if tab.id==id then changeCategory(index);return end
            end
        end}
    navigation.props.position=v2(16*s,48*s)
    body[#body+1]=navigation
    rowViews={}
    for row=1,pageRows do
        local entry=visible[offset+row]
        if entry then
            local view={highlight=image(textures.white,0,0,rowWidth*s,ROW_HEIGHT*s,white,.095)}
            view.highlight.name='favoritesFocus.'..entry.id
            local rowContent={view.highlight}
            if entry.equipped or entry.selected then
                local stripe=image(textures.white,0,4*s,2*s,26*s,gold,.95)
                stripe.name='favoritesEquippedMarker.'..entry.id
                rowContent[#rowContent+1]=stripe
            end
            local nameX=44*s
            local icon=iconFor(entry.icon)
            if icon then
                rowContent[#rowContent+1]=image(icon,8*s,5*s,24*s,24*s)
                if entry.effectIcons then
                    local width=require('scripts.Requiem.potion_icon').overlay(rowContent,entry.effectIcons,
                        8*s,5*s,24*s,iconFor,(bindingX-18)*s*.45,3)
                    nameX=20*s+width
                end
            else
                rowContent[#rowContent+1]=image(textures.white,12*s,9*s,16*s,16*s,muted,.22)
            end
            local name=tostring(entry.name or '')
            local count=tonumber(entry.count)
            if count and count>1 then name=name..' × '..count end
            view.name=label(name,nameX,0,math.max(1,(bindingX-6)*s-nameX),ROW_HEIGHT*s,15*s,ivory,false,'favoritesName.'..entry.id)
            local binding=callbacks.bindingLabel(entry.id)
            view.binding=label(binding and binding~='' and binding or L('FavoritesNoBinding'),
                bindingX*s,0,bindingWidth*s,ROW_HEIGHT*s,12*s,muted,true,'favoritesBinding.'..entry.id)
            rowViews[entry.id]=view
            tintRow(view,entry.id==selected)
            rowContent[#rowContent+1]=view.name
            rowContent[#rowContent+1]=view.binding
            rowContent[#rowContent+1]=line(44*s,33*s,(rowWidth-50)*s,white,.045)
            local widget=click('favoritesRow.'..entry.id,16*s,(LIST_TOP+(row-1)*ROW_HEIGHT)*s,
                rowWidth*s,ROW_HEIGHT*s,token,function()
                    pointerRow=row;selected=entry.id;activate()
                end,rowContent)
            widget.events.mouseMove=async:callback(function() hover(entry.id,row,token);return false end)
            widget.events.focusLoss=async:callback(function()
                if active(token) and pointerRow==row then pointerRow=nil end
                return false
            end)
            body[#body+1]=widget
        end
    end
    if #visible==0 then
        body[#body+1]=label(L(#entries==0 and (sourceIssue(sources) or 'FavoritesEmpty') or 'FavoritesEmptyFilter'),
            28*s,(LIST_TOP+(listHeight-80)/2)*s,(listWidth-32)*s,80*s,16*s,muted,true,'favoritesEmpty')
    end
    if #visible>pageRows then
        local scrollbar=picker.verticalScrollbar{width=16*s,height=listHeight*s,
            arrowHeight=18*s,totalRows=#visible,visibleRows=pageRows,offset=offset,
            onOffsetChanged=function(value) if active(token) then scroll(value) end end}
        scrollbar.name='favoritesScrollbar';scrollbar.props.position=v2(listWidth*s,LIST_TOP*s)
        body[#body+1]=scrollbar
    end
    body[#body+1]=label(L('FavoritesShowing',{first=#visible>0 and offset+1 or 0,
        last=math.min(offset+pageRows,#visible),total=#visible}),(width-16-countWidth)*s,16*s,countWidth*s,22*s,12*s,muted,true)
    local root={type=ui.TYPE.Widget,name='requiemFavorites',layer='Windows',
        props={size=v2(w,h)},content=ui.content(body)}
    return placement.attach(root,title,screen,{resize=rebuild,defaultX=x/math.max(1,screen.x-w),defaultY=.5,bottomInset=inset})
end
hide=function()
    hints.destroy()
    -- Native UI replacement callbacks also hide us beneath foreign modes.
    -- Release only this view/focus; the native mode stack remains its owner's.
    placement.finish()
    if element then element:destroy();element=nil end
    if registered then picker.unregisterKeyboardMenu(OWNER);registered=false end
    ownsMode=false;selected=nil;pointerRow=nil;entries={};visible={};sources={};rowViews={}
    observedKey=nil
    generation=generation+1
end
close=function()
    local removeMode=ownsMode and I.UI and I.UI.removeMode and I.UI.getMode()==MODE
        and (not registered or picker.keyboardAllowed(OWNER))
    hide()
    if removeMode then I.UI.removeMode(MODE) end
end
rebuild=function()
    if not element then return end
    local ok,err=pcall(function()
        element.layout=layout();element:update()
        observedKey=catalogueKey{entries=entries,sources=sources}
    end)
    if not ok then close();print('[Requiem:Favorites] UPDATE FAILED | '..tostring(err)) end
end
function M.configure(value)
    assert(callbacks==nil,'Favorites menu must be configured once')
    for _,key in ipairs({'snapshot','bindingLabel','activate','assign','unbind'}) do
        assert(type(value[key])=='function','Missing Favorites callback: '..key)
    end
    callbacks=value
end
function M.isOpen() return element~=nil end
function M.show()
    if element then return active() end
    -- The native QuickKeys window owner admits the mode before showing us.
    -- Never create a second Interface lease or a replacement input owner.
    if not callbacks or not I.UI or I.UI.getMode()~=MODE then return false end
    category=1;offset=0;selected=nil
    ownsMode=true
    local ok,err=pcall(function()
        takeSnapshot()
        element=ui.create(layout(),{noWarnUnused=true})
        picker.registerKeyboardMenu(OWNER,M.isOpen,MODE);registered=true
    end)
    if not ok then close();print('[Requiem:Favorites] OPEN FAILED | '..tostring(err));return false end
    return true
end
function M.refresh()
    if not active() then return false end
    local ok,changed=pcall(takeSnapshot)
    if not ok then close();print('[Requiem:Favorites] SNAPSHOT FAILED | '..tostring(changed));return false end
    if changed then rebuild() end
    return element~=nil
end
function M.onFrame()
    if not element then return end
    if not active() then hide();return end
    hints.onFrame()
    if not element then return end
    local size=viewportSize()
    if size.x~=screenX or size.y~=screenY then rebuild() end
end
function M.onMouseWheel(vertical)
    if not active() then return end
    local nextOffset=picker.wheelOffset(offset,math.max(0,#visible-pageRows),vertical)
    if nextOffset~=offset then scroll(nextOffset) end
    return true
end
local function modifier(key)
    return key==input.KEY.LeftShift or key==input.KEY.RightShift
        or key==input.KEY.LeftCtrl or key==input.KEY.RightCtrl
        or key==input.KEY.LeftAlt or key==input.KEY.RightAlt
        or key==input.KEY.LeftSuper or key==input.KEY.RightSuper
end
function M.onKeyPress(event)
    if not active() then return end
    if hints.onKeyPress(event) then return true end
    local key=event.code
    if key==nil or modifier(key) then return true end
    if key==input.KEY.Escape then close();return true end
    if plain(event) then
        if key==input.KEY.E then activate();return true end
        if key==input.KEY.A or key==input.KEY.LeftArrow then nextCategory(-1);return true end
        if key==input.KEY.D or key==input.KEY.RightArrow then nextCategory(1);return true end
        if key==input.KEY.Home or key==input.KEY.End then
            pointerRow=nil
            local first=key==input.KEY.Home
            offset=first and 0 or math.max(0,#visible-pageRows)
            local entry=visible[first and 1 or #visible]
            selected=entry and entry.id
            rebuild();return true
        end
        if key==input.KEY.Delete or key==input.KEY.Backspace then
            if rowViews[selected] then callbacks.unbind(selected);rebuild() end
            return true
        end
    end
    local direction=picker.navigationDirection(event)
    if direction then
        pointerRow=nil
        local _,index=current()
        index,offset=picker.selectionStep(#visible,index,direction,offset,pageRows)
        selected=index and visible[index].id;rebuild();return true
    end
    if picker.isSelectionConfirmKey(event) then activate();return true end
    if rowViews[selected] then
        local ok,success,reason,params=pcall(callbacks.assign,selected,event)
        if ok and success then rebuild()
        elseif ok and type(reason)=='string' then ui.showMessage(L(reason,params))
        else ui.showMessage(L('FavoritesAssignmentFailed')) end
    end
    return true
end
M.close=close
M.hide=hide
return M
