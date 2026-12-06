-- Real inventory owner with no Inventory Extender, MWE or optional companion.
local current, spec, shown = nil, nil, false
local records, equipment, items, events = {}, {}, {}, {}
local player = {object={}}
local core = {
    l10n=function() return function(key, args)
        if key=='StolenCount' then return 'Stolen '..args.count end
        return key
    end end,
    sendGlobalEvent=function(key, data) events[#events+1] = {key, data} end,
}
local types = {Item={isCarriable=function(item) return not item.hidden end}, Actor={}}
for _, name in ipairs({'Weapon','Armor','Clothing','Light','Book','Ingredient','Potion','Miscellaneous','Repair','Apparatus','Lockpick','Probe'}) do
    local kind = {}
    kind.objectIsInstance=function(item) return item.type==kind end
    kind.record=function(item) return records[item.recordId] end
    types[name]=kind
end
types.Weapon.TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,
    BluntOneHand=3,BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
    MarksmanThrown=42}
types.Armor.TYPE={Helmet=0,Cuirass=1}
types.Clothing.TYPE={Pants=0,Shirt=2,LGlove=6,Skirt=7}
local actor = types.Actor
local pouch = {getAll=function() return items end}
function pouch:countOf(recordId)
    assert(recordId=='gold_001')
    local total=0
    for _,item in ipairs(items) do
        if item.recordId==recordId and item.parentContainer==player.object then total=total+item.count end
    end
    return total
