-- Actual PLAYER consumers with the shared keyboard owner and step helpers.
-- OpenMW services/records are mocked; this does not certify native input/rendering.
local report=print
local harness=dofile('tools/test_staff_enchanting_ui.lua')
local f=harness.f
local picker=require('scripts.Requiem.item_picker_ui')
local input=require('openmw.input')
input.KEY={W=17,S=31,E=18,Escape=1,Backspace=14,UpArrow=200,DownArrow=208,Enter=28,NP_Enter=156}
local engineUi=require('openmw.ui')
engineUi.texture=function(value)return value end
local util=require('openmw.util')
util.color={rgb=function(r,g,b)return {r=r,g=g,b=b}end}
local mode='Interface'
f.I.UI={getMode=function()return mode end,setMode=function(value)mode=value end,
    addMode=function(value)mode=value end,removeMode=function()mode=nil end}
local actual=dofile('scripts/Requiem/item_picker_ui.lua')
local sharedKeys={'registerKeyboardMenu','unregisterKeyboardMenu','keyboardAllowed',
    'navigationDirection','selectionStep','isSelectionConfirmKey','readingHeight'}
for _,name in ipairs(sharedKeys)do picker[name]=assert(actual[name],name)end
local client=harness.client()
local function key(symbol)
    return client.engineHandlers.onKeyPress({symbol=(symbol=='W' or symbol=='S')and symbol:lower()or'',code=input.KEY[symbol]})
end
local function row(predicate)return harness.find(function(n)return n.onClick and predicate(n)end)end
local function focused()return row(function(n)return n.keyboardFocused end)end
local function chosen()return row(function(n)return n.selected and n.item end)end
local function resize(grip,dx,dy)
    grip.events.mousePress({button=1,position={x=0,y=0}})
    grip.events.mouseRelease({button=1,position={x=dx,y=dy}})
end
local function bar()return assert(harness.find(function(n)return n.onOffsetChanged and n.visibleRows~=nil end))end
local function summary()
    local one=harness.find(function(n)return n.title and n.title:find('EnchantingSummaryItem ',1,true)end)
    return one and one.title
end
local function fresh(known)
    client.engineHandlers.onInactive();harness.clearInventory();harness.clearState()
    client.engineHandlers.onLoad({known=known or {}})
    mode='Interface'
end

-- Single-choice equipment, mouse synchronisation, autoscroll, clamped bounds.
fresh()
for index=1,8 do
    local id='keyboard_sword_'..index
    f.records[id]=f.copy(f.records.sword);f.records[id].id=id;f.records[id].name='Sword '..index
    f.object(id)
end
client.interface.openEnchant()
key('S');assert(chosen().title=='Sword 1' and focused().title=='Sword 1')
for _=1,5 do key('DownArrow')end
assert(chosen().title=='Sword 6' and bar().offset==math.max(0,6-bar().visibleRows),'item selection must scroll into view')
row(function(n)return n.title=='Sword 4'end).onClick();key('W')
assert(chosen().title=='Sword 3','mouse selection must become the keyboard starting point')
for _=1,20 do key('UpArrow')end
assert(chosen().title=='Sword 1' and bar().offset==0)
local before=summary();key('UpArrow');assert(summary()==before,'boundary movement must not deselect')
picker.registerKeyboardMenu('keyboard-overlay',function()return true end)
assert(key('S')==false and chosen().title=='Sword 1','covered enchanting consumes navigation')
client.eventHandlers.RequiemEnchantingStaffProfiles({})
assert(key('S')==false,'background rebuild must not steal keyboard ownership')
picker.unregisterKeyboardMenu('keyboard-overlay')
mode='Console';assert(key('S')==false);mode='Interface'

-- Blocked souls remain blocked while their row may receive keyboard focus.
fresh({staff_requiem_fireball=true})
local staff=f.object('silver staff')
local small,large=f.gem(30),f.gem(90)
client.interface.openEnchant();harness.choose(staff);harness.tab('effect');harness.chooseEffect('staff_requiem_fireball')
harness.tab('soul');key('S')
assert(chosen().item==large,'first compatible soul must be selected')
key('DownArrow')
assert(focused().item==small and focused().available==false,'blocked neighboring soul must stay inspectable')
assert(chosen().item==large,'keyboard must not bypass the soul strength veto')

