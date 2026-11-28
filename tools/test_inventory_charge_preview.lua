-- The real modifier changes only the existing IE charge bar. Native OpenMW
-- rendering/clipping/color acceptance remains a separate visual check.
local function content(rows)
    for _, child in ipairs(rows) do
        local row = child.layout or child
        if row.name then rows[row.name] = child end
    end
    return rows
end
local function vector2(x, y) return { x=x, y=y } end
local resource, gold, blue, separatorValues = {}, {}, {}, {}
local I = {
    InventoryExtender = {
        Constants = { Colors={GOLD=gold} },
        Helpers = { addSeparators=function(value)
            separatorValues[#separatorValues+1] = value
            assert(value == math.floor(value), 'Separators must receive display-rounded numbers')
            if value == 1200 then return '1,200' end
            return tostring(value)
        end },
    },
}
package.loaded['openmw.interfaces'] = I
package.loaded['openmw.ui'] = { TYPE={Image='Image'}, content=content }
package.loaded['openmw.util'] = { vector2=vector2, color={rgb=function() return gold end} }
package.loaded['openmw.core'] = {
    sendGlobalEvent=function() error('Charge preview attempted a gameplay transaction') end,
}
package.loaded['scripts.Requiem.enchanting_rules'] = setmetatable({}, {
    __index=function() error('Charge preview attempted to own charge rules') end,
})
local preview = require('scripts.Requiem.inventory_charge_preview')
local function near(actual, expected)
    assert(math.abs(actual-expected)<1e-10, tostring(actual)..' ~= '..expected)
end
for _, case in ipairs({
    {0,'0'}, {0.49,'0'}, {0.5,'1'}, {7.49,'7'}, {7.5,'8'},
    {32.140933990479,'32'}, {1199.5,'1,200'}, {'40.49','40'},
}) do
    assert(preview.formatCharge(case[1])==case[2])
end
assert(#separatorValues==8)
for _, value in ipairs({'?',math.huge,-math.huge,0/0}) do
    assert(preview.formatCharge(value)==nil)
end
assert(preview.formatCharge(nil)==nil)
for _, case in ipairs({
    {100,100,20,0.8,0.2,1}, {40,100,20,0.2,0.2,0.4},
    {5,100,20,0,0.05,0.05}, {0,100,20,0,0,0},
    {120,100,20,0.8,0.2,1}, {-5,100,20,0,0,0},
    {60,100,0,0.6,0,0.6}, {5.5,100,1.25,0.0425,0.0125,0.055},
}) do
    local result = assert(preview.fractions(case[1],case[2],case[3]))
    near(result.start,case[4]); near(result.width,case[5]); near(result.filled,case[6])
    assert(result.start >= 0 and result.start+result.width <= 1)
end
for _, case in ipairs({{0,0,10},{1,-1,10},{0,100,-1},{0,100,0/0},{0,math.huge,1},
    {'?',100,10},{1,100,'?'},{1,100,math.huge}}) do
    assert(preview.fractions(case[1],case[2],case[3])==nil)
end
local function bar()
    return {
        name='value', template='existing IE bordered theme', props={size=vector2(204,20)},
        content=content({
            {type='Image',props={resource=resource,color=blue,relativeSize=vector2(0.7,1)}},
            {template='existing IE text',props={text='70/100',anchor=vector2(0.5,1)}},
        }),
    }
end
local function layout(wrapped)
    local chargeBar, conditionBar = bar(), bar()
    local charge = {name='charge',props={horizontal=true},content=content({
        {props={text='Charge label'}},wrapped and {layout=chargeBar} or chargeBar,
    })}
    local condition = {name='condition',content=content({conditionBar})}
    local view = {content={padding={content={tooltip={content=content({
        {name='header',props={text='Weapon'}},condition,wrapped and {layout=charge} or charge,
        {name='foreignDescription',props={text='Keep'}},
    })}}}}}
    return view,charge,chargeBar,condition,conditionBar
end
local function existingBar(charge) return charge.content.value end
local function overlayCount(node)
    node=node.layout or node
    local count=node.name=='requiemChargeCostPreview' and 1 or 0
    for _,child in ipairs(node.content or {}) do count=count+overlayCount(child) end
    return count
end
local function clone(value, seen)
    if type(value)~='table' then return value end
    seen=seen or {}
    if seen[value] then return seen[value] end
    local result={}
    seen[value]=result
    for key,child in pairs(value) do result[clone(key,seen)]=clone(child,seen) end
    return result
end
-- OpenMW scripts load independent module instances; native layouts can also
-- be copied between callbacks, so weak-cache identity alone is insufficient.
local otherPreview=dofile('scripts/Requiem/inventory_charge_preview.lua')
for _, wrapped in ipairs({false,true}) do
    local item={kind='weapon'}
    local view,charge=layout(wrapped)
    preview.modify(item,view,{current=70,maximum=100,cost=15})
    otherPreview.modify(item,view,{current=61.49,maximum=100,cost=1.25})
    local decorated=existingBar(charge)
    assert(overlayCount(charge)==1 and #decorated.content==3)
    assert(decorated.content[3].props.text=='61/100')
    near(decorated.content[1].props.relativeSize.x,0.6149)
    near(decorated.content[2].props.relativePosition.x,0.6024)
    near(decorated.content[2].props.relativeSize.x,0.0125)
    local copied=clone(view)
    local copiedCharge=copied.content.padding.content.tooltip.content.charge
    copiedCharge=copiedCharge.layout or copiedCharge
    preview.modify(item,copied,{current=20.5,maximum=100,cost=3.75})
    decorated=existingBar(copiedCharge)
    assert(overlayCount(copiedCharge)==1 and #decorated.content==3)
    assert(decorated.content[3].props.text=='21/100')
    near(decorated.content[1].props.relativeSize.x,0.205)
    near(decorated.content[2].props.relativePosition.x,0.1675)
    near(decorated.content[2].props.relativeSize.x,0.0375)
    otherPreview.modify(item,copied,{current=20.5,maximum=100,cost=0})
    assert(overlayCount(copiedCharge)==0 and #existingBar(copiedCharge).content==2)
end
for _, wrapped in ipairs({false,true}) do
    local item, other = {kind='staff'}, {kind='weapon'}
    local view,charge,original,condition,originalCondition = layout(wrapped)
    local sourceFill,sourceText = original.content[1],original.content[2]
    preview.modify(item,view)
    assert((existingBar(charge).layout or existingBar(charge))==original)
    preview.modify(item,view,{current=70,maximum=100,cost=15})
    local decorated=existingBar(charge)
    assert(decorated~=original and decorated.template==original.template
        and decorated.props==original.props and #decorated.content==3)
    local fill,marker,text=decorated.content[1],decorated.content[2],decorated.content[3]
    assert(fill.props.resource==resource and fill.props.color==blue)
    assert(marker.props.resource==resource and marker.props.color==gold)
    assert(marker.name=='requiemChargeCostPreview' and marker.type=='Image')
    assert(text.props.text=='70/100' and text.props.anchor==sourceText.props.anchor)
    near(marker.props.relativePosition.x,0.55); near(marker.props.relativeSize.x,0.15)
    assert(sourceFill.props.relativeSize.x==0.7 and sourceText.props.text=='70/100')
    assert(condition.content[1]==originalCondition and #condition.content==1)
    assert(overlayCount(charge)==1)
    for _=1,3 do preview.modify(item,view) end
    assert(existingBar(charge)==decorated and overlayCount(charge)==1,
        'The general callback must keep the exact charge owner quote')
    preview.modify(item,view,{current=1200,maximum=1200,cost=300})
    decorated=existingBar(charge)
    assert(decorated.content[3].props.text=='1,200/1,200' and overlayCount(charge)==1)
    near(decorated.content[2].props.relativePosition.x,0.75)
    preview.modify(item,view,{current=5,maximum=100,cost=15})
    decorated=existingBar(charge)
    near(decorated.content[2].props.relativePosition.x,0)
    near(decorated.content[2].props.relativeSize.x,0.05)
    local fractionalQuote={current=32.140933990479,maximum=40,cost=1.25}
    preview.modify(item,view,fractionalQuote)
    decorated=existingBar(charge)
    assert(decorated.content[3].props.text=='32/40')
    near(decorated.content[1].props.relativeSize.x,fractionalQuote.current/40)
    near(decorated.content[2].props.relativePosition.x,(fractionalQuote.current-1.25)/40)
    near(decorated.content[2].props.relativeSize.x,1.25/40)
    assert(fractionalQuote.current==32.140933990479 and fractionalQuote.cost==1.25)
    preview.modify(item,view)
    assert(existingBar(charge)==decorated and decorated.content[3].props.text=='32/40')
    preview.modify(item,view,{current=50,maximum=100,cost=4,text='50/100 · 4/s'})
    assert(existingBar(charge).content[3].props.text=='50/100 · 4/s')
    preview.modify(item,view)
    assert(existingBar(charge).content[3].props.text=='50/100 · 4/s')
    -- Custom prose is owned by the supplying callback; never parse localized
    -- text or round unrelated percentages in it.
    preview.modify(item,view,{current=7.5,maximum=100,cost=1.25,text='8/100 · 12.5% bonus'})
    assert(existingBar(charge).content[3].props.text=='8/100 · 12.5% bonus')
    preview.modify(other,view)
    assert(existingBar(charge)==original and overlayCount(charge)==0,
        'Reusing a layout for another item must discard the prior quote')
    preview.modify(item,view,{current=70,maximum=100,cost=0})
    assert(overlayCount(charge)==0 and existingBar(charge).content[2].props.text=='70/100')
    preview.modify(item,view,false)
    assert(existingBar(charge)==original)
    preview.modify(item,view,{current=0,maximum=0,cost=5})
    assert(existingBar(charge)==original and overlayCount(charge)==0)
    preview.modify(item,view,{current=0,maximum=100,cost=5})
    assert(existingBar(charge).content[2].props.text=='0/100' and overlayCount(charge)==0)
    preview.modify(item,view,{current=40,maximum=100,cost=5})
    preview.modify(item,view,{current=1,maximum=0,cost=5})
    assert(existingBar(charge)==original)
end
-- Missing/unknown bar templates and zero-capacity projectile layouts remain
-- untouched; the helper must never manufacture a new charge pool or strip.
local projectile={content={padding={content={tooltip={content=content({
    {name='effects',content=content({{props={text='Projectile effect'}}})},
})}}}}}
assert(preview.modify({},projectile,{current=0,maximum=0,cost=0})==projectile)
assert(#projectile.content.padding.content.tooltip.content==1)
local view,charge=layout()
charge.content=content({{name='value',content=content({{props={text='Unknown bar'}}})}})
local original=charge.content.value
preview.modify({},view,{current=90,maximum=100,cost=10})
assert(charge.content.value==original)
assert(preview.modify({},nil,{current=1,maximum=100,cost=1})==nil)
I.InventoryExtender=nil
local fallbackView,fallbackCharge=layout()
preview.modify({},fallbackView,{current=5.5,maximum=100,cost=1.25})
assert(fallbackCharge.content.value.content[3].props.text=='6/100')
near(fallbackCharge.content.value.content[1].props.relativeSize.x,0.055)
near(fallbackCharge.content.value.content[2].props.relativeSize.x,0.0125)
assert(preview.formatCharge(5.49)=='5' and preview.formatCharge(5.5)=='6')
I.InventoryExtender={Helpers={addSeparators=function() error('Optional helper unavailable') end}}
assert(preview.formatCharge(1199.5)=='1200')
print('PASS: integer charge captions, exact quotes/geometry, low/empty/free pools, owner text and layout reuse')
