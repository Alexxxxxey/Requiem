-- Independent approved-slot matrix exercised through the shared preview rules
-- and authoritative GLOBAL create handler. Engine records/objects are modeled;
-- native inventory, OpenMW enums and gameplay remain separate acceptance checks.
local printResult=print
local function copy(value)
    if type(value)~='table'then return value end
    local out={};for key,row in pairs(value)do out[key]=copy(row)end;return out
end
local records,enchants,effects,objects={},{},{},{}
local serial=0
local actor={id='slot-policy-player',events={}}
local inventory={getAll=function()
    local out={};for _,obj in ipairs(objects)do
        if obj.count>0 and obj.parentContainer==actor then out[#out+1]=obj end
    end;return out
end}
function actor:sendEvent(name,data)self.events[#self.events+1]={name=name,data=data}end
local function object(id,count)
    serial=serial+1
    local obj={recordId=id,id='slot-object-'..serial,count=count or 1,data={},parentContainer=actor}
    function obj:isValid()return self.count>0 end
    function obj:remove(n)assert(self.count>=n);self.count=self.count-n end
    function obj:moveInto(target)assert(target==inventory);self.parentContainer=actor end
    objects[#objects+1]=obj;return obj
end
local function typeApi(kind)
    return {objectIsInstance=function(obj)return obj and records[obj.recordId]
            and records[obj.recordId].kind==kind end,
        record=function(obj)return records[type(obj)=='string'and obj or obj.recordId]end,
        createRecordDraft=function(data)
            local out=copy(data.template or{})
            for key,value in pairs(data)do if key~='template'then out[key]=value end end
            out.kind=kind;return out
        end}
end
local types={Weapon=typeApi('weapon'),Armor=typeApi('armor'),Clothing=typeApi('clothing'),
    Book=typeApi('book'),Miscellaneous=typeApi('misc'),
    Creature={record=function(id)return{name=id,soulValue=tonumber(id:match('%d+'))}end},
    Item={itemData=function(obj)return obj.data end},
    Player={objectIsInstance=function(value)return value==actor end},
    Actor={objectIsInstance=function(value)return value==actor end,
        inventory=function(value)assert(value==actor);return inventory end,
        activeEffects=function()return{getEffect=function()return{magnitude=0}end}end}}
-- Public OpenMW subtype names and native numbers. Do not reuse weapon TYPE
-- values to stand in for armor slots or classify by a display name/material.
types.Weapon.TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,
    BluntOneHand=3,BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
    MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13}
types.Armor.TYPE={Helmet=0,Cuirass=1,LPauldron=2,RPauldron=3,Greaves=4,Boots=5,
    LGauntlet=6,RGauntlet=7,Shield=8,LBracer=9,RBracer=10}
types.Clothing.TYPE={Shirt=0,Shoes=1,Pants=2,Belt=3,Robe=4,RGlove=5,LGlove=6,
    Skirt=7,Ring=8,Amulet=9}
local I={}
local core={magic={effects={records=effects},enchantments={records=enchants,
        createRecordDraft=function(data)data.kind='enchant';return data end},
    RANGE={Self=0,Touch=1,Target=2},ENCHANTMENT_TYPE={CastOnUse=1,CastOnStrike=2,ConstantEffect=3}},
    l10n=function()return function(key)return key end end,
    getRealTime=function()return 0 end,getSimulationTime=function()return 0 end}
local world={createObject=object,activeActors={},createRecord=function(data)
    serial=serial+1;local rec=copy(data);rec.id='Generated:slot-policy-'..serial
    if rec.kind=='enchant'then enchants[rec.id]=rec else records[rec.id]=rec end
    return rec
end}
package.loaded['openmw.core']=core;package.loaded['openmw.types']=types
package.loaded['openmw.interfaces']=I;package.loaded['openmw.world']=world
local sections={}
package.loaded['openmw.storage']={globalSection=function(name)
    sections[name]=sections[name]or{}
    local data=sections[name]
    return {get=function(_,key)return data[key]end,getCopy=function(_,key)return copy(data[key])end,
        set=function(_,key,value)data[key]=copy(value)end}
end}
package.loaded['scripts.Requiem.debug_log']={print=printResult,enabled=function()return false end}
package.loaded['scripts.Requiem.equipment_stats']={getRequiemValue=function()return nil end}
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.enchantment_catalog')
local activeItems=require('scripts.Requiem.active_item_enchanting')
local staffs=require('scripts.Requiem.staff_enchanting')
local rules=require('scripts.Requiem.enchanting_rules')

-- These expectations reproduce the approved design, independently of its
-- production balance table. Each catalog form must occur exactly once here.
local matrix={}
local function row(keys,slots,clothingOnly)
    local allowed={};for slot in slots:gmatch('%S+')do allowed[slot]=true end
    for key in keys:gmatch('%S+')do
        assert(not matrix[key],'duplicate test expectation '..key)
        matrix[key]={slots=allowed,clothingOnly=clothingOnly==true}
    end
end
row('fortify_health','body legs belt shield ring amulet')
row('fortify_magicka','head body hands ring amulet')
row('fortify_stamina','body legs feet belt shield ring amulet')
row('health_regeneration','body belt ring amulet')
row('magicka_regeneration','head body ring amulet')
row('fatigue_regeneration','body legs feet belt ring amulet')
row('carry_weight','hands legs feet belt ring amulet')
row('all_melee_damage melee_damage axe_damage blunt_damage long_blade_damage short_blade_damage spear_damage',
    'hands belt ring amulet')
row('ranged_damage','head hands ring amulet')
row('hand_to_hand_damage','hands belt ring amulet')
row('bow_draw_speed short_blade_attack_speed','hands ring amulet')
row('one_handed_armor_penetration two_handed_armor_penetration','hands belt ring amulet')
row('stamina_cost_reduction','hands legs belt ring amulet')
row('shield','body hands legs belt shield ring amulet')
row('block','hands belt shield ring amulet')
row('impact_resistance','body legs feet belt shield ring amulet')
row('light_armor_per_piece medium_armor_per_piece heavy_armor_per_piece','body hands belt ring amulet')
row('unarmored_armor','body hands feet belt ring amulet',true)
row('resistfire resistfrost resistshock','body feet shield ring amulet')
row('resistmagicka','body shield ring amulet')
row('resistpoison resistcommondisease resistblightdisease','body legs belt shield ring amulet')
row('movement_speed','feet belt ring amulet')
row('jump_height fall_damage_reduction','feet ring amulet')
row('muffle','feet')
row('visual_detection_reduction','hands feet ring amulet')
row('pickpocket_expertise','hands ring amulet')
row('lockpicking_precision','head hands belt ring amulet')
row('spell_absorption','body shield ring amulet')
row('fire_spell_damage','head body hands ring amulet')
row('spell_cost_reduction','head body ring amulet')
row('spell_cost_reduction_alteration spell_cost_reduction_conjuration spell_cost_reduction_destruction '
    ..'spell_cost_reduction_illusion spell_cost_reduction_mysticism spell_cost_reduction_restoration',
    'head body ring amulet')
row('summon_duration undead_summon_duration daedra_summon_duration','head body belt ring amulet')
row('weapon_charge_cost_reduction','head hands ring amulet')
row('item_almsivi item_divine item_mark item_recall','ring amulet')
row('item_waterwalking item_levitation','feet ring amulet')
row('item_open_novice item_open_apprentice item_detect_enchantment item_telekinesis '
    ..'item_restore_health item_cure_common item_cure_blight','ring amulet')
row('attack_speed','hands ring amulet')
row('item_bound_armor','head')

local cases={
    {kind='armor',type=0,slots={head=true}},
    {kind='armor',type=1,slots={body=true}},
    {kind='armor',type=4,slots={legs=true}},
    {kind='armor',type=5,slots={feet=true}},
    {kind='armor',type=6,slots={hands=true}},
    {kind='armor',type=7,slots={hands=true}},
    {kind='armor',type=8,slots={shield=true}},
    {kind='armor',type=9,slots={hands=true}},
    {kind='armor',type=10,slots={hands=true}},
    {kind='clothing',type=types.Clothing.TYPE.Belt,slots={belt=true}},
    -- Robes cover the union, not merely body. Stamina-cost saving is an actual
    -- legs-only effect in this table and must therefore work on a robe too.
    {kind='clothing',type=types.Clothing.TYPE.Robe,slots={body=true,legs=true}},
    {kind='clothing',type=types.Clothing.TYPE.Shoes,slots={feet=true}},
    {kind='clothing',type=types.Clothing.TYPE.LGlove,slots={hands=true}},
    {kind='clothing',type=types.Clothing.TYPE.RGlove,slots={hands=true}},
    {kind='clothing',type=types.Clothing.TYPE.Ring,slots={ring=true}},
    {kind='clothing',type=types.Clothing.TYPE.Amulet,slots={amulet=true}},
}
local excluded=dofile('tools/fixtures/enchantment_transfer_exclusions.lua').excluded
local function wanted(key,case)
    if excluded[key] then return false end
    local expected=matrix[key]
    if expected.clothingOnly and case.kind~='clothing'then return false end
    for slot in pairs(case.slots)do if expected.slots[slot]then return true end end
    return false
end
local function blank(id,kind,subtype)
    records[id]={id=id,name='Misleading robe ring shield',kind=kind,type=subtype,
        enchantCapacity=600,value=10}
    return object(id)
end
records.gem={id='gem',kind='misc',name='Soul gem'}
local function gem()local obj=object('gem');obj.data.soul='soul600';return obj end
local options={maxSoulPower=600,allowDual=true}
local passiveCount,activeCount,total=0,0,0
for key,expected in pairs(matrix)do
    local def=assert(catalog.get(key),key)
    assert((def.policy=='learnable')==(not excluded[key]),key)
    total=total+1
    if def.ordinaryPassive and key~='attack_speed'then passiveCount=passiveCount+1 end
    if activeItems.get(key)then
        activeCount=activeCount+1
        local marker=activeItems.markerEffect(key)
        effects[marker]={id=marker,hasMagnitude=false,hasDuration=false}
    else
        for _,id in ipairs(def.aliases or{})do
            effects[id]={id=id,hasMagnitude=true,hasDuration=true,allowsEnchanting=false}
        end
    end
    local byKind={armor=false,clothing=false}
    for _,case in ipairs(cases)do
        local right=wanted(key,case)
        byKind[case.kind]=byKind[case.kind]or right
        local rec={type=case.type}
        assert((rules.effectCompatible(key,case.kind,rec)==true)==right,
            key..' recipient '..case.kind..':'..case.type)
        local item=blank('matrix-'..key..'-'..case.kind..case.type,case.kind,case.type)
        assert(rules.canEnchantItem(item),'supported subtype rejected')
        local selected,reason=rules.selectionStatus(item,nil,{key},options)
        assert(selected==right,key..' partial recipient: '..tostring(reason))
        local plan,why=rules.creationPlan(item,gem(),{key},options)
        assert((plan~=nil)==right,key..' full recipient: '..tostring(why))
    end
    for kind,right in pairs(byKind)do
        assert((rules.effectCompatible(key,kind)==true)==right,key..' effect-first '..kind)
    end
    assert(rules.selectionStatus(nil,nil,{key},options)==(not excluded[key]),key..' effect-first selection rejected')
    assert(not rules.effectCompatible(key,'weapon'),key..' weapon leakage')
    assert(not rules.effectCompatible(key,'staff'),key..' staff leakage')
end
assert(passiveCount==55 and activeCount==14 and total==70,'incomplete matrix inventory')
for key,def in pairs(catalog.entries)do
    if def.ordinaryPassive or activeItems.get(key)then
        assert(matrix[key],'catalog form missing from independent approved matrix: '..key)
    end
end

-- A present but unknown/missing subtype must not inherit a partial selection's
-- permissive "some subtype exists" answer. Absent enum members cannot match nil.
for _,kind in ipairs({'armor','clothing'})do
    for _,rec in ipairs({{}, {type=-1}, {type=999}, {type='Ring'}})do
        for key in pairs(matrix)do assert(not rules.effectCompatible(key,kind,rec),
            key..' invalid subtype accepted on '..kind)end
    end
end
local savedRing=types.Clothing.TYPE.Ring;types.Clothing.TYPE.Ring=nil
assert(not rules.effectCompatible('fortify_health','clothing',{}),'nil Ring enum matched nil subtype')
types.Clothing.TYPE.Ring=savedRing
local savedHelmet=types.Armor.TYPE.Helmet;types.Armor.TYPE.Helmet=nil
assert(not rules.effectCompatible('fortify_magicka','armor',{}),'nil Helmet enum matched nil subtype')
types.Armor.TYPE.Helmet=savedHelmet

local forbidden={
    {kind='armor',type=2,reason='pauldron-enchanting-forbidden'},
    {kind='armor',type=3,reason='pauldron-enchanting-forbidden'},
    {kind='clothing',type=types.Clothing.TYPE.Shirt,reason='unsupported-clothing-type'},
    {kind='clothing',type=types.Clothing.TYPE.Pants,reason='unsupported-clothing-type'},
    {kind='clothing',type=types.Clothing.TYPE.Skirt,reason='unsupported-clothing-type'},
}
for index,case in ipairs(forbidden)do
    local item=blank('forbidden-slot-'..index,case.kind,case.type)
    local yes,reason=rules.canEnchantItem(item)
    assert(not yes and reason==case.reason,'global recipient ban changed')
    for key in pairs(matrix)do assert(not rules.effectCompatible(key,case.kind,records[item.recordId]),
        key..' bypassed global subtype ban')end
end
for _,key in ipairs({'fire_damage','frost_damage','shock_damage','damage_magicka','damage_stamina',
    'absorb_magicka','absorb_stamina','soul_trap','turn_undead','banish_daedra','staff_requiem_fireball'})do
    for _,case in ipairs(cases)do
        assert(not rules.effectCompatible(key,case.kind,{type=case.type}),key..' leaked onto apparel')
    end
end
for key,def in pairs(catalog.entries)do
    if def.policy~='learnable'then
        for _,case in ipairs(cases)do
            assert(not rules.effectCompatible(key,case.kind,{type=case.type}),key..' protected form leaked')
        end
    end
end

-- Mixed passives validate both selected rows on the exact item in either order.
local boots=blank('dual-valid-boots','armor',5)
local belt=blank('dual-valid-belt','clothing',types.Clothing.TYPE.Belt)
local robe=blank('union-valid-robe','clothing',types.Clothing.TYPE.Robe)
for _,item in ipairs({boots,belt,robe})do
    assert(rules.selectionStatus(item,nil,{},options),'empty selection rejected a valid base')
end
for _,keys in ipairs({{'jump_height','movement_speed'},{'movement_speed','jump_height'}})do
    assert(rules.selectionStatus(nil,nil,keys,options),'compatible effect-first pair rejected')
    assert(rules.creationPlan(boots,gem(),keys,options),'valid footwear pair rejected')
    local yes,reason=rules.selectionStatus(belt,nil,keys,options)
    assert(not yes and reason=='incompatible-effect','invalid second effect bypassed slot')
end
for _,keys in ipairs({{'muffle','spell_cost_reduction'},{'spell_cost_reduction','muffle'}})do
    local yes,reason=rules.selectionStatus(nil,nil,keys,options)
    assert(not yes and reason=='incompatible-effect','found-only Muffle accepted')
end
assert(rules.selectionStatus(nil,nil,{'jump_height','visual_detection_reduction'},options),
    'effect-first pair lost its shared clothing-shoes recipient')
assert(rules.selectionStatus(nil,nil,{'health_regeneration','carry_weight'},options),
    'effect-first pair failed to consider a robe covering body and legs')
assert(rules.creationPlan(robe,gem(),{'carry_weight'},options),'robe lost legs union')
assert(not rules.creationPlan(blank('same-body-cuirass','armor',1),gem(),
    {'carry_weight'},options),'legs-only effect leaked onto cuirass')
assert(not rules.creationPlan(boots,gem(),{'item_levitation','muffle'},options),
    'active and passive forms became combinable')

local global=dofile('scripts/Requiem/enchanting_global.lua');I.RequiemEnchanting=global.interface
local function commit(item,keys)
    local soul=gem()
    local before=#actor.events
    global.eventHandlers.RequiemEnchantingCreate({actor=actor,item=item,soulGem=soul,
        effectKeys=keys,hasFundamentals=true,maxSoulPower=600,allowDual=true,
        -- Untrusted client hints never override the exact native recipient.
        kind='clothing',sourceType=types.Clothing.TYPE.Ring,slot='ring',compatible=true})
    local result
    for n=before+1,#actor.events do
        if actor.events[n].name=='RequiemEnchantingCreateResult'then result=actor.events[n].data end
    end
    return assert(result,'missing GLOBAL result'),soul
end
for _,case in ipairs({
    {kind='clothing',type=types.Clothing.TYPE.Belt,keys={'movement_speed'},ok=true},
    {kind='clothing',type=types.Clothing.TYPE.Shoes,keys={'jump_height','movement_speed'},ok=true},
    {kind='armor',type=5,keys={'jump_height','movement_speed'},ok=true},
    {kind='clothing',type=types.Clothing.TYPE.Robe,keys={'carry_weight'},ok=true},
    {kind='clothing',type=types.Clothing.TYPE.LGlove,keys={'unarmored_armor'},ok=false},
    {kind='armor',type=6,keys={'attack_speed'},ok=false},
    {kind='clothing',type=types.Clothing.TYPE.Shoes,keys={'item_levitation'},ok=false},
    {kind='armor',type=5,keys={'item_waterwalking'},ok=false},
    {kind='armor',type=0,keys={'movement_speed'},ok=false},
    {kind='armor',type=6,keys={'unarmored_armor'},ok=false},
    {kind='armor',type=5,keys={'item_recall'},ok=false},
    {kind='clothing',type=types.Clothing.TYPE.Belt,keys={'jump_height','movement_speed'},ok=false},
    {kind='armor',type=2,keys={'fortify_health'},ok=false},
    {kind='clothing',type=types.Clothing.TYPE.Shirt,keys={'fortify_health'},ok=false},
    {kind='clothing',type=types.Clothing.TYPE.Ring,keys={'guard_healing'},ok=false},
    {kind='clothing',type=types.Clothing.TYPE.Amulet,keys={'fortify_speech'},ok=false},
})do
    local item=blank('global-recipient-'..serial,case.kind,case.type)
    local result,soul=commit(item,case.keys)
    assert(result.ok==case.ok,'GLOBAL recipient result: '..table.concat(case.keys,',')
        ..' / '..case.kind..':'..case.type..' / '..tostring(result.reason))
    assert(item.count==(case.ok and 0 or 1)and soul.count==(case.ok and 0 or 1),
        'GLOBAL slot rejection consumed an ingredient')
    if case.ok then
        local rec=assert(records[result.resultRecordId])
        assert(rec.kind==case.kind and rec.type==case.type,'created record changed native subtype')
        local ench=assert(enchants[rec.enchant])
        assert(ench.type==(activeItems.get(case.keys[1])and core.magic.ENCHANTMENT_TYPE.CastOnUse
            or core.magic.ENCHANTMENT_TYPE.ConstantEffect),'recipient policy changed trigger')
    end
end
printResult('PASS: independent55 passive+14 active+attack-speed slot matrix;16 exact recipient subtypes; '
    ..'robe union, shoes/belts, missing enums/subtypes, effect-first and mixed selection, protected forms '
    ..'and authoritative GLOBAL commit rejection without ingredient loss')
