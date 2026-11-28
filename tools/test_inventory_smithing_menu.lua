-- Actual Repair ItemUsage -> PLAYER hub and its existing action callbacks.
-- Native modes/layouts and crafting transactions are modeled, never executed.
local report=print
local balance=require('scripts.Requiem.balance_config')
local state={mode='Interface',inventoryVisible=true,created={},messages={},events={}}
local function noop()end
local function vector2(x,y)return {x=x,y=y}end
local function content(v)return setmetatable(v,{__index={add=table.insert}})end
local function surface(rows,width,height)return {content=content(rows),props={size=vector2(width,height)}}end
local actor={}
local inventory={getAll=function()return {}end}
local types={Actor={inventory=function()return inventory end},NPC={stats={skills={}}},
    Weapon={},Armor={},Item={},Repair={},Player={objectIsInstance=function(obj)return obj==actor end}}
local interfaces={MWUI={templates={textNormal={},textHeader={}}},
    ItemUsage={addHandlerForType=function(kind,handler)assert(kind==types.Repair);state.use=handler end}}
local function setMode(mode,opts)
    if state.mode~=mode then state.inventoryVisible=mode=='Interface' and not (opts and opts.windows) end
    state.mode=mode
end
interfaces.UI={getMode=function()return state.mode end,setMode=setMode,addMode=setMode,
    removeMode=function()setMode(nil)end}
