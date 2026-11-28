-- Actual PLAYER disenchant layout and transaction, with the existing engine
-- fixture. This checks bounded layout data; native font rendering is UNTESTED.
local ui=dofile('tools/test_staff_enchanting_ui.lua')
local f=ui.f
local catalog=require('scripts.Requiem.enchantment_catalog')
local balance=require('scripts.Requiem.balance_config')
local overrides=require('scripts.Requiem.enchanting_item_overrides')
local picker=require('scripts.Requiem.item_picker_ui')
local engineUi=require('openmw.ui')
local I=f.I
local layout
local fixedWindow,area,create=picker.fixedWindow,picker.area,engineUi.create
picker.fixedWindow=function(content,width,height,opts)
    local result=fixedWindow(content,width,height,opts)
    result.testWindow={width=width,height=height}
    layout=result
    return result
end
picker.area=function(content,width,height,opts)
    local result=area(content,width,height,opts)
    result.testArea={width=width,height=height}
    return result
end
engineUi.create=function(value,...)
    layout=value
    return create(value,...)
end
local function collect(predicate,node,out)
    node=node or layout;out=out or {}
    if predicate(node)then out[#out+1]=node end
    for _,child in ipairs(node.content or {})do collect(predicate,child,out)end
    return out
end
local function one(predicate,message)
    local found=collect(predicate)
    assert(#found==1,(message or 'expected one matching layout node')..': '..#found)
    return found[1]
end
local function effectRows()
    return collect(function(n)return type(n.tooltipKey)=='string'
        and n.tooltipKey:sub(1,18)=='disenchant-effect|' end)
end
local function source(profile,name)
    local id=profile.recordId
    f.records[id]={id=id,name=name or id,kind='clothing',
        type=f.types.Clothing.TYPE.Ring,enchant=profile.enchantmentId}
    local effects={}
    for _,effect in ipairs(profile.effects)do
        local effectId=effect.id or assert(balance.pureBonuses.effects[effect.key]).id
        f.effects[effectId]=f.effects[effectId] or {id=effectId,icon='fixture/'..effectId..'.dds'}
        effects[#effects+1]={id=effectId,range=f.core.magic.RANGE.Self,duration=0,area=0,
            magnitudeMin=effect.magnitude,magnitudeMax=effect.magnitude}
    end
    f.enchants[profile.enchantmentId]={id=profile.enchantmentId,
        type=f.core.magic.ENCHANTMENT_TYPE.ConstantEffect,charge=0,cost=0,effects=effects}
    return f.object(id)
end
local function visible(item)
    return one(function(n)return n.item==item and n.onClick end,'inventory source row')
end
local function select(item)
    visible(item).onClick()
end
local function expectedRows(item,keys)
    local rows=effectRows()
    assert(#rows==#keys,'one separate visible row per learnable component')
    for index,key in ipairs(keys)do
        local row=rows[index]
        assert(row.title==catalog.get(key).nameKey,'component display order/name: '..key)
        assert(row.tooltipKey=='disenchant-effect|'..tostring(item)..'|'..key)
        assert(row.detail==nil or row.detail=='','component must not repeat destruction/status text')
        assert(row.height>=row.iconSize and row.height>=24,'component row is bounded and readable')
    end
    return rows
end
local function tooltip(item,keys)
    local spec=visible(item).tooltipSpec()
    local resultRows,statusCount={},0
    for _,row in ipairs(spec.rows)do
        if row.label=='EnchantingTooltipResult'then resultRows[#resultRows+1]=row end
        if row.label=='EnchantingTooltipStatus'then statusCount=statusCount+1 end
    end
    assert(statusCount==1,'tooltip has a single source status')
    assert(#resultRows==#keys,'tooltip separates every learnable component')
    for index,key in ipairs(keys)do
        assert(resultRows[index].value==catalog.get(key).nameKey,'tooltip component order/name')
        assert(resultRows[index].icon==require('scripts.Requiem.magic_icons').effect(f.rules.effectRecord(key)),'tooltip component icon')
    end
    return spec
end
local function geometry()
    assert(layout.testWindow and layout.testWindow.width==706,'fixed disenchant width')
    local total=0
    for _,node in ipairs(layout.content[1].content)do
        total=total+(node.testArea and node.testArea.height
            or node.props and node.props.size and node.props.size.y or 28)
    end
    total=total+6*(#layout.content[1].content-1)
    assert(total<=layout.testWindow.height-32,'sections exceed the shared fixed-window inner height')
    return layout.testWindow.width..'x'..layout.testWindow.height
end
local function warningOnce()
    assert(#collect(function(n)return n.props and n.props.text=='EnchantingDestroyWarning' end)==1,
        'destruction warning appears once below the effect list')
end
local profile=assert(overrides.get('ring of the five fingers of pai'))
local keys=profile.teaches
assert(#keys==4,'the reviewed four-component source remains representative')
ui.clearInventory();ui.clearState()
local four=source(profile)
assert(ui.client().interface.openDisenchant());select(four)
expectedRows(four,keys);tooltip(four,keys);warningOnce()
local fixedGeometry=geometry()
assert(not collect(function(n)return n.onOffsetChanged and n.totalRows==4 end)[1],
    'all four current components fit without a redundant effect scrollbar')

-- A normal one-component source keeps the same window and confirmation flow.
ui.clearInventory();ui.clearState()
local singleProfile=assert(overrides.get('ring of vampire\'s kiss'))
local single=source(singleProfile)
assert(ui.client().interface.openDisenchant());select(single)
expectedRows(single,{singleProfile.teaches});tooltip(single,{singleProfile.teaches})
warningOnce();assert(geometry()==fixedGeometry,'selection must not resize the window')

-- The rules intentionally retain every teachable component when some are known;
-- the presentation follows that authoritative list and does not invent a mix.
ui.clearInventory();ui.clearState()
four=source(profile)
ui.client().engineHandlers.onLoad({known={[keys[1]]=true}})
assert(ui.client().interface.openDisenchant());select(four)
assert(f.rules.disenchantPlan(four,ui.client().interface.getKnown()).allowed)
expectedRows(four,keys);tooltip(four,keys)
local requests={}
local send=f.core.sendGlobalEvent
f.core.sendGlobalEvent=function(name,data)
    if name=='RequiemEnchantingDisenchant'then requests[#requests+1]=data end
    return send(name,data)
end
ui.click('EnchantingLearnButton');ui.click('EnchantingConfirmDestroy')
assert(#requests==1 and requests[1].item==four and four.count==1)
assert(table.concat(requests[1].teaches,'|')==table.concat(keys,'|'),
    'separate presentation must not split or alter the destruction transaction')
ui.flush()
assert(four.count==0,'the source is consumed once')
for _,key in ipairs(keys)do assert(ui.client().interface.isKnown(key),key..' not learned')end
f.core.sendGlobalEvent=send

-- Explicitly reviewed synthetic five-component source exercises future overflow
-- without changing production profiles or broadening the generic learning gate.
ui.clearInventory();ui.clearState()
local fiveProfile=f.copy(profile)
fiveProfile.recordId='fixture-disenchant-five-components'
fiveProfile.enchantmentId='fixture-disenchant-five-enchantment'
fiveProfile.teaches[#fiveProfile.teaches+1]='resistpoison'
fiveProfile.effects[#fiveProfile.effects+1]={id='resistpoison',magnitude=10}
overrides.overrides[fiveProfile.recordId]=fiveProfile
local five=source(fiveProfile,'A00 Five effects')
local temporaryIds={fiveProfile.recordId}
for index=1,8 do
    local duplicate=f.copy(singleProfile)
    duplicate.recordId='fixture-disenchant-single-'..index
    duplicate.enchantmentId='fixture-disenchant-single-enchantment-'..index
    overrides.overrides[duplicate.recordId]=duplicate
    temporaryIds[#temporaryIds+1]=duplicate.recordId
    source(duplicate,'A'..index..' Single effect')
end
assert(f.rules.disenchantPlan(five).allowed,'synthetic source must pass the actual reviewed-source gate')
assert(ui.client().interface.openDisenchant())
local function mainScroll()
    return one(function(n)return n.onOffsetChanged and n.totalRows==9 end,'main inventory scrollbar')
end
mainScroll().onOffsetChanged(0);select(five)
expectedRows(five,{keys[1],keys[2],keys[3],keys[4]})
tooltip(five,fiveProfile.teaches)
local function effectScroll()
    return one(function(n)return n.onOffsetChanged and n.totalRows==5 end,'effect scrollbar')
end
assert(effectScroll().visibleRows==4 and effectScroll().offset==0)
mainScroll().onOffsetChanged(2)
effectScroll().onOffsetChanged(1)
expectedRows(five,{keys[2],keys[3],keys[4],'resistpoison'})
assert(mainScroll().offset==2,'effect scrolling must not move the inventory list')
assert(geometry()==fixedGeometry,'overflow must stay inside the same fixed window')
local other=assert(collect(function(n)return n.item and n.onClick and n.item~=five end)[1])
other.onClick()
mainScroll().onOffsetChanged(0);select(five)
assert(effectScroll().offset==0,'changing the selected item resets its effect preview offset')
expectedRows(five,{keys[1],keys[2],keys[3],keys[4]})
for _,id in ipairs(temporaryIds)do overrides.overrides[id]=nil end

-- Source protections and the single confirmation action survive the layout.
ui.clearInventory();ui.clearState()
local protected=source(assert(overrides.get('hortatorring')))
assert(ui.client().interface.openDisenchant());select(protected)
assert(visible(protected).available==false and protected.count==1)
assert(#collect(function(n)return n.props and n.props.text=='EnchantingLearnButton' end)==0,
    'protected sources must not expose the learning action')
assert(geometry()==fixedGeometry,'protected sources keep the same window geometry')

-- Load the actual RU/EN subtitle strings into the real PLAYER build, rather
-- than proving wrapping against the fixture's identity translation alone.
local originalL10n=f.core.l10n
local translate=originalL10n('Requiem')
local perkStatus=I.RequiemPerks.getEnchantingStatus
local canLearn=true
I.RequiemPerks.getEnchantingStatus=function()
    local status=f.copy(perkStatus());status.canDisenchant=canLearn;return status
end
local function subtitle(locale)
    local file=assert(io.open('l10n/Requiem/'..locale..'.yaml','r'))
    local data=file:read('*a');file:close()
    local value=assert(data:match('\nEnchantingDisenchantSubtitle: "([^\n]*)"'))
    local first,second=value:match('^(.-)\\n(.-)$')
    assert(first and first~='' and second~='' and not second:find('\\n',1,true),
        'subtitle has exactly two explicit localized lines: '..locale)
    return first,second
end
ui.clearInventory();ui.clearState()
source(singleProfile)
for _,locale in ipairs({'ru','en'})do
    local first,second=subtitle(locale)
    f.core.l10n=function()
        return function(key,params)
            if key=='EnchantingDisenchantSubtitle'then return first..'\n'..second end
            return translate(key,params)
        end
    end
    local client=dofile('scripts/Requiem/enchanting_player.lua')
    I.RequiemEnchanting=client.interface
    for _,permission in ipairs({true,false})do
        canLearn=permission
        assert(client.interface.openDisenchant())
        local header=layout.content[1].content[2]
        assert(header.props and header.props.size.y==48,'subtitle reserves two full lines')
        assert(#header.content==2,'subtitle is rendered as separate bounded rows')
        for index,line in ipairs({first,second})do
            local row=header.content[index]
            assert(row.props.text==line and row.props.size.y==24 and row.props.size.x==666,
                'localized subtitle row must fit its own reserved area: '..locale)
        end
        assert(geometry()==fixedGeometry,'locked and unlocked views keep the same outer window')
    end
end
f.core.l10n=originalL10n
I.RequiemPerks.getEnchantingStatus=perkStatus
I.RequiemEnchanting=ui.client().interface
picker.fixedWindow,picker.area,engineUi.create=fixedWindow,area,create
print('PASS: actual disenchant PLAYER layout, RU/EN subtitle rows, one/four components, future overflow, independent scroll offsets, partial knowledge, protected sources and unchanged single destruction transaction')