-- Effect movement only focuses; Enter toggles via the normal multiselect path.
fresh({fire_damage=true,frost_damage=true})
f.object('sword');f.gem(100)
client.interface.openEnchant();harness.tab('effect')
key('Enter');assert(not row(function(n)return n.selected end),'Enter without focus selects an arbitrary effect')
key('S');local first=focused().tooltipKey
assert(not row(function(n)return n.selected end),'effect cursor movement toggles an effect')
key('Enter');assert(row(function(n)return n.tooltipKey==first end).selected)
key('S');local second=focused().tooltipKey
assert(second~=first and not row(function(n)return n.tooltipKey==second end).selected)
key('Enter');assert(row(function(n)return n.tooltipKey==first end).selected and focused().selected)
key('Enter');assert(not focused().selected and row(function(n)return n.tooltipKey==first end).selected)

-- Recharge has two independent single-choice lists and no implicit payment.
fresh()
for index=1,7 do
    local id='keyboard_recharge_'..index
    f.records[id]=f.copy(f.records['steel staff of war'])
    f.records[id].id=id;f.records[id].name='Recharge '..index
    local item=f.object(id);item.data.enchantmentCharge=0
end
local soulA,soulB=f.gem(30),f.gem(90)
client.interface.openRecharge();key('S')
assert(chosen().title=='Recharge 1')
for _=1,5 do key('DownArrow')end
assert(chosen().title=='Recharge 6' and bar().offset==math.max(0,6-bar().visibleRows))
harness.tab('soul');key('S');assert(chosen().item==soulA)
key('S');assert(chosen().item==soulB)
key('Enter');assert(soulA.count==1 and soulB.count==1,'recharge selection consumes a gem')
harness.tab('item');assert(chosen().title=='Recharge 6' and bar().offset==math.max(0,6-bar().visibleRows),'recharge tabs lost independent selections/scroll')

-- Disenchant arrows cancel an old confirmation, never destroy the source.
fresh()
local overrides=require('scripts.Requiem.enchanting_item_overrides')
local function source(id,name)
    local p=assert(overrides.get(id));f.records[id]={id=id,name=name,kind='clothing',
        type=f.types.Clothing.TYPE.Ring,enchant=p.enchantmentId}
    local effects={}
    for _,effect in ipairs(p.effects)do
        local effectId=effect.id or assert(require('scripts.Requiem.balance_config').pureBonuses.effects[effect.key]).id
        f.effects[effectId]=f.effects[effectId]or{id=effectId}
        effects[#effects+1]={id=effectId,range=f.core.magic.RANGE.Self,duration=0,area=0,
            magnitudeMin=effect.magnitude,magnitudeMax=effect.magnitude}
    end
    f.enchants[p.enchantmentId]={id=p.enchantmentId,type=f.core.magic.ENCHANTMENT_TYPE.ConstantEffect,
        charge=0,cost=0,effects=effects}
    return f.object(id)
end
local a=source("ring of vampire's kiss",'A learnable')
local b=source('hortatorring','B protected')
client.interface.openDisenchant();assert(key('E'))
key('E')
assert(a.count==1 and b.count==1,'Holding E across the Learn/Confirm rebuild must not destroy an item')
client.engineHandlers.onFrame()
assert(key('Backspace') and not harness.find(function(n)return n.props and n.props.text=='EnchantingConfirmDestroy'end),
    'Backspace cancels the destructive confirmation without leaving the service')
client.engineHandlers.onFrame()
assert(key('E'))
assert(harness.find(function(n)return n.props and n.props.text=='EnchantingConfirmDestroy'end))
key('S');assert(chosen().item==b and chosen().available==false)
assert(not harness.find(function(n)return n.props and n.props.text=='EnchantingConfirmDestroy'end))
key('Enter');assert(a.count==1 and b.count==1,'navigation/Enter destroyed an item')
key('W');harness.click('EnchantingLearnButton');harness.click('EnchantingConfirmDestroy')
assert(key('S')==false,'pending transaction must freeze keyboard selection')
harness.flush();assert(a.count==0 and b.count==1)
client.engineHandlers.onInactive();assert(key('S')==false,'closed menu consumes keys')

-- Real SpellBuying selection, service host mode and separate Buy transaction.
fresh()
for index=1,8 do f.object('keyboard_sword_'..index) end
client.interface.openEnchant();key('S')
local function enchantGrip()return assert(harness.find(function(n)return n.name=='resizeGrip'end))end
local originalVisible=bar().visibleRows
local originalHeight=harness.element().layout.props.size.y
resize(enchantGrip(),70,100)
assert(chosen().title=='Sword 1' and chosen().width==690)
assert(bar().visibleRows>=originalVisible and bar().totalRows==8,
    'Enlarging the window preserves or increases the candidate list within viewport bounds')
