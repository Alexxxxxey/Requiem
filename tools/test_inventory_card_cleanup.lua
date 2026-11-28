-- Exercise the complete finalizer even when optional effect helpers are absent.
local function content(rows)
    for _,child in ipairs(rows) do
        local row=child.layout or child
        if row.name then rows[row.name]=child end
    end
    return rows
end
local function kind(name)
    return {objectIsInstance=function(item)return item and item.kind==name end}
end
package.loaded['openmw.types']={Weapon=kind('weapon'),Armor=kind('armor'),Clothing=kind('clothing')}
package.loaded['openmw.core']={magic={effects={records={}}},l10n=function()
    return function(key)return key end
end}
local I={InventoryExtender={Templates={BASE={textNormal='normal',textParagraph='paragraph'}},
    Constants={Colors={GOLD='gold'}}}}
package.loaded['openmw.interfaces']=I
package.loaded['openmw.ui']={TYPE={Image='image',Flex='flex'},ALIGNMENT={Start='start'},content=content}
package.loaded['openmw.util']={vector2=function(x,y)return {x=x,y=y}end}
local presentation=require('scripts.Requiem.inventory_enchantment_presentation')
local removed={'castType','castCost','cost','requiemMeleeCastType','requiemStaffCharge',
    'requiemStaffBaseCharge','requiemBowChargeCost','requiemMeleeChargeCost','requiemHybridChargeCost',
    'enchantCapacity','requiemStaffCapacity'}
local function layout(list)
    return {content={padding={content={tooltip={content=content(list)}}}}}
end
local function rows(view)return view.content.padding.content.tooltip.content end
local function wrap(row,wrapped)return wrapped and {layout=row} or row end
for _,wrapped in ipairs({false,true}) do
    for _,footerMode in ipairs({'icons','separate'}) do
        local header={name='name',props={text='Item'}}
        local charge={name='charge',props={text='Native blue bar'}}
        local description={name='foreignDescription',props={text='Full mechanics'}}
        local weight={name=footerMode=='icons' and 'weightValue' or 'weight',content={{props={text='Icons/text'}}}}
        local value={name='value',props={text='Price'}}
        local list={wrap(header,wrapped),{props={size={x=0,y=8}}},wrap(weight,wrapped)}
        if footerMode=='separate' then list[#list+1]=wrap(value,wrapped) end
        for _,name in ipairs(removed) do list[#list+1]=wrap({name=name,props={text='Unwanted summary'}},wrapped) end
        list[#list+1]={props={size={x=0,y=8}}}
        list[#list+1]={props={size={x=0,y=4}}}
        list[#list+1]=wrap(charge,wrapped)
        list[#list+1]=wrap(description,wrapped)
        list[#list+1]={props={size={x=0,y=8}}}
        local view=layout(list)
        for _=1,2 do
            presentation.modify({kind='armor'},view)
            local result=rows(view)
            for _,name in ipairs(removed) do assert(not result[name],'Old summary remains: '..name) end
            local expected=footerMode=='icons' and weight or value
            assert((result[#result].layout or result[#result])==expected,'Price/weight must be last')
            assert((result.charge.layout or result.charge)==charge,'Native charge row was replaced')
            assert((result.foreignDescription.layout or result.foreignDescription)==description,
                'Detailed mechanics were removed')
        end
    end
end

-- Hidden standalone cost does not prevent the same bar from showing an exact
-- paid segment. The later callback without a quote preserves it.
local item={kind='armor'}
local fill={type='image',props={resource='native-blue-texture',relativeSize={x=1,y=1}}}
local text={props={text='100/100'}}
local view=layout({{name='charge',content=content({{name='value',template='native-frame',content=content({fill,text})}})},
    {name='requiemStaffBaseCharge',props={text='cost10'}},{name='weightValue'}})
presentation.modify(item,view,{chargeQuote={current=60,maximum=100,cost=10}})
presentation.modify(item,view)
local bar=rows(view).charge.content.value
assert(bar.template=='native-frame' and bar.content.requiemChargeCostPreview)
local segment=bar.content.requiemChargeCostPreview.props
assert(segment.relativePosition.x==0.5 and math.abs(segment.relativeSize.x-0.1)<1e-9)
assert(bar.content[3].props.text=='60/100' and not rows(view).requiemStaffBaseCharge)
assert(rows(view)[#rows(view)].name=='weightValue')
print('PASS: full compact finalizer, hidden summaries, price/weight footer, wrapped/repeated layouts and charge quote order')
