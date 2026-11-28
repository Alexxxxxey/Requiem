-- Independent approved expectations, executed by the existing real metadata,
-- LOAD, charge and origin consumer model rather than a second billing model.
local report=print
local shapes={
    tanto={kind='ShortBladeOneHand',material='iron',model='w\\W_Tanto.nif',icon='w\\Tx_Tanto.tga',
        health=500,speed=2.25,reach=1,chopMinDamage=5,chopMaxDamage=6,
        slashMinDamage=5,slashMaxDamage=6,thrustMinDamage=6,thrustMaxDamage=6},
    katana={kind='LongBladeOneHand',material='steel',model='w\\W_N_Katana.nif',icon='w\\Tx_Katana.tga',
        health=1200,speed=1.5,reach=1,chopMinDamage=3,chopMaxDamage=20,
        slashMinDamage=1,slashMaxDamage=18,thrustMinDamage=1,thrustMaxDamage=6},
    mace={kind='BluntOneHand',material='ebony',model='w\\W_mace_ebony.nif',icon='w\\Tx_mace_ebony.tga',
        health=3600,speed=1.2999999523162842,reach=1,chopMinDamage=5,chopMaxDamage=26,
        slashMinDamage=5,slashMaxDamage=26,thrustMinDamage=1,thrustMaxDamage=3},
    spear={kind='SpearTwoWide',material='steel',model='w\\W_spear.nif',icon='w\\Tx_Spear01.tga',
        health=600,speed=1,reach=1.7999999523162842,chopMinDamage=2,chopMaxDamage=5,
        slashMinDamage=2,slashMaxDamage=5,thrustMinDamage=6,thrustMaxDamage=17},
    battleaxe={kind='AxeTwoHand',material='steel',model='w\\W_steel_battleaxe.nif',icon='w\\Tx_steel_battleaxe.tga',
        health=1800,speed=1,reach=1,chopMinDamage=1,chopMaxDamage=36,
        slashMinDamage=1,slashMaxDamage=27,thrustMinDamage=1,thrustMaxDamage=4},
    bow={kind='MarksmanBow',material='steel',model='w\\W_longbow_steel.NIF',icon='w\\tx_longbow_Steel.tga',
        health=600,speed=1,reach=1,chopMinDamage=1,chopMaxDamage=25,
        slashMinDamage=0,slashMaxDamage=1,thrustMinDamage=0,thrustMaxDamage=1},
}
local function binding(id,key,shape,price,nativePrice,weight,max,cost,enchant)
    local source=assert(shapes[shape]);local native={}
    for field,value in pairs(source)do if field~='kind' and field~='material' then native[field]=value end end
    return {id=id,price=price,nativePrice=nativePrice,weight=weight,
        kind=source.kind,material=source.material,nativeFields=native,
        enchant=enchant or 'requiem_'..key..'_en',route='binding',max=max,cost=cost}
end
local cases={
    binding('demon tanto','demon_tanto','tanto',1000,125,4,150,10),
    binding('devil tanto','devil_tanto','tanto',1000,157,4,150,10),
    binding('devil_tanto_tgamg','devil_tanto_anareren','tanto',1000,157,4,150,10),
    binding('fiend tanto','fiend_tanto','tanto',1000,3000,4,150,10),
    binding('demon katana','demon_katana','katana',1500,10000,18,300,20),
    binding('devil katana','devil_katana','katana',1500,253,18,300,20),
    binding('fiend katana','fiend_katana','katana',1500,9000,18,300,20),
    binding('demon mace','demon_mace','mace',3500,10000,25,300,20),
    binding('devil spear','devil_spear','spear',1500,165,14,300,20),
    binding('fiend spear','fiend_spear','spear',1500,3000,14,300,20),
    binding('fiend spear_dae_cursed','fiend_spear_cursed','spear',1500,3000,14,300,20),
    binding('fiend battle axe','fiend_battleaxe','battleaxe',1750,9000,30,300,20),
    binding('demon longbow',nil,'bow',1500,11000,8,300,20,'bound longbow_en'),
    binding('devil longbow',nil,'bow',1500,265,8,300,20,'devil longbow_en'),
    binding('fiend longbow',nil,'bow',1500,9000,8,300,20,'fiend_longbow_en'),
}
cases[3].material='steel'
for _,field in ipairs({'chopMaxDamage','slashMaxDamage','thrustMaxDamage'})do cases[3].nativeFields[field]=9 end
local soulPower=100
local function configureTypes(types)
    types.Miscellaneous={objectIsInstance=function(object)return object and object.kind=='soul' end,
        record=function(object)return {id=object.recordId,name='Soul gem'}end}
    types.Creature={record=function(id)
        if id=='fixture_soul' then return {name='Soul',soulValue=soulPower} end
    end}
end
local context=assert(loadfile('tools/test_reworked_bow_balance.lua'))({
    cases=cases,configureTypes=configureTypes,quiet=true})
local stats,charge,recharge=context.stats,context.charge,context.recharge
local profiles,balance,core=context.profiles,context.balance,context.core
local pricing=require('scripts.Requiem.service_pricing')
local function near(actual,expected,label)
    assert(type(actual)=='number' and math.abs(actual-expected)<1e-7,
        (label or '')..': '..tostring(actual)..' expected '..tostring(expected))
end
local gem={kind='soul',recordId='misc_soulgem_fixture',data={soul='fixture_soul'},
    isValid=function()return true end}
local fullFees={[1000]=50,[1500]=75,[3500]=175,[1750]=88}
local hundredFees={[1000]=33,[1500]=25,[3500]=58,[1750]=29}
local oneUseFees={[1000]=3,[1500]=5,[3500]=12,[1750]=6}
local expected={}
-- Large duration perks must not change item-only fixed-duration markers.
context.I.RequiemPerks.getConjurationStatus=function()
    return {mysticBinding=true,mysticBindingDurationMultiplier=10,durationMultiplier=10}