resize(enchantGrip(),-70,originalHeight-harness.element().layout.props.size.y)
assert(chosen().title=='Sword 1' and bar().visibleRows==originalVisible)


package.loaded['scripts.Requiem.loadout_action_hints']=nil
local shop=dofile('tools/test_spell_buying.lua')
local shopPicker=require('scripts.Requiem.item_picker_ui')
local shopInput={KEY=input.KEY}
package.loaded['openmw.input']=shopInput
shop.ui.texture=function(value)return value end
require('openmw.util').color=util.color
package.loaded['scripts.Requiem.debug_log'].enabled=function()return false end
mode='SpellBuying';shop.interfaces.UI.getMode=function()return mode end
local shopActual=dofile('scripts/Requiem/item_picker_ui.lua')
for _,name in ipairs(sharedKeys)do shopPicker[name]=shopActual[name]end
shop.window.engineHandlers.onInit()
shop.clearSent()
local meta=require('scripts.Requiem.spell_catalog').implemented()
local admitted=0
shop.merchant.recordId='custom keyboard-test merchant'
for _,entry in ipairs(meta)do
    if require('scripts.Requiem.spell_buying_rules').publicSpell(entry.id)then
        shop.records[entry.id]={id=entry.id,name=entry.id,type='Spell',cost=10}
        shop.merchant.spellbook[entry.id]=shop.records[entry.id];admitted=admitted+1
        if admitted==16 then break end
    end
end
shop.window.eventHandlers.UiModeChanged({newMode='SpellBuying',arg=shop.merchant})
shop.window.engineHandlers.onFrame()
local function shopKey(symbol)
    return shop.window.engineHandlers.onKeyPress({symbol=(symbol=='W' or symbol=='S')and symbol:lower()or'',code=shopInput.KEY[symbol]})
end
local function title()
    local heading=shop.findNamed(shop.element().layout,'spellBuyingName')
    return heading.content and heading.content[2].props.text or heading.props.text
end
local firstTitle
shopKey('S');firstTitle=title();assert(firstTitle~='' and shop.sent()==nil)
local function shopNode(name)return assert(shop.findNamed(shop.element().layout,name))end
local listSize=shopNode('spellBuyingList').props.size
local textSize=shopNode('spellBuyingDescription').props.size
resize(shopNode('resizeGrip'),120,80)
assert(shopNode('spellBuyingList').props.size.y==listSize.y+80 and shopNode('spellBuyingList').props.size.x>listSize.x)
assert(shopNode('spellBuyingDescription').props.size.x>textSize.x and title()==firstTitle and shop.sent()==nil)
resize(shopNode('resizeGrip'),-120,-80)
assert(shopNode('spellBuyingList').props.size.y==listSize.y)

shopKey('Enter');assert(shop.sent()==nil,'Enter/navigation must not purchase a spell')
for _=1,shopNode('scrollbar').opts.visibleRows do shopKey('DownArrow')end
assert(title()~=firstTitle and shop.sent()==nil,'spell cursor failed to advance')
local function scrollbar(node)
    if node.name=='scrollbar' and node.opts.totalRows>=16 then return node.opts end
    for _,child in pairs(node.content or {})do local found=scrollbar(child);if found then return found end end
end
assert(scrollbar(shop.element().layout).offset>0,'spell cursor did not scroll into view')
for _=1,40 do shopKey('W')end
assert(title()==firstTitle and scrollbar(shop.element().layout).offset==0)
mode='Dialogue';assert(shopKey('S')==false and title()==firstTitle,'spell shop handles native dialogue keys')
mode='SpellBuying'
shopPicker.registerKeyboardMenu('shop-overlay',function()return true end,'SpellBuying')
assert(shopKey('S')==false,'covered spell shop handles navigation')
shopPicker.unregisterKeyboardMenu('shop-overlay')
for _=1,16 do
    local button=shop.findText(shop.element().layout,'SpellBuyingBuy')
    if button.props.textColor~='gray'then button.events.mouseClick();break end
    shopKey('S')
end
assert(shop.sent()and shop.sent().event=='RequiemSpellBuyingPurchase','explicit Buy still sends one request')
local pendingTitle=title()
assert(shopKey('S')==false and title()==pendingTitle,'pending spell purchase changed selection')
shop.window.engineHandlers.onInactive();assert(shopKey('S')==false)
report('PASS: actual enchanting item/soul/effect/recharge/disenchant keyboard paths, veto, confirmation/pending protection, mouse sync, scrolling, ownership; actual spell shop selection, scrolling and separate Buy action')
