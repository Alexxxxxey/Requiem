-- Actual presentation module, public IE API and localized record descriptions.
-- This proves layout/data contracts; native font wrapping remains a game check.
local function read(path)
    local f = assert(io.open(path)); local text = f:read('*a'); f:close(); return text
end
local locale = 'ru'
local function localized(key, params)
    local text = '\n' .. read('l10n/Requiem/' .. locale .. '.yaml')
    text = assert(text:match('\n' .. key .. ': "([^\n]*)"'), key):gsub('\\n','\n')
    for name, value in pairs(params or {}) do
        text = text:gsub('{' .. name .. '}', function() return tostring(value) end)
    end
    return text
end
local function content(rows)
    for _, row in ipairs(rows) do
        local value = row.layout or row
        if value.name then rows[value.name] = row end
    end
    return rows
end
local function kind(name)
    return { objectIsInstance = function(item) return item.kind == name end }
end
local types = { Weapon=kind('weapon'), Armor=kind('armor'), Clothing=kind('clothing') }
local descriptions = {}
local custom = { name='Custom override', description='A custom MagicWindow explanation.' }
local interfaces = {
    InventoryExtender = {
        Templates = { BASE = { textParagraph='bounded paragraph' } },
        Helpers = {},
    },
    MagicWindow = { Spells = { getCustomEffect = function(id)
        if id == 'custom_override' then return custom end
    end } },
}
local helperCalls, formatterCalls = 0, 0
local helpers = interfaces.InventoryExtender.Helpers
helpers.getTooltipMagicEffectEntries = function(item)
    helperCalls = helperCalls + 1
    if item.failEntries then error('Unavailable optional API') end
    return item.entries or {}
end
helpers.createSpellEffectString = function(effect, constant)
    formatterCalls = formatterCalls + 1
    if effect.id == 'unknown' then return '' end
    local record = descriptions[effect.id] or effect.id == 'custom_override' and custom
    if not record then error('Missing effect record') end
    local text = record.name
    if effect.magnitudeMin then
        text = text .. ' ' .. effect.magnitudeMin
        if effect.magnitudeMax ~= effect.magnitudeMin then text = text .. '–' .. effect.magnitudeMax end
    end
    if not constant and effect.duration and effect.duration > 0 then text = text .. ' / ' .. effect.duration .. 's' end
    return text
end
package.loaded['openmw.interfaces'] = interfaces
package.loaded['openmw.ui'] = {
    TYPE={Flex='flex', Image='image'}, ALIGNMENT={Start='start'}, content=content,
}
package.loaded['openmw.util'] = { vector2=function(x,y) return {x=x,y=y} end }
package.loaded['openmw.types'] = types
package.loaded['openmw.core'] = {
    magic={effects={records=descriptions}, RANGE={Self=0,Touch=1,Target=2},
        EFFECT_TYPE={FireDamage='firedamage',FrostDamage='frostdamage',
            ShockDamage='shockdamage',AbsorbHealth='absorbhealth',
            Soultrap='soultrap',ResistFire='resistfire'}},
    stats={Attribute={records={strength={name='Strength'}}}},
    l10n=function() return localized end,
    sendGlobalEvent=function() error('Presentation attempted to change gameplay') end,
}
local module = require('scripts.Requiem.inventory_enchantment_presentation')
local function layout()
    return {content={padding={content={tooltip={content=content({
        {name='header',props={text='Equipment'}},
        {name='effects',content={{type='image'},{props={text='Old compact effect'}}}},
        {name='charge',props={text='70/100'}},
        {name='foreignDescription',props={text='Keep this paragraph'}},
    })}}}}}
end
local function rows(view) return view.content.padding.content.tooltip.content end
local function assertNoIcons(row)
    assert(row.type ~= 'image', 'Detailed effects must not contain icons')
    for _, child in ipairs(row.content or {}) do assertNoIcons(child.layout or child) end
