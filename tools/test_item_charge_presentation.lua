-- Actual card quote module and shared charge reduction/geometry, with engine
-- readers replaced by explicit source fixtures. No payments or item mutation.
local actor={id='actor'}
local perk,worn=0.4,10
local I={RequiemPerks={getEnchantingStatus=function()
    return {fundamentals=true,weaponChargeCostReduction=perk}
end}}
local lang='en'
local translations={}
for _,locale in ipairs({'ru','en'}) do
    local file=assert(io.open('l10n/Requiem/'..locale..'.yaml'))
    translations[locale]=assert(file:read('*a'):match('\nStaffChannelChargeShort: "([^\n]*)"'))
    file:close()
end
package.loaded['openmw.self']=actor
package.loaded['openmw.interfaces']=I
package.loaded['openmw.core']={l10n=function(scope)
    assert(scope=='Requiem')
    return function(key,params)
        assert(key=='StaffChannelChargeShort')
        return translations[lang]:gsub('{cost}',params.cost)
    end
end,sendGlobalEvent=function()error('Presentation attempted a transaction')end}
package.loaded['openmw.ui']={}
package.loaded['openmw.util']={}
package.loaded['scripts.Requiem.pure_bonuses']={effectMagnitude=function(who,key)
    assert(key=='weaponChargeCostReduction')
    return who==actor and worn or 0
end}
local costs=require('scripts.Requiem.weapon_charge_cost')
local balance=require('scripts.Requiem.balance_config')
local templates={}
for _,profile in ipairs(balance.channelItems.profiles) do templates[profile.recordId]=profile end
local readers={item=0,strike=0}
package.loaded['scripts.Requiem.enchanting_rules']={rechargeInfo=function(item)
    readers.item=readers.item+1
    return item and not item.invalid and item.info or nil
end}
package.loaded['scripts.Requiem.channel_item_profiles']={
    forItem=function(item)return item.apparel end,
    descriptionParams=function(_,item)return item.params end,
    declaredByRecord=function(id)return templates[id] end,
}
package.loaded['scripts.Requiem.staff_profiles']={forItem=function(item)return item.staff end}
package.loaded['scripts.Requiem.bow_enchantments']={
    meleeProfile=function(item)return nil,item.meleeEnchant,item.melee end,
    source=function(item)return nil,item.bowEnchant end,
    shotCost=function(enchant,reduction,profile,who)
        readers.strike=readers.strike+1
        assert(reduction==nil and who==actor,'Card replaced the live weapon owner context')
        if profile and profile.free then return 0 end
        return costs.cost(profile and profile.hybridActivation and profile.cost or enchant.cost,who)
    end,
}
local model=require('scripts.Requiem.item_charge_presentation')
local geometry=require('scripts.Requiem.inventory_charge_preview')
local function near(actual,expected)assert(math.abs(actual-expected)<1e-9,tostring(actual)..' ~= '..expected)end
local function item(current,maximum)
    return {info={currentCharge=current,maxCharge=maximum},data={enchantmentCharge=current}}
end
local native=item(17.49,100)
local q=assert(model.forItem(native))
assert(q.current==17.49 and q.maximum==100 and q.cost==nil and q.text=='17 / 100')
-- The old optional UI API is not consulted, even if a caller still provides it.
I.InventoryExtender={Helpers={getModifiedSpellCost=function()error('Native cost was guessed via old dependency')end}}
assert(model.forItem(native).cost==nil)
I.InventoryExtender=nil
assert(model.forItem(nil)==nil and model.forItem({invalid=true})==nil)
for _,maximum in ipairs({0,-1,math.huge,0/0}) do assert(model.forItem(item(1,maximum))==nil) end
assert(model.forItem(item('bad',100))==nil)
local clamped=item(120,100)
assert(model.forItem(clamped).current==100 and clamped.info.currentCharge==120)
local empty=item(0,100)
assert(model.forItem(empty).current==0 and model.forItem(empty).text=='0 / 100')

local contact=item(3.25,100)
contact.meleeEnchant={cost=20}
q=assert(model.forItem(contact))
near(q.cost,10)
local f=assert(geometry.fractions(q.current,q.maximum,q.cost))
near(f.start,0);near(f.width,.0325)
assert(contact.data.enchantmentCharge==3.25 and contact.meleeEnchant.cost==20)
contact.info.currentCharge=0
q=assert(model.forItem(contact));near(q.cost,10)
f=assert(geometry.fractions(q.current,q.maximum,q.cost));near(f.width,0)
local bow=item(50,100);bow.bowEnchant={cost=12}
near(model.forItem(bow).cost,6)
contact.melee={free=true};near(model.forItem(contact).cost,0)
-- Hybrid pools preview contact rather than the alternate held activation.
contact.melee={hybridActivation=true,cost=7}
contact.staff={kind='channel',chargePerSecond=90,chargeCost=9}
near(model.forItem(contact).cost,3.5)

local staff=item(11,600)
staff.staff={kind='release',chargeCost=24}
near(model.forItem(staff).cost,12)
staff.staff={kind='channel',chargePerSecond=12.5,chargeCost=1.25}
local active=item(1,600)
active.apparel={castType='channel'}
active.params={charge=1,maxCharge=600,rate=10}
for _,locale in ipairs({'ru','en'}) do
    lang=locale
    q=assert(model.forItem(staff));near(q.cost,6.25)
    assert(q.text=='11 / 600 · 6'..(locale=='ru' and '/с' or '/s'))
    q=assert(model.forItem(active));near(q.cost,10)
    assert(q.text=='1 / 600 · 10'..(locale=='ru' and '/с' or '/s'))
end
active.apparel.castType='release';active.params={charge=1,maxCharge=600,cost=120}
q=assert(model.forItem(active));assert(q.cost==120 and q.text=='1 / 600')
assert(active.data.enchantmentCharge==1)
active.params=nil;assert(model.forItem(active)==nil)
staff.staff.chargePerSecond=0/0
assert(model.forItem(staff).cost==nil)

local plan={kind='weapon',trigger='strike',charge=600,cost=15}
q=assert(model.forPlan(plan));near(q.current,600);near(q.cost,7.5)
near(model.forPlan(plan,{id='other'}).cost,15)
assert(plan.charge==600 and plan.cost==15)
local projectedStaff={kind='staff',charge=900,cost=40,staffProfile={kind='release'}}
near(model.forPlan(projectedStaff).cost,20)
projectedStaff.staffProfile={kind='channel',chargePerSecond=12.5}
q=assert(model.forPlan(projectedStaff));near(q.cost,6.25)
assert(q.text=='900 / 900 · 6/s')
local activePlan={kind='clothing',activeItem=true,effectKey='item_levitation',charge=120,cost=5}
q=assert(model.forPlan(activePlan));near(q.cost,templates['amulet of levitating'].chargePerSecond)
assert(q.text=='120 / 120 · 10/s')
activePlan.effectKey='item_recall';activePlan.cost=18
q=assert(model.forPlan(activePlan));near(q.cost,18);assert(q.text=='120 / 120')
for _,p in ipairs({{kind='armor',trigger='constant',charge=0,cost=0},{charge=-1},{charge=math.huge}}) do
    assert(model.forPlan(p)==nil)
end
assert(model.forPlan(nil)==nil and readers.strike>=5)
print('PASS item charge cards: actual shared cost/geometry, exact owners, low/empty/free/hybrid pools, one-second RU/EN channels, fixed apparel, full enchanting projections, native unknown-cost fallback and read-only source data')