local ui={screenSize=function()return vector2(1600,900)end,texture=function(v)return v end,TYPE={Text='Text',Flex='Flex',Container='Container',Image='Image',Widget='Widget'},
    ALIGNMENT={Start='Start',Center='Center'},content=content,
    showMessage=function(value)state.messages[#state.messages+1]=value end,
    create=function(layout)
        local element={layout=layout,update=noop,destroy=function(self)self.destroyed=true end}
        state.created[#state.created+1]=element;return element
    end}
local crafting={update=noop,close=function()state.crafting=nil end,isOpen=function()return state.crafting~=nil end,
    open=function(profession,onClose,opts)
        state.crafting={profession=profession,onClose=onClose,opts=opts}
    end}
local modules={
    ['openmw.async']={callback=function(_,fn)return fn end},['openmw.camera']={},['openmw.nearby']={},
    ['openmw.core']={l10n=function()return function(key)return key end end,sendGlobalEvent=noop},
    ['openmw.interfaces']=interfaces,['openmw.self']=actor,['openmw.types']=types,['openmw.ui']=ui,
    ['openmw.util']={vector2=vector2,color={rgb=noop}},['openmw.world']={},
    ['openmw.storage']={globalSection=function()return {set=noop}end,
        playerSection=function()return {get=function()return false end,getCopy=noop,set=noop}end},
    ['scripts.Requiem.debug_log']={print=noop,enabled=function()return false end},
    ['scripts.Requiem.ui_style']={},['scripts.Requiem.equipment_stats']={},
    ['scripts.Requiem.context_ui']={choicePanel=function(title,choices)return {title=title,choices=choices}end},
    ['scripts.Requiem.item_picker_ui']={hideTooltip=noop,cleanDisplayText=tostring,
        rightToolLayout=function(viewport)return {viewport=viewport,mainWidth=706,sideWidth=360,mainX=300,sideX=1200,availableHeight=viewport.y-32}end,registerKeyboardMenu=noop,unregisterKeyboardMenu=noop,
        fixedWindow=surface,area=surface,verticalScrollbar=function()return {}end},
    ['scripts.Requiem.smithing_upgrade_rules']={},['scripts.Requiem.smithing_upgrade_cache']={},
    ['scripts.Requiem.smithing_xp']={},['scripts.Requiem.guard_common']={},
    ['scripts.Requiem.gameplay_input']={},['scripts.Requiem.crafting_tooltips']={register=noop},
    ['scripts.Requiem.smithing_crafting_ui']=crafting,['scripts.Requiem.service_pricing']={},
}
for key,value in pairs(modules)do package.loaded[key]=value end
dofile('tools/fixtures/action_hints_ui.lua')
local smithing=dofile('scripts/Requiem/smithing_upgrade.lua')
function actor:sendEvent(name,data)
    state.events[#state.events+1]=name
    assert(smithing.eventHandlers[name],name)(data)
end
dofile('scripts/Requiem/smithing_upgrade_global.lua')
assert(state.use,'Repair ItemUsage was not registered')
local function element()return state.created[#state.created]end
local function openHammer(recordId)
    setMode('Interface');state.inventoryVisible=true
    assert(state.use({recordId=recordId},actor)==false,'native repair was not suppressed')
    assert(not state.inventoryVisible,'hammer left inventory visible')
    smithing.engineHandlers.onUpdate(0)
    smithing.engineHandlers.onUpdate(0)
    assert(state.mode=='Interface' and not state.inventoryVisible,'hub restored inventory')
    local choices=element().layout.choices
    assert(element().layout.title=='SmithingHubTitle')
    for index,label in ipairs({'SmithingHubCraftButton','SmithingHubTemperButton','SmithingHubSmeltButton'})do
        assert(choices[index].label==label,'missing or misordered smithing action')
    end
    assert(#choices==3 and ui.findActionHint('SmithingTemperClose'))
    return choices
end
for _,hammer in ipairs(balance.perks.smithing.tools.hammers)do
    local choices=openHammer(hammer.recordId)
    local created=#state.created
    state.use({recordId=hammer.recordId},actor)
    assert(#state.created==created,'repeated use duplicated the hub')
    smithing.engineHandlers.onKeyPress({code=package.loaded['openmw.input'].KEY.Escape})
    assert(state.mode==nil and element().destroyed,'close did not release the hub')
end
local hammer=balance.perks.smithing.tools.hammers[1].recordId
for _,route in ipairs({{1,'Requiem Smithing'},{3,'Requiem Smelting'}})do
    local choices=openHammer(hammer)
    choices[route[1]].onClick()
    assert(state.crafting.profession==route[2] and state.crafting.opts.serviceMode==false,
        'hammer did not enter the existing personal crafting route')
    assert(element().destroyed and not state.inventoryVisible)
    local created=#state.created
    state.use({recordId=hammer},actor)
    assert(#state.created==created,'hammer opened over active crafting')
    state.crafting.onClose();crafting.close()
end
local choices=openHammer(hammer)
choices[2].onClick()
assert(not element().layout.choices and not element().destroyed,'tempering did not replace the hub')
smithing.engineHandlers.onInactive()
assert(state.mode==nil)
local count=#state.created
setMode('Interface');state.inventoryVisible=true
assert(state.use({recordId='repair_prongs'},actor)==false)
assert(#state.created==count and state.inventoryVisible and state.messages[#state.messages]=='SmithingRepairDisabled',
    'repair prongs became a smithing hammer')
local eventCount=#state.events
assert(state.use({recordId=hammer},{})==false and #state.events==eventCount,'NPC use opened a player menu')
-- Normal world/hotkey admission still refuses to open over another menu.
smithing.interface.openHub('portable');assert(#state.created==count and state.inventoryVisible)
-- screenshot093: NPC service prose was used as the narrow single-line title.
-- Use the existing short localized heading, preserving the same service actor
-- and action route rather than changing the shared contextual panel geometry.
local smith={id='smith'}
setMode('Dialogue')
assert(smithing.interface.openServiceHub({serviceActor=smith})==true)
assert(element().layout.title=='NpcSmithingTitle' and #element().layout.choices==3)
element().layout.choices[1].onClick()
assert(state.crafting.profession=='Requiem Smithing'
    and state.crafting.opts.serviceMode==true and state.crafting.opts.serviceActor==smith)
state.crafting.onClose();crafting.close()
report('PASS: configured hammers close inventory and route all three hub actions; close, repeat-use, active crafting, prongs, NPC and ordinary admission guards')
