-- Actual IE filter installer and final Requiem haggle bridge, not value-zero
-- or a mock substitute for the final acceptance authority.
local report=print
local balance=require('scripts.Requiem.balance_config')
local sections={
    RequiemWeaponPoisonCache={origins={['generated:poison']='generated:temper'}},
    RequiemSmithingUpgradeCache={variants={['generated:temper']={originalRecordId='generated:enchanted'}}},
    RequiemDaedraEquipmentOrigins={origins={['generated:enchanted']='rq_cursed_daedric_longsword'}},
}
package.loaded['openmw.storage']={globalSection=function(name)
    return {getCopy=function(_,key)return (sections[name] or {})[key]end,
        get=function(_,key)return (sections[name] or {})[key]end}
end}
local mode,context,messages,events='Barter',{}, {},{}
local player={id='player'}
local types={Actor={},NPC={objectIsInstance=function(v)return v.kind=='npc'end},
    Creature={objectIsInstance=function(v)return v.kind=='creature'end},
    Weapon={objectIsInstance=function(v)return v.kind=='weapon'end},
    Armor={objectIsInstance=function(v)return v.kind=='armor'end}}
local core={getGMST=function()return 0 end,getGameTime=function()return 0 end,
    l10n=function()return function(key)return key end end,
    sendGlobalEvent=function(name,data)events[#events+1]={name=name,data=data}end}
local perkStatus={merchant=true,fencing=true}
local I={UI={getMode=function()return mode end},InventoryExtender={
    getContext=function()return context end,getWindow=function()return nil end},
    RequiemPerks={getSpeechcraftStatus=function()return perkStatus end}}
package.loaded['openmw.types']=types
package.loaded['openmw.core']=core
package.loaded['openmw.self']=player
package.loaded['openmw.interfaces']=I
package.loaded['openmw.ui']={showMessage=function(text)messages[#messages+1]=text end}
package.loaded['openmw.async']={}
package.loaded['openmw.util']={color={rgb=function()return {}end}}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.pure_bonuses']={effectMagnitude=function()return 0 end}
package.loaded['scripts.Requiem.equipment_stats']={getRequiemValue=function(item)return item.value or 100 end}
-- Unrelated inventory display owners are not invoked by the filter installer.
for _,name in ipairs({'armor_weight','channel_scroll_rules','ingredient_database',
    'consumable_database','food_effects_data','racial_traits','crafting_recipe_data',
    'smithing_perk_common','smithing_upgrade_rules','equipment_compatibility_rules'})do
    package.loaded['scripts.Requiem.'..name]={}
end
local rules=require('scripts.Requiem.daedra_equipment_rules')
local trade=dofile('scripts/Requiem/economy_barter_probe.lua')
I.RequiemEconomyTrade=trade.interface
local bridge=dofile('scripts/InventoryExtender/util/barter.lua')
local function item(id,kind)
    local value={id=id,recordId=id,kind=kind or 'weapon',count=1,
        isValid=function()return true end}
    value.type={record=function()return {id=id,name='Daedric Longsword',value=100}end}
    return value
end
local ordinary=item('daedric longsword')
for _,kind in ipairs({'npc','creature'})do
    local merchant={id='merchant',recordId='merchant',kind=kind}
    for _,def in ipairs(rules.definitions())do
        for _,id in ipairs({def.cursedId,'generated:poison'})do
            local gear=item(id,def.kind)
            context.barterState={buying={},selling={selected={item=gear,count=1}},
                currentBalance=100,currentMerchantOffer=100,
                _requiemFinalCounter={basket='stale',counterOffer=100}}
            context.windowArgs={Trade=merchant}
            local state=context.barterState
            local handled,accepted,xp=trade.interface.resolveHaggle(merchant,100,100)
            assert(handled and accepted==false and xp==0,'final bridge accepted cursed sale')
            assert(state._requiemFinalCounter==nil,'cached counter survived no-sale veto')
            assert(state.selling.selected.item==gear and state.selling.selected.count==1,
                'rejection must not transfer/destroy or trap selected goods')
            assert(messages[#messages]=='EconomyCursedEquipmentNoSale',tostring(messages[#messages]))
            local ok,gain=bridge.haggle(merchant,100,100)
            assert(ok==false and gain==0,'existing IE bridge bypassed the final veto')
        end
    end
end
assert(#events==0,'rejected sale created ownership/XP/stock effects')
context.barterState={buying={},selling={}}
local handled=trade.interface.resolveHaggle({kind='npc'},0,0)
assert(handled==false,'empty baskets changed behavior')

-- A real ordinary sale still follows the existing creature 1:1 acceptance.
local creature={id='mudcrab',recordId='mudcrab',kind='creature'}
context.barterState={buying={},selling={ordinary={item=ordinary,count=1}}}
context.windowArgs={Trade=creature}
local ok,gain=bridge.haggle(creature,100,100)
assert(ok==true and gain==0,'intrinsic identity denied an ordinary namesake')

-- Load the production module, then access its existing private installer
-- through the actual onUpdate closure; no production test-only API is added.
local inventory=dofile('scripts/Requiem/inventory_extender_integration.lua')
local function upvalue(fn,wanted)
    for index=1,100 do
        local name,value=debug.getupvalue(fn,index)
        if not name then break end
        if name==wanted then return value end
    end
    error('missing actual consumer '..wanted)
end
local install=upvalue(inventory.engineHandlers.onUpdate,'ensureCommerceBarterFilter')
local installTrade=upvalue(inventory.engineHandlers.onUpdate,'ensureCommerceTradeBarterFilter')
local function window(kind,merchant,original)
    local state={filters={barterFilter=original}}
    local userData={getState=function()return state end,setFilter=function(name,fn)state.filters[name]=fn end}
    return {type=kind,target=merchant,ctx=context,itemTable={layout={userData=userData}}},state
end
local cursed={item=item('generated:poison'),isBartered=false,getCount=function()return 1 end}
local normal={item=ordinary,isBartered=false,getCount=function()return 1 end}
for _,merchantKind in ipairs({'npc','creature'})do
    local merchant={kind=merchantKind}
    context.windowArgs={Trade=merchant}
    context.barterState={buying={},selling={}}
    context.stolenItems={['generated:poison']={victim=1}}
    for _,perks in ipairs({{merchant=false,fencing=false},{merchant=true,fencing=true}})do
        perkStatus=perks
        local inv,state=window('Inventory',merchant,function()return true end)
        assert(install(inv))
        local filter=state.filters.barterFilter
        assert(filter(cursed)==false,'creature merchant or commerce perks laundered curse')
        assert(filter(normal)==true,'ordinary goods disappeared')
        cursed.isBartered=true
        assert(filter(cursed)==true,'selected purchase cannot be removed')
        cursed.isBartered=false
        mode='Inventory';assert(filter(cursed)==true,'non-barter inventory hid usable loot');mode='Barter'
        assert(install(inv) and state.filters.barterFilter==filter,'filter was wrapped twice')
    end
end
-- Sale rows already in the Trade basket must remain available to remove;
-- the hard authority above rejects Offer until the cursed row is removed.
cursed.isBartered=true
local win,state=window('Trade',creature,function()return true end)
assert(installTrade(win) and state.filters.barterFilter(cursed)==true)
report('PASS: actual IE filters + final haggle veto cover cursed weapon/shield origins, NPC/creature merchants, Merchant/Fencing, cached counters and selected baskets; ordinary trade remains available')
