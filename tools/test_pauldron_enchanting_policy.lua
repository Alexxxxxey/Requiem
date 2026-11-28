-- Exercise the real shared rules, PLAYER selection and authoritative GLOBAL
-- transaction. Engine inventory/record APIs use the existing enchanting model.
-- Native OpenMW gameplay remains UNTESTED.
local ui=dofile('tools/test_staff_enchanting_ui.lua')
local f=ui.f
local rules=f.rules
local catalog=require('scripts.Requiem.enchantment_catalog')
local active=require('scripts.Requiem.active_item_enchanting')
local balance=require('scripts.Requiem.balance_config')
local overrides=require('scripts.Requiem.enchanting_item_overrides')
local reason='pauldron-enchanting-forbidden'
-- Exact Armor.TYPE names and values, independent of record IDs/materials.
f.types.Armor.TYPE={Helmet=0,Cuirass=1,LPauldron=2,RPauldron=3,Greaves=4,
    Boots=5,LGauntlet=6,RGauntlet=7,Shield=8,LBracer=9,RBracer=10}
local function blank(id,kind,t)
    f.records[id]={id=id,name=id,kind=kind,type=t,enchantCapacity=500,value=20}
    return f.object(id)
end
local keys,knowledge={},{}
local excluded=dofile('tools/fixtures/enchantment_transfer_exclusions.lua').excluded
local passives,actives=0,0
for key,def in pairs(catalog.entries)do
    if def.ordinaryPassive or active.get(key)then
        assert((def.policy=='learnable')==(not excluded[key]))
        keys[#keys+1]=key;knowledge[key]=true
        if def.ordinaryPassive then
            passives=passives+1
            for _,id in ipairs(def.aliases)do
                f.effects[id]={id=id,hasMagnitude=true,hasDuration=true}
            end
        else
            actives=actives+1
            local id=active.markerEffect(key)
            f.effects[id]={id=id,hasMagnitude=false,hasDuration=false}
        end
    end
end
assert(passives==56 and actives==14 and active.get('item_bound_armor'),
    'include the existing helmet-only full Bound Armor form in shoulder rejection')
table.sort(keys)
local replies={}
local originalSend=f.actor.sendEvent
function f.actor:sendEvent(name,data)replies[name]=data;originalSend(self,name,data)end
local world=require('openmw.world')
local originalCreate=world.createRecord
local recordCreations=0
world.createRecord=function(d)recordCreations=recordCreations+1;return originalCreate(d)end
local function commit(base,soul,effects,service)
    f.global.eventHandlers.RequiemEnchantingCreate({actor=f.actor,item=base,soulGem=soul,
        effectKeys=effects,token=812,hasFundamentals=true,maxSoulPower=600,
        allowDual=true,dualMultiplier=1,serviceActor=f.artisan('elbert nermarc'),serviceMode=service})
    ui.flush()
    return assert(replies.RequiemEnchantingCreateResult)
end
ui.clearInventory();ui.clearState();f.object('gold_001',100000)
local gold=f.inv:countOf('gold_001')
local shoulders={}
for _,source in ipairs({'official','oaab','td','custom','Generated:fixture-tempered'})do
    for _,slot in ipairs({f.types.Armor.TYPE.LPauldron,f.types.Armor.TYPE.RPauldron})do
        shoulders[#shoulders+1]=blank(source..'-pauldron-'..slot,'armor',slot)
    end
end
for _,entry in ipairs(balance.enchantingMvp.unenchantedArmor.profiles)do
    if entry.sourceArmorType==2 or entry.sourceArmorType==3 then
        shoulders[#shoulders+1]=blank(entry.recordId,'armor',entry.sourceArmorType)
    end
end
assert(#shoulders==16,'expected ten arbitrary plus six official pauldrons')
for _,item in ipairs(shoulders)do
    local rec=f.records[item.recordId]
    local ok,why,actual,kind=rules.canEnchantItem(item)
    assert(not ok and why==reason and actual==rec and kind=='armor',item.recordId)
    for _,key in ipairs(keys)do
        assert(not rules.effectCompatible(key,'armor',rec),item.recordId..':'..key)
        local soul=f.gem(600)
        local selected,why=rules.selectionStatus(item,soul,{key},{maxSoulPower=600,allowDual=true})
        assert(not selected and why==reason)
        local plan,why=rules.creationPlan(item,soul,{key},{maxSoulPower=600,allowDual=true})
        assert(not plan and why==reason)
        for _,service in ipairs({false,true})do
            local beforeRecords,beforeObjects=recordCreations,#f.objects
            local result=commit(item,soul,{key},service)
            assert(not result.ok and result.reason==reason)
            assert(item.count==1 and soul.count==1 and f.inv:countOf('gold_001')==gold,
                'rejected transaction consumed item/soul/gold')
            assert(recordCreations==beforeRecords and #f.objects==beforeObjects,
                'rejected transaction created an output')
        end
        soul.count=0
    end
    -- Master/multiple effects and implausibly high capacity cannot bypass it.
    local gem=f.gem(600)
    assert(not commit(item,gem,{'shield','fortify_health'},true).ok)
    assert(item.count==1 and gem.count==1);gem.count=0
    -- Enchantment/script/capacity/provenance checks must never precede the
    -- recipient policy. Do not accidentally turn a blank low-capacity shoulder
    -- into an alternate eligibility or silently inspect generated origins.
    local savedCapacity,savedPolicy=rules.capacity,overrides.resolvePolicy
    rules.capacity=function()error('pauldron reached capacity check')end
    overrides.resolvePolicy=function()error('pauldron reached provenance check')end
    rec.enchant,rec.mwscript='foreign-enchantment','foreign-script'
    local allowed,why=rules.canEnchantItem(item)
    assert(not allowed and why==reason)
    rec.enchant,rec.mwscript=nil,nil
    allowed,why=rules.canEnchantItem(item)
    assert(not allowed and why==reason)
    rules.capacity,overrides.resolvePolicy=savedCapacity,savedPolicy
end

-- Other pieces of the stripped snow sets remain valid recipients. Their
-- physical AR, material, crafting and tempering permissions are not rewritten.
local snowOther=0
local function legalArmorEffect(subtype)
    if subtype==f.types.Armor.TYPE.Helmet then return 'fortify_magicka' end
    if subtype==f.types.Armor.TYPE.Boots then return 'movement_speed' end
    return 'shield'
end
for _,entry in ipairs(balance.enchantingMvp.unenchantedArmor.profiles)do
    if entry.recordId:find('_snow',1,true) and entry.sourceArmorType~=2 and entry.sourceArmorType~=3 then
        local item=blank(entry.recordId,'armor',entry.sourceArmorType)
        assert(rules.canEnchantItem(item),item.recordId)
        assert(rules.creationPlan(item,f.gem(600),{legalArmorEffect(entry.sourceArmorType)},
            {maxSoulPower=600}),item.recordId)
        snowOther=snowOther+1
    end
end
assert(snowOther==12)
for name,t in pairs(f.types.Armor.TYPE)do
    local item=blank('ordinary-armor-'..name,'armor',t)
    if name~='LPauldron' and name~='RPauldron'then
        assert(rules.canEnchantItem(item))
        local key=legalArmorEffect(t)
        assert(rules.effectCompatible(key,'armor',f.records[item.recordId]))
        assert(rules.creationPlan(item,f.gem(600),{key},{maxSoulPower=600}))
    end
end
-- The harness's valid Robe/LGlove types deliberately collide with Armor's
-- pauldron numbers2/3. The kind check preserves their existing eligibility.
for _,name in ipairs({'Robe','LGlove'})do
    local item=blank('numeric-collision-'..name,'clothing',f.types.Clothing.TYPE[name])
    assert(f.records[item.recordId].type==2 or f.records[item.recordId].type==3)
    assert(rules.canEnchantItem(item))
    assert(rules.effectCompatible('shield','clothing',f.records[item.recordId]))
    assert(rules.creationPlan(item,f.gem(600),{'shield'},{maxSoulPower=600}))
end

-- All six actual PLAYER selection orders and the NPC-service menu exclude
-- both shoulder types. A valid body piece remains usable in every order.
local function noPauldronRows()
    local function check()
        assert(not ui.find(function(n)
            local rec=n.item and f.records[n.item.recordId]
            return n.onClick and rec and rec.kind=='armor' and (rec.type==2 or rec.type==3)
        end),'pauldron leaked into PLAYER candidates')
    end
    check()
    local bar=ui.find(function(n)return n.onOffsetChanged end)
    if bar then for offset=0,bar.maxOffset do bar.onOffsetChanged(offset);check()end end
end
for _,service in ipairs({false,true})do
    for _,order in ipairs({'ise','ies','sie','sei','eis','esi'})do
        ui.clearInventory();ui.clearState()
        f.object('gold_001',100000)
        local client=ui.client();client.engineHandlers.onLoad({known=knowledge})
        local shoulder=blank('menu-shoulder','armor',2)
        local shoulderR=blank('menu-shoulder-r','armor',3)
        local base=blank('menu-valid-body','armor',1)
        local soul=f.gem(600)
        if service then assert(client.interface.openService({serviceActor=f.artisan('elbert nermarc')}));ui.click('EnchantingActionEnchant')
        else assert(client.interface.openEnchant())end
        for part in order:gmatch('.')do
            if part=='i'then ui.tab('item');noPauldronRows();ui.choose(base)
            elseif part=='s'then ui.tab('soul');ui.choose(soul)
            else ui.tab('effect');ui.chooseEffect('shield')end
        end
        assert(ui.find(function(n)return n.opts and n.opts.available end),
            'valid body preview lost: '..tostring(service)..' '..order)
        assert(shoulder.count==1 and shoulderR.count==1 and base.count==1 and soul.count==1)
        -- A previously selected valid item changing type before release cannot
        -- send creation or consume inputs through a stale preview/callback.
        local beforeRecords=recordCreations
        f.records[base.recordId].type=3
        ui.click('EnchantingCreateButton');ui.flush()
        assert(recordCreations==beforeRecords and base.count==1 and soul.count==1)
    end
end
world.createRecord=originalCreate
print('PASS pauldron policy: all sources and actual Armor subtypes; all56 passive/all14 active forms including Bound Armor; real GLOBAL self/NPC transactions reject before record/item/soul/gold mutations; six PLAYER orders/service/stale preview; twelve other snow pieces retain their legal subtype-specific effects and type-colliding clothing remains eligible; native gameplay UNTESTED')
