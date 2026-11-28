local events,elements,sounds,registrations={},{},{},{}
local pressed={}
local screen={x=1280,y=900}
local function vec(x,y)return {x=x,y=y}end
local ui={TYPE={Widget='Widget',Image='Image',Text='Text',TextEdit='TextEdit',Flex='Flex'},
    ALIGNMENT={Start='start',Center='center',End='end'},content=function(t)return t end,
    texture=function(t)return t end}
local updates,destroyed=0,0
function ui.create(layout)
    local el={layout=layout,update=function()updates=updates+1 end,
        destroy=function(self)self.destroyed=true;destroyed=destroyed+1 end}
    elements[#elements+1]=el;return el
end
local p={id='player',recordId='player',factions={guild=1}}
local UI={WINDOW={Book='Book',Scroll='Scroll'},modes={}}
function UI.getMode()return UI.modes[#UI.modes]end
function UI.registerWindow(name,show,hide)
    registrations[name]={show=show,hide=hide}
end
function UI.removeMode(mode)assert(mode==UI.getMode());table.remove(UI.modes)end
local keyboard
local picker={selectedTextColor={r=.9,g=.9,b=.9},disabledTextColor={},
    registerKeyboardMenu=function(key,query,mode)keyboard={key=key,query=query,mode=mode}end,
    unregisterKeyboardMenu=function()keyboard=nil end,
    keyboardAllowed=function(key)return keyboard and keyboard.key==key and keyboard.query() and keyboard.mode==UI.getMode()end,
    isSelectionConfirmKey=function(e)return e.code=='Enter'end,
    wheelOffset=function(n,maximum,delta)return math.max(0,math.min(maximum,n-delta*3))end,
    verticalScrollbar=function()return {type='Widget',props={}}end}
local bottomInset=0
local geometry={finish=function()end,size=function(_,w,h,_,_,_,maxH)return math.min(w,screen.x),math.min(h,maxH or screen.y)end,
    attach=function(root,title,_,opts)assert(title.name=='bookDragArea');bottomInset=opts.bottomInset;return root end}
local types={Book={objectIsInstance=function(o)return o.kind=='book'end,record=function(o)return o.record end},
    NPC={isWerewolf=function()return false end,getFactionRank=function(actor,id)return actor.factions[id]or 0 end},
    Container={objectIsInstance=function(o)return o.kind=='container'end,isLocked=function()return false end,
        getTrapSpell=function()end},
    Actor={objectIsInstance=function(o)return o.kind=='actor'end,isDead=function(o)return o.dead end}}
package.loaded['openmw.core']={l10n=function()return function(key)return key end end,
    sendGlobalEvent=function(name,data)events[#events+1]={name=name,data=data}end}
package.loaded['openmw.self']=setmetatable({object=p},{__index=p})
package.loaded['openmw.types']=types
package.loaded['openmw.interfaces']={UI=UI}
package.loaded['openmw.ui']=ui
package.loaded['openmw.util']={vector2=vec,color={rgb=function(r,g,b)return {r=r,g=g,b=b}end}}
package.loaded['openmw.input']={KEY={E='E',Escape='Escape',LeftArrow='Left',RightArrow='Right',
    UpArrow='Up',DownArrow='Down',A='A',D='D'},isKeyPressed=function(code)return pressed[code]end,
    isCtrlPressed=function()return false end,isAltPressed=function()return false end,
    isShiftPressed=function()return false end,isSuperPressed=function()return false end}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
package.loaded['openmw.ambient']={playSound=function(id)sounds[#sounds+1]=id end}
package.loaded['openmw.vfs']={fileExists=function(path)return path=='bookart/picture.dds'end}
package.loaded['scripts.Requiem.item_picker_ui']=picker
package.loaded['scripts.Requiem.window_placement']={new=function()return geometry end,viewport=function()return screen end}
local quantityModal={}
function quantityModal.isOpen()return quantityModal.confirm~=nil end
function quantityModal.close()quantityModal.confirm=nil end
function quantityModal.choose(action,title,event,confirm)
    if action.quantity==1 or event and event.withCtrl then confirm(1)
    elseif event and event.withShift then confirm(action.quantity)
    else quantityModal.confirm=confirm end
end
quantityModal.onFrame=function()end
quantityModal.onKeyPress=function()end
package.loaded['scripts.Requiem.stack_quantity']={new=function()return quantityModal end}
package.loaded['openmw.storage']={playerSection=function()return {get=function()end}end}
package.loaded['scripts.Requiem.guard_common']={}
package.loaded['scripts.Requiem.context_ui']={keycap=function(text)
    return {type='Widget',props={size=vec(60,24)},content={{type='Image',props={}},{type='Text',props={text=text}}}}
end}
local markup=require('scripts.Requiem.book_markup')
local blocks=markup.parse('<DIV ALIGN="CENTER"><FONT COLOR="#AABBCC">Заголовок &amp; &#x41;</FONT></DIV>'
    ..'<P>Книга &lt;не тег&gt; &#1040; &quot;текст&quot; &nbsp; #hash<br>Строка</P>'
    ..'<img src="picture.tga" width="100" height="60"><PAGEBREAK>Последняя строка')
assert(blocks[1].align=='center' and blocks[1].runs[1].text=='Заголовок & A' and blocks[1].runs[1].color=='AABBCC')
assert(blocks[2].runs[1].text:find('Книга <не тег> А "текст"',1,true))
assert(blocks[3].path=='bookart/picture.tga' and blocks[4].kind=='break')
local pages=markup.paginate(blocks,250,328,16)
assert(#pages>=2)
local function textOf(pages)
    local out={}
    for _,page in ipairs(pages)do for _,item in ipairs(page)do
        if item.kind=='text'then for _,run in ipairs(item.runs)do out[#out+1]=run.text end;out[#out+1]=' 'end
    end end
    return table.concat(out):gsub('%s+',' ')
end
local text=textOf(pages)
assert(text:find('Последняя строка',1,true) and text:find('Строка',1,true))
assert(markup.decode('&#x1f600;')=='\240\159\152\128' and markup.decode('&#x110000;')=='')
assert(#markup.parse('<img src="https://example.test/a.png"><img src="../file">Safe')==1)
-- Every glyph survives conservative pagination of long, non-space UTF-8 text.
local long=string.rep('Оченьдлинноеслово',250)
local many=markup.paginate(markup.parse(long),250,328,16)
assert(#many>2 and textOf(many):gsub('%s','')==long)
local script=dofile('scripts/Requiem/book_reader_player.lua')
script.engineHandlers.onInit()
assert(registrations.Book and registrations.Scroll and events[1].name=='RequiemBookReaderReady' and events[1].data.ready)
local function source(id)
    return {id=id,recordId=id,kind='book',count=1,owner={},record={name=id,text=string.rep('Глава. Полный текст книги. ',100)
        ..'<PAGEBREAK><img src="picture.tga" width="100" height="60"><P>THE END</P>'},
        isValid=function(o)return not o.invalid end,moveInto=function()error('PLAYER must never transfer')end,
        activateBy=function()error('page turns must never repeat ActionRead')end}
end
local book=source('book')
local function show(item,mode)
    mode=mode or 'Book';UI.modes={mode};registrations[mode].show(item);script.engineHandlers.onFrame()
end
local function root()
    for i=#elements,1,-1 do if elements[i].layout.name~='RequiemLoadoutHints'then return elements[i].layout end end
end
local function walk(node,predicate)
    if predicate(node)then return node end
    for _,child in ipairs(node.content or {})do local found=walk(child,predicate);if found then return found end end
end
local function label(text)return walk(root(),function(n)return n.props and n.props.text==text end)end
local function hint(id)
    for i=#elements,1,-1 do
        local layout=elements[i].layout
        if layout.name=='RequiemLoadoutHints'then
            for _,node in ipairs(layout.content)do if node.name=='hint.'..id then return node,layout,elements[i] end end
            return nil,layout,elements[i]
        end
    end
end
local function clickHint(id)local n=assert(hint(id),id);n.events.mouseRelease{button=1}end
pressed.E=true;show(book)
local previous,strip=hint('previous')
assert(previous and strip.props.visible and hint('next') and hint('take') and hint('close') and bottomInset>0)
local soundCount=#sounds;previous.events.mouseRelease{button=1}
assert(#sounds==soundCount,'disabled first-page hint must not turn')
script.engineHandlers.onKeyPress{code='E'};assert(#events==1,'opening activation cannot take a book')
pressed.E=false;script.engineHandlers.onKeyRelease{code='E'}
assert(root().content[1].props.resource.path=='textures/tx_menubook.dds')
assert(root().props.size.x==728 and root().props.size.y==398)
assert(label('1') and label('2'),'paper page numbers must remain')
assert(not label('Take') and not label('CloseBook') and not label('<') and not label('>'),
    'paper actions must appear only in the shared screen strip')
assert(walk(root(),function(n)return n.type=='TextEdit' and n.props.position.x==101 and n.props.readOnly end))
assert(walk(root(),function(n)return n.type=='TextEdit' and n.props.position.x==381 and n.props.readOnly end))
assert(#events==1,'merely reading/page composition cannot request theft or native pickup')
local seenImage=false
local function markImage()seenImage=seenImage or walk(root(),function(n)
    return n.type=='Image' and n.props.resource.path=='bookart/picture.dds'end)~=nil end
markImage()
local turns=0
while not walk(root(),function(n)return n.type=='TextEdit' and n.props.text:find('THE END',1,true)end)do
    turns=turns+1;assert(turns<100)
    clickHint('next');markImage()
end
assert(seenImage and sounds[1]=='book page2')
soundCount=#sounds;hint('next').events.mouseRelease{button=1}
assert(#sounds==soundCount,'disabled last-page hint must not turn')
hint('previous').events.mouseRelease{button=1};assert(#sounds==soundCount+1)
script.engineHandlers.onKeyPress{code='Left'}
assert(sounds[#sounds]=='book page')
-- Reader uses one queued Take, remains open while waiting and ignores stale replies.
clickHint('take');assert(events[#events].name=='RequiemBookTake' and events[#events].data.item==book)
local request=events[#events].data
local count=#events
script.engineHandlers.onKeyPress{code='E'};assert(#events==count)
script.eventHandlers.RequiemTheftPickupResult{bookSession=request.session+1,reason='Done'}
assert(UI.getMode()=='Book')
script.eventHandlers.RequiemTheftPickupResult{bookSession=request.session,reason='Changed'}
script.engineHandlers.onKeyRelease{code='E'}
script.engineHandlers.onKeyPress{code='E'};assert(#events==count+1)
script.eventHandlers.RequiemTheftPickupResult{bookSession=request.session,reason='Done'}
assert(UI.getMode()==nil)
-- Nested modal retains the pinned book and session without gaining a skill again.
show(book);clickHint('take');request=events[#events].data
UI.modes={'Book','Console'};registrations.Book.hide();script.engineHandlers.onFrame();script.eventHandlers.UiModeChanged()
assert(select(3,hint('close')).destroyed and not keyboard,'nested modal must destroy reader hints')
count=#events;script.engineHandlers.onKeyPress{code='E'};assert(#events==count)
UI.modes={'Book'};registrations.Book.show(nil);script.engineHandlers.onFrame()
script.eventHandlers.RequiemTheftPickupResult{bookSession=request.session,reason='Done'}
assert(UI.getMode()==nil)
-- Carried books remain readable and have no Take button/request.
book=source('carried');book.parentContainer=p;show(book)
assert(not label('Take'))
assert(not hint('take') and hint('close'))
count=#events;script.engineHandlers.onKeyPress{code='E'};assert(#events==count)
script.engineHandlers.onKeyPress{code='Escape'}
show(source('scroll'),'Scroll')
assert(root().content[1].props.resource.path=='textures/scroll.dds' and not label('Take') and not label('CloseBook'))
assert(hint('take') and hint('close'))
assert(hint('scroll') and not hint('previous') and not hint('next'))
local saved=script.engineHandlers.onSave();script.engineHandlers.onLoad(saved)
assert(events[#events].name=='RequiemBookReaderReady')
show(source('new'));clickHint('take');assert(events[#events].data.session>request.session)
script.eventHandlers.RequiemTheftPickupResult{bookSession=events[#events].data.session,reason='Done'}
local pile=source('pile');pile.count=5;show(pile)
count=#events;clickHint('take');assert(#events==count and quantityModal.isOpen())
assert(not select(2,hint('take')).props.visible,'quantity picker owns its hints')
local confirm=quantityModal.confirm;quantityModal.close();confirm(2)
assert(events[#events].data.count==2 and events[#events].data.expected==5)
script.eventHandlers.RequiemTheftPickupResult{bookSession=events[#events].data.session,reason='Changed'}
script.engineHandlers.onKeyPress{code='E',withCtrl=true}
assert(events[#events].data.count==1)
script.eventHandlers.RequiemTheftPickupResult{bookSession=events[#events].data.session,reason='Changed'}
script.engineHandlers.onKeyRelease{code='E'}
script.engineHandlers.onKeyPress{code='E',withShift=true}
assert(events[#events].data.count==5)
-- Screen-level hints reserve space even when the viewport is very small.
script.eventHandlers.RequiemTheftPickupResult{bookSession=events[#events].data.session,reason='Changed'}
screen={x=320,y=300};script.engineHandlers.onFrame()
assert(root().props.size.y<=screen.y-bottomInset and root().props.size.x<=screen.x)
local staleClose=hint('close').events.mouseRelease
hint('close').events.mouseRelease{button=1};assert(UI.getMode()==nil)
show(source('reopened'));staleClose{button=1};assert(UI.getMode()=='Book','stale hint closed a new reader')
hint('close').events.mouseRelease{button=1};assert(UI.getMode()==nil)
-- Caption uses the actual shared ownership policy on the source, rather than
-- treating every uncarried book or every stolen inventory copy as a crime.
local function takeText()
    for _,node in ipairs(assert(hint('take')).content)do
        if node.name=='hint.take.label'then return node.props.text end
    end
end
local owned=source('owned-caption');owned.owner.recordId='someone'
count=#events;show(owned);assert(takeText()=='Steal' and #events==count)
owned.owner.recordId=p.recordId;show(owned);assert(takeText()=='Take')
owned.owner={factionId='guild',factionRank=1};show(owned);assert(takeText()=='Take')
owned.owner.factionRank=2;show(owned);assert(takeText()=='Steal')
local container=source('container-caption');container.kind='container';container.owner.recordId='someone'
owned.owner={};owned.parentContainer=container;show(owned);assert(takeText()=='Steal')
container.kind='actor';container.dead=true;show(owned);assert(takeText()=='Take')
container.kind='container';container.owner={};container.recordId='stolen_goods';show(owned);assert(takeText()=='Steal')
owned.parentContainer=nil;owned.owner={recordId='someone'};show(owned,'Scroll');assert(takeText()=='Steal')
-- GLOBAL-only quest permission only updates this pinned reader's caption.
owned.globalVariable='quest_permission';show(owned)
local permission=events[#events].data
assert(events[#events].name=='RequiemBookPermission' and permission.item==owned and takeText()=='Steal')
count=#events
script.eventHandlers.RequiemBookPermission{item=owned,source=owned,session=permission.session+1,released=true}
assert(takeText()=='Steal')
script.eventHandlers.RequiemBookPermission{item=owned,source=container,session=permission.session,released=true}
assert(takeText()=='Steal')
script.eventHandlers.RequiemBookPermission{item=owned,source=owned,session=permission.session,released=true}
assert(takeText()=='Take' and #events==count,'caption cannot itself request a transfer or crime')
script.eventHandlers.RequiemBookPermission{item=owned,source=owned,session=permission.session,released=false}
assert(takeText()=='Steal')
clickHint('close');show(owned)
script.eventHandlers.RequiemBookPermission{item=owned,source=owned,session=permission.session,released=true}
assert(takeText()=='Steal','old reader permission must not update a reopened book')
clickHint('close')
local magicScroll=source('magic-scroll');magicScroll.record.isScroll=true;magicScroll.record.enchant='spell'
local elementCount=#elements
show(magicScroll,'Scroll');assert(UI.getMode()==nil and #elements==elementCount,'magical scroll text must never render')
magicScroll.record.enchant=''
show(magicScroll,'Scroll');assert(UI.getMode()=='Scroll' and hint('take'),'nonmagical notes remain readable')
clickHint('close')
print('PASS: native-art two-page reader, all UTF-8 text/images/page breaks, page controls/sounds, owned Take nonce/modal/current-load/inventory gates, native ActionRead remains separate')
