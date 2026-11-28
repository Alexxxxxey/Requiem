-- Actual optional controller, identity, model and shared HUD layout.
local clock,mode,paused,hud=0,nil,false,true
local created,renewals={},{}
local actorRequests={}
local failCreate=false
local function v(x,y)return setmetatable({x=x,y=y},{__tostring=function(a)return a.x..','..a.y end})end
local UI={modes={},getMode=function()return mode end,isHudVisible=function()return hud end}
local contextActive,prompt=false,nil
local refreshPrompt
local I={UI=UI,MWUI={templates={textNormal={},textHeader={},box={}}},RequiemContextActions={
 setWorldCardActive=function(value)contextActive=value end,
 refreshWorldPrompt=function(object)if refreshPrompt then return refreshPrompt(object)end end,
 getWorldPrompt=function(object)if prompt and (not object or object==prompt.object)then return prompt end end,
 isOwnershipCrime=function(object)return object.owned==true end}}
local core={getRealTime=function()return clock end,isWorldPaused=function()return paused end,
 getGMST=function()return '200 180 130'end,l10n=function()return function(key)return key end end}
local ui={TYPE={Widget='Widget',Text='Text',Flex='Flex',Image='Image',Container='Container'},ALIGNMENT={Start='start',Center='center'},
 content=function(value)return value end,texture=function(value)return value.path end,screenSize=function()return v(1920,1080)end,
 layers={indexOf=function(name)assert(name=='HUD');return 1 end,[1]={size=v(960,540)}},
 create=function(layout)
  if failCreate then error('simulated world-card renderer failure')end
  local e={layout=layout,updates=0};function e:update()self.updates=self.updates+1 end
  function e:destroy()self.destroyed=true end;created[#created+1]=e;return e
 end}
local types={}
local actors={NPC=true,Creature=true};local items={Weapon=true,Armor=true,Book=true,Ingredient=true,Light=true,Miscellaneous=true}
for _,kind in ipairs({'NPC','Creature','Actor','Item','Weapon','Armor','Book','Ingredient','Light','Miscellaneous','Door','Container','Activator','Static'})do
 local name=kind
 types[name]={objectIsInstance=function(o)return o.kind==name or name=='Actor' and actors[o.kind]or name=='Item'and items[o.kind]or false end,
 record=function(o)return o.record end}
end
types.NPC.races={records={dunmer={name='Dunmer'},custom={name='Custom race'}}}
types.Actor.isDead=function(o)return o.dead==true end
types.Item.isCarriable=function(o)return o.carriable~=false end
types.Door.isTeleport=function(o)return o.teleport end
local destination={name='Destination',displayName='Назначение'}
types.Door.destCell=function(o)return destination end
types.Door.isOpen=function(o)return o.open end
types.Lockable={isLocked=function(o)return o.locked==true end,
 getLockLevel=function(o)return o.lockLevel or 40 end,getKeyRecord=function(o)return o.key and {id=o.key}end}
local function object(kind,id,name)
 return {kind=kind,id=id,recordId='shared_'..kind,type=types[kind],enabled=true,count=1,
 record={name=name,race='dunmer'},isValid=function()return true end,
 sendEvent=function(actor,event,data)
  assert(event=='RequiemActorInspectRequest' and data.interactionOnly)
  actorRequests[#actorRequests+1]={actor=actor,data=data}
 end}
end
local self=object('NPC','player','Player')
self.object=self
-- Run the actual existing ownership predicate exposed by the context owner,
-- rather than defining a separate world-card interpretation of ownership.
local factionRank,expelled=0,false
types.NPC.getFactionRank=function()return factionRank end
types.NPC.isExpelled=function()return expelled end
do
 local f=assert(io.open('scripts/Requiem/context_actions_player.lua'))
 local source=f:read('*a');f:close()
 local body=assert(source:match('(local function playerRecordId%(%)\n.-)local function matchPatternList'))
 assert(source:find('isOwnershipCrime=takingWouldBeOwnershipCrime',1,true),'ownership callback is not exposed')
 local chunk=assert(loadstring(body..'\nreturn takingWouldBeOwnershipCrime'))
 setfenv(chunk,setmetatable({self=self,NPC=types.NPC,
  lower=function(value)return tostring(value or ''):lower()end,
  number=function(value,fallback)return tonumber(value)or fallback end,
  validObject=function(value)return value and value:isValid()end},{__index=_G}))
 I.RequiemContextActions.isOwnershipCrime=chunk()
end
package.loaded['openmw.core']=core;package.loaded['openmw.interfaces']=I
package.loaded['openmw.types']=types;package.loaded['openmw.self']=self;package.loaded['openmw.ui']=ui
package.loaded['openmw.util']={vector2=v,color={rgb=function(...)return {...}end}}
package.loaded['scripts.Requiem.ui_style']={}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
package.loaded['scripts.Requiem.item_picker_ui']={disabledTextColor={.58,.58,.58},itemTooltipSpec=function(o,opts)
 assert(opts.weaponSummary==(o.kind=='Weapon'))
 local rows={{label='requiemWeight',value='0.05'},{label='ItemPickerValue',value='120',icon='icons/gold.dds'},
 {label='ArmorPenetration',value='MUST NOT SHOW'},{label='enchantment',value='MUST NOT SHOW'},{label='reach',value='MUST NOT SHOW'}}
 if o.kind=='Weapon' then table.insert(rows,1,{label='requiemDamage',value='42'})end
 if o.kind=='Armor' then table.insert(rows,1,{label='requiemArmorRating',value='50'})end
 return {rows=rows}
end}
local prefix='extras.requiem_engine_ui.scripts.RequiemEngineUI.'
local introductions=dofile('scripts/Requiem/actor_identity_player.lua')
local identity=introductions.interface
I.RequiemActorIdentity=identity
package.loaded['scripts.RequiemEngineUI.world_card_model']=require(prefix..'world_card_model')
local model=package.loaded['scripts.RequiemEngineUI.world_card_model']
local module=require(prefix..'world_tooltips')
local contextUi=require('scripts.Requiem.context_ui')
local worldCardLayout=contextUi.worldCardLayout
local renderedSpec
contextUi.worldCardLayout=function(spec,cfg)
 renderedSpec=spec;return worldCardLayout(spec,cfg)
end
local function reply(combat,request)
 request=request or actorRequests[#actorRequests]
 assert(request.data.requester==self)
 module.actorState{actor=request.actor,requestId=request.data.requestId,inCombat=combat}
end
local function quietCard()
 module.update();reply(false);module.update();return created[#created]
end
local function noCard()
 assert(#created==0 or created[#created].destroyed,'actor card remained visible')
 assert(contextActive and renewals[#renewals],'native/context caption fallback was not suppressed')
end
local function find(node,name)
 if node.name==name then return node end
 for _,child in ipairs(node.content or {})do local match=find(child,name);if match then return match end end
end
local function hasText(node,value)
 if node.props and node.props.text==value then return true end
 for _,child in ipairs(node.content or {})do if hasText(child,value)then return true end end
 return false
end
module.update();assert(not contextActive and #created==0 and module.getTarget()==nil)
local npc=object('NPC','ref1','Real name');local target=npc
ui._requiemWorldTooltips={version=1,suppress=function(player,hide)assert(player==self);renewals[#renewals+1]=hide end,
 getTarget=function(player)assert(player==self);return target end}
module.update();assert(renewals[#renewals] and contextActive)
noCard() -- Do not flash name/race while the initial combat query is pending.
reply(false);module.update();local view=created[#created]
assert(find(view.layout,'worldCardTitle').props.text=='Dunmer' and hasText(view.layout,'WorldTalk'))
view.updates=0
for n=1,20 do clock=clock+.01;module.update()end
assert(#created==1 and view.updates==0,'stable world card rebuilt unnecessarily')
reply(true);module.update();assert(view.destroyed,'combat transition retained the name/race grace');noCard()
assert(module.getTarget()==npc,'hidden card changed actual interaction focus')
local queryCount=#actorRequests
clock=clock+.11;module.update();noCard();assert(#actorRequests>queryCount,'hidden actor stopped being polled')
reply(false);module.update();view=created[#created];assert(hasText(view.layout,'WorldTalk'),'card did not return after combat')
clock=clock+.4;module.update();noCard()
reply(false);module.update();view=created[#created];assert(hasText(view.layout,'WorldTalk'))
introductions.eventHandlers.UiModeChanged({newMode='Container',arg=npc});assert(not introductions.engineHandlers.onSave().ref1,'pockets revealed name')
introductions.eventHandlers.UiModeChanged({newMode='Dialogue',arg=npc});assert(not introductions.engineHandlers.onSave().ref1,'failed/closed dialogue revealed name')
mode='Dialogue';UI.modes={'Dialogue'};introductions.eventHandlers.UiModeChanged({newMode='Dialogue',arg=npc});module.update()
assert(view.destroyed and not contextActive)
assert(introductions.engineHandlers.onSave().ref1)
mode=nil;UI.modes={};view=quietCard()
assert(find(view.layout,'worldCardTitle').props.text=='Real name')
reply(true);module.update();assert(view.destroyed,'known NPC name remained during combat');noCard()
npc.dead=true;module.update();view=created[#created]
assert(find(view.layout,'worldCardTitle').props.text=='Real name' and hasText(view.layout,'WorldSearch'),'corpse stayed hidden')
npc.dead=false;module.update();noCard();view=quietCard()
assert(find(view.layout,'worldCardTitle').props.text=='Real name','combat/death display erased introduction')
local saved=introductions.engineHandlers.onSave();saved.ref1=false
assert(introductions.engineHandlers.onSave().ref1,'save result aliases live knowledge')
target=object('NPC','ref2','Real name');module.update()
local currentRequest=actorRequests[#actorRequests]
reply(false,actorRequests[1]);module.update();noCard()
reply(false,currentRequest);module.update();assert(hasText(created[#created].layout,'WorldTalk'))
assert(find(created[#created].layout,'worldCardTitle').props.text=='Dunmer','reference knowledge leaked to another spawned NPC')
introductions.engineHandlers.onLoad({ref1=true});module.load();target=npc;quietCard()
assert(find(created[#created].layout,'worldCardTitle').props.text=='Real name')
introductions.engineHandlers.onLoad(nil);module.load();quietCard();assert(find(created[#created].layout,'worldCardTitle').props.text=='Dunmer')
assert(model.build(npc,nil,identity,false,false).action=='WorldTalk')
assert(model.build(npc,nil,identity,false,true)==nil)
assert(model.build(npc,nil,identity,false,nil)==nil)
local weapon=object('Weapon','sword','Sword');weapon.count=3;weapon.owner={recordId='merchant'}
I.Combat={getRequiemWeaponDisplayStats=function(item,player)
 assert(item==weapon and player==self)
 return {mode='melee',armorPenetration={penetratingAttack='thrust',thrust={min=.25,max=.8}}}
end}
local spec=model.build(weapon,nil,identity,false)
assert(spec.title=='Sword (3)' and spec.action=='WorldSteal' and #spec.rows==3)
for _,case in ipairs({
 {owner={},expected='WorldTake'},
 {owner={recordId='PLAYER'},expected='WorldTake'},
 {owner={recordId=self.recordId},expected='WorldTake'},
 {owner={recordId='merchant'},expected='WorldSteal'},
 {owner={factionId='fighters',factionRank=1},rank=1,expected='WorldSteal'},
 {owner={factionId='fighters',factionRank=1},rank=2,expected='WorldTake'},
 {owner={factionId='fighters',factionRank=1},rank=2,expelled=true,expected='WorldSteal'},
})do
 weapon.owner=case.owner;factionRank,expelled=case.rank or 0,case.expelled or false
 assert(model.build(weapon,nil,identity,false).action==case.expected,'world verb bypassed the common owner/faction rule')
end
weapon.owner={recordId='merchant'};factionRank,expelled=0,false
assert(spec.rows[1].value=='42' and spec.rows[2].value=='0.05')
local layout=require('scripts.Requiem.context_ui').worldCardLayout(spec,require('scripts.Requiem.balance_config').uiPresentation.worldCard)
local stats=find(layout,'worldCardStats')
assert(stats.props.size.x<=560 and stats.content[2].props.position.x>=stats.content[1].props.size.x)
assert(stats.content[1].content[1].props.text=='requiemDamage 42')
ui.layers[1].size=v(320,240)
local small=require('scripts.Requiem.context_ui').worldCardLayout(spec,require('scripts.Requiem.balance_config').uiPresentation.worldCard)
assert(find(small,'worldCardStats').props.size.x<=296)
assert(small.props.relativePosition.y<.56,'compact card was not kept above the bottom edge')
ui.layers[1].size=v(960,540)

assert(#spec.details==0,'world weapon card must omit penetration')
local armor=model.build(object('Armor','armor','Armor'),nil,identity,false)
assert(armor.rows[1].label=='requiemArmorRating')
local book=model.build(object('Book','book','Book'),nil,identity,false);assert(book.action=='WorldTake')
local ownedBook=object('Book','owned-book','Owned book');ownedBook.owner={recordId='merchant'}
assert(model.build(ownedBook,nil,identity,false).action=='WorldSteal','ordinary E activation is pickup')
local readContext={kind='book-read',action='ContextBookReadAction',key='F',object=ownedBook}
local bookCard=model.build(ownedBook,readContext,identity,false)
assert(bookCard.action=='WorldSteal' and bookCard.context==readContext,'E pickup and F read need separate prompts')
-- Moving/unavailable instance state is not scripted activation identity. A
-- missing availability flag used to turn the native verb into Read here.
ownedBook.enabled=nil
assert(model.build(ownedBook,nil,identity,false).action=='WorldSteal','temporary book state changed Steal into Read')
ownedBook.owner={}
assert(model.build(ownedBook,nil,identity,false).action=='WorldTake','temporary book state changed Take into Read')
ownedBook.enabled=true
assert(model.build(ownedBook,readContext,identity,false).action=='WorldTake','settled book lost its Take route')
ownedBook.count=0;assert(model.build(ownedBook,nil,identity,false)==nil,'removed world book offered Read')
ownedBook.count=1;ownedBook.parentContainer=self
assert(model.build(ownedBook,nil,identity,false)==nil,'carried book became a world Read target')
ownedBook.parentContainer=nil;ownedBook.owner={recordId='merchant'}
ownedBook.record.mwscript='quest-book'
assert(model.build(ownedBook,nil,identity,false).action=='WorldRead','special scripted activation must retain its route')
-- The reviewed passive notice uses the same E pickup/F read identity as the
-- actual GLOBAL handler. A same-name activation rewrite must keep native Read.
local notice=object('Book','notice','Notice');notice.recordId='bk_nerevarinenotice'
notice.record.mwscript='enablenotice';notice.owner={recordId='merchant'}
local noticeSource=dofile('tools/fixtures/passive_pickup_scripts.lua').enablenotice
core.mwscripts={records={enablenotice={text=noticeSource}}}
local noticeRead={kind='book-read',action='ContextBookReadAction',key='F',object=notice}
local noticeCard=model.build(notice,noticeRead,identity,false)
assert(noticeCard.action=='WorldSteal'and noticeCard.context==noticeRead,'passive notice lost separate E/F actions')
notice.owner={};assert(model.build(notice,nil,identity,false).action=='WorldTake')
core.mwscripts.records.enablenotice.text=noticeSource..'\nActivate\n'
assert(model.build(notice,nil,identity,false).action=='WorldRead','changed notice acquired owned pickup')
core.mwscripts=nil
local creature=object('Creature','rat','Rat');assert(model.build(creature,nil,identity,false,false).title=='Rat')
assert(model.build(creature,nil,identity,false,true)==nil)
do
    local guar=object('Creature','owned-pack','Pack guar')
    I.RequiemPackGuar={describe=function(obj)if obj==guar then return 'Inspect packs','Wait here','follow' end end}
    local order={object=guar,kind='pack-guar',action='Wait here',key='F'}
    local card=model.build(guar,order,identity,false,false)
    assert(card.action=='Inspect packs' and card.context==order and not model.build(creature,nil,identity,false,false).action)
    assert(not model.build(guar,order,identity,true,false) and not model.build(guar,order,identity,false,true))
    I.RequiemPackGuar=nil
end
creature.dead=true;assert(model.build(creature,nil,identity,false).action=='WorldSearch')
assert(model.build(creature,nil,identity,false,true).action=='WorldSearch')
local door=object('Door','door','Door');door.open=true;door.teleport=true
assert(model.build(door,nil,identity,false).action=='WorldClose')
assert(model.build(door,nil,identity,false).title=='Назначение','door ignored localized cell displayName')
destination.displayName='Destination';assert(model.build(door,nil,identity,false).title=='Destination')
destination.displayName='';assert(model.build(door,nil,identity,false).title=='Destination','untranslated destination lost')
destination=nil;assert(model.build(door,nil,identity,false).title=='Door')
local chest=object('Container','chest','Chest');chest.record.isOrganic=true
assert(model.build(chest,nil,identity,false).action=='WorldGather')
chest.record.isOrganic=false;chest.locked=true
assert(model.build(chest,nil,identity,false).action=='WorldPickLock')
chest.key='key_nuncius';assert(model.build(chest,nil,identity,false).action=='WorldRequiresKey')
chest.key=nil;chest.locked=false;chest.lockLevel=99
assert(model.build(chest,nil,identity,false).action=='WorldOpen','unlocked chest used stale lock level')
door.open=false;door.locked=true;assert(model.build(door,nil,identity,false).action=='WorldPickLock')
local sign=object('Activator','shop_sign','Shop sign')
assert(model.build(sign,nil,identity,false).action==nil,'decorative sign advertised Use')
sign.record.mwscript='any_script';assert(model.build(sign,nil,identity,false).action==nil,'unknown script invented Use')
assert(model.build(sign,{object=sign,key='F',action='Supported action'},identity,false).context.action=='Supported action')
I.RequiemHiddenTraps={isDetected=function()return false end}
assert(#model.build(chest,nil,identity,false).details==0,'hidden trap leaked')
I.RequiemHiddenTraps.isDetected=function()return true end
assert(model.build(chest,nil,identity,false).details[1]=='WorldDetectedTrap')
local lamp=object('Light','lamp','Lamp');lamp.carriable=false
assert(model.build(lamp,nil,identity,false)==nil,'noncarriable light offered Take')
-- Requiem owns Activate on furniture. Draw it once above the noun, even
-- when native focus is empty (statics) or the bed has a native record name.
local function countText(node,text)
 local count=node.props and node.props.text==text and 1 or 0
 for _,child in ipairs(node.content or {}) do count=count+countText(child,text) end
 return count
end
for _,case in ipairs({{'Static','','Стул','Сесть'},{'Static','','Скамья','Сесть'},
                      {'Static','','Stool','Sit down'},{'Activator','Спальник','Спальник','Лечь'},
                      {'Activator','Hammock','Hammock','Lie down'}}) do
 local item=object(case[1],'seat',case[2])
 target=case[1]=='Activator' and item or nil
 prompt={object=item,title=case[3],action=case[4],binding='Activate',key=false}
 module.release();module.update()
 local card=created[#created].layout
 assert(hasText(card.content[1],case[4]) and countText(card,case[4])==1)
 assert(card.content[3].name=='worldCardTitle' and card.content[3].props.text==case[3])
 prompt.action=nil;module.changed();module.update()
 card=created[#created].layout
 assert(countText(card,case[4])==0 and find(card,'worldCardTitle').props.text==case[3])
end
module.release()
local anvil=object('Static','anvil','');prompt={object=anvil,kind='smithing',stationKind='anvil',key='F',action='Smithing',detail='Lock: Novice',
 run=function()error('retained presentation executed the provider')end}
target=nil;module.update();assert(find(created[#created].layout,'worldCardTitle').props.text=='WorldAnvil')
assert(model.build(anvil,prompt,identity,false).action==nil,'static station offered native Activate')
assert(model.build(anvil,prompt,identity,true).action==nil,'out-of-Activate-range context offered native activation')
local beforeLossHeight=#created[#created].layout.content
prompt.action='Changed after display';prompt=nil;module.update();assert(not created[#created].destroyed,'brief focus loss blinked the card')
assert(hasText(created[#created].layout,'Smithing') and hasText(created[#created].layout,'Lock: Novice'),
 'focus loss removed the displayed F action/detail')
assert(#created[#created].layout.content==beforeLossHeight,'focus loss changed card geometry')
assert(renderedSpec.context.object==nil and renderedSpec.context.run==nil,
 'display grace retained a provider target/callback')
clock=clock+.21;module.update();assert(created[#created].destroyed)
mode='Console';module.update();assert(not contextActive)
mode=nil;target=npc;module.update();reply(false);failCreate=true;module.update()
assert(not contextActive and renewals[#renewals]==false,'renderer failure left vanilla cards hidden')
failCreate=false;quietCard();assert(contextActive)
local delegated,hasSurvivalRows,refillDisabled=false,true,false
I.RequiemSunsDuskCompat={getWorldPrompts=function(o)
 if not hasSurvivalRows then return nil end
 if o and o~=lamp then return nil end
 return {{object=lamp,key='F',action='Bathe',disabled=true,detail='Remove armor'},
 {object=lamp,key='R',action='Get wet'},{object=lamp,key=false,binding='Activate',action='Refill',
 disabled=refillDisabled,detail=refillDisabled and 'Cannot refill' or nil}}end,
 setWorldPromptsActive=function(v)delegated=v end}
target=lamp;module.update();assert(delegated)
assert(find(created[#created].layout,'worldCardTitle').props.text=='Lamp')
assert(#created[#created].layout.content>=5,'survival rows missing from combined world card')
assert(hasText(created[#created].layout,'Refill') and not hasText(created[#created].layout,'Space'))
assert(hasText(created[#created].layout.content[1],'Refill'),'native survival action was not above title')
assert(created[#created].layout.content[3].name=='worldCardTitle','object title was not below action')
refillDisabled=true;clock=clock+.001;module.update()
assert(created[#created].layout.content[1].props.alpha==.5 and hasText(created[#created].layout.content[1],'Cannot refill'),'primary refusal state lost')
refillDisabled=false;clock=clock+.001;module.update()
assert(not created[#created].layout.content[1].props.alpha and not hasText(created[#created].layout,'Cannot refill'),'primary refusal stamp did not refresh')
-- A common-range refusal must suppress the original survival popup too,
-- rather than letting it appear separately while our whole card is withheld.
module.release();prompt={object=lamp,action='Extra action',key='F',outOfRange=true}
module.update();noCard();assert(delegated,'withheld card leaked the original survival popup')
prompt=nil;module.update()
hasSurvivalRows=false;target=nil;module.update()
assert(not delegated and not created[#created].destroyed,'survival lease retained through grace')
assert(hasText(created[#created].layout,'Bathe') and hasText(created[#created].layout,'Get wet')
 and hasText(created[#created].layout,'Refill'),'focus loss removed survival action lines')
assert(created[#created].layout.content[3].name=='worldCardTitle','primary action loss moved the object title')
assert(renderedSpec.primary.object==nil and renderedSpec.survival[1].object==nil,
 'survival grace retained provider targets')
mode='Inventory';module.update();assert(not delegated)
mode=nil;target=nil;hasSurvivalRows=true;module.update();assert(delegated,'non-native bath static/context target lost')
failCreate=true;module.release();module.update();assert(not delegated and not contextActive)
failCreate=false;I.RequiemSunsDuskCompat=nil
module.release();assert(not contextActive and renewals[#renewals]==false)
-- Display grace is independent of first-/third-person selection and must not
-- retain an action target or survive menus, pickup, cell change or current load.
local delay=require('scripts.Requiem.balance_config').uiPresentation.worldCard.hideDelaySeconds
 target=npc;view=quietCard();assert(hasText(view.layout,'WorldTalk'))
 clock=clock+.01;target=nil;module.update()
 assert(not view.destroyed and module.getTarget()==nil,'grace changed actual focus')
 assert(find(view.layout,'worldCardTitle').props.text=='Dunmer')
 assert(hasText(view.layout,'WorldTalk'),'focus loss removed native action text')
 clock=clock+delay/2;module.update();assert(not view.destroyed)
 target=npc;module.update();assert(not view.destroyed,'same target return rebuilt card')
 target=weapon;module.update();assert(find(view.layout,'worldCardTitle').props.text=='Sword (3)','new target was delayed')
 assert(hasText(view.layout,'WorldSteal'),'owned world item did not advertise Steal')
 weapon.owner={};clock=clock+.11;module.update()
 assert(hasText(view.layout,'WorldTake') and not hasText(view.layout,'WorldSteal'),'ownership changes left a stale crime caption')
 weapon.owner={recordId='merchant'};clock=clock+.11;module.update()
 clock=clock+.01;target=nil;module.update();clock=clock+delay+.001;module.update()
 assert(view.destroyed,'grace renewed itself instead of expiring')
-- Acquire the context action before constructing the first native card, then
-- react to changed action rows without waiting for the slower item-stat refresh.
module.release();target=chest;prompt=nil
chest.locked,chest.key=false,nil
refreshPrompt=function(object)
 assert(object==chest)
 prompt={object=chest,key='F',action='Inspect immediately'}
 refreshPrompt=nil
end
module.update();view=created[#created]
assert(hasText(view.layout,'WorldOpen') and hasText(view.layout,'Inspect immediately'),
 'first native card appeared before its extra action')
prompt.action='Disarm immediately';clock=clock+.001;module.update()
assert(hasText(view.layout,'Disarm immediately') and not hasText(view.layout,'Inspect immediately'),
 'extra action waited for the item-stat refresh interval')
prompt=nil;clock=clock+.001;module.update()
assert(not hasText(view.layout,'Disarm immediately'),'removed extra action waited for metadata refresh')
refreshPrompt=function()error('simulated synchronous context failure')end
module.update()
assert(not contextActive and renewals[#renewals]==false,'frame sampling failure kept native/context UI suppressed')
refreshPrompt=nil;module.release()
-- The container example must keep both rows, including disabled/locked actions.
for _,case in ipairs({{false,nil,'WorldOpen'},{true,nil,'WorldPickLock'},{true,'key_nuncius','WorldRequiresKey'}})do
 chest.locked,chest.key=case[1],case[2]
 target=chest;module.update();view=created[#created]
 local count=#view.layout.content
 target=nil;clock=clock+.01;module.update()
 assert(hasText(view.layout,case[3]) and find(view.layout,'worldCardTitle').props.text=='Chest'
  and #view.layout.content==count and module.getTarget()==nil,'container action/title split on focus loss: '..case[3])
 clock=clock+delay+.001;module.update();assert(view.destroyed)
end
-- Native focus can disappear before the asynchronous context scan notices it.
-- Its old descriptor then survives on the core context owner's own miss grace.
-- Neither phase may rebuild an Open + title + F card into a context-only card,
-- refresh its display deadline or bring it back after expiry.
chest.locked,chest.key=false,nil
ownedBook.record.mwscript=nil
for _,case in ipairs({{chest,'WorldOpen','Inspect traps'},
 {door,'WorldPickLock','Disarm trap'},{ownedBook,'WorldSteal','Read book'}})do
 module.release()
 local item,action,extra=case[1],case[2],case[3]
 target=item
 prompt={object=item,kind='container',key='F',action=extra,detail='Lock detail',fading=false}
 module.update();view=created[#created]
 local count=#view.layout.content
 local lastPresence=clock
 assert(hasText(view.layout,action) and hasText(view.layout,extra))
 target=nil;clock=clock+.11;module.update()
 assert(hasText(view.layout,action) and hasText(view.layout,extra) and #view.layout.content==count,
  'pending context scan removed native action: '..action)
 assert(module.getTarget()==nil,'retained context changed actual native focus')
 prompt.fading=true;clock=clock+.02;module.update()
 assert(hasText(view.layout,action) and hasText(view.layout,extra) and #view.layout.content==count,
  'context miss grace changed the complete card')
 assert(renderedSpec.context.object==nil and renderedSpec.context.fading==nil,
  'frozen presentation retained context target/freshness authority')
 clock=lastPresence+delay+.001;module.update();assert(view.destroyed,'context miss renewed the full-card deadline')
 module.changed();clock=clock+.11;module.update();noCard()
 prompt.fading=false;target=item;module.update()
 assert(hasText(created[#created].layout,action) and hasText(created[#created].layout,extra),'reacquisition lost a row')
end
-- Native and extra actions have one presentation boundary. Losing native
-- reach cannot leave a farther Read-only card after the complete loss grace.
local bookOwner=ownedBook.owner;ownedBook.owner={}
module.release();target=ownedBook
prompt={object=ownedBook,kind='book-read',key='F',action='Read book',fading=false}
module.update();view=created[#created]
assert(hasText(view.layout,'WorldTake') and hasText(view.layout,'Read book'))
local bookLines=#view.layout.content
target=nil;clock=clock+.11;module.update()
assert(hasText(view.layout,'WorldTake') and hasText(view.layout,'Read book') and #view.layout.content==bookLines)
clock=clock+delay+.01;module.update()
assert(view.destroyed,'book card survived beyond the common action boundary')
module.changed();module.update();noCard()
target=ownedBook;module.update()
assert(hasText(created[#created].layout,'WorldTake') and hasText(created[#created].layout,'Read book'))
module.release();target=nil;prompt=nil;module.update();noCard()
ownedBook.owner=bookOwner
-- Native-only cards obey the same range response, including immediate entry
-- when the descriptor text remains empty and metadata refresh is not due yet.
module.release();target=weapon
refreshPrompt=function()return nil,false end
module.update();noCard()
refreshPrompt=function()return nil,true end;clock=clock+.001;module.update()
assert(hasText(created[#created].layout,'WorldSteal'),'native-only card delayed common-range entry')
refreshPrompt=nil
-- An otherwise eligible action outside its own reach blocks the WHOLE card,
-- including when native focus remains (e.g. native pickup versus Read/pockets).
module.release();target=ownedBook
prompt={object=ownedBook,kind='book-read',key='F',action='Read book',rangeLimited=true,disabled=true,outOfRange=true}
refreshPrompt=function()return prompt end
module.update();noCard()
prompt.disabled=false;prompt.outOfRange=false;clock=clock+.001;module.update();view=created[#created]
assert(hasText(view.layout,'WorldSteal') and hasText(view.layout,'Read book'),'common-boundary acquisition lost an action')
local nearCount=#view.layout.content
prompt.disabled=true;prompt.outOfRange=true;clock=clock+.001;module.update()
assert(hasText(view.layout,'WorldSteal') and hasText(view.layout,'Read book') and #view.layout.content==nearCount,
 'range exit stripped individual rows during the loss grace')
assert(not hasText(view.layout,'ContextMoveCloser') and renderedSpec.actionDisabled==nil and renderedSpec.rangeHintSlot==nil,
 'removed gray/range-hint presentation survived')
clock=clock+delay+.01;module.update();assert(view.destroyed,'native presence renewed a blocked card forever')
module.changed();clock=clock+.11;module.update();noCard()
prompt.disabled=false;prompt.outOfRange=false;clock=clock+.001;module.update()
assert(hasText(created[#created].layout,'WorldSteal') and hasText(created[#created].layout,'Read book'),
 'range reentry waited for metadata or failed to restore the whole card')
refreshPrompt=nil;prompt=nil
-- Native verbs require native focus; context-only statics must also be in ordinary activation reach.
module.release();target=nil
prompt={object=anvil,kind='smithing',stationKind='anvil',key='F',action='Smithing',activationInRange=false}
module.update();noCard()
prompt.activationInRange=true;clock=clock+.001;module.update()
assert(hasText(created[#created].layout,'Smithing'),'native-less station failed at common activation reach')
module.release();target=chest
prompt={object=chest,key='F',action='Inspect outside native reach',fading=false}
module.update();view=created[#created]
target=nil;clock=clock+.07;module.update();assert(hasText(view.layout,'WorldOpen'))
target=chest;clock=clock+.02;module.update()
local lastReturn=clock
assert(hasText(view.layout,'WorldOpen') and hasText(view.layout,'Inspect outside native reach'))
target=nil;clock=clock+.11;module.update();assert(hasText(view.layout,'WorldOpen'))
clock=lastReturn+delay+.001;module.update()
assert(view.destroyed,'farther context kept a card whose native action is unavailable')
prompt={object=anvil,kind='smithing',stationKind='anvil',key='F',action='Smithing',fading=false}
module.update();view=created[#created]
assert(hasText(view.layout,'WorldAnvil') and not hasText(view.layout,'Inspect outside native reach'),
 'different context-only target was delayed')
module.release();target=nil
prompt={object=chest,key='F',action='Inspect outside native reach',fading=false}
module.update();noCard()
clock=clock+delay+.01;module.update();noCard()
prompt.fading=true;clock=clock+.01;module.update();noCard()
module.release()
prompt={object=anvil,kind='smithing',stationKind='anvil',key='F',action='Smithing',fading=false}
module.update();view=created[#created];prompt.fading=true;clock=clock+.11;module.update()
assert(hasText(view.layout,'Smithing') and hasText(view.layout,'WorldAnvil'),'static miss lost text')
clock=clock+delay+.01;module.update();assert(view.destroyed,'static miss survived the display deadline')
prompt=nil
target=weapon;module.update();view=created[#created];target=nil;module.update()
weapon.count=0;module.update();assert(view.destroyed,'removed stack lingered');weapon.count=3
target=npc;view=quietCard();target=nil;module.update()
mode='Inventory';module.update();assert(view.destroyed,'menu retained grace');mode=nil
module.update();assert(created[#created].destroyed,'menu close restored stale card')
target=npc;view=quietCard();target=nil;module.update()
self.cell={};module.update();assert(view.destroyed,'old-cell card lingered');self.cell=nil
target=npc;view=quietCard();target=nil;module.update()
module.load(nil);module.update();assert(view.destroyed,'load restored stale card')
local beforeLoad=actorRequests[#actorRequests]
target=npc;module.update();reply(false,beforeLoad);module.update();noCard()
reply(false);module.update();assert(hasText(created[#created].layout,'WorldTalk'))
ui._requiemWorldTooltips.version=2;module.update();assert(not contextActive and module.getTarget()==nil)
ui._requiemWorldTooltips=nil;setmetatable(ui,{__index=function()error('strict missing API')end})
module.update();module.release();assert(module.getTarget()==nil)
print('PASS world card: full display-only action/title grace, sanitized provider snapshots, immediate focus/lease release, localized doors and lifecycle; canonical stats, context/survival, introductions and native fail-open')
