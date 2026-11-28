-- Authored developer TEST prices/charge, not historical Morrowind ENCH facts.
-- Execute canonical metadata, actual LOAD ENCH generation, native charge
-- readers and both existing payment routes; engine APIs remain modeled.
local report=print
local options=...;if type(options)~='table' then options={} end
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_weapon_poison_identity.lua'):match('^(.-)\nlocal upgrade ='))
local run=assert(loadstring(fixture..'\n'..[=[
local function near(a,b,label)
    assert(type(a)=='number' and math.abs(a-b)<1e-7,(label or 'value')..': '..tostring(a)..' ~= '..tostring(b))
end
local balance=require('scripts.Requiem.balance_config')
local staffCfg=balance.staffTest
local strikeCfg=balance.enchantingMvp.bowOnStrike
local sanguine=balance.combat.rangedHandling.sanguineBow
-- Native price/mass are intentionally different from authored logical prices.
-- They expose accidental native fallback and unintended mass changes.
local cases=economyCases or {
    {id=sanguine.recordId,price=2500,nativePrice=80,weight=4,enchant=sanguine.enchantmentId,route='constant',max=0,cost=0},
    {id=strikeCfg.bonebiter.recordId,price=1500,nativePrice=105,weight=2,enchant=strikeCfg.bonebiter.enchantmentId,route='strike',max=300,cost=6},
    {id=strikeCfg.auriel.recordId,price=12000,nativePrice=30000,weight=16,enchant=strikeCfg.auriel.enchantmentId,route='strike',max=1500,cost=25},
    {id=staffCfg.shadowBow.recordId,price=10000,nativePrice=42000,weight=10,enchant=staffCfg.shadowBow.enchantmentId,route='channel',max=600,cost=1},
    {id=staffCfg.demonLongbow.recordId,price=1500,nativePrice=11000,weight=8,enchant=staffCfg.demonLongbow.enchantmentId,route='binding',max=300,cost=20},
    {id=staffCfg.devilLongbow.recordId,price=1500,nativePrice=265,weight=8,enchant=staffCfg.devilLongbow.enchantmentId,route='binding',max=300,cost=20},
    {id=staffCfg.fiendLongbow.recordId,price=1500,nativePrice=9000,weight=8,enchant=staffCfg.fiendLongbow.enchantmentId,route='binding',max=300,cost=20},
}
local types=require('openmw.types')
local core=require('openmw.core')
core.magic.ENCHANTMENT_TYPE={CastOnStrike=1,CastOnUse=2,ConstantEffect=3}
core.magic.RANGE={Self=0,Touch=1,Target=2}
local actor={id='player',isValid=function()return true end}
types.Actor={objectIsInstance=function(o)return o==actor end}
types.Item={itemData=function(o)return o.data end}
local I={RequiemPerks={getEnchantingStatus=function()
    return {fundamentals=true,weaponChargeCostReduction=.4}
end}}
package.loaded['openmw.interfaces']=I
package.loaded['openmw.world']={}
local function object(rec,id)
    local o=item(id or 'instance:'..rec.id,rec.id)
    o.isValid=function()return true end;o.data={};return o
end
if configureEconomyTypes then configureEconomyTypes(types) end
for _,case in ipairs(cases)do
    local fields={weight=case.weight,value=case.nativePrice,enchant=case.enchant}
    for key,value in pairs(case.nativeFields or {})do fields[key]=value end
    case.record=record(case.id,W[case.kind or 'MarksmanBow'],fields)
    case.item=object(case.record)
    local override=assert(balance.economy.weaponUniqueBalance.overrides[case.id])
    near(override.value,case.price,'central price')
end
local profiles=require('scripts.Requiem.staff_profiles')
local spellCatalog=require('scripts.Requiem.spell_catalog')
local templates={restorehealth={id='restorehealth'},demoralizecreature={},demoralizehumanoid={},dispel={}}
for _,def in pairs(balance.pureBonuses.effects)do templates[def.id]={id=def.id}end
for _,p in ipairs(profiles.all())do
    local id=p.markerTemplate or 'firedamage';templates[id]={id=id}
    if p.boundMarkerSpellId then
        local meta=assert(spellCatalog.get(p.spellId));templates[meta.markerEffectId]={id=meta.markerEffectId}
    end
end
local content={magicEffects={records=templates},enchantments={records=core.magic.enchantments.records,TYPE=core.magic.ENCHANTMENT_TYPE},
    spells={records={},TYPE={Spell=0}},RANGE=core.magic.RANGE}
package.loaded['openmw.content']=content
dofile('scripts/Requiem/staff_test_content.lua').engineHandlers.onContentFilesLoaded()
local bowContent=assert(read('scripts/Requiem/content.lua'):match(
    '(local function registerSupernaturalWeaponEffects.-)\nlocal function registerDaedraControlSpells'))
local chunk=assert(loadstring(bowContent..'\nreturn registerSupernaturalWeaponEffects'))
setfenv(chunk,setmetatable({content=content,balance=balance,LPreferred=core.l10n('Requiem')},{__index=_G}))
chunk()()
core.magic.spells=content.spells;core.magic.effects=content.magicEffects
local stats=require('scripts.Requiem.equipment_stats')
local recharge=require('scripts.Requiem.enchanting_rules')
local charge=require('scripts.Requiem.staff_charge')
local bowRules=require('scripts.Requiem.bow_enchantments')
local strike=require('scripts.Requiem.bow_enchantments_global')

-- Actual IE value consumer, without installing an unrelated UI/controller.
local priceBody=assert(read('scripts/Requiem/inventory_extender_integration.lua'):match(
    '(local function resolvedTooltipValue.-)\nlocal function patchEquipmentTooltipValue'))
chunk=assert(loadstring(priceBody..'\nreturn resolvedTooltipValue'))
setfenv(chunk,setmetatable({types=types,equipmentStats=stats,number=function(v,d)return tonumber(v) or d end},{__index=_G}))
local tooltipValue=chunk()
for _,case in ipairs(cases)do
    local poisonItem,poisonRec=isolated('Generated:balance-poison:'..case.id,case.record)
    local temperRec=copy(case.record);temperRec.id='Generated:balance-temper:'..case.id
    records[temperRec.id:lower()]=temperRec
    sections.RequiemSmithingUpgradeCache.variants[temperRec.id:lower()]={originalRecordId=case.id,tier=3,multiplier=1.25}
    local temperItem=object(temperRec)
    local bothItem,bothRec=isolated('Generated:balance-both:'..case.id,temperRec)
    case.instances={{case.item,case.record},{poisonItem,poisonRec},{temperItem,temperRec},{bothItem,bothRec}}
    for _,pair in ipairs(case.instances)do
        pair[1].isValid=function()return true end;pair[1].data={}
        for _,input in ipairs({pair[1],pair[2],pair[2].id})do
            near(stats.getRequiemValue(input),case.price,'actual canonical price '..case.id)
            assert(stats.recordId(input)==case.id,'origin identity drift')
        end
        near(tooltipValue(pair[1]),case.price,'actual tooltip price')
        assert(pair[2].enchant==case.enchant,'derived ENCH lost')
    end
    local ench=assert(content.enchantments.records[case.enchant])
    near(ench.charge,case.max,'actual LOAD max charge');near(ench.cost,case.cost,'actual LOAD base cost')
    assert(not ench.isAutocalc)
    if case.route=='constant' then
        assert(ench.type==core.magic.ENCHANTMENT_TYPE.ConstantEffect and #ench.effects==1)
        assert(not profiles.forItem(case.item) and not charge.isStaff(case.item) and not bowRules.source(case.item))
        for _,raw in ipairs({0,12.5,999})do
            case.item.data.enchantmentCharge=raw
            assert(recharge.rechargeInfo(case.item)==nil and charge.reserve(case.item)==nil)
            assert(strike.release(actor,case.item,.4)==nil)
            near(case.item.data.enchantmentCharge,raw,'constant must never debit')
        end
    else
        assert(ench.type==(case.route=='strike' and core.magic.ENCHANTMENT_TYPE.CastOnStrike
            or core.magic.ENCHANTMENT_TYPE.CastOnUse))
        for _,raw in ipairs({false,0,case.max/2+.25,case.max+100,-10})do
            case.item.data.enchantmentCharge=raw~=false and raw or nil
            local info=assert(recharge.rechargeInfo(case.item))
            local expected=raw==false and case.max or math.max(0,math.min(case.max,raw))
            near(info.currentCharge,expected,'native current clamp');near(info.maxCharge,case.max)
            near(info.missingCharge,case.max-expected)
        end
        if case.route=='strike' then
            assert(not charge.isStaff(case.item))
            for _,reduction in ipairs({0,.4,1,-1})do
                local expected=math.max(strikeCfg.minimumCost,case.cost*(1-math.max(0,math.min(.95,reduction))))
                case.item.data.enchantmentCharge=nil
                assert(strike.release(actor,case.item,reduction))
                near(case.item.data.enchantmentCharge,case.max-expected,'actual strike bill')
                case.item.data.enchantmentCharge=expected
                assert(strike.release(actor,case.item,reduction));near(case.item.data.enchantmentCharge,0,'last paid shot')
                assert(not strike.release(actor,case.item,reduction),'empty strike paid')
                case.item.data.enchantmentCharge=expected-.01
                assert(not strike.release(actor,case.item,reduction),'insufficient strike paid')
                near(case.item.data.enchantmentCharge,expected-.01)
            end
        else
            local p=assert(profiles.forItem(case.item))
            assert(not bowRules.source(case.item),'Self bow entered strike billing')
            case.item.data.enchantmentCharge=nil
            local before=assert(charge.inspect(case.item));near(before.cost,case.cost)
            local receipt=assert(charge.reserve(case.item))
            near(case.item.data.enchantmentCharge,case.max-case.cost,'actual authored staff reserve')
            charge.rollback(receipt);assert(case.item.data.enchantmentCharge==nil,'exact unused/full refund')
            for _=1,case.max/case.cost do assert(charge.reserve(case.item))end
            near(case.item.data.enchantmentCharge,0,'paid uses exhaust native pool')
            assert(not charge.reserve(case.item),'empty staff reserve')
            if case.route=='binding' then
                near(case.max/case.cost,15);near(p.durationSeconds,60)
            else
                near(p.tickSeconds,.5);near(p.chargePerSecond,2)
                near(case.max/case.cost*p.tickSeconds,300,'nominal Shadow paid duration')
            end
        end
    end
end
-- Price-only rows must leave native construction mass untouched; artifact and
-- named-unique mass still comes from the preexisting unique economy rules.
for _,case in ipairs(cases)do if case.route=='binding' or case.route=='constant' then
    near(stats.getLogicalWeight(case.item),case.weight,'value-only mass preservation')
    local entry=assert(stats.getEntry(case.item))
    assert(entry.damage==nil and entry.weight==nil and entry.uniqueWeaponCategory==nil
        and entry.uniqueWeaponProfile==nil,'price-only override changed physical/rarity balance')
end end
return {cases=cases,types=types,core=core,I=I,balance=balance,stats=stats,profiles=profiles,
    recharge=recharge,charge=charge,content=content,record=record,object=object,
    sections=sections,records=records,copy=copy,isolated=isolated,tooltipValue=tooltipValue}
]=]))
setfenv(run,setmetatable({read=read,economyCases=options.cases,
    configureEconomyTypes=options.configureTypes},{__index=_G}))
local ok,result=xpcall(run,debug.traceback);assert(ok,result)
if not options.quiet then
    report('PASS seven reworked bows: central logical prices through actual metadata/origins/IE value consumer; actual LOAD/recharge native current/max; strike discounts/minimum/last-empty bills; authored binding/channel reserves and exact refund; passive Sanguine never charged')
end
return result