end
dofile('scripts/Requiem/staff_test_content.lua').engineHandlers.onContentFilesLoaded()
for _,case in ipairs(cases)do
    assert(not expected[case.id]);expected[case.id]=true
    local profile=assert(profiles.byRecord(case.id))
    assert(profile.enchantmentId==case.enchant)
    near(profile.maxCharge,case.max,'authored reserve');near(profile.chargeCost,case.cost,'authored expense')
    near(profile.durationSeconds,60,'item lifetime')
    local marker=assert(context.content.spells.records[profile.boundMarkerSpellId])
    assert(#marker.effects==1 and marker.effects[1].range==core.magic.RANGE.Self)
    near(marker.effects[1].duration,60,'LOAD lifetime despite Mystic Binding')
    local payload=assert(context.content.enchantments.records[case.enchant])
    assert(payload.type==core.magic.ENCHANTMENT_TYPE.CastOnUse and not payload.isAutocalc and #payload.effects==1)
    assert(payload.effects[1].id==profile.markerEffectId,'original elemental shield payload retained')
    near(payload.charge,case.max);near(payload.cost,case.cost)
    for _,pair in ipairs(case.instances)do
        local object,record=pair[1],pair[2]
        assert(profiles.forItem(object)==profile,'transformed source authentication lost')
        for _,input in ipairs({object,record,record.id})do
            local meta=assert(stats.getWeaponStats(input))
            near(stats.getRequiemValue(input),case.price,'canonical price')
            near(pricing.recordValue(input),case.price,'service price origin')
            assert(meta.material==case.material and meta.damageMaterial==case.material and not meta.boundWeapon)
            assert(meta.entry.uniqueWeaponValueOnly and meta.damage==nil
                and meta.entry.weight==nil and meta.entry.uniqueWeaponCategory==nil,'price gave artifact/physical bonuses')
        end
        near(context.tooltipValue(object),case.price,'IE value')
        near(stats.getLogicalWeight(object),case.weight,'logical mass preserved')
        assert(record.type==case.record.type and record.enchant==case.enchant)
        for field,value in pairs(case.nativeFields)do assert(record[field]==value,'native field changed: '..field)end
        near(record.value,case.nativePrice,'native value must remain untouched')

        -- The same native paid pool/rollback owner authenticates all four
        -- original, poison, temper and poison+temper inventory objects.
        object.data.enchantmentCharge=nil
        for _=1,15 do assert(charge.reserve(object))end
        near(object.data.enchantmentCharge,0,'15 uses exhaust the reserve')
        assert(not charge.reserve(object),'empty weapon paid another activation')
        object.data.enchantmentCharge=case.cost-.01
        assert(not charge.reserve(object),'insufficient charge paid activation')
        near(object.data.enchantmentCharge,case.cost-.01,'failed debit changed charge')
        object.data.enchantmentCharge=case.cost+.25
        local receipt=assert(charge.reserve(object))
        near(object.data.enchantmentCharge,.25,'paid partial pool')
        charge.rollback(receipt)
        near(object.data.enchantmentCharge,case.cost+.25,'cancellation exact refund')

        -- Actual self-recharge plan stays soulPower×1, with no crafted-staff
        -- ×10 exception. NPC pricing uses logical value and capped restoration.
        object.data.enchantmentCharge=0;soulPower=100
        local plan=assert(recharge.rechargePlan(object,gem))
        near(plan.rechargeAmount,100,'ordinary soul power multiplier')
        near(plan.resultCharge,100,'self recharge result')
        near(pricing.enchantingRechargeCost(plan),hundredFees[case.price],'NPC partial fee')
        object.data.enchantmentCharge=case.max-case.cost
        plan=assert(recharge.rechargePlan(object,gem))
        near(plan.rechargeAmount,case.cost,'soul restoration capped by missing reserve')
        near(plan.resultCharge,case.max,'capped recharge')
        near(pricing.enchantingRechargeCost(plan),oneUseFees[case.price],'NPC actual amount fee')
        object.data.enchantmentCharge=0;soulPower=10000
        plan=assert(recharge.rechargePlan(object,gem))
        near(plan.rechargeAmount,case.max,'full reserve cap')
        near(pricing.enchantingRechargeCost(plan),fullFees[case.price],'NPC full fee')
        object.data.enchantmentCharge=case.max
        assert(not recharge.rechargePlan(object,gem),'already-full item recharged')
    end
end
assert(#cases==15 and #balance.staffTest.boundWeaponItems==12)
for _,profile in ipairs(balance.staffTest.boundWeaponItems)do assert(expected[profile.recordId],'unexpected external family member')end
for _,id in ipairs({'t_bre_uni_azramace','t_com_steel_battleaxe_demon','t_com_steel_battleaxe_devil',
    't_com_steel_mace_devil','t_com_steel_mace_fiend','t_com_steel_spear_demon'})do
    assert(not profiles.byRecord(id) and not balance.economy.weaponUniqueBalance.overrides[id],
        'external weapon gained family price/charge: '..id)
end
for id,value in pairs({ebony_bow_auriel=12000,bonebiter_bow_unique=1500,longbow_shadows_unique=10000,
    ['shortbow of sanguine sureflight']=2500})do
    near(balance.economy.weaponUniqueBalance.overrides[id].value,value,'other bow price unchanged')
end
report('PASS 15 original Bound items: approved prices/reserves/costs; actual metadata/IE/service values for original+poison+temper chains; native material/shape/mass/damage preserved; LOAD fixed60s; 15 uses/empty/insufficient/refund; soul×1/NPC capped fees; TD/OAAB exclusions and other bows unchanged')
