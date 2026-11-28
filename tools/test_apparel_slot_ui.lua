-- Actual PLAYER menu uses the same anatomical policy for either selection
-- order. Shared staff/transaction fixture supplies engine mocks; no game test.
local ui=dofile('tools/test_staff_enchanting_ui.lua')
local f=ui.f
local catalog=require('scripts.Requiem.enchantment_catalog')
local Armor,Clothing=f.types.Armor,f.types.Clothing
local function subtype(api,key)return assert(api.TYPE[key],'missing shared fixture subtype '..key)end
local function record(id,kind,t)
    f.records[id]={id=id,name=id,kind=kind,type=t,enchantCapacity=500,value=10}
    return id
end
local bases={
    belt=record('slot-ui-belt','clothing',subtype(Clothing,'Belt')),
    shoes=record('slot-ui-shoes','clothing',subtype(Clothing,'Shoes')),
    boots=record('slot-ui-boots','armor',subtype(Armor,'Boots')),
    helmet=record('slot-ui-helmet','armor',subtype(Armor,'Helmet')),
    glove=record('slot-ui-glove','clothing',subtype(Clothing,'LGlove')),
    gauntlet=record('slot-ui-gauntlet','armor',subtype(Armor,'RGauntlet')),
    robe=record('slot-ui-robe','clothing',subtype(Clothing,'Robe')),
    cuirass=record('slot-ui-cuirass','armor',subtype(Armor,'Cuirass')),
}
local forms={'fortify_health','fortify_magicka','movement_speed','pickpocket_expertise',
    'carry_weight','resistmagicka','jump_height','unarmored_armor','spell_cost_reduction'}
for _,key in ipairs(forms)do
    for _,alias in ipairs(assert(catalog.get(key)).aliases)do
        f.effects[alias]={id=alias,hasMagnitude=true,hasDuration=true,allowsEnchanting=false}
    end
end
local function fresh(keys)
    ui.clearInventory();ui.clearState()
    local client=ui.client()
    local known={};for _,key in ipairs(keys)do known[key]=true end
    client.engineHandlers.onLoad({known=known})
    f.I.RequiemEnchanting=client.interface
    assert(client.interface.openEnchant())
    return client
end
local function paged(predicate)
    local row=ui.find(predicate);if row then return row end
    local bar=assert(ui.find(function(n)return n.onOffsetChanged end),'missing list scrollbar')
    for offset=0,bar.maxOffset do
        bar.onOffsetChanged(offset);row=ui.find(predicate);if row then return row end
    end
    error('missing menu candidate')
end
local function effectRow(key)
    return paged(function(n)return n.tooltipKey=='enchant-effect|'..key end)