end
local health = {id='health',range=0,duration=0,magnitudeMin=25,magnitudeMax=25}
local block = {id='block',range=0,duration=0,magnitudeMin=5,magnitudeMax=5}
local fire = {id='fire',range=1,duration=3,magnitudeMin=9,magnitudeMax=12}
for _, lang in ipairs({'ru','en'}) do
    locale = lang
    descriptions.health = {
        name=localized('PureMaxHealthEffectName'),
        description=localized('PureMaxHealthEffectDescription'),
        hasMagnitude=true,hasDuration=true,
    }
    descriptions.block = {
        name=localized('AlchemyFortifyBlockEffectName'),
        description=localized('AlchemyFortifyBlockEffectDescription'),
        hasMagnitude=true,hasDuration=true,
    }
    descriptions.fire = {name='Fire Damage',description='Deals fire damage over time.',hasMagnitude=true,hasDuration=true}
    for _, equipmentKind in ipairs({'weapon','armor','clothing'}) do
        local item = {kind=equipmentKind,entries={
            {effect=health,text=helpers.createSpellEffectString(health,true),visible=true},
            {effect=block,text=helpers.createSpellEffectString(block,true),visible=true},
        }}
        local view = layout()
        local header, charge, foreign = rows(view).header, rows(view).charge, rows(view).foreignDescription
        module.modify(item,view)
        local effects = assert(rows(view).effects)
        assert(#effects.content==2 and #rows(view)==4)
        for index, expected in ipairs({{25,descriptions.health},{5,descriptions.block}}) do
            local row = effects.content[index]
            assert(row.template=='bounded paragraph' and row.props.size.x==320
                and row.props.size.y==0 and row.props.autoSize==true)
            assert(row.props.text:find(tostring(expected[1]),1,true), 'Own custom effect lost actual magnitude')
            assert(row.props.text:find(expected[2].description,1,true), 'Localized explanation missing')
        end
        assertNoIcons(effects)
        module.modify(item,view)
        assert(#rows(view)==4 and #rows(view).effects.content==2,'Reapplication duplicated paragraphs')
        assert(rows(view).header==header and rows(view).charge==charge
            and rows(view).foreignDescription==foreign,'Unrelated rows changed')
    end
end

local item={kind='weapon',entries={}}
local view=layout()
local calls=helperCalls
module.modify(item,view,{effects={fire},constant=false})
assert(helperCalls==calls,'Exact logical payload must not query the empty native selector')
assert(rows(view).effects.content[1].props.text=='Fire Damage 9–12 / 3s\nDeals fire damage over time.')
module.modify(item,view,{effects={health},constant=true})
assert(not rows(view).effects.content[1].props.text:find('/ 0s',1,true))

-- Public helper-provided text/overrides win over reconstructed native records.
item.entries={{effect={id='custom_override',magnitudeMin=7,magnitudeMax=7},text='Actual override 7',visible=true}}
module.modify(item,view)
assert(rows(view).effects.content[1].props.text=='Actual override 7\n'..custom.description)
assertNoIcons(rows(view).effects)

-- Unknown/missing prose retains useful numbers; no need for effect metadata.
descriptions.no_description={name='Resist Magic',hasMagnitude=true}
assert(module.effectText({id='no_description',magnitudeMin=20,magnitudeMax=20},true)=='Resist Magic 20')
local unknown={id='unknown',magnitudeMin=9,magnitudeMax=12,duration=4,range=1,area=2}
local fallback=module.effectText(unknown,false)
assert(fallback:find('9–12',1,true) and fallback:find('4',1,true) and fallback:find('2',1,true))
assert(fallback:find(localized('ChargenEffectRangeTouch'),1,true))
local savedFormatter=helpers.createSpellEffectString
helpers.createSpellEffectString=nil
assert(module.effectText(health,true):find('25',1,true))
helpers.createSpellEffectString=savedFormatter

-- A complete exact-source paragraph authorizes removing generic marker rows.
view=layout()
local authored={name='requiemStaffDescription',props={text='Complete authored mechanics with actual values'}}
table.insert(rows(view),authored)
module.modify(item,view,{skipEffects=true})
assert(not rows(view).effects and #rows(view)==4 and rows(view)[4]==authored)
module.modify(item,view,{skipEffects=true})
assert(#rows(view)==4,'Repeated authored presentation changed other rows')
for _, name in ipairs({'requiemStaffDescription','requiemMeleeDescription','requiemChannelScroll'}) do
    view=layout()
    table.insert(rows(view),{name=name,props={text='Complete exact-source description'}})
    module.modify(item,view)
    assert(not rows(view).effects and #rows(view)==4,'Later general pass restored duplicate compact effects')
    module.modify(item,view,{effects={fire}})
    assert(rows(view).effects and #rows(view).effects.content==1,
        'Authenticated logical payload must be able to supplement an authored paragraph')
    module.modify(item,view,{skipEffects=false})
    assert(rows(view).effects,'Explicit generic effect request was overridden by authored detection')
end

-- Constants inferred from the equipped record must not gain a misleading
-- duration if a third-party/unknown effect needs the fallback formatter.
local core=package.loaded['openmw.core']
core.magic.ENCHANTMENT_TYPE={ConstantEffect=3}
core.magic.enchantments={records={constant={type=3}}}
types.Armor.record=function()return {enchant='constant'}end
view=layout()
module.modify({kind='armor',entries={{effect=unknown,visible=true}}},view)
local constantText=rows(view).effects.content[1].props.text
assert(not constantText:find(localized('ChargenEffectDuration'),1,true),
    'Constant fallback displayed a timed duration')

-- Unenchanted equipment may expose nil or an empty ID. Neither may index the
-- native record store with a missing key or treat false as an enchantment.
local armorRecord=types.Armor.record
local enchantmentRecords=core.magic.enchantments.records
core.magic.enchantments.records=setmetatable({}, {__index=function(_,id)
    error('Unenchanted item queried enchantment store: '..tostring(id))
end})
for _,record in ipairs({{}, {enchant=''}}) do
    types.Armor.record=function()return record end
    view=layout();local before=rows(view)
    assert(module.modify({kind='armor'},view)==view and rows(view)==before)
end
types.Armor.record=armorRecord
core.magic.enchantments.records=enchantmentRecords

-- Hide durability on weapons and armor independently of enchantment formatting;
-- retain charge and unrelated clothing rows by exact identity.
for _,equipmentKind in ipairs({'weapon','armor','clothing'}) do
    for _,wrapped in ipairs({false,true}) do
        local weaponView=layout()
        local before=rows(weaponView)
        local charge,header=before.charge,before.header
        local condition={name='condition',props={value=3000,maxValue=3000}}
        table.insert(before,wrapped and {layout=condition} or condition)
        module.modify({kind=equipmentKind,failEntries=true},weaponView)
        module.modify({kind=equipmentKind,failEntries=true},weaponView)
        local count=0
        for _,child in ipairs(rows(weaponView)) do
            if (child.layout or child)==condition then count=count+1 end
        end
        assert(count==(equipmentKind=='clothing' and 1 or 0),
            'Equipment durability visibility changed clothing or depends on enchantment data')
        assert(rows(weaponView).charge==charge and rows(weaponView).header==header,
            'Hiding durability changed enchantment charge or other gameplay rows')
    end
end

-- Only consumed projectile pools with a known zero maximum disappear. Empty
-- rechargeable weapons (0/N), launchers and missing/auto metadata keep charge.
do
    local weapon=types.Weapon
    local oldTypes,oldRecord=weapon.TYPE,weapon.record
    local oldEnchantments=core.magic.enchantments.records
    weapon.TYPE={Arrow=12,Bolt=13,MarksmanThrown=11,MarksmanBow=9,
        MarksmanCrossbow=10,LongBladeOneHand=1,BluntTwoWide=5}
    weapon.record=function(item)return item.record end
    core.magic.enchantments.records={
        zero={charge=0,isAutocalc=false},positive={charge=1200},
        auto={charge=0,isAutocalc=true},missing={},
    }
    local function check(record,hidden,wrapped)
        local projectileView=layout()
        local before=rows(projectileView)
        local charge,header,description=before.charge,before.header,before.foreignDescription
        charge.props.text=hidden and '0/0' or '0/1200'
        if wrapped then
            for index,row in ipairs(before) do
                if row==charge then before[index]={layout=charge} end
            end
        end
        local projectile={kind='weapon',record=record,failEntries=true}
        module.modify(projectile,projectileView)
        module.modify(projectile,projectileView)
        local found=false
        for _,row in ipairs(rows(projectileView)) do
            if (row.layout or row)==charge then found=true end
        end
        assert(found~=hidden,'Wrong projectile charge visibility for '..tostring(record.type))
        assert(rows(projectileView).header==header and rows(projectileView).foreignDescription==description,
            'Hiding empty projectile charge removed unrelated information')
    end
    for _,wrapped in ipairs({false,true}) do
        for _,subtype in ipairs({12,13,11}) do
            check({type=subtype,enchant='zero'},true,wrapped)
            for _,enchant in ipairs({'positive','auto','missing','unknown',''}) do
                check({type=subtype,enchant=enchant},false,wrapped)
            end
        end
        for _,subtype in ipairs({9,10,1,5}) do check({type=subtype,enchant='zero'},false,wrapped) end
        check({enchant='zero'},false,wrapped)
    end
    weapon.TYPE,weapon.record=oldTypes,oldRecord
    core.magic.enchantments.records=oldEnchantments
end

-- Missing/unavailable data never erases the dependency's existing effect list.
view=layout()
local original=rows(view)
module.modify({kind='armor',failEntries=true},view)
assert(rows(view)==original)
local savedHelper=helpers.getTooltipMagicEffectEntries
helpers.getTooltipMagicEffectEntries=nil
module.modify(item,view)
assert(rows(view)==original)
helpers.getTooltipMagicEffectEntries=savedHelper
module.modify(item,view,{effects={{magnitudeMin=5}}})
assert(rows(view)==original,'Malformed payload removed the native effects')
local savedTemplate=interfaces.InventoryExtender.Templates.BASE.textParagraph
interfaces.InventoryExtender.Templates.BASE.textParagraph=nil
module.modify(item,view,{effects={fire}})
assert(rows(view)==original,'Missing template removed the native effects')
interfaces.InventoryExtender.Templates.BASE.textParagraph=savedTemplate

-- Empty known data removes only this module's old block, never a foreign one.
item.entries={}
module.modify(item,view)
assert(rows(view)==original,'No viable replacement removed a foreign effect list')
module.modify(item,view,{effects={fire}})
module.modify(item,view)
assert(not rows(view).effects and rows(view).charge==original.charge)

-- Scope is equipment only; food, ingredient knowledge and scrolls stay owned
-- by their existing integrations even when the caller passes effect options.
for _, nonEquipment in ipairs({'potion','ingredient','book','misc'}) do
    view=layout();original=rows(view)
    module.modify({kind=nonEquipment,entries={{effect=fire}}},view,{skipEffects=true})
    assert(rows(view)==original)
end
assert(helperCalls>0 and formatterCalls>0)

-- Capacity belongs in the Enchanting menu. Inventory finalization hides both
-- native and staff-owned rows, without reading or changing gameplay eligibility.
-- Actual capacity/provenance/formula consumers are tested separately.
do
    local savedRules=package.loaded['scripts.Requiem.enchanting_rules']
    local savedRecords={}
    package.loaded['scripts.Requiem.enchanting_rules']={
        capacity=function()error('Inventory presentation read gameplay capacity')end,
        canEnchantItem=function()error('Inventory presentation read enchanting eligibility')end,
    }
    for _,api in ipairs({types.Weapon,types.Armor,types.Clothing})do
        savedRecords[api]=api.record
        api.record=function(item)return item.record end
    end
    local function addCapacity(view, name, wrapped)
        local row={name=name,props={text='Capacity 140'}}
        local children={}
        for _,child in ipairs(rows(view))do children[#children+1]=child end
        table.insert(children,2,wrapped and {layout=row}or row)
        view.content.padding.content.tooltip.content=content(children)
    end
    local function assertHidden(view)
        for _,child in ipairs(rows(view))do
            local row=child.layout or child
            assert(row.name~='enchantCapacity'and row.name~='requiemStaffCapacity',
                'Inventory retained capacity: '..tostring(row.name))
        end
        assert(not rows(view).enchantCapacity and not rows(view).requiemStaffCapacity)
    end
    local function sample(kind,native,logical)
        return {kind=kind,record={enchantCapacity=native,enchant='',model='replacer.nif',icon='replacer.dds'},
            logicalCapacity=logical,failEntries=true}
    end
    for _,lang in ipairs({'ru','en'})do
        locale=lang
        for _,kindName in ipairs({'weapon','armor','clothing'})do
            for _,wrapped in ipairs({false,true})do
                for _,capacityShown in ipairs({false,true})do
                    for _,native in ipairs({0,2})do
                        local equipment=sample(kindName,native,400)
                        local capacityView=layout()
                        if capacityShown then addCapacity(capacityView,'enchantCapacity',wrapped)end
                        local header,charge,foreign,effects=rows(capacityView).header,rows(capacityView).charge,
                            rows(capacityView).foreignDescription,rows(capacityView).effects
                        for _=1,2 do module.modify(equipment,capacityView);assertHidden(capacityView)end
                        assert(equipment.record.enchantCapacity==native and equipment.logicalCapacity==400
                            and equipment.record.model=='replacer.nif'and equipment.record.icon=='replacer.dds',
                            'Tooltip changed winning native/logical capacity or replacer fields')
                        assert(rows(capacityView).header==header and rows(capacityView).charge==charge
                            and rows(capacityView).foreignDescription==foreign and rows(capacityView).effects==effects,
                            'Hiding capacity changed unrelated information')
                        -- Same layout, another source and an independently added
                        -- capacity row: the later callback still strips it.
                        local other=sample(kindName,120,0)
                        addCapacity(capacityView,'enchantCapacity',not wrapped)
                        module.modify(other,capacityView);assertHidden(capacityView)
                        assert(other.record.enchantCapacity==120 and other.logicalCapacity==0)
                    end
                end
            end
        end
    end
    -- Blank/casting staffs, foreign equipment and worn items may provide either
    -- row. Both modifier orders and reused/non-equipment layouts remain clean.
    for _,kindName in ipairs({'weapon','armor','clothing','potion'})do
        local capacityView=layout()
        local item=sample(kindName,0,140)
        addCapacity(capacityView,'enchantCapacity',true)
        addCapacity(capacityView,'requiemStaffCapacity',false)
        module.modify(item,capacityView);assertHidden(capacityView)
        addCapacity(capacityView,'requiemStaffCapacity',true)
        module.modify(item,capacityView);assertHidden(capacityView)
        module.modify(sample(kindName,37,0),capacityView);assertHidden(capacityView)
    end
    for api,record in pairs(savedRecords)do api.record=record end
    package.loaded['scripts.Requiem.enchanting_rules']=savedRules
end
print('PASS: equipment-only detailed enchantment paragraphs, RU/EN descriptions, actual values, public overrides, logical payloads, safe fallback and reuse')
print('PASS: native/staff capacity hidden for all inventory modes, positive/zero source values, wrapped/repeated layouts and callback/source changes; RU/EN, no gameplay capacity reads or writes')

-- Real equipment effects use factual one-line summaries. One second on an
-- impact-transfer payload is implementation timing, while Soultrap, control,
-- damage over time and actual Self recipients keep their meaningful details.
do
    local balance=require('scripts.Requiem.balance_config')
    local pure=balance.pureBonuses.effects
    local function effect(id,magnitude,duration,range,area)
        return {id=id,magnitudeMin=magnitude,magnitudeMax=magnitude,
            duration=duration or 0,range=range or 1,area=area or 0}
    end
    local function copy(source)
        local result={};for k,v in pairs(source)do
            result[k]=type(v)=='table'and copy(v)or v
        end
        return result
    end
    local function same(a,b)
        if type(a)~='table'or type(b)~='table'then return a==b end
        for k,v in pairs(a)do assert(same(v,b[k]),'Presentation mutated effect field '..tostring(k))end
        for k,v in pairs(b)do assert(same(a[k],v),'Presentation added effect field '..tostring(k))end
        return true
    end
    local function register(id,name)
        descriptions[id]={name=name,description='EXCLUDED: clots, controls, touch and charging tutorial',
            hasMagnitude=true,hasDuration=true}
    end
    local function exact(payload,constant,expected,context)
        local snapshot=copy(payload)
        local actual=module.effectText(payload,constant,context)
        assert(actual==expected,'Unexpected factual '..locale..' '..payload.id..': '..tostring(actual)..' != '..expected)
        assert(not actual:find('EXCLUDED',1,true),'Generic prose leaked into a known equipment summary')
        assert(same(payload,snapshot))
    end
    for _,lang in ipairs({'ru','en'})do
        locale=lang
        local labels=lang=='ru'and {
            firedamage='Удар огня',frostdamage='Удар холодом',shockdamage='Удар электричества',
            absorbhealth='Поглощение здоровья',soultrap='Заключение души',resistfire='Сопротивление огню',
        }or {
            firedamage='Fire Damage',frostdamage='Frost Damage',shockdamage='Shock Damage',
            absorbhealth='Absorb Health',soultrap='Soultrap',resistfire='Fire Resistance',
        }
        for id,name in pairs(labels)do register(id,name)end
        local onHit={onHit=true}
        for _,id in ipairs({'firedamage','frostdamage','shockdamage','absorbhealth'})do
            exact(effect(id,30,1),false,labels[id]..' 30',onHit)
            exact(effect(id,9,0),false,labels[id]..' 9',onHit)
        end
        local variable=effect('frostdamage',20,1);variable.magnitudeMax=30
        exact(variable,false,labels.frostdamage..' 20–30',onHit)
        local soul=effect('soultrap',0,1)
        exact(soul,false,localized('EquipmentEnchantDuration',{effect=labels.soultrap,duration=1}),onHit)
        for _,key in ipairs({'movementSlow','attackSlow'})do
            local id=pure[key].id;register(id,lang=='ru'and 'Замедление' or 'Slow')
            exact(effect(id,20,1),false,localized('EquipmentEnchantDuration',{
                effect=descriptions[id].name..' 20%',duration=1}),onHit)
        end
        exact(effect('firedamage',30,5),false,localized('EquipmentEnchantDuration',{
            effect=localized('EquipmentEnchantRate',{value=labels.firedamage..' 30'}),duration=5}),onHit)
        exact(effect('resistfire',25),true,labels.resistfire..' 25%')
        local guard=pure.guardHealing.id
        register(guard,localized('ItemGuardHealingEffectName'))
        exact(effect(guard,5),true,localized('EquipmentEnchantMagnitude',{
            effect=descriptions[guard].name,value=localized('EquipmentEnchantRate',{value=5})}))
        local recovery=pure.guardFatigueRestore.id
        register(recovery,localized('ItemGuardFatigueRestoreEffectName'))
        exact(effect(recovery,5),true,localized('EquipmentEnchantMagnitude',{
            effect=descriptions[recovery].name,value=localized('EquipmentEnchantRate',{value=5})}))
        for _,info in ipairs({
            {'lightArmorPerPiece','EquipmentEnchantLightArmorPiece'},
            {'mediumArmorPerPiece','EquipmentEnchantMediumArmorPiece'},
            {'heavyArmorPerPiece','EquipmentEnchantHeavyArmorPiece'},
            {'unarmoredArmor','EquipmentEnchantUnarmored'},
            {'guardHealthAbsorb','EquipmentEnchantGuardHealthAbsorb'},
        })do
            register(pure[info[1]].id,'Known conditional effect')
            exact(effect(pure[info[1]].id,2),true,localized(info[2],{value=2}))
        end
        for _,info in ipairs({
            {'vampiricAura','EquipmentEnchantVampiricAura'},
            {'poisonAura','EquipmentEnchantPoisonAura'},
        })do
            register(pure[info[1]].id,'Known aura')
            exact(effect(pure[info[1]].id,3),true,localized(info[2],{
                value=3,radius=balance.destructionCloaks.radiusFeet}))
        end
        exact(effect('firedamage',30,1,0),false,localized('EquipmentEnchantOnSelf',{
            effect=labels.firedamage..' 30'}),onHit)
        exact(effect('firedamage',30,1,1,10),false,localized('EquipmentEnchantArea',{
            effect=labels.firedamage..' 30',area=10}),onHit)
        -- A timed non-contact effect retains duration. This option cannot
        -- globally erase one-second effects on active equipment.
        exact(effect('firedamage',30,1),false,localized('EquipmentEnchantDuration',{
            effect=labels.firedamage..' 30',duration=1}))

        -- Exercise the public modifier, both exact logical payload and native
        -- CastOnStrike inference, with an existing live charge bar.
        local oldRecord,oldEnums=types.Weapon.record,core.magic.ENCHANTMENT_TYPE
        local oldEnchantments=core.magic.enchantments
        types.Weapon.record=function(object)return object.record end
        core.magic.ENCHANTMENT_TYPE={CastOnStrike=2,ConstantEffect=3}
        core.magic.enchantments={records={contact={type=2,charge=1200,cost=12}}}
        local actual=effect('absorbhealth',20,1)
        local snapshot=copy(actual)
        local equipment={kind='weapon',record={enchant='contact'},charge=77,
            entries={{effect=actual,text='OLD 20 points for 1 second on Touch',visible=true}}}
        for _,options in ipairs({{}, {effects={actual},onHit=true,constant=false}})do
            local card=layout()
            local charge,header,foreign=rows(card).charge,rows(card).header,rows(card).foreignDescription
            for _=1,2 do
                module.modify(equipment,card,options)
                assert(rows(card).effects.content[1].props.text==labels.absorbhealth..' 20')
                assert(rows(card).charge==charge and charge.props.text=='70/100'
                    and rows(card).header==header and rows(card).foreignDescription==foreign)
            end
            assert(equipment.charge==77 and core.magic.enchantments.records.contact.charge==1200
                and core.magic.enchantments.records.contact.cost==12 and same(actual,snapshot),
                'Factual tooltip changed charge, cost or the source gameplay payload')
        end
        types.Weapon.record=oldRecord
        core.magic.ENCHANTMENT_TYPE=oldEnums
        core.magic.enchantments=oldEnchantments

        -- Foreign effects keep the dependency's custom summary and prose;
        -- factual formatting applies only to known native/Requiem identities.
        local external={kind='clothing',entries={{effect={id='custom_override',magnitudeMin=7,magnitudeMax=7},
            text='External custom units 7',visible=true}}}
        local card=layout();module.modify(external,card)
        assert(rows(card).effects.content[1].props.text=='External custom units 7\n'..custom.description)
    end
end
print('PASS: factual equipment summaries in RU/EN: instant hit damage/Health absorption, meaningful control/DoT durations, percent/rate/conditional/aura values, actual Self recipients, native/logical routes, foreign overrides and immutable charge/payloads')

-- Inventory and exchange descriptions must expand the private Skooma marker
-- into every actual outcome, rather than displaying its inert magnitude of1.
do
    local drug=require('scripts.Requiem.balance_config').alchemyMvp.skooma
    local saved={bonuses=drug.bonuses,euphoria=drug.euphoriaSeconds,lethargy=drug.lethargySeconds,
        penalty=drug.lethargyPenaltyPercent,khajiit=drug.khajiitPenaltyPercent}
    local function check()
        for _,lang in ipairs({'ru','en'})do
            locale=lang
            local carrier={id=drug.effectId,magnitudeMin=1,magnitudeMax=1,duration=drug.euphoriaSeconds}
            local text=module.effectText(carrier,false)
            for _,value in pairs(drug.bonuses)do
                assert(text:find('+'..value,1,true),'Missing configured Skooma bonus')
            end
            assert(text:find(drug.euphoriaSeconds/60 ..' min',1,true) or
                text:find(drug.euphoriaSeconds/60 ..' мин',1,true))
            assert(text:find(drug.lethargySeconds/60 ..' min',1,true) or
                text:find(drug.lethargySeconds/60 ..' мин',1,true))
            assert(text:find(drug.lethargyPenaltyPercent..'%',1,true) and
                text:find(drug.khajiitPenaltyPercent..'%',1,true))
            assert(not text:find('{',1,true) and not text:find(drug.effectId,1,true))
            local _,lineBreaks=text:gsub('\n','');assert(lineBreaks==8)
            assert(carrier.magnitudeMin==1 and carrier.magnitudeMax==1 and carrier.duration==drug.euphoriaSeconds,
                'Item description changed the native gameplay payload')
        end
    end
    check()
    drug.bonuses={movementSpeed=31,attackSpeed=27,handToHandDamage=55,maxHealth=45,maxFatigue=420}
    drug.euphoriaSeconds=420;drug.lethargySeconds=960
    drug.lethargyPenaltyPercent=80;drug.khajiitPenaltyPercent=40
    check()
    drug.bonuses=saved.bonuses;drug.euphoriaSeconds=saved.euphoria;drug.lethargySeconds=saved.lethargy
    drug.lethargyPenaltyPercent=saved.penalty;drug.khajiitPenaltyPercent=saved.khajiit
end
print('PASS: full RU/EN Skooma inventory effects, both phase durations, normal/Khajiit withdrawal, live balance values and immutable carrier')
