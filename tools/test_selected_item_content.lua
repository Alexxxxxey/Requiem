-- Actual selected-item LOAD/profile and public IE/MWE adapter helpers.
-- These mocked APIs establish ownership/presentation, not native gameplay.
local report=print
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.channel_item_profiles')
local teachings={['amulet of water walking']='item_waterwalking',
    ['amulet of almsivi intervention']='item_almsivi',['amulet of divine intervention']='item_divine',
    ['amulet of mark']='item_mark',['amulet of recall']='item_recall',
    ['hawkshaw ring']='item_open_novice',mark_ring='item_mark'}
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function compile(source,env)local fn=assert(loadstring(source));setfenv(fn,setmetatable(env,{__index=_G}));return fn()end
local function strings(lang)
    local out={};for key,value in ('\n'..read('l10n/Requiem/'..lang..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not out[key],lang..' duplicate '..key);out[key]=value:gsub('\\n','\n')
    end;return out
end
local expected={
    {'amulet of levitating','levitate_en','requiem_amulet_levitation_en','levitate','requiem_alt_levitation',600,10,.5,5,9},
    {'amulet of water walking','water walking_en','requiem_amulet_waterwalk_en','waterwalking','requiem_alt_water_walking',600,10,.5,5,9},
    {'detect_enchantment_ring','detect enchantment_en','requiem_ring_detect_ench_en','detectenchantment','requiem_detect_enchantment_spell',250,4,.5,2,8},
    {'ring of telekinesis_unique','telekinesis_en','requiem_ring_distant_hand_en','telekinesis','requiem_telekinesis',300,10,.5,5,8},
    {'boots_apostle_unique','weight of the apostle','requiem_boots_apostle_en','levitate','requiem_alt_levitation',1200,10,.5,5,5,'armor'},
    {'boots_apostle_unique_x','weight of the apostle','requiem_boots_apostle_en','levitate','requiem_alt_levitation',1200,10,.5,5,5,'armor'},
    {'dwemer_boots of flying','wild levitate_en','requiem_boots_dwemer_en','levitate','requiem_alt_levitation',300,10,.5,5,5,'armor'},
}
assert(#profiles.all()==24 and #balance.enchantingMvp.amuletPassives.profiles==71)
local releases={
    {'amulet of almsivi intervention','almsivi intervention_en','requiem_amulet_almsivi_en','almsiviintervention','almsivi intervention',40,8},
    {'amulet of divine intervention','divine intervention_en','requiem_amulet_divine_en','divineintervention','divine intervention',40,8},
    {'amulet of mark','mark_en','requiem_amulet_mark_en','mark','mark',90,18},
    {'amulet of recall','recall_en','requiem_amulet_recall_en','recall','recall',90,18},
    {'amulet of ashamanu (unique)',"ashamanu's blessing",'requiem_amulet_ashamanu_en','restorehealth','requiem_item_ashamanu_heal',530,106},
    {'hawkshaw ring',"tevral's hawkshaw_en",'requiem_ring_hawkshaw_en','open','requiem_alt_knock_1',50,10,8,1},
    {"ondusi's key","ondusi's open door_en",'requiem_ring_ondusi_en','open','requiem_alt_knock_1',100,20,8,2},
    {"adusamsi's_ring",'divine intervention_en','requiem_ring_adusamsi_en','divineintervention','divine intervention',40,8,8},
    {'mark_ring','markring_en','requiem_ring_mark_en','mark','mark',90,18,8},
    {'recall_ring','recallring_en','requiem_ring_recall_en','recall','recall',90,18,8},
    {'demon helm','bound gauntlets_en','requiem_helm_demon_en','boundcuirass','requiem_conj_bound_armor',600,120,0,nil,'plain','armor'},
    {'devil helm','devil helm_en','requiem_helm_devil_en','boundcuirass','requiem_conj_bound_armor',600,120,0,nil,'magic','armor'},
    {'fiend helm','fiend_helm_en','requiem_helm_fiend_en','boundcuirass','requiem_conj_bound_armor',600,120,0,nil,'shock','armor'},
    {'demon cephalopod','bound cuirass_en','requiem_helm_demon_ceph_en','boundcuirass','requiem_conj_bound_armor',600,120,0,nil,'plain','armor'},
    {'devil cephalopod helm','devil cephalopod','requiem_helm_devil_ceph_en','boundcuirass','requiem_conj_bound_armor',600,120,0,nil,'absorption','armor'},
    {'demon mole crab','bound boots_en','requiem_helm_demon_crab_en','boundcuirass','requiem_conj_bound_armor',600,120,0,nil,'plain','armor'},
    {'devil mole crab helm','devil mole crab','requiem_helm_devil_crab_en','boundcuirass','requiem_conj_bound_armor',600,120,0,nil,'absorption','armor'},
}
for _,row in ipairs(releases)do if row[10]then teachings[row[1]]='item_bound_armor'end end
local allExpected={};for _,row in ipairs(expected)do allExpected[#allExpected+1]=row end
for _,row in ipairs(releases)do allExpected[#allExpected+1]=row end
local function sourceFixture(index,row)
    if row[1]=='hawkshaw ring'then
        return{id=row[2],type=2,cost=5,charge=25,isAutocalc=true,
            effects={{id='detectkey',range=0,area=0,duration=10,magnitudeMin=10,magnitudeMax=10}}}
    elseif row[1]=="ondusi's key"then
        return{id=row[2],type=2,cost=15,charge=75,isAutocalc=true,
            effects={{id='open',range=1,area=0,duration=1,magnitudeMin=50,magnitudeMax=50}}}
    elseif row[1]=='detect_enchantment_ring'then
        return{id=row[2],type=2,cost=50,charge=250,isAutocalc=true,
            effects={{id='detectenchantment',range=0,area=0,duration=10,magnitudeMin=100,magnitudeMax=100}}}
    elseif row[1]=='ring of telekinesis_unique'then
        return{id=row[2],type=2,cost=6,charge=30,isAutocalc=true,
            effects={{id='telekinesis',range=0,area=0,duration=5,magnitudeMin=25,magnitudeMax=25}}}
    end
    local duration= index==1 and 30 or index==2 and 20 or row[4]=='restorehealth'and 5 or 1
    local magnitude=index==1 and 10 or row[4]=='restorehealth'and 5 or 1
    local effects={{id=row[4],range=0,area=0,duration=duration,magnitudeMin=magnitude,magnitudeMax=magnitude}}
    if row[4]=='restorehealth'then table.insert(effects,1,{id='cureblightdisease',range=0,area=0,duration=1,magnitudeMin=1,magnitudeMax=1})end
    local channel=index<=#expected
    return{id=row[2],type=2,cost=channel and(index==1 and 45 or 3)or row[7],
        charge=channel and(index==1 and 225 or 15)or row[6],isAutocalc=true,effects=effects}
end
local loadedContent
local contentSrc=read('scripts/Requiem/content.lua')
local registerBody=assert(contentSrc:match('(local function registerChannelItems%b().-)\nlocal function onContentFilesLoaded'))
assert(contentSrc:find('    registerChannelItems()\n',1,true))
local runtimeEnchants, clothing={},{ }
local types={Clothing={objectIsInstance=function(item)return item.kind=='clothing'end,
    record=function(item)return clothing[item.recordId]end},
    Armor={TYPE={Boots=5,Helmet=0},objectIsInstance=function(item)return item.kind=='armor'end,
        record=function(item)return clothing[item.recordId]end},
    Item={itemData=function(item)return item.data end}}
local core={magic={RANGE={Self=0,Target=2},ENCHANTMENT_TYPE={CastOnUse=2,ConstantEffect=3,CastOnStrike=1,CastOnce=0},enchantments={records=runtimeEnchants}}}
package.loaded['openmw.types']=types;package.loaded['openmw.core']=core
local function object(id,kind,charge)
    local profile=profiles.byRecord(id)
    return{recordId=id,kind=kind or(profile and profile.sourceKind)or'clothing',count=1,
        isValid=function(self)return not self.invalid end,data={enchantmentCharge=charge}}
end
for _,lang in ipairs({'ru','en'})do
    local text=strings(lang)
    local function localized(key,params)
        return(assert(text[key],key):gsub('{([%w]+)}',function(field)return tostring(assert(params and params[field],field))end))
    end
    local sources={}
    local native={}
    for index,row in ipairs(allExpected)do
        sources[row[2]]=sourceFixture(index,row)
        native[row[4]]={id=row[4],hasMagnitude=true,hasDuration=true,baseCost=7,onSelf=true}
    end
    for key in pairs(require('scripts.Requiem.active_item_enchanting').entries)do
        local def=require('scripts.Requiem.active_item_enchanting').markerDefinition(key)
        native[def.nativeEffectId]=native[def.nativeEffectId]or{id=def.nativeEffectId}
    end
    local sentinel={id='requiem_amulet_health_en',type=3,effects={{id='requiem_max_health',magnitudeMin=25}}}
    sources.requiem_amulet_health_en=sentinel
    local content={magicEffects={records=native},enchantments={TYPE={CastOnUse=2},records=sources},spells={TYPE={Spell=0},records={}},RANGE={Self=0,Target=2}}
    loadedContent=content
    local before={};for key,value in pairs(sources)do before[key]=value end
    local register=compile(registerBody..'\nreturn registerChannelItems', {content=content,LPreferred=localized,balance=balance})
    balance.channelItems.enabled=false
    register() -- Static private selector records must remain defined when disabled.
    balance.channelItems.enabled=true
    for _,row in ipairs(expected)do
        local p=assert(profiles.byRecord(row[1]))
        assert(p.sourceEnchantmentId==row[2]and p.enchantmentId==row[3]and p.nativeEffectId==row[4]and p.spellId==row[5])
        assert(p.castType=='channel'and (p.sourceType or p.sourceClothingType)==row[10]
            and p.maxCharge==row[6]and p.chargePerSecond==row[7])
        assert((row[11]=='armor'and p.sourceKind=='armor'and p.sourceClothingType==nil and p.sourceArmorType==5)
            or(row[11]==nil and p.sourceKind==nil))
        assert(p.chargeInterval==row[8]and p.chargeCost==row[9]and p.effectiveSkill==25)
        assert(p.disenchantable==(teachings[p.recordId]~=nil)
            and p.reason==(teachings[p.recordId]and 'ok'or 'channel-item')
            and p.teaches==teachings[p.recordId])
        assert(sources[row[2]]==before[row[2]]and #sources[row[2]].effects==1 and sources[row[2]].effects[1].id==row[4])
        local enchant=sources[p.enchantmentId];assert(enchant.type==2 and enchant.cost==row[9]and enchant.charge==row[6]and not enchant.isAutocalc)
        assert(#enchant.effects==1 and not enchant.template)
        local e=enchant.effects[1];assert(e.id==p.markerEffectId and e.range==0 and e.area==0 and e.duration==0 and e.magnitudeMin==0 and e.magnitudeMax==0)
        local marker=native[e.id];assert(marker.template==native[row[4]]and marker.school==(row[4]=='detectenchantment'and'mysticism'or'alteration')and marker.baseCost==0)
        assert(not marker.hasMagnitude and not marker.hasDuration and not marker.hasSkill and not marker.hasAttribute and not marker.harmful)
        assert(marker.isAppliedOnce and not marker.nonRecastable and not marker.casterLinked and marker.onSelf and not marker.onTarget and not marker.onTouch)
        assert(not marker.allowsEnchanting and not marker.allowsSpellmaking and marker.name==localized(p.effectNameKey))
        assert(marker.description==localized(p.descriptionKey)..'\n'..localized('ChannelItemChargeDetails',
            {charge=row[6],maxCharge=row[6],rate=row[7],seconds=row[6]/row[7]}))
        assert(e.id~='levitate'and e.id~='waterwalking'and e.id~='reflect')
        runtimeEnchants[p.enchantmentId]=enchant;clothing[p.recordId]={id=p.recordId,type=row[10],enchant=p.enchantmentId}
    end
    for _,row in ipairs(releases)do
        local p=assert(profiles.byRecord(row[1]));assert(p.castType=='release'and p.spellId==row[5]and p.enchantmentId==row[3])
        assert(p.sourceEnchantmentId==row[2]and p.nativeEffectId==row[4])
        assert((row[11]=='armor'and p.sourceKind=='armor'and p.sourceArmorType==0 and p.sourceType==0
            or row[11]==nil and p.sourceClothingType==(row[8]or 9))and p.knockMaxTier==row[9]
            and p.boundArmorBonus==row[10]
            and p.markerRange==(row[9]and'target'or nil))
        assert(p.maxCharge==row[6]and p.chargeCost==row[7]and p.effectiveSkill==25 and p.chargeInterval==nil and p.chargePerSecond==nil)
        local e=sources[p.enchantmentId];assert(e.type==2 and e.cost==row[7]and e.charge==row[6]and #e.effects==1)
        local marker=native[p.markerEffectId];assert(marker and not marker.hasMagnitude and not marker.hasDuration and not marker.harmful)
        assert(marker.school==(row[10]and'conjuration'or row[9]and'alteration'or row[4]=='restorehealth'and'restoration'or'mysticism'))
        assert(e.effects[1].id==p.markerEffectId and e.effects[1].range==(row[9]and 2 or 0)and e.effects[1].magnitudeMin==0)
        assert(marker.onTarget==(row[9]~=nil)and marker.onSelf==(row[9]==nil)and not marker.onTouch)
        assert(e.effects[1].id~='open','native Open must stay inert artwork only')
        local params=profiles.descriptionParams(p)
        if p.spellId==balance.channelItems.ashamanu.spellId then
            assert(params.health==balance.channelItems.ashamanu.health,'item healing text must use its actual shared config')
        end
        assert(marker.description==localized(p.descriptionKey,params)..'\n'..localized('ReleaseItemChargeDetails',{charge=row[6],maxCharge=row[6],cost=row[7],uses=5}))
        if row[10]then
            local cfg=balance.channelItems.boundArmor;local bonus=cfg.bonuses[row[10]]
            assert(params.baseDuration==120 and params.magicResistance==bonus.magicResistance
                and params.spellAbsorption==bonus.spellAbsorption and params.shockResistance==bonus.shockResistance)
            assert(e.effects[1].id~='boundcuirass'and marker.baseCost==0 and not marker.hasMagnitude
                and not marker.hasDuration and not marker.allowsEnchanting and not marker.allowsSpellmaking)
        end
        assert(sources[row[2]]==before[row[2]])
        runtimeEnchants[p.enchantmentId]=e;clothing[p.recordId]={id=p.recordId,type=row[8]or 9,enchant=p.enchantmentId}
    end
    local ash=assert(content.spells.records.requiem_item_ashamanu_heal)
    assert(ash.cost==0 and not ash.starterSpellFlag and ash.alwaysSucceedFlag and #ash.effects==1)
    assert(ash.effects[1].id==profiles.byRecord(releases[5][1]).markerEffectId and ash.effects[1].duration==0)
    assert(sources.requiem_amulet_health_en==sentinel)
    local craftedMarkerCount=0
    for key in pairs(require('scripts.Requiem.active_item_enchanting').entries)do
        craftedMarkerCount=craftedMarkerCount+1
        local def=require('scripts.Requiem.active_item_enchanting').markerDefinition(key)
        local marker=assert(native[def.id])
        assert(#def.id<=31 and marker.template==native[def.nativeEffectId])
        assert(marker.name==localized(def.effectNameKey)
            and marker.description==localized(def.descriptionKey,{health=def.health,baseDuration=balance.channelItems.boundArmor.baseDuration}))
        assert(marker.baseCost==0 and not marker.hasMagnitude and not marker.hasDuration
            and not marker.harmful and not marker.allowsSpellmaking and not marker.allowsEnchanting)
        assert(marker.onTarget==def.target and marker.onSelf==not def.target and not marker.onTouch)
    end
    assert(craftedMarkerCount==14)
    -- All sources preflight before any write: a missing second original must not
    -- partially enroll the first amulet.
    local second=expected[2][2];local original=sources[second];sources[second]=nil
    local first=sources[expected[1][3]];assert(not pcall(register)and sources[expected[1][3]]==first);sources[second]=original
    register()
end
for _,row in ipairs(expected)do
    local p=profiles.byRecord(row[1]);local item=object(row[1])
    assert(profiles.forItem(item)==p and profiles.byRecord(row[1]:upper())==p)
    assert(profiles.descriptionParams(p,item).seconds==row[6]/row[7]and profiles.descriptionParams(p,item).charge==row[6])
    for _,case in ipairs({{row[6],row[6]/row[7]},{row[6]-1,(math.floor((row[6]-1)/row[9]))*row[8]},
        {row[9],row[8]},{row[9]-1,0},{0,0},{-1,0},{row[6]+100,row[6]/row[7]}})do
        item.data.enchantmentCharge=case[1];assert(profiles.descriptionParams(p,item).seconds==case[2])
    end
    item.data.enchantmentCharge=0/0;assert(not profiles.descriptionParams(p,item));item.data.enchantmentCharge=nil
    assert(not profiles.forItem(object(row[1],'weapon')))
    item.count=0;assert(not profiles.forItem(item));item.count=1
    item.invalid=true;assert(not profiles.forItem(item));item.invalid=nil
    local record=clothing[row[1]];record.type=row[10]==8 and 9 or 8;assert(not profiles.forItem(item));record.type=row[10]
    record.enchant=row[2];assert(not profiles.forItem(item));record.enchant=p.enchantmentId
    runtimeEnchants[p.enchantmentId].type=3;assert(not profiles.forItem(item));runtimeEnchants[p.enchantmentId].type=2
    balance.channelItems.enabled=false
    assert(#profiles.all()==0 and not profiles.byRecord(row[1])and not profiles.forItem(item))
    assert(profiles.forItem(item,true)==p,'disabled native-fallback suppression must authenticate declared owned selectors')
    record.enchant=row[2];assert(not profiles.forItem(item,true));record.enchant=p.enchantmentId
    balance.channelItems.enabled=true
end
for _,row in ipairs(releases)do
    local p=profiles.byRecord(row[1]);local item=object(row[1]);assert(profiles.forItem(item)==p)
    local rec=clothing[row[1]];local nativeType=p.sourceType or p.sourceClothingType
    rec.type=nativeType==8 and 9 or 8
    assert(not profiles.forItem(item),'selected release accepted wrong native equipment type');rec.type=nativeType
    assert(not profiles.forItem(object(row[1],row[11]=='armor'and'clothing'or'armor')))
    rec.enchant=row[2];assert(not profiles.forItem(item));rec.enchant=p.enchantmentId
    runtimeEnchants[p.enchantmentId].type=3;assert(not profiles.forItem(item));runtimeEnchants[p.enchantmentId].type=2
    for _,case in ipairs({{row[6],5},{row[6]-1,4},{row[7],1},{row[7]-1,0},{0,0},{-1,0},{row[6]+100,5}})do
        item.data.enchantmentCharge=case[1];local detail=profiles.descriptionParams(p,item)
        assert(detail.uses==case[2]and detail.cost==row[7]and detail.seconds==nil and detail.rate==nil)
    end
    balance.channelItems.enabled=false;assert(not profiles.forItem(item)and profiles.forItem(item,true)==p);balance.channelItems.enabled=true
end
assert(not profiles.forItem(object('amulet of health'))and not profiles.forItem(object('foreign-same-enchantment')))
local policy=require('scripts.Requiem.enchanting_item_overrides')
for _,row in ipairs(expected)do
    local p=profiles.byRecord(row[1]);assert(policy.get(row[1])==p)
    assert(policy.defaultPolicy(row[1],clothing[row[1]]).disenchantable==(teachings[row[1]]~=nil))
end
-- Exact public adapters, including native charge updates, de-duplication and
-- original scroll presentation. No changes to external MWE/IE implementation.
local function find(layout,name)
    if type(layout)~='table'then return end
    if layout.name==name then return layout end
    for _,row in ipairs(layout.content or{})do local got=find(row,name);if got then return got end end
end
local src=read('scripts/Requiem/magic_window_extender_integration.lua')
local helper=assert(src:match('(local function makeChannelScrollTooltipModifier.-)\nlocal function install'))
local template={name='public paragraph'}
local util={vector2=function(x,y)return{x=x,y=y}end}
local function content(rows)
    for _,row in ipairs(rows)do if row.name then rows[row.name]=row end end
    return rows
end
package.loaded['openmw.interfaces']={InventoryExtender={Constants={Colors={GOLD={}}}}}
package.loaded['openmw.ui']={TYPE={Image='Image'},content=content}
package.loaded['openmw.util']=util
local scroll={recordId='foreign_scroll',descriptionKey='foreign-description',spellId='foreign-spell'}
local scrollRules={byRecord=function(id)return id==scroll.recordId and scroll end,descriptionParams=function()return{}end}
local function loc(key,params)
    if key=='ReleaseItemChargeDetails'then return string.format('Charge:%s/%s;cost:%s;uses:%s',params.charge,params.maxCharge,params.cost,params.uses)end
    if key=='ChannelItemChargeDetails'then return string.format('Charge:%s/%s;rate:%s;time:%s',params.charge,params.maxCharge,params.rate,params.seconds)end
    if key=='StaffChannelChargeShort'then return params.cost..'/s'end
    return key
end
local env={channelScrollRules=scrollRules,findNamedLayout=find,l10n=loc,util=util,summonDurationPreview=function()return nil end}
local make=compile(helper..'\nreturn makeChannelScrollTooltipModifier',env)
local callback=make({Templates={BASE={textParagraph=template}},Constants={Colors={DEFAULT={}}}})
local function layout()local inner={};function inner:add(row)table.insert(self,row)end;return{content={{name='tooltip',content=inner}}},inner end
for _,row in ipairs(expected)do
    local item=object(row[1],nil,50);local outer,inner=layout();assert(callback(item,outer)==outer and #inner==1)
    local p=profiles.byRecord(row[1]);local seconds=math.floor(50/row[9])*row[8]
    assert(inner[1].props.text==p.descriptionKey..'\nCharge:50/'..row[6]..';rate:'..row[7]..';time:'..seconds)
    assert(inner[1].template==template and inner[1].props.size.x==320 and inner[1].props.autoSize)
    item.data.enchantmentCharge=row[9]-1;callback(item,outer);assert(#inner==1 and inner[1].props.text:find('time:0',1,true))
end
local outer,inner=layout();assert(callback({recordId=scroll.recordId},outer)==outer and inner[1].props.text=='foreign-description')
outer,inner=layout();assert(callback(object('amulet of health'),outer)==nil and #inner==0)
-- Screenshot067: MWE runs after the IE builder and must replace its fractional
-- caption without changing the live charge, packet cost or remaining uses.
local chargePreview=require('scripts.Requiem.inventory_charge_preview')
local function chargeLayout()
    local bar={name='value',content=content({
        {type='Image',props={resource={},relativeSize=util.vector2(1,1)}},
        {props={text='32.140933990479/40'}},
    })}
    local charge={name='charge',content=content({bar})}
    local rows=content({charge});function rows:add(row)table.insert(self,row);self[row.name]=row end
    local tooltip={name='tooltip',content=rows}
    local padding={name='padding',content=content({tooltip})}
    return{content=content({padding})},charge,rows
end
for _,case in ipairs({{32.140933990479,'32'},{7.49,'7'},{7.5,'8'},{0.49,'0'},{0.5,'1'}})do
    local item=object('amulet of divine intervention',nil,case[1])
    local out,charge,rows=chargeLayout()
    chargePreview.modify(item,out,{current=31,maximum=40,cost=8})
    local originalDescriptionParams=profiles.descriptionParams
    local actualParams
    profiles.descriptionParams=function(profile,current)
        actualParams=originalDescriptionParams(profile,current)
        return actualParams
    end
    assert(callback(item,out)==out)
    profiles.descriptionParams=originalDescriptionParams
    local bar=charge.content.value
    assert(bar.content[3].props.text==case[2]..'/40')
    assert(rows.requiemChannelScroll.props.text:find('Charge:'..case[2]..'/40;cost:8;uses:'..math.floor((case[1]+0.000001)/8),1,true))
    assert(actualParams.charge==case[1]and actualParams.maxCharge==40 and actualParams.cost==8)
    assert(actualParams.uses==math.floor((case[1]+0.000001)/8)and item.data.enchantmentCharge==case[1])
    assert(math.abs(bar.content[1].props.relativeSize.x-case[1]/40)<1e-10)
    assert(math.abs(bar.content[2].props.relativeSize.x-math.min(case[1],8)/40)<1e-10)
    callback(item,out)
    assert(#charge.content.value.content==3,'MWE must retain one cost marker after repeated callbacks')
end
for _,lang in ipairs({'ru','en'})do
    local text=strings(lang)
    local localizedEnv={channelScrollRules=scrollRules,findNamedLayout=find,util=util,
        summonDurationPreview=function()return nil end,l10n=function(key,params)
            return(assert(text[key],key):gsub('{([%w]+)}',function(field)return tostring(assert(params and params[field],field))end))
        end}
    local localizedCallback=compile(helper..'\nreturn makeChannelScrollTooltipModifier',localizedEnv)(
        {Templates={BASE={textParagraph=template}},Constants={Colors={DEFAULT={}}}})
    local item=object('amulet of levitating',nil,32.140933990479)
    local out,charge,rows=chargeLayout()
    localizedCallback(item,out)
    assert(charge.content.value.content[3].props.text=='32 / 600 · 10/'..(lang=='ru'and'с'or's'))
    assert(not rows.requiemChannelScroll.props.text:find('32.140',1,true))
    assert(rows.requiemChannelScroll.props.text:find('32/600',1,true))
    assert(profiles.descriptionParams(profiles.byRecord(item.recordId),item).seconds==3
        and item.data.enchantmentCharge==32.140933990479)
end
-- Actual tracked-list closure: preserve native mod scrolls, exclude books,
-- CE/strike/passive/foreign clothing, and include only live authenticated copies.
local getter
local bookType={record=function(item)return item.record end};types.Book=bookType
local active=object(expected[1][1]);local depleted=object(expected[2][1],nil,0)
local nativeScroll={record={isScroll=true,enchant='foreign_scroll_en'}}
runtimeEnchants.foreign_scroll_en={type=0};runtimeEnchants.ce_en={type=3};runtimeEnchants.strike_en={type=1}
local books={nativeScroll,{record={isScroll=false,enchant='foreign_scroll_en'}},{record={isScroll=true,enchant='ce_en'}},{record={isScroll=true,enchant='strike_en'}}}
local clothes,armors={active,depleted},{}
for _,row in ipairs(releases)do local list=row[11]=='armor'and armors or clothes;list[#list+1]=object(row[1])end
for index=3,#expected do
    local row=expected[index]
    local list=row[11]=='armor'and armors or clothes
    list[#list+1]=object(row[1])
end
clothes[#clothes+1]=object('amulet of health');clothes[#clothes+1]=object('foreign-same-enchantment')
types.Actor={inventory=function()return{getAll=function(_,kind)
    return kind==bookType and books or kind==types.Armor and armors or clothes
end}end}
local tracked=assert(src:match('(local function selectableItems%b().-)\nlocal function install'))
getter=compile(tracked..'\nreturn selectableItems',{types=types,core=core,self={}})
local listed=getter();assert(#listed==25 and listed[1]==nativeScroll and listed[2]==active and listed[3]==depleted)
for index=1,#armors do assert(listed[#listed-#armors+index]==armors[index],'armor selectors must occur once after clothing')end
balance.channelItems.enabled=false;listed=getter();assert(#listed==1 and listed[1]==nativeScroll);balance.channelItems.enabled=true
local ie=read('scripts/Requiem/inventory_extender_integration.lua')
local ieHelper=assert(ie:match('(local function ensureArmorTooltipIntegration.-)\nlocal function makeWeightRenderer'))
local ieCallback;local ieEnv={channelScrollRules=scrollRules,l10n=loc,util=util,
    I={InventoryExtender={registerTooltipModifier=function(_,fn)ieCallback=fn end,Templates={BASE={textParagraph=template}}}},
    findNamed=function(inner,name)for _,row in ipairs(inner)do if row.name==name then return row end end end,
    tooltipInner=function(outer)return outer.inner end,requiemDebugEnabled=function()return false end}
for _,key in ipairs({'patchTemperedTooltipName','patchEquipmentTooltipWeight','patchEquipmentTooltipValue','patchEquipmentTooltipMetadata',
    'patchWeaponPoisonTooltip','patchBlockingReflectionTooltip','patchEquipmentSmithingDebug','stripSunsDuskSectionFromNonFoodIngredient','patchFoodTooltip','patchIngredientTooltipKnowledge'})do
    ieEnv[key]=function(_,current)return current end
end
ieEnv.patchEquipmentEnchantmentDescriptions=function(_,current)return current end
assert(compile(ieHelper..'\nreturn ensureArmorTooltipIntegration',ieEnv)())
for _,row in ipairs(expected)do
    local current={inner={}};local item=object(row[1],nil,45);assert(ieCallback(item,current)==current and #current.inner==1)
    assert(current.inner[1].props.text==profiles.byRecord(row[1]).descriptionKey)
    item.data.enchantmentCharge=20;ieCallback(item,current)
    assert(#current.inner==1 and current.inner[1].props.text==profiles.byRecord(row[1]).descriptionKey)
end
for _,row in ipairs(releases)do
    local p=profiles.byRecord(row[1]);local item=object(row[1],nil,row[6]);local out,rows=layout()
    local text=p.descriptionKey..'\nCharge:'..row[6]..'/'..row[6]..';cost:'..row[7]..';uses:5'
    assert(callback(item,out)==out and #rows==1 and rows[1].props.text==text)
    local current={inner={}};assert(ieCallback(item,current)==current and current.inner[1].props.text==p.descriptionKey)
    item.data.enchantmentCharge=row[7]-1;callback(item,out);ieCallback(item,current)
    assert(#rows==1 and rows[1].props.text:find('uses:0',1,true)and current.inner[1].props.text==p.descriptionKey)
end
local untouched={inner={}};ieCallback(object('amulet of health'),untouched);assert(#untouched.inner==0)
-- Actual current disenchantment rules on authentic source ENCH before and
-- after the actual pure migration. Only authenticated current profiles teach
-- the approved ordinary forms; obsolete native payloads remain unavailable.
local sections={}
package.loaded['openmw.storage']={globalSection=function(name)
    sections[name]=sections[name]or{}
    return{get=function(_,key)return sections[name][key]end,getCopy=function(_,key)return sections[name][key]end}
end}
for _,kind in ipairs({'Weapon','Miscellaneous','Creature'})do
    types[kind]={TYPE={},objectIsInstance=function()return false end,record=function()return nil end}
end
types.Clothing.TYPE={Amulet=9,Ring=8,Robe=4,LGlove=6,RGlove=5}
core.magic.effects={records={}};core.magic.RANGE={Self=0,Touch=1,Target=2}
local catalog=require('scripts.Requiem.enchantment_catalog')
local knownBefore=table.concat(catalog.learnableKeys(),'|')
local rules=require('scripts.Requiem.enchanting_rules')
local nativeRecords={}
for index,row in ipairs(allExpected)do nativeRecords[row[2]]=sourceFixture(index,row)end
local newRecords=core.magic.enchantments.records;core.magic.enchantments.records=nativeRecords
local function auditOriginals()
    for _,row in ipairs(allExpected)do
        local p=policy.overrides[row[1]];local rec=clothing[row[1]];rec.enchant=row[2]
        policy.overrides[row[1]]=nil
        local plan=assert(rules.disenchantPlan(object(row[1])))
        policy.overrides[row[1]]=p;rec.enchant=row[3]
        local unique=row[1]=='ring of telekinesis_unique'or row[1]:find('boots_apostle_unique',1,true)
        local reason=unique and'unique-or-quest-id'or'unsupported-effect'
        assert(not plan.allowed and plan.reason==reason and #plan.teaches==0,row[1]..' old policy changed '..tostring(plan.reason))
    end
end
auditOriginals()
package.loaded['openmw.content']={enchantments={records=nativeRecords},magicEffects={records={}},spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
auditOriginals()
core.magic.enchantments.records=newRecords
for _,row in ipairs(allExpected)do
    local plan=rules.disenchantPlan(object(row[1]))
    local teaching=teachings[row[1]]
    local artifact=row[1]=='boots_apostle_unique'
    local reason=teaching and'nontransferable-effect'or artifact and'unique-or-quest-id'or'channel-item'
    assert(not plan.allowed and plan.reason==reason,row[1]..': '..tostring(plan.reason))
    assert(#plan.teaches==0)
    local profile=profiles.byRecord(row[1])
    local nativeType=profile.sourceType or profile.sourceClothingType
    local id='foreign-owned-'..row[1];clothing[id]={id=id,type=nativeType,enchant=row[3]}
    plan=rules.disenchantPlan(object(id,profile.sourceKind));assert(not plan.allowed and plan.reason=='item-blocked')
    local derived='generated-'..row[1];clothing[derived]={id=derived,type=nativeType,enchant=row[3]}
    sections.RequiemSmithingUpgradeCache.variants={[derived]={originalRecordId=row[1]}}
    plan=rules.disenchantPlan(object(derived,profile.sourceKind));assert(not plan.allowed
        and plan.reason==(teaching and'unsupported-effect'or reason))
    sections.RequiemSmithingUpgradeCache.variants=nil
end
assert(table.concat(catalog.learnableKeys(),'|')==knownBefore,'utility channels must not introduce learning archetypes')
report('PASS: exact24 selected item profiles with authenticated Ring8/Amulet9/ArmorBoots5/ArmorHelmet0; disabled declaration/native fallback guard, actual inert LOAD/RUEN/source preservation, Target Knock and Self utility markers without native gameplay payload, exact7 channel rates/17 release packets; full7 bound armor selectors, dynamic base duration and bonus descriptions,14 crafted markers, IE/MWE charge/tooltips/list and passive exclusion')