end
actor.inventory=function() return pouch end
actor.getEquipment=function(_,slot) if slot then return equipment[slot] end;return equipment end
actor.hasEquipped=function(_,item) return equipment[0]==item end
actor.setSelectedEnchantedItem=function(_,item) events[#events+1]={'select',item} end
local I={
    UI={WINDOW={Inventory='Inventory'}, getMode=function() return current end,
        getWindowsForMode=function() return {Inventory='Inventory'} end},
    RequiemEquipmentCompatibility={
        requestEquip=function(item) events[#events+1]={'equip',item};return true end,
        requestUnequip=function(item) events[#events+1]={'unequip',item};return true end},
    RequiemPotionNormalization={isPendingItem=function(item) return item.pending end},
    RequiemInventoryPresentation={getTemperedName=function(item)
        if item.recordId=='blade' then return 'Fine Blade' end
    end, getCarry=function() return {current=20,maximum=150} end},
}
package.loaded['openmw.interfaces']=I
package.loaded['openmw.core']=core
package.loaded['openmw.self']=player
package.loaded['openmw.types']=types
local poisonData={items={},coats={},recordTokens={}}
package.loaded['openmw.storage']={globalSection=function()return {getCopy=function(_,key)return poisonData[key] end}end,playerSection=function()return {get=function()end}end}
package.loaded['scripts.Requiem.equipment_stats']={
    getLogicalWeight=function(item)return records[item.recordId].logicalWeight end,
    getRequiemValue=function(item)return records[item.recordId].requiemValue end,
    getWeaponStats=function(record)return record end,
}
package.loaded['scripts.Requiem.weapon_archetypes']={isHalberd=function()return false end}
package.loaded['scripts.Requiem.inventory_compact_stats']={rangedTypeName=function(_,record)
    if record.type==types.Weapon.TYPE.MarksmanThrown then return 'Thrown' end
end,
    damageValue=function(stats)return stats.maxDamage end}
package.loaded['scripts.Requiem.balance_config']={offhandThrowTest={enabled=true},alchemyMvp={enabled=true,replaceNativeAlchemyUse=true}}
package.loaded['scripts.Requiem.ingredient_database']={
    isFood=function(id) return id=='bread' end, isNonAlchemy=function(id) return id=='ore' or id=='bread' end}
package.loaded['scripts.Requiem.consumable_database']={isBeverage=function(id) return id=='ale' end,isSkooma=function(id)return id=='potion_skooma_01'end}
package.loaded['scripts.Requiem.item_inspection']={close=function()end}
local previewActive=false
package.loaded['scripts.Requiem.inventory_preview']={update=function()previewActive=true end,
    savedCamera=function()return previewActive and {mode=1} or nil end,close=function()previewActive=false end}
package.loaded['scripts.Requiem.loadout_window_view']={new=function(options)
    assert(options.rememberTab==true,'Personal Inventory must retain its tab in memory')
    spec=options;return {}
end}
package.loaded['scripts.Requiem.loadout_window_host']={new=function(id)
    assert(id=='Inventory')
    return {
        open=function() current='Interface';shown=true;return true end,
        isOpen=function() return shown and current=='Interface' end,
        close=function() shown=false;current=nil end, reset=function() shown=false end,
        onFrame=function() end,onKeyPress=function() end,onMouseWheel=function() end,
    }
end}
local function make(kind,record,id,attrs)
    records[record]=attrs or {name=record}
    local obj={id=id,recordId=record,count=1,type=types[kind],parentContainer=player.object,owner={}}
    function obj:isValid() return not self.invalid end
    items[#items+1]=obj
    return obj
end
local sword=make('Weapon','blade','w',{name='Blade',type=0,weight=20,logicalWeight=7.5,value=3,requiemValue=99,health=100})
sword.condition=35
local dart=make('Weapon','dart','d',{name='Dart',type=42,weight=.05,value=1});dart.count=4
local scroll=make('Book','scroll','s',{name='Scroll',isScroll=true,enchant='magic'})
local drink=make('Potion','potion','p')
make('Ingredient','bread','b');make('Potion','ale','a')
make('Ingredient','ore','o');make('Ingredient','leaf','l')
make('Light','lamp','h').hidden=true
make('Clothing','werewolfrobe','wr')
make('Potion','normalizing','n').pending=true
local host=dofile('scripts/Requiem/inventory_window.lua')
I.RequiemInventoryWindow=host.interface
host.engineHandlers.onInit()
assert(host.interface.open())
assert(spec.inventoryRows==true,'the actual inventory owner must request the shared larger item rows')
local function locate(id,tab)
    for _,row in ipairs(spec.rows(tab or 'all')) do if row.id==id then return row end end
end
assert(#spec.rows('all')==8 and #spec.rows('food')==2 and #spec.rows('other')==1 and #spec.rows('ingredients')==1)
assert(spec.tabAvailability().weapons and not spec.tabAvailability().apparel and not spec.tabAvailability().favorites)
assert(not locate('h') and not locate('n') and not locate('wr') and locate('w').name=='Fine Blade' and locate('d').name=='Dart x 4')
do
    local twin=make('Weapon','blade','twin',records.blade)
    poisonData.items.w='coat'
    poisonData.coats.coat={charges=2}
    assert(locate('w').poisoned and not locate('twin').poisoned and not locate('d').poisoned)
    poisonData.coats.coat=nil
    assert(not locate('w','weapons').poisoned)
    twin.invalid=true
end
assert(locate('d').sortName=='Dart' and locate('w').sortName=='Fine Blade')
for _,tab in ipairs(spec.tabs) do
    for _,column in ipairs(spec.columns(tab.id)) do
        assert(column.id~='count' and column.id~='condition')
    end
end
-- Read the effect list from the bottle itself, including generated mixtures.
do
    local icons=require('scripts.Requiem.magic_icons')
    local health={id='requiem_fortify_max_health'}
    local poison={id='requiem_poison_bottle_lingeringdamagehealth'}
    local hidden={id='hidden',icon='icons/requiem/blank_effect.dds'}
    records.potion.icon='bottle.dds'
    records.potion.effects={{effect=health},{effect=hidden},{effect=poison}}
    records.ale.effects=records.potion.effects
    local row=locate('p','potions')
    assert(row.icon=='bottle.dds' and #row.effectIcons==2)
    assert(row.effectIcons[1]=='icons/requiem/magic/potions/health/resource_health_maximum.png')
    assert(row.effectIcons[2]=='icons/requiem/magic/potions/poison/sketch_poison_bottle_lingeringdamagehealth.png')
    assert(icons.activeEffect(health):find('/neutral/',1,true) and icons.activeEffect(poison):find('/neutral/',1,true))
    assert(not locate('a','food').effectIcons and not locate('w').effectIcons)
    records.potion.effects=nil
end
do
    local art=require('scripts.Requiem.magic_icon_catalog')
    local id='requiem_scroll_fireball'
    local originalId,originalIcon=scroll.recordId,records.scroll.icon
    records[id]=records.scroll;scroll.recordId=id;records[id].icon=art.scrolls[id]
    local row=locate('s','books')
    assert(row.icon=='icons/requiem/scroll_base.png' and row.effectIcons[1]==art.scrollGlyphs[id])
    assert(#row.effectIcons==1 and row.effectIcons.reservedSlots==1)
    scroll.recordId=originalId;records.scroll.icon=originalIcon;records[id]=nil
end
local blade=locate('w','weapons')
assert(not blade.cells.condition and not blade.cellText.condition and blade.cells.weight==7.5 and blade.cells.value==99)
assert(blade.cells.type=='Type_shortsword1H' and locate('s').cells.type=='Scroll')
do
    assert(spec.columns('weapons')[2].id=='type' and spec.columns('apparel')[2].id=='type')
    make('Weapon','testKnife','knife',{name='Engraved',type=0,bladeProfile='dagger1H'})
    make('Armor','testHelm','helm',{name='Iron',type=0})
    make('Armor','testChest','chest',{name='Iron',type=1})
    make('Clothing','testPants','pants',{name='Common',type=0})
    make('Clothing','testShirt','shirt',{name='Common',type=2})
    assert(locate('knife','weapons').cells.type=='Type_dagger1H' and locate('d','weapons').cells.type=='Thrown')
    assert(locate('helm','apparel').cells.type=='Type_Helmet' and locate('chest','apparel').cells.type=='Type_Cuirass')
    assert(locate('pants','apparel').cells.type=='Type_Pants' and locate('shirt','apparel').cells.type=='Type_Shirt')
    for _,name in ipairs({'openmw.async','openmw.ui','openmw.util','scripts.Requiem.item_picker_ui'}) do
        package.loaded[name]={}
    end
    package.loaded['openmw.util'].color={rgb=function()return {} end}
    local sort=dofile('scripts/Requiem/loadout_table.lua').sorted
    for tab,expected in pairs({weapons={'d','knife','w'},apparel={'chest','helm','pants','shirt'}}) do
        local rows=spec.rows(tab)
        local ascending,descending=sort(rows,'type',false),sort(rows,'type',true)
        for i,id in ipairs(expected) do
            assert(ascending[i].id==id and descending[#expected+1-i].id==id)
        end
    end
    for _,id in ipairs({'req_ahem_robert_wrap','req_ahem_robert_linen','common_skirt_01'}) do
        make('Clothing',id,id,{name=id,type=7})
        local expected=id=='common_skirt_01' and 'Type_Skirt' or 'Type_Dress'
        assert(locate(id,'apparel').cells.type==expected and locate(id,'all').cells.type==expected)
    end
    for _,id in ipairs({'req_coast_road_trousers','req_ash_road_trousers'}) do
        make('Clothing',id,id,{name=id,type=7})
        assert(locate(id,'apparel').cells.type=='Type_Pants' and locate(id,'all').cells.type=='Type_Pants')
    end
    local wrap=make('Armor','req_ash_road_headwrap','headwrap',{name='Ashlands road headwrap',type=0})
    make('Clothing','ordinary_left_glove','glove',{name='Left glove',type=6})
    local origins = 'scripts.Requiem.enchanting_item_overrides'
    local originalModule = package.loaded[origins]
    package.loaded[origins] = {sourceRecordId=function(_,record)
        if record.id=='generated:enchanted_wrap' then return 'req_ash_road_headwrap' end
    end}
    local enchanted = make('Armor','generated:enchanted_wrap','enchantedWrap',{type=0,name='Enchanted headwrap'})
    for _,tab in ipairs({'all','apparel'}) do
        assert(locate('headwrap',tab).cells.type=='Type_Headwear')
        assert(locate('enchantedWrap',tab).cells.type=='Type_Headwear')
        assert(locate('glove',tab).cells.type=='Type_LGlove')
    end
    local categories = require('scripts.Requiem.clothing_categories')
    assert(not categories.isArmor(wrap) and not categories.isArmor(enchanted))
    enchanted.invalid=true
    package.loaded[origins] = originalModule
end
I.Combat={getRequiemWeaponDisplayStats=function(item,actor)
    assert(item.type==types.Weapon and actor==player);return {maxDamage=25}
end}
assert(locate('w','weapons').cells.damage==25)
I.Combat.getRequiemWeaponDisplayStats=function()error('unsupported preview')end
assert(locate('w','weapons').cells.damage==nil)
local dartCells=locate('d').cells
assert(not dartCells.count and dartCells.stackWeight==.2 and dartCells.ratio==20 and not dartCells.condition)
assert(not spec.activate(nil) and current=='Interface')
do
    local mt={}
    local function v(x,y,z)return setmetatable({x=x,y=y,z=z},mt)end
    function mt.__add(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end
    function mt.__sub(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
    function mt.__mul(a,n)return v(a.x*n,a.y*n,a.z*n)end
    player.position=v(0,0,0);player.rotation={getYaw=function()return 0 end};player.cell={id='room'}
    player.ATTACK_TYPE={NoAttack=0};player.controls={use=0}
    actor.EQUIPMENT_SLOT={CarriedRight=0};actor.STANCE={Weapon=1};actor.getStance=function()return 1 end
    local wall,floor,message=false,true,nil
    package.loaded['openmw.util']={vector3=v}
    package.loaded['openmw.ui']={showMessage=function(key)message=key end}
    package.loaded['openmw.nearby']={COLLISION_TYPE={World=1,HeightMap=2},castRay=function(origin,dest,opts)
        assert(opts.ignore==player)
        if origin.z==dest.z then return {hit=wall} end
        assert(opts.collisionType==3 and dest.z<origin.z)
        return {hit=floor,hitPos=v(origin.x,origin.y,0),hitNormal=v(0,0,1)}
    end}
    local drop=spec.dropAction(locate('d'))
    assert(not spec.dropAction(nil) and drop.quantity==4 and drop.run(2))
    local request=events[#events]
    assert(request[1]=='RequiemInventoryDrop' and request[2].item==dart and request[2].count==4
        and request[2].amount==2 and request[2].cellId=='room' and request[2].position.y==48)
    wall=true;assert(spec.actions(locate('d'))[3].run(1) and events[#events][2].position.y==0)
    floor=false;assert(not spec.dropAction(locate('d')).run(1) and message=='DropNoGround')
    player.controls.use=1;equipment[0]=sword
    assert(not spec.dropAction(blade).run(1) and message=='DropUnavailable')
    player.controls.use=0;equipment[0]=nil
end
assert(spec.toggleFavorite(blade) and locate('w','favorites') and spec.toggleFavorite(blade))
do
    local armor=18.25
    I.Combat.getRequiemDefenseDisplayStats=function(wearer)
        assert(wearer==player)
        return {armorRating=armor, damageReductionPercent=3}
    end
    local totals=spec.footer()
    assert(totals[1].id=='armor' and totals[1].label=='FooterArmor' and totals[1].value==string.format('%.1f',armor))
    assert(totals[2].id=='gold' and totals[2].label=='FooterGold' and totals[2].value=='0')
    assert(totals[3].id=='weight' and totals[3].label=='FooterWeight' and totals[3].value=='20.0 / 150.0')
    local coins=make('Miscellaneous','gold_001','coins',{name='Gold',value=1})
    coins.count=134
    armor=0
    I.RequiemInventoryPresentation.getCarry=function() return {current=152.5,maximum=150} end
    totals=spec.footer()
    assert(totals[1].value=='0.0' and totals[2].value=='134' and totals[3].value=='152.5 / 150.0')
    I.Combat.getRequiemDefenseDisplayStats=nil
    assert(spec.footer()[1].value=='—')
    assert(not spec.status,'Inventory totals should only appear in the footer')
end
assert(spec.actions(locate('w'))[1].run() and events[#events][1]=='equip')
equipment[0]=sword
assert(spec.actions(locate('w'))[1].run() and events[#events][1]=='unequip')
local candle=make('Light','light_com_candle_01','candle')
assert(spec.actions(locate(candle.id))[1].label=='Equip' and spec.activate(locate(candle.id)))
assert(events[#events][1]=='equip' and events[#events][2]==candle)
equipment[0]=candle
assert(spec.actions(locate(candle.id))[1].label=='Unequip' and spec.activate(locate(candle.id)))
assert(events[#events][1]=='unequip' and events[#events][2]==candle)
equipment[0]=sword
assert(spec.activate(locate('d')) and events[#events][1]=='RequiemOffhandThrowSelect'
    and events[#events][2].item==dart and events[#events][2].actor==player.object)
assert(spec.actions(locate('s'))[1].run() and events[#events][1]=='select' and events[#events][2]==scroll)
local potionRow=locate('p')
local potion=spec.actions(potionRow)[1]
assert(potion.run() and events[#events][1]=='UseItem' and events[#events][2].object==drink)
local sentBeforeBusy=#events
I.RequiemConsumption={requestUse=function(object) assert(object==drink); return false end}
assert(not potion.run() and not spec.activate(potionRow) and #events==sentBeforeBusy)
I.RequiemConsumption=nil
drink.parentContainer={}
assert(not spec.activate(potionRow) and not potion.run() and not locate('p'),'Moved item must not be used through a stale row')
local pin=spec.actions(locate('w'))[2]
assert(pin.run() and #spec.rows('favorites')==1)
local copy=host.interface.getPinned();copy.w=nil
assert(host.interface.getPinned().w==true,'Interface must not expose mutable pins')
local tome=make('Book','history_vol_1','ownBook',{name='History'})
local shelf=make('Book','history_vol_1','shelfBook',{name='History'})
shelf.parentContainer=nil
local otherVolume=make('Book','history_vol_2','otherBook',{name='History'})
local modeChanged=host.eventHandlers.UiModeChanged
modeChanged{newMode='Container',arg=shelf}
modeChanged{newMode='Book'}
modeChanged{newMode='Book',arg=sword}
assert(not locate(tome.id,'books').bookRead and not locate(scroll.id).bookRead)
modeChanged{newMode='Book',arg=shelf}
modeChanged{newMode='Book',arg=shelf}
assert(locate(tome.id).bookRead and not locate(otherVolume.id).bookRead)
modeChanged{newMode='Scroll',arg=scroll}
assert(not locate(scroll.id).bookRead,'forbidden magical-scroll reading must not set a read mark')
local catalog=require('scripts.Requiem.inventory_catalog')
local state=catalog.playerState()
for _,row in ipairs({{id='buy',item=shelf}, {id='chest',item=shelf,theftRisk=true},
        {id='reserved',item=tome,offerCount=1}, {id='pockets',item=shelf,disabled=true}}) do
    assert(catalog.present(row,'books',state).bookRead,'visible book must be marked regardless of transfer rules')
end
local saved=host.engineHandlers.onSave()
for key in pairs(saved) do assert(key=='pins' or key=='readBooks' or key=='camera','Inventory view state must not enter saves') end
host.engineHandlers.onInit();assert(not host.interface.getPinned().w and not host.interface.isBookRead(tome.recordId))
host.engineHandlers.onLoad(saved);saved.pins.w=nil;host.interface.open()
saved.readBooks[tome.recordId]=nil
assert(locate(tome.id).bookRead and not locate(scroll.id).bookRead and not locate(otherVolume.id).bookRead)
assert(locate('w').marked,'Current save and detached marks')
I.RequiemFavorites={
    equipInventoryItem=function(item) assert(item==sword);events[#events+1]={'favoritesEquip',item};return true end,
    sourceItemId=function(id) if id=='merged' then return 'w' end end,
}
sword.id='merged'
assert(locate('merged').marked and spec.actions(locate('merged'))[1].run() and events[#events][1]=='favoritesEquip')
assert(spec.actions(locate('merged'))[2].run() and not host.interface.getPinned().w,'Unpin a verified restack by its source')
local actions=spec.actions(locate('merged'))
assert(#actions==3 and actions[1].label=='Unequip' and actions[2].label=='Pin' and actions[3].label=='Drop')
assert(#spec.actions(nil)==0 and #spec.actions(potionRow)==0,'No actions for an empty selection or an item no longer carried')
host.interface.close()
assert(not pin.run() and not actions[3].run() and not potion.run(),'Closed inventory must reject callbacks')
print('PASS: independent inventory categories, ownership, use/equip/offhand/scroll/drop actions, armor/gold/carry totals, saved marks and verified restacks')

-- Actual detail builder must read only the Requiem ingredient knowledge slots,
-- not reveal the four underlying native INGR effects. Spell/food/equipment
-- summaries use the corresponding owners even without Extender templates.
I.RequiemInventoryPresentation.getFoodLines=function() return {'Food bonus'} end
I.RequiemAlchemyMvp={getIngredientEffectSlots=function()
    return {{known=true,name='Restore Alchemy'},{known=false,name='Hidden secret'}}
end}
local detailsCore=package.loaded['openmw.core']
detailsCore.magic={ENCHANTMENT_TYPE={ConstantEffect=1},enchantments={records={}}}
local tooltip={itemTooltipSpec=function() return {rows={{label='requiemWeight',value='3'}}} end}
package.loaded['scripts.Requiem.item_picker_ui']=tooltip
package.loaded['scripts.Requiem.channel_scroll_rules']={byRecord=function(id)
    if id=='scroll' then return {descriptionKey='ChannelScrollDescription',spellId='test',recordId=id} end
end,descriptionParams=function() return {skill=25} end}
package.loaded['scripts.Requiem.channel_item_profiles']={forItem=function() return nil end}
package.loaded['scripts.Requiem.staff_profiles']={forItem=function()return nil end}
package.loaded['scripts.Requiem.inventory_enchantment_presentation']={effectText=function(row)return row.name end}
package.loaded['scripts.Requiem.armor_weight']={getItemBreakdown=function() return {effectiveWeight=1.25} end}
local describe=dofile('scripts/Requiem/inventory_window_details.lua').describe
I.RequiemTheft={getStolenCount=function(id) return id=='shirt' and 3 or 0 end,
    getStolenItems=function() return {shirt={victim=3}} end}
local armor=make('Armor','shirt','ar',{name='Shirt',weight=4});armor.count=3;equipment[0]=armor
local worn=locate('ar','apparel')
assert(worn.name=='Shirt x 3' and not worn.cells.condition and worn.cells.weight==1.25 and worn.cells.stackWeight==9.25)
local shirtDetails=describe(armor,'apparel')
assert(shirtDetails:find('1.25',1,true) and shirtDetails:find('Stolen 3',1,true))
local food=locate('b');assert(describe(food.item,'food'):find('Food bonus',1,true))
local herbs=locate('l')
records.leaf.effects={{name='Do not reveal'}}
local text=describe(herbs.item,'ingredients')
assert(text:find('Restore Alchemy',1,true) and text:find('AlchemyUiUnknownEffect',1,true))
assert(not text:find('Hidden secret',1,true) and not text:find('Do not reveal',1,true))
assert(not text:find('Stolen',1,true))
assert(describe(scroll,'books'):find('ChannelScrollDescription',1,true))
print('PASS: selected-item details reuse worn weight, canonical food/ingredient knowledge and scroll owners without extenders')

-- The same stack presentation serves both exchange sides. Foreign goods
-- neither acquire player marks nor borrow the player's worn-weight discount.
do
    local catalog=require('scripts.Requiem.inventory_catalog')
    assert(catalog.tabs==spec.tabs and #catalog.tabs==9 and catalog.columns==spec.columns and catalog.footer==spec.footer)
    I.RequiemInventoryWindow={getPinned=function() return {ar=true,merged=true} end}
    local snapshot=catalog.playerState()
    local own=catalog.present({id='sell.ar',item=armor},'favorites',snapshot)
    assert(own.marked and own.equipped and own.cells.weight==1.25 and own.id=='sell.ar')
    local remote=make('Armor','shirt','npcArmor',{name='Shirt',type=1,weight=4,value=12})
    remote.parentContainer={id='actor'}
    remote.count=8
    local selected={id='pockets.npcArmor',item=remote,count=2,equipped=true,disabled=true,
        detail=function() return 'Requirement' end}
    assert(not catalog.present(selected,'favorites',snapshot) and not catalog.present(selected,'weapons',snapshot))
    assert(catalog.present(selected,'apparel',snapshot)==selected)
    assert(selected.detail()=='Requirement' and selected.disabled and selected.equipped and not selected.marked)
    assert(selected.name=='Shirt x 2' and selected.sortName=='Shirt' and selected.category=='apparel')
    assert(selected.cells.type=='Type_Cuirass' and selected.cells.weight==4 and selected.cells.stackWeight==8
        and selected.cells.value==12 and selected.cells.ratio==3)
    assert(not catalog.detail(remote):find('Stolen 3',1,true))
    -- Merchant buyback can offer only part of a stack. Prices and logical
    -- weights must resolve the concrete item, even when it comes from a shelf.
    local swordForSale=make('Weapon','blade','shelfBlade',{name='Blade',type=0,logicalWeight=7.5,requiemValue=99})
    swordForSale.parentContainer=nil
    swordForSale.count=9
    local quote=catalog.present({id='buy.shelfBlade',item=swordForSale,count=3},'all',snapshot)
    assert(quote.name=='Fine Blade x 3' and quote.cells.stackWeight==22.5 and quote.cells.ratio==99/7.5)
    assert(not quote.equipped and not quote.marked and not catalog.present(quote,'favorites',snapshot))
    -- Two stack references can share one claim pool. Reserve the explicitly
    -- owned instance first, then only the unaccounted balance on the other.
    local owned=make('Armor','shirt','zz',{name='Shirt',type=1,weight=4,value=12})
    owned.owner.recordId='victim';owned.count=2
    snapshot=catalog.playerState()
    assert(snapshot.stolen[owned.id]==2 and snapshot.stolen[armor.id]==1)
    local remainder=catalog.present({id='r',item=armor,count=1},'all',snapshot)
    local offer=catalog.present({id='s',item=armor,count=2,offerCount=2},'all',snapshot)
    assert(remainder.stolenCount==1 and offer.stolenCount==0 and not offer.marked and not offer.equipped)
    I.RequiemInventoryWindow=nil
    print('PASS: common exchange catalog, equipment owner, foreign claims, preserved row actions, partial stock and tempered names')
end

-- Real inventory and Interface host. Run the outgoing callback, dispatch to a
-- new UI owner, then deliver a stale click and frame from the original browser.
local keyboard, removals, viewOpen
local picker={}
function picker.registerKeyboardMenu(key) keyboard=key end
function picker.unregisterKeyboardMenu(key) if keyboard==key then keyboard=nil end end
function picker.keyboardAllowed(key) return keyboard==key end
package.loaded['scripts.Requiem.item_picker_ui']=picker
package.loaded['openmw.input']={KEY={},isKeyPressed=function()return false end}
package.loaded['scripts.Requiem.loadout_window_host']=dofile('scripts/Requiem/loadout_window_host.lua')
package.loaded['scripts.Requiem.loadout_window_view']={new=function(options)
    spec=options
    return {setActiveCheck=function()end,isOpen=function() return viewOpen end,
        show=function() viewOpen=true end,hide=function() viewOpen=false end,onFrame=function()end}
end}
package.loaded['scripts.Requiem.smithing_tools']={isHammer=function(id)return id=='hammer'end}
package.loaded['scripts.Requiem.enchanting_rules']={soulInfo=function(item)return item.soul end}
types.Player={getControlSwitch=function()return true end,CONTROL_SWITCH={Controls='Controls'}}
types.Actor.isDead=function()return false end
I.UI.isWindowVisible=function()return false end
I.UI.addMode=function(mode,opts)assert(not current and mode=='Interface' and #opts.windows==0);current=mode end
I.UI.removeMode=function(mode)assert(mode=='Interface' and current==mode);current=nil;removals=removals+1 end
local own=dofile('scripts/Requiem/inventory_window.lua')
local book=make('Book','history','bk')
local mortar=make('Apparatus','mortar','mr')
local hammer=make('Repair','hammer','hm')
local gem=make('Miscellaneous','gem','gm');gem.soul='rat'
for _,item in ipairs({book,mortar,hammer,gem}) do
    current,removals=nil,0
    assert(own.interface.open() and previewActive and own.engineHandlers.onSave().camera.mode==1)
    local run=spec.actions(locate(item.id))[1].run
    local dispatches=0
    core.sendGlobalEvent=function(event,data)
        assert(event=='UseItem' and data.object==item and data.actor==player.object)
        assert(not current and not own.interface.isOpen() and not keyboard and not previewActive,'hand off before dispatch')
        dispatches=dispatches+1
        current=item==book and 'Book' or 'Interface'
        keyboard='recipient'
    end
    assert(run() and not run())
    own.engineHandlers.onFrame(.1);own.interface.close()
    assert(current and keyboard=='recipient' and dispatches==1 and removals==1,'new owner kept its mode')
end
current,removals=nil,0;assert(own.interface.open())
core.sendGlobalEvent=function(name)assert(name=='UseItem' and own.interface.isOpen())end
I.RequiemAlchemyMvp.canOpen=function()return false end
assert(spec.actions(locate(mortar.id))[1].run() and own.interface.isOpen() and removals==0)
gem.soul=nil
local prongs=make('Repair','prongs','pr')
for _,item in ipairs({gem,prongs,herbs.item}) do assert(spec.actions(locate(item.id))[1].run() and removals==0) end
assert(spec.actions(locate('s'))[1].run() and events[#events][1]=='select' and removals==0)
print('PASS: book/smithing/alchemy/enchanting take one clean handoff, scroll and non-modal uses retain the browser')

-- Independent tools share the owner and equipped-row presentation, including
-- other copies of the selected grade. Offered/foreign rows remain unmarked.
do
    I.RequiemFavorites=nil
    host.interface.open()
    local toolSlots={}
    local tools=require('scripts.Requiem.security_tools')
    types.Item.itemData=function(o)return {condition=o.condition or -1}end
    local owner=I.RequiemEquipmentCompatibility
    owner.getSelectedTool=function(kind)return toolSlots[kind]end
    owner.isSelectedTool=function(o)
        local selected=toolSlots[tools.kind(o)]
        return selected and selected.recordId==o.recordId or false
    end
    owner.requestEquip=function(o)toolSlots[assert(tools.kind(o))]=o;return true end
    owner.requestUnequip=function(o)toolSlots[assert(tools.kind(o))]=nil;return true end
    local pick=make('Lockpick','selected_pick','pick',{name='Pick',maxCondition=20,quality=1})
    local probe=make('Probe','selected_probe','probe',{name='Probe',maxCondition=20,quality=1})
    local copy=make('Probe','selected_probe','probe_copy',records.selected_probe)
    local before=#events
    assert(spec.activate(locate('pick')) and spec.activate(locate('probe')))
    assert(toolSlots.lockpick==pick and toolSlots.probe==probe and #events==before)
    assert(locate('pick').equipped and locate('probe').equipped and locate('probe_copy').equipped)
    assert(spec.actions(locate('probe_copy'))[1].label=='Unequip')
    assert(spec.activate(locate('probe_copy')) and not locate('probe').equipped and locate('pick').equipped)
    assert(spec.actions(locate('probe'))[1].label=='Equip')
    local catalog=require('scripts.Requiem.inventory_catalog')
    assert(not catalog.present({item=pick,count=1,offerCount=1},'all',catalog.playerState({})).equipped)
    probe.parentContainer={}
    assert(not catalog.present({item=probe,count=1},'all',catalog.playerState({})).equipped)
end
print('PASS: inventory equips independent tool slots and consistently marks selected grades without native use; projected and foreign rows remain unequipped')
