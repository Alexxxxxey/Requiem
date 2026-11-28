-- Actual PLAYER UI actions -> GLOBAL transactions -> PLAYER replies/knowledge.
local f=dofile('tools/test_staff_enchanting.lua')
local I,core,actor=f.I,f.core,f.actor
local client,element
local queue={}
local function flush()
    while #queue>0 do
        local q=table.remove(queue,1)
        if q.global then
            I.RequiemEnchanting=f.global.interface
            f.global.eventHandlers[q.name](q.data)
        else
            I.RequiemEnchanting=client.interface
            if client.eventHandlers[q.name] then client.eventHandlers[q.name](q.data) end
        end
    end
    I.RequiemEnchanting=client.interface
end
core.sendGlobalEvent=function(name,data) queue[#queue+1]={global=true,name=name,data=data}end
function actor:sendEvent(name,data)queue[#queue+1]={name=name,data=data}end
local function vec(x,y)return {x=x,y=y}end
package.loaded['openmw.self']=actor
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
package.loaded['openmw.input']={getBooleanActionValue=function()return false end}
package.loaded['openmw.util']={vector2=vec,color={rgb=function(r,g,b)return {r=r,g=g,b=b}end}}
package.loaded['openmw.ui']={TYPE={Text=1,Flex=2,Container=3,Image=4},ALIGNMENT={Start=1,Center=2,End=3},
    content=function(v)return v end,texture=function(spec)return spec end,showMessage=function()end,
    create=function(layout) element={layout=layout,update=function()end,destroy=function()end};return element end}
package.loaded['scripts.Requiem.ui_style']={flatPanelTemplate=function(opts)return opts end}
local function container(c,w,h,opts)return {content=c,props=w and {size=vec(w,h)},areaOptions=opts}end
package.loaded['scripts.Requiem.item_picker_ui']={hideTooltip=function()end,fixedWindow=dofile('tools/fixtures/floating_window_ui.lua'),area=container,
    registerKeyboardMenu=function()end,unregisterKeyboardMenu=function()end,keyboardAllowed=function()return true end,
    itemRow=function(r)return r end,verticalScrollbar=function(r)return r end,
    itemTooltipSpec=function(_,r)r.rows=r.rows or {{label='ItemPickerValue',value=r.resultValue}};return r end,resultCard=function(spec,opts)return {spec=spec,opts=opts}end}
local pickerFile=assert(io.open('scripts/Requiem/item_picker_ui.lua'))
local pickerSource=pickerFile:read('*a');pickerFile:close()
package.loaded['scripts.Requiem.item_picker_ui'].readingHeight=assert(loadstring('local M={}\n'..assert(pickerSource:match('(function M.readingHeight%b().-\nend)'))..'\nreturn M.readingHeight'))()
package.loaded['scripts.Requiem.guard_common']={enchantingActionKey='enchanting'}
I.MWUI={templates={textHeader={},textNormal={}}}
-- Tab layout and callbacks are production code; rows/records keep this harness's
-- existing lightweight transaction fixtures.
package.loaded['scripts.Requiem.item_picker_ui'].sectionTabs=dofile('scripts/Requiem/item_picker_ui.lua').sectionTabs
local perks={fundamentals=true,master=true,canEnchant=true,canDisenchant=true,canRecharge=true,
    maxSoulPower=600,maxEffects=2,weaponChargeCostReduction=0}
I.RequiemPerks={getEnchantingStatus=function()return perks end}
client=dofile('scripts/Requiem/enchanting_player.lua');I.RequiemEnchanting=client.interface
local function find(predicate,node)
    local main=node==nil
    node=node or element.layout
    if predicate(node)then return node end
    for _,child in ipairs(node.content or {})do local v=find(predicate,child);if v then return v end end
    local hints=main and require('openmw.ui').actionHints
    if hints and hints.layout.props.visible then
        for _,hint in ipairs(hints.layout.content)do
            for _,child in ipairs(hint.content or {})do
                if child.name==hint.name..'.label'then
                    local proxy={props=child.props,events={mouseClick=hint.events.mouseRelease},hint=hint}
                    if predicate(proxy)then return proxy end
                end
            end
        end
    end
end
local function click(label)
    local row=assert(find(function(n)return n.props and n.props.text==label and n.events end),'button '..label)
    row.events.mouseClick()
end
local function tab(key)
    local row=assert(find(function(n)return n.name=='enchantingSections.'..key end),'missing section '..key)
    if row.events and row.events.mouseClick then row.events.mouseClick({button=1}) end
end
local function choose(item)
    local row=assert(find(function(n)return n.item==item and n.onClick end),'missing item row '..item.recordId)
    assert(row.available~=false);row.onClick()
end
local function clearInventory()for _,o in ipairs(f.objects)do o.count=0 end end
local function clearState()
    client.engineHandlers.onLoad(nil);f.global.engineHandlers.onNewGame()
    I.RequiemEnchanting=client.interface;client.engineHandlers.onUpdate();flush()
end
local function learn(id,key)
    local source=f.object(id)
    assert(client.interface.openDisenchant())
    choose(source);click('EnchantingLearnButton');click('EnchantingConfirmDestroy');flush()
    assert(source.count==0 and client.interface.isKnown(key))
end
local function create(baseId,power,key)
    local base,soul=f.object(baseId),f.gem(power)
    assert(client.interface.openEnchant());choose(base)
    for _,id in ipairs({'item','soul','effect'}) do
        assert(find(function(n)return n.name=='enchantingSections.'..id end),'all sections must be visible')
    end
    local currentLayout=element.layout
    tab('item');assert(element.layout==currentLayout,'active tab must not rebuild or alter choices')
    local staleSoulClick=find(function(n)return n.name=='enchantingSections.soul'end).events.mouseClick
    tab('soul');choose(soul);tab('effect')
    assert(find(function(n)return n.props and n.props.text=='ItemPickerToggleHint'end),'effect keyboard hint remains visible')
    local effectTab=find(function(n)return n.name=='enchantingSections.effect'end)
    assert(effectTab.content[1].props.text=='EnchantingSectionEffect','effect tab must not include the keyboard hint')
    local row=assert(find(function(n)return n.tooltipKey=='enchant-effect|'..key end))
    assert(row.detail:find('EnchantingStaffRequirements',1,true))
    local tip=row.tooltipSpec();assert(#tip.rows==4)
    local partialRows=assert(find(function(n)return n.visibleRows end)).visibleRows
    local emptySummary=assert(find(function(n)return n.areaOptions and n.areaOptions.alpha==.30 end))
    assert(emptySummary.props.size.y==114 and partialRows>=6,'unfinished recipe reserved a result card')
    row.onClick()
    assert(find(function(n)return n.title=='EnchantingStaffSingleEffect' end),'staff never offers dual')
    local preview=assert(find(function(n)return n.opts and n.opts.available end),'preview exists')
    local readyRows=assert(find(function(n)return n.visibleRows end)).visibleRows
    assert(preview.opts.height>=160 and preview.opts.height<=240 and readyRows>=3 and readyRows<partialRows)
    local resultBlock=assert(find(function(n)return n.areaOptions and n.areaOptions.alpha==.30 end))
    local summary=resultBlock.content[1]
    local required=(#summary.content-1)*summary.props.gap
    for _,node in ipairs(summary.content)do
        required=required+(node.opts and node.opts.height or node.props.size.y)
    end
    local padding=resultBlock.areaOptions.padding
    assert(required+padding.top+padding.bottom<=resultBlock.props.size.y,'Selection summary clips the finished item')
    local pairs=0
    for _,node in ipairs(summary.content)do
        if node.props and node.props.horizontal then
            assert(#node.content==2,'Selected components should form a two-column row')
            local first,second=node.content[1],node.content[2]
            assert(first.width+second.width+node.props.gap<=node.props.size.x)
            pairs=pairs+1
        end
    end
    assert(pairs==2,'Selected components still consume four full rows')
    local body=element.layout.content[1].content
    local bodyHeight=(#body-1)*6+32
    for _,node in ipairs(body)do bodyHeight=bodyHeight+node.props.size.y end
    assert(bodyHeight<=element.layout.props.size.y,'Enchanting content extends outside its window')
    click('EnchantingCreateButton')
    local pendingLayout=element.layout
    tab('item');staleSoulClick({button=1})
    assert(element.layout==pendingLayout,'pending creation must block both current and queued earlier tab callbacks')
    flush()
    assert(base.count==0 and soul.count==0)
    assert(find(function(n)return n.title=='EnchantingSummaryEffect value=EnchantingNotSelected' end),'creation clears the previous effect')
    local out
    for _,o in ipairs(f.objects)do
        if o.count>0 and f.profiles.forItem(o) and f.profiles.forItem(o).craftedEffectKey==key then out=o end
    end
    assert(out,'generated profile available in PLAYER')
    assert(preview.spec.resultValue==f.types.Weapon.record(out).value,'quoted price differs from finished item')
    local projected=assert(preview.spec.charge,'enchanting result lost its charge bar')
    local actual=assert(require('scripts.Requiem.item_charge_presentation').forItem(out))
    assert(projected.current==actual.current and projected.maximum==actual.maximum
        and projected.cost==actual.cost and projected.text==actual.text,
        'projected charge/cost differs from the finished staff')
    return out
end
for _,case in ipairs({{'steel staff of war','staff_requiem_fireball','release'},
    {'wooden staff of war','staff_requiem_icewind','channel','wooden staff',15}})do
    clearInventory();clearState();learn(case[1],case[2])
    local out=create(case[4] or 'silver staff',case[5] or 90,case[2])
    assert(f.profiles.forItem(out).kind==case[3])
    local cs,gs=f.copy(client.engineHandlers.onSave()),f.copy(f.global.engineHandlers.onSave())
    client.engineHandlers.onLoad(cs);f.global.engineHandlers.onLoad(gs)
    client.engineHandlers.onUpdate();flush()
    assert(client.interface.isKnown(case[2]) and f.profiles.forItem(out).kind==case[3])
end
-- A save between GLOBAL learning and the PLAYER result must not lose knowledge.
clearInventory();clearState()
local source=f.object('steel staff of war')
I.RequiemEnchanting=f.global.interface
f.global.eventHandlers.RequiemEnchantingDisenchant({actor=actor,item=source,hasFundamentals=true,
    recordId=source.recordId,enchantId=f.records[source.recordId].enchant})
queue={};client.engineHandlers.onLoad(nil)
I.RequiemEnchanting=client.interface;client.engineHandlers.onUpdate();flush()
assert(client.interface.isKnown('staff_requiem_fireball'),'GLOBAL knowledge reconciles incomplete UI reply')
print('PASS: actual UI learn -> create for release/stream/self, requirements, single effect, separate contexts, save/load and in-flight learning')

-- Inventory descriptions hide capacity even when the existing blank-staff
-- producer adds it; the Enchanting UI retains its actual eligibility/preview.
local modifier
I.InventoryExtender={Templates={BASE={textNormal={},textParagraph={}}},
    registerTooltipModifier=function(_,fn) modifier=fn end}
local tooltips=dofile('scripts/Requiem/staff_test_tooltips.lua')
tooltips.engineHandlers.onUpdate()
local function layout()return {content={padding={content={tooltip={content={{name='enchantCapacity',props={text='old'}},{name='weight'}}}}}}}end
local blank=f.object('silver staff')
local view=layout();modifier(blank,view);modifier(blank,view)
local rows=view.content.padding.content.tooltip.content
assert(#rows==1 and rows[1].name=='weight')
local sword=f.object('sword');view=layout();modifier(sword,view)
rows=view.content.padding.content.tooltip.content
assert(#rows==1 and rows[1].name=='weight')
assert(f.rules.capacity(blank)==140 and f.rules.capacity(sword)>0,
    'Inventory hiding altered the actual Enchanting capacity')
print('PASS: hidden blank-staff/ordinary capacity, repeat callbacks and unchanged Enchanting values')

clearInventory()
local bracer=f.object('bracer');assert(client.interface.openEnchant());choose(bracer)
assert(not find(function(n)return n.title=='EnchantingStaffSingleEffect' end),'armor TYPE5 is not a staff')
-- Existing NPC service can supply a normal form without destroying its protected
-- source; that commissioned staff can then teach the player through the same UI.
clearInventory();clearState()
f.records.gold_001={id='gold_001',kind='misc',name='Gold'}
f.object('gold_001',10000)
function f.inv:countOf(id) local n=0;for _,o in ipairs(self.getAll())do if o.recordId==id then n=n+o.count end end;return n end
function f.inv:findAll(id) local out={};for _,o in ipairs(self.getAll())do if o.recordId==id then out[#out+1]=o end end;return out end
local base,soul=f.object('glass staff'),f.gem(150)
I.RequiemEnchanting=f.global.interface
f.global.eventHandlers.RequiemEnchantingCreate({actor=actor,item=base,soulGem=soul,
    serviceActor=f.artisan('dabienne mornardl'),serviceMode=true,effectKeys={'staff_requiem_chain_lightning'},token=9})
flush();assert(base.count==0 and soul.count==0 and f.inv:countOf('gold_001')<10000)
local commissioned
for _,o in ipairs(f.objects)do
    if o.count>0 and f.profiles.forItem(o) and f.profiles.forItem(o).craftedEffectKey=='staff_requiem_chain_lightning' then commissioned=o end
end
assert(commissioned and f.profiles.forItem(commissioned).spellId=='requiem_chain_lightning')
assert(not client.interface.isKnown('staff_requiem_chain_lightning'))
assert(client.interface.openDisenchant());choose(commissioned)
click('EnchantingLearnButton');click('EnchantingConfirmDestroy');flush()
assert(commissioned.count==0 and client.interface.isKnown('staff_requiem_chain_lightning'))
print('PASS: paid NPC staff service, generated normal source and player learning without artifact destruction')

-- Candidate gating runs through the actual menu, including partially filled
-- selections, disabled clicks, replacements, pagination and the NPC service.
local fire,novice='staff_requiem_fireball','staff_requiem_icewind'
local function fresh(keys,cap,master)
    clearInventory();queue={}
    perks.maxSoulPower=cap or 600;perks.master=master~=false;perks.maxEffects=perks.master and 2 or 1
    client=dofile('scripts/Requiem/enchanting_player.lua');I.RequiemEnchanting=client.interface
    local learned={};for _,key in ipairs(keys or {fire,novice})do learned[key]=true end
    client.engineHandlers.onLoad({known=learned})
    assert(client.interface.openEnchant())
end
local function paged(predicate)
    local row=find(predicate);if row then return row end
    local bar=assert(find(function(n)return n.onOffsetChanged end))
    for offset=0,bar.maxOffset do
        bar.onOffsetChanged(offset);row=find(predicate);if row then return row end
    end
    error('missing candidate')
end
local function itemRow(item)
    return paged(function(n)return n.item==item and n.onClick end)
end
local function effectRow(key)
    return paged(function(n)return n.tooltipKey=='enchant-effect|'..key end)
end
local function chooseEffect(key)
    local row=effectRow(key);assert(row.available);row.onClick()
end
local function summary()
    local result={}
    local function visit(node)
        if node.title and node.title:find('EnchantingSummary',1,true)then result[#result+1]=node.title end
        for _,child in ipairs(node.content or {})do visit(child)end
    end
    visit(element.layout);return table.concat(result,'\n')
end
local function blocked(row,reason,detail)
    assert(row.available==false,'candidate must be disabled')
    assert(row.detail:find(reason,1,true),row.detail)
    if detail then assert(row.detail:find(detail,1,true),row.detail)end
    local tooltip=row.tooltipSpec()
    assert(tooltip.rows[#tooltip.rows].value:find(reason,1,true),'tooltip explains the block')
    local before=summary();row.onClick();assert(summary()==before,'disabled click must preserve all previous choices')
end
for _,order in ipairs({'ise','ies','sie','sei','eis','esi'})do
    fresh()
    local base,soul=f.object('silver staff'),f.gem(90)
    client.interface.openEnchant()
    for slot in order:gmatch('.')do
        if slot=='i' then tab('item');choose(base)
        elseif slot=='s' then tab('soul');choose(soul)
        else tab('effect');chooseEffect(fire)end
    end
    assert(find(function(n)return n.opts and n.opts.available end),'valid preview for order '..order)
    assert(not find(function(n)return n.props and tostring(n.props.text):find('EnchantingPlanInvalid',1,true)end))
end
-- Every incompatible pair is gated before the third selection, in both orders.
fresh();local weakBase=f.object('wooden staff')
client.interface.openEnchant();choose(weakBase);tab('effect')
blocked(effectRow(fire),'EnchantingSelectionCapacityTooLow','required=80')
chooseEffect(novice);assert(effectRow(novice).selected)
tab('item');choose(weakBase);tab('effect');chooseEffect(fire)
tab('item');blocked(itemRow(weakBase),'EnchantingSelectionCapacityTooLow','actual=40')
tab('effect');chooseEffect(fire);tab('item');assert(itemRow(weakBase).available,'deselecting releases the gate')

fresh();local weakSoul=f.gem(30)
tab('soul');choose(weakSoul);tab('effect')
blocked(effectRow(fire),'EnchantingSelectionSoulTooWeak','required=90')
chooseEffect(novice);tab('soul');choose(weakSoul);tab('effect');chooseEffect(fire)
tab('soul');blocked(itemRow(weakSoul),'EnchantingSelectionSoulTooWeak','actual=30')
tab('effect');chooseEffect(fire);tab('soul');assert(itemRow(weakSoul).available)

-- Staff-only knowledge must not hide or reject the blank sword. All learned
-- forms remain visible with a type-specific reason, not the staff minima text.
fresh();local blade=f.object('sword')
client.interface.openEnchant();choose(blade);tab('effect')
for _,key in ipairs({fire,novice})do
    blocked(effectRow(key),'EnchantingEffectItemTypeRequired','types=EnchantingCompatStaffs')
end
tab('item');choose(blade);tab('effect');chooseEffect(fire);tab('item')
blocked(itemRow(blade),'EnchantingEffectItemTypeRequired','types=EnchantingCompatStaffs')
tab('effect');chooseEffect(fire);tab('item');choose(blade)

fresh({fire},60,false)
local tooStrong=f.gem(90);tab('soul')
local locked=itemRow(tooStrong);assert(not locked.available and locked.detail:find('EnchantingSoulLockedShort',1,true))
local before=summary();locked.onClick();assert(summary()==before)
assert(locked.tooltipSpec().rows[3].value:find('EnchantingSoulTooStrong',1,true))

-- Two ordinary effects still work. With no item selected, reject a second
-- effect which cannot share any item type with the first; a single-slot
-- replacement is evaluated without the outgoing effect.
fresh({'fire_damage','frost_damage','shield'})
local sword2,ring=f.object('sword'),f.object('ring')
tab('effect');chooseEffect('fire_damage')
blocked(effectRow('shield'),'EnchantingEffectsNoCommonItem')
chooseEffect('frost_damage');tab('item')
blocked(itemRow(ring),'EnchantingEffectItemTypeRequired','types=EnchantingCompatWeapons')
choose(sword2);local soul=f.gem(100);tab('soul');choose(soul)
assert(find(function(n)return n.opts and n.opts.available end),'ordinary dual preview')
tab('effect');chooseEffect('fire_damage');assert(effectRow('frost_damage').detail:find('EnchantingEffectSlotOne',1,true))
chooseEffect('frost_damage');tab('item');choose(sword2);tab('effect');chooseEffect('shield')
tab('item');choose(ring);assert(find(function(n)return n.opts and n.opts.available end),'constant apparel preview')

fresh({'fire_damage','shield'},600,false)
tab('effect');chooseEffect('fire_damage');chooseEffect('shield')
assert(effectRow('shield').selected and not effectRow('fire_damage').selected,'single-slot replacement')

-- Service knowledge/perk caps use the same gates, regardless of player perks.
fresh({},60,false)
local npcBase,npcSoul=f.object('silver staff'),f.gem(90)
assert(client.interface.openService({serviceActor=f.artisan('dabienne mornardl')}));click('EnchantingActionEnchant');choose(npcBase)
tab('soul');choose(npcSoul);tab('effect');chooseEffect(fire)
assert(not pcall(effectRow,'staff_requiem_lightning_ray'),'sourceless Lightning Ray appeared in the paid picker')
assert(not pcall(effectRow,'staff_requiem_rest_sunfire'),'an artisan listed a form outside her repertoire')
assert(not client.interface.openService({serviceActor=f.artisan('ilen faveran')}))
assert(client.interface.openService({serviceActor=f.artisan('tanar llervi')}))
click('EnchantingActionEnchant');tab('effect')
assert(effectRow('frost_damage') and not pcall(effectRow,fire),'previous artisan recipes survived a switch')
tab('soul')
assert(not itemRow(npcSoul).available and itemRow(npcSoul).detail:find('NpcEnchantingSoulLimit cap=60',1,true))

-- Completing an order shrinks the list. The clicked row can start below
-- the bottom of the shorter list and must remain visible after selection.
fresh({})
local staffBlank,largeSoul=f.object('daedric staff'),f.gem(600)
assert(client.interface.openService({serviceActor=f.artisan('elbert nermarc')}))
click('EnchantingActionEnchant');choose(staffBlank);tab('soul');choose(largeSoul);tab('effect')
local lastAvailable
find(function(row)
    if row.available and row.tooltipKey and row.tooltipKey:match('^enchant%-effect|') then lastAvailable=row end
end)
assert(lastAvailable);lastAvailable.onClick()
assert(find(function(row)return row.tooltipKey==lastAvailable.tooltipKey and row.selected end),
    'the chosen effect scrolled out of view when the result card appeared')

-- Opening via a gem shortcut must not silently preselect an incompatible soul.
fresh({fire});tab('effect');chooseEffect(fire)
local shortcutSoul=f.gem(30)
client.interface.open({soulGem=shortcutSoul});click('EnchantingActionEnchant')
assert(summary():find('EnchantingSummarySoul value=EnchantingNotSelected',1,true))
tab('soul');blocked(itemRow(shortcutSoul),'EnchantingSelectionSoulTooWeak')
-- The filled-gem entry must close inventory even when Interface is active.
client.engineHandlers.onInactive()
local oldUI=I.UI
local mode,inventoryVisible='Interface',true
I.UI={getMode=function()return mode end,setMode=function(nextMode,opts)
    if nextMode~=mode then inventoryVisible=nextMode=='Interface' and not (opts and opts.windows) end
    mode=nextMode
end,removeMode=function()mode=nil end}
client.eventHandlers.RequiemEnchantingOpenMenu({source='filled-soul-gem',soulGem=shortcutSoul})
assert(mode=='Interface' and not inventoryVisible,'filled soul gem left inventory visible')
client.engineHandlers.onInactive()
assert(mode==nil and not inventoryVisible,'closing enchanting restored inventory')
I.UI=oldUI
print('PASS: six selection orders, partial capacity/soul/type gates, disabled clicks, staff-only sword visibility, deselection, perk cap, dual/replacement, NPC service and gem shortcut')
-- Reuse the actual menu/transaction harness for ordinary enchanted-source
-- consumers without duplicating UI mocks or the staff knowledge owner.
return {f=f,client=function()return client end,element=function()return element end,find=find,click=click,choose=choose,flush=flush,
    clearInventory=clearInventory,clearState=clearState,learn=learn,tab=tab,chooseEffect=chooseEffect,
    itemRow=itemRow}