end
local function summary()
    local names={}
    for _,key in ipairs({'Item','Soul','Effect','Effect2'})do
        local prefix='EnchantingSummary'..key..' value='
        local row=ui.find(function(n)return n.title and n.title:sub(1,#prefix)==prefix end)
        names[#names+1]=row and row.title or ''
    end
    return table.concat(names,'\n')
end
local function blocked(row,reason,compatible)
    assert(row.available==false,'incompatible candidate enabled')
    assert(row.detail:find(reason,1,true),row.detail)
    local tip=assert(row.tooltipSpec())
    local last=assert(tip.rows[#tip.rows]).value
    assert(last:find(reason,1,true),'tooltip must explain rejected selection')
    if compatible then
        assert(row.detail:find(compatible,1,true),row.detail)
        assert(last:find(compatible,1,true),last)
    end
    local before=summary();row.onClick()
    assert(summary()==before,'disabled click changed previous selection')
end
local function assertSpecificSlots(text,expected)
    assert(text==expected,'wrong recipient label: '..tostring(text))
    assert(not text:find('EnchantingCompatArmor',1,true),'generic armor hides exact slots')
    assert(not text:find('EnchantingCompatClothing',1,true),'generic clothing hides exact slots')
end
local function validInBothOrders(baseId,key)
    for _,order in ipairs({'item-first','effect-first'})do
        fresh({key})
        local item,soul=f.object(baseId),f.gem(500)
        assert(ui.client().interface.openEnchant())
        if order=='item-first' then
            ui.choose(item);ui.tab('effect');ui.chooseEffect(key)
        else
            ui.tab('effect');ui.chooseEffect(key);ui.tab('item');ui.choose(item)
        end
        ui.tab('soul');ui.choose(soul)
        assert(ui.find(function(n)return n.opts and n.opts.available end),
            'valid anatomical selection lacks preview: '..baseId..'/'..key..'/'..order)
    end
end
for _,case in ipairs({
    {bases.belt,'fortify_health'},
    {bases.shoes,'movement_speed'},
    {bases.boots,'movement_speed'},
    {bases.glove,'pickpocket_expertise'},
    {bases.gauntlet,'pickpocket_expertise'},
    -- Carry is permitted on Legs but not Body, so a robe must use their union.
    {bases.robe,'carry_weight'},
})do validInBothOrders(case[1],case[2])end
local function invalidInBothOrders(baseId,key,slots)
    for _,order in ipairs({'item-first','effect-first'})do
        fresh({key})
        local item=f.object(baseId)
        assert(ui.client().interface.openEnchant())
        if order=='item-first' then
            ui.choose(item);ui.tab('effect')
            blocked(effectRow(key),'EnchantingEffectItemTypeRequired','types='..slots)
        else
            ui.tab('effect');ui.chooseEffect(key);ui.tab('item')
            blocked(ui.itemRow(item),'EnchantingEffectItemTypeRequired','types='..slots)
        end
    end
end
local movementSlots='EnchantingCompatFootwear, EnchantingCompatBelt, EnchantingCompatRings, EnchantingCompatAmulets'
local magickaSlots='EnchantingCompatHead, EnchantingCompatBody, EnchantingCompatHands, EnchantingCompatRings, EnchantingCompatAmulets'
local mrSlots='EnchantingCompatBody, EnchantingCompatShield, EnchantingCompatRings, EnchantingCompatAmulets'
invalidInBothOrders(bases.helmet,'movement_speed',movementSlots)
invalidInBothOrders(bases.belt,'fortify_magicka',magickaSlots)
invalidInBothOrders(bases.cuirass,'carry_weight',
    'EnchantingCompatHands, EnchantingCompatLegs, EnchantingCompatFootwear, EnchantingCompatBelt, EnchantingCompatRings, EnchantingCompatAmulets')
invalidInBothOrders(bases.glove,'resistmagicka',mrSlots)
-- A found-only key in serialized knowledge cannot reappear in the picker.
fresh({'muffle','attack_speed','unarmored_armor','spell_cost_reduction','absorb_magicka','shield'});ui.tab('effect')
for _,key in ipairs({'muffle','attack_speed','unarmored_armor','spell_cost_reduction','absorb_magicka'})do
    assert(not ui.find(function(row)return row.tooltipKey=='enchant-effect|'..key end))
end

fresh({'resistmagicka','jump_height','unarmored_armor','pickpocket_expertise'})
ui.tab('effect')
for key,expected in pairs({resistmagicka={'EnchantingCompatBody','EnchantingCompatShield',
        'EnchantingCompatRings','EnchantingCompatAmulets'},jump_height={'EnchantingCompatFootwear','EnchantingCompatRings','EnchantingCompatAmulets'},
    pickpocket_expertise={'EnchantingCompatHands','EnchantingCompatRings','EnchantingCompatAmulets'}})do
    local row=effectRow(key)
    assert(row.available,'tooltip-only candidate unexpectedly locked')
    local rows=assert(row.tooltipSpec().rows)
    assert(#rows==#expected,'each recipient needs its own tooltip line: '..key)
    for index,value in ipairs(expected)do
        local line=assert(rows[index])
        assert(index==1 and line.label=='EnchantingCompatibleWith'
            or index>1 and (line.label==nil or line.label==''),'unexpected compatibility label')
        assertSpecificSlots(line.value,value)
    end
end

-- These eleven labels are newly introduced; Footwear already existed. Both
-- locales must define each once and keep nontransferable/unique gates intact.
local newKeys={'EnchantingCompatHead','EnchantingCompatBody','EnchantingCompatHands',
    'EnchantingCompatLegs','EnchantingCompatBelt','EnchantingCompatShield',
    'EnchantingCompatRings','EnchantingCompatAmulets','EnchantingCompatRobes',
    'EnchantingCompatClothGloves','EnchantingCompatShoes'}
for _,locale in ipairs({'ru','en'})do
    local file=assert(io.open('l10n/Requiem/'..locale..'.yaml','r'))
    local text=file:read('*a');file:close()
    for _,key in ipairs(newKeys)do
        local count,value=0,nil
        for line in text:gmatch('[^\r\n]+')do
            if line:sub(1,#key+1)==key..':'then
                count=count+1;value=line:match(':%s*"(.-)"%s*$')
            end
        end
        assert(count==1 and value and #value>0 and value~=key,
            'missing/duplicate/empty recipient label '..locale..'/'..key)
    end
    assert(text:find('EnchantingCompatFootwear:',1,true),'existing footwear label lost')
end
for _,key in ipairs({'fortify_speech','fortify_barter','smithing_improvement','light'})do
    assert(catalog.get(key).policy=='nontransferable' and not catalog.isLearnable(key),
        'recipient UI must not unlock excluded form '..key)
end
for _,effectId in ipairs({'reflect','nighteye','paralyze'})do
    local def=catalog.resolveEffect(effectId)
    assert(not def or def.policy~='learnable','recipient UI exposed prohibited native form '..effectId)
end
print('PASS: actual PLAYER apparel selection both orders, belt/feet/hand/robe permissions, exact anatomy failures, no-common-slot disabled preservation, multiline slot tooltips and eleven RU/EN labels with protected effects')
