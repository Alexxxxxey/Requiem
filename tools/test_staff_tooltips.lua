-- Real adapter exercised against UI layouts, with read-only engine/API mocks.
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.staffTest
local bowCfg=balance.enchantingMvp.bowOnStrike
local goldbrand=balance.enchantingMvp.weaponOnStrike.goldbrand
local eltonbrand=balance.enchantingMvp.weaponOnStrike.eltonbrand
local razor=balance.enchantingMvp.weaponOnStrike.razor
local molag=assert(balance.enchantingMvp.weaponOnStrike.molagBal)
local scourge=assert(balance.enchantingMvp.weaponOnStrike.scourge)
local chrysamere=assert(cfg.chrysamere)
local bitterMercy=assert(cfg.bitterMercy)
local fleshChannel,luckyBreak=assert(cfg.fleshChannel),assert(cfg.luckyBreak)
local mercyContact=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey.bitterMercy)
local volendrung=assert(balance.combat.impact.artifactWeapons.volendrung)
local hunter=assert(balance.combat.impact.artifactWeapons.hunterspear)
local sunder=assert(balance.combat.impact.artifactWeapons.sunder)
local bipolar=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey.bipolar)
local callbacks,registrations={},{}
local I={}
local hideCharge=false
local showIcons,pinnedIcon=true,false
local lastOriginal,lastOriginalValue
local enchantments={}
for _,profile in ipairs({bowCfg.auriel,bowCfg.bonebiter}) do
    enchantments[profile.enchantmentId]={id=profile.enchantmentId,type=1,isAutocalc=false,
        cost=profile.cost,charge=profile.charge,
        effects=profile==bowCfg.auriel and {} or {{id='native-effect-description'}}}
end
local sanguine=balance.combat.rangedHandling.sanguineBow
enchantments[sanguine.enchantmentId]={type=3,isAutocalc=false,cost=0,charge=0,effects={}}
enchantments.generic_bow={type=1,isAutocalc=false,cost=10,charge=100,
    effects={{id='firedamage',magnitudeMin=10,magnitudeMax=10,duration=1,range=1,area=0}}}
enchantments[molag.enchantmentId]={id=molag.enchantmentId,type=2,isAutocalc=false,
    cost=molag.cost,charge=molag.charge,effects={
        {id='soultrap',range=1,area=0,duration=3,magnitudeMin=1,magnitudeMax=1},
        {id='absorbmagicka',range=1,area=0,duration=1,magnitudeMin=25,magnitudeMax=25},
        {id='absorbfatigue',range=1,area=0,duration=1,magnitudeMin=25,magnitudeMax=25}}}
local function splitPayload(id)
    local visible=assert(enchantments[id])
    local payload={};for key,value in pairs(visible)do payload[key]=value end
    payload.id=id..'_payload';enchantments[payload.id]=payload;visible.effects={}
    return payload
end
splitPayload(molag.enchantmentId)
for _,profile in ipairs({goldbrand,eltonbrand,razor})do
    enchantments[profile.enchantmentId]={id=profile.enchantmentId,type=2,isAutocalc=false,
        cost=profile.cost,charge=profile.charge,effects={}}
end
enchantments[scourge.enchantmentId]={id=scourge.enchantmentId,type=2,isAutocalc=false,
    cost=100,charge=1500,effects={{id=scourge.effectId}}}
enchantments[chrysamere.enchantmentId]={id=chrysamere.enchantmentId,type=2,isAutocalc=false,
    cost=chrysamere.chargeCost,charge=chrysamere.maxCharge,effects={{id=chrysamere.markerEffectId}}}
enchantments[bitterMercy.enchantmentId]={id=bitterMercy.enchantmentId,type=2,isAutocalc=false,
    cost=bitterMercy.chargeCost,charge=bitterMercy.maxCharge,
    effects={{id=bitterMercy.markerEffectId,range=0,area=0,duration=0}}}
enchantments[bitterMercy.enchantmentId..'_payload']={id=bitterMercy.enchantmentId..'_payload',
    type=2,isAutocalc=false,cost=mercyContact.cost,charge=mercyContact.charge,
    effects={{id='shockdamage',range=1,area=0,duration=1,magnitudeMin=30,magnitudeMax=30}}}
for _,profile in ipairs(cfg.boundWeaponItems)do
    enchantments[profile.enchantmentId]={id=profile.enchantmentId,type=2,isAutocalc=false,
        cost=profile.chargeCost,charge=profile.maxCharge,effects={{id=profile.markerEffectId}}}
end
enchantments[bipolar.enchantmentId]={id=bipolar.enchantmentId,type=2,isAutocalc=false,cost=10,charge=1000,effects={}}
enchantments[bipolar.enchantmentId..'_payload']={id=bipolar.enchantmentId..'_payload',type=2,
    isAutocalc=false,cost=10,charge=1000,effects={}}
for _,profile in ipairs({fleshChannel,luckyBreak})do
    enchantments[profile.enchantmentId]={id=profile.enchantmentId,type=2,isAutocalc=false,
        cost=profile.chargeCost,charge=profile.maxCharge,
        effects={{id=profile.markerEffectId,range=0,area=0,duration=0}}}
end
local function content(rows)
    for _,row in ipairs(rows) do if row.name then rows[row.name]=row end end
    return rows
end
package.loaded['openmw.core']={magic={RANGE={Self=0,Touch=1,Target=2},
    effects={records={damageattribute={name='Damage Attribute',icon='attribute.dds',baseCost=10.25,hasMagnitude=true,hasDuration=true,isAppliedOnce=false},
        soultrap={name='Soultrap',icon='soultrap.dds',hasMagnitude=false,hasDuration=true},
        absorbmagicka={name='Absorb Magicka',icon='magicka.dds',hasMagnitude=true,hasDuration=true},
        absorbfatigue={name='Absorb Fatigue',icon='fatigue.dds',hasMagnitude=true,hasDuration=true},
        firedamage={name='Fire Damage',icon='fire.dds',hasMagnitude=true,hasDuration=true},
        shockdamage={name='Shock Damage',icon='shock.dds',baseCost=4.375,hasMagnitude=true,hasDuration=true,isAppliedOnce=false},
        [bitterMercy.markerEffectId]={name='Bitter Mercy Mirror',icon='mirror.dds',hasMagnitude=false,hasDuration=false},
        damagehealth={name='Damage Health',icon='health.dds',baseCost=10.25,hasMagnitude=true,hasDuration=true,isAppliedOnce=false},
        damagemagicka={name='Damage Magicka',icon='damage-magicka.dds',hasMagnitude=true,hasDuration=true},
        resistmagicka={name='Resist Magicka',icon='resist-magicka.dds',hasMagnitude=true,hasDuration=false},
        paralyze={name='Paralyze',icon='paralyze.dds',hasMagnitude=false,hasDuration=true}}},
    ENCHANTMENT_TYPE={CastOnUse=2,CastOnStrike=1,ConstantEffect=3},
    enchantments={records=enchantments}},
getGMST=function(key)return assert(({fEffectCostMult=1,iMagicItemChargeStrike=3,iMagicItemChargeUse=5})[key],key)end,
sendGlobalEvent=function()error('read-only tooltip sent a payment event')end,
l10n=function()return function(key,params)
    if key=='EquipmentEnchantMagnitude'then return params.effect..' '..params.value end
    if key=='EquipmentEnchantDuration'then return params.effect..', '..params.duration..' s' end
    if key=='EquipmentEnchantRate'then return params.value..'/s' end
    if key=='EquipmentEnchantArea'then return params.effect..', '..params.area..' ft radius' end
    if key=='EquipmentEnchantOnSelf'then return params.effect..' (on wielder)' end
    if key=='StaffChannelChargePerSecond' then return params.cost..' charge/s' end
    if key=='StaffChannelChargeShort' then return params.cost..'/s' end
    if key=='StaffFireballBaseChargeCost' then return 'Base '..params.cost end
    if key=='BowChargeCost' then return params.cost..' per arrow' end
    if key=='WeaponHitChargeCost' then return params.cost..' per hit' end
    if key=='ScourgeChargeCost' then return params.useCost..' per summon; '..params.hitCost..' per Daedra hit' end
    if key=='ScourgeChargeCostShort' then return params.useCost..' use/'..params.hitCost..' hit' end
    if key=='WeaponChannelHitChargeCost' then return params.channelCost..' charge/s; '..params.hitCost..' per hit' end
    if key=='WeaponChannelHitChargeCostShort' then return params.channelCost..'/s channel/'..params.hitCost..' hit' end
    if key=='ScourgeEnchantDescription' then return params.damage..' pure Daedra damage; Dremora '..params.duration..'s' end
    if key=='ChrysamereEnchantDescription' then return params.fireResistance..'% fire; '..params.power..' WP; '
        ..params.healing..' HP/s while held' end
    if key=='BitterMercyEnchantDescription' then
        assert(params.healing==nil and params.fireResistance==nil,'Mercy acquired unrelated passive/healing')
        return params.damage..' shock; '..params.power..' WP while held'
    end
    if key=='BipolarEnchantDescription' then
        return params.power..' Fear then immediate Courage '..params.courageDuration..'s on victim'
    end
    if key=='SuldreniEnchantDescription' then
        assert(params.fearDuration==nil and params.courageDuration==nil,'Frenzy inherited the paired Fear/Courage description')
        return params.power..' Frenzy for '..params.frenzyDuration..'s'
    end
    if key=='StaffFleshChannelDescription' then return 'Bonewalker base '..params.duration..'s; ordinary summon perks' end
    if key=='StaffLuckyBreakDescription' then return 'One self heal; base '..params.healing..'; ordinary healing perks' end
    if key=='HunterSpearImpactDescription' or key=='SunderImpactDescription' then
        assert(params.immunity==nil,'physical artifact retained post-recovery immunity text')
        return params.staggerBonus..'% stagger; '..params.knockdownBonus..'% knockdown; '
            ..params.duration..'s'
    end
    if key=='BoundWeaponEnchantDescription' then return params.effect..' for '..params.duration..'s' end
    if key=='GoldbrandEnchantDescription' then return params.damage..' fire on hit' end
    if key=='MehrunesRazorEnchantDescription' then return params.chance..'%: '..params.damage..' irresistible health' end
    if key=='MolagBalEnchantDescription' then
        return params.duration..'s Soultrap; '..params.magicka..' Magicka; '..params.fatigue..' Fatigue / '..params.absorbDuration..'s'
    end
    if key=='VolendrungImpactDescription' then
        assert(params.chance==nil and params.cooldown==nil,'physical description retained RNG/attempt cooldown parameters')
        assert(params.immunity==nil,'physical description retained post-recovery immunity text')
        return params.staggerBonus..'% impact; power knockdown / '
            ..params.duration..'s'
    end
    if key=='StaffFireballCharge' then return params.current..' / '..params.maximum end
    if key=='MagicWindowSummonDurationLabel' then return 'Duration' end
    if key=='MagicWindowSecondsShort' then return params.seconds..' s' end
    return key
end end}
package.loaded['openmw.types']={Weapon={TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,
    BluntOneHand=3,BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
    MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13},
    objectIsInstance=function(item)return item.weapon end,
    record=function(item)
        -- Fixture records are declared throughout this UI suite. Complete each
        -- raw private selector as the final LOAD owner does before native use.
        local held=enchantments[item.enchant]
        local payload=item.enchant and enchantments[item.enchant..'_payload']
        if held and payload and #held.effects==0 then
            local display=require('scripts.Requiem.equipment_display_effects')
            held.effects=display.contactEffects(payload.effects)
            for _,extra in ipairs(require('scripts.Requiem.item_passive_summaries').extras(item.originalRecordId or item.recordId))do
                held.effects[#held.effects+1]=display.descriptionEffect(extra.key)
            end
        end
        return {id=item.recordId or 'ordinary',type=item.weaponType or 5,enchant=item.enchant}
    end},
    Item={itemData=function()error('read-only tooltip attempted a charge transaction')end},
    Actor={objectIsInstance=function(actor)return actor==package.loaded['openmw.self'] end,
        activeEffects=function()return {} end}}
package.loaded['openmw.interfaces']=I
local storageSections={RequiemBoundWeaponRecords={records={}},RequiemEnchantingOrigins={origins={},kinds={},payloads={},enchantments={}}}
package.loaded['openmw.storage']={globalSection=function(name)
    local data=assert(storageSections[name],name)
    return {get=function(_,key)return data[key]end,getCopy=function(_,key)return data[key]end}
end}
package.loaded['scripts.Requiem.smithing_upgrade_cache']={originalRecordId=function(item)
    return item.originalRecordId or item.recordId
end}
package.loaded['openmw.ui']={content=content,TYPE={Flex='Flex'},ALIGNMENT={Start='Start'}}
package.loaded['openmw.util']={vector2=function(x,y)return {x=x,y=y}end}
package.loaded['scripts.Requiem.enchanting_rules']={rechargeInfo=function(item)
    assert(not item.physicalArtifact,'physical artifact queried charge/payment metadata')
    assert(not item.projectile,'single-use projectile queried owned charge/payment metadata')
    if item.unavailable then return nil end
    local maximum=enchantments[item.enchant] and enchantments[item.enchant].charge or cfg.maxCharge
    if enchantments[item.enchant] and enchantments[item.enchant].isAutocalc then
        local _,capacity=require('scripts.Requiem.bow_enchantments').values(enchantments[item.enchant])
        maximum=capacity
    end
    return {currentCharge=item.charge==nil and maximum or item.charge,maxCharge=maximum}
end}
-- Identity/origin resolution is exercised by the actual Impact model suite.
-- This presentation fixture models only its public profile result.
local artifactQueries={}
package.loaded['scripts.Requiem.impact_model']={artifactItemProfile=function(item)
    artifactQueries[#artifactQueries+1]=item
    if item.physicalArtifact=='hunterspear' then return hunter,'hunterspear' end
    if item.physicalArtifact then return volendrung,'volendrung' end
    if item.impactArtifact=='sunder' then return sunder,'sunder' end
end}
-- Keep the existing broad charge/source/MWE suite independent of prose
-- rendering. Its inventory wrapper calls are inspected below, followed by
-- end-to-end cases using the real presentation module and public IE helpers.
local presentationCalls, passivePresentationCalls = {}, {}
package.loaded['scripts.Requiem.inventory_enchantment_presentation']={
    modify=function(item,view,options)
        presentationCalls[#presentationCalls+1]={item=item,view=view,options=options}
        return view
    end,
    effectRow=function(name,effect,constant)
        passivePresentationCalls[#passivePresentationCalls+1]={name=name,effect=effect,constant=constant}
        return nil -- Existing shared row remains available for charge assertions.
    end,
}
local adapter=dofile('scripts/Requiem/staff_test_tooltips.lua')
assert(adapter.modify==nil and adapter.install==nil,'PLAYER script exposes unsupported top-level sections')
local install=adapter.engineHandlers.onUpdate
adapter.engineHandlers.onUpdate() -- Optional interfaces can arrive later.
local templates={BASE={textNormal={},textParagraph={}}}
local function formatPayload(effect,constant)
    assert(type(constant)=='boolean')
    return (constant and 'constant|' or '')..table.concat({effect.id,tostring(effect.magnitudeMin or '-'),tostring(effect.magnitudeMax or '-'),
        tostring(effect.duration or '-'),tostring(effect.range or '-'),effect.affectedAttribute or effect.affectedSkill or '-'},'|')
end
I.InventoryExtender={Templates=templates,Helpers={createSpellEffectString=formatPayload},registerTooltipModifier=function(id,fn)
    registrations.inventory=(registrations.inventory or 0)+1;callbacks.inventory=fn
end}
install();install();assert(registrations.inventory==1)
I.MagicWindow={Templates=templates,Constants={TooltipType={MAGIC_ITEM='item'}},
    Tooltips={registerModifier=function(kind,id,fn)
        assert(kind=='item');registrations.magic=(registrations.magic or 0)+1;callbacks.magic=fn
    end},LineBuilders={MAGIC_ITEM=function(item,editMode)
        lastOriginal={item=item,editMode=editMode,value=function()return {string=hideCharge and '' or ' WRONG/600'}end,
            icon=function()
                if not showIcons then return pinnedIcon and 'pinned.dds' or nil end
                local enchant=enchantments[item.enchant]
                if enchant and #enchant.effects==0 then return enchant.effects[1].effect.icon end
                return 'native.dds'
            end,
            onClick=function()return item end,tooltip=function()return 'native-tooltip' end}
        lastOriginalValue=lastOriginal.value
        return lastOriginal
    end},overrideLineBuilder=function(kind,fn)
        assert(kind=='MAGIC_ITEM');I.MagicWindow.LineBuilders[kind]=fn
        registrations.line=(registrations.line or 0)+1
    end}
install();install();assert(registrations.magic==1)
assert(registrations.line==1)
local function layout()
    return {content={padding={content={tooltip={content=content({
        {name='header'},{name='castType'},{name='effects'},{name='charge'},
        {name='castCost',props={text='vanilla wrong skill cost'}},
    })}}}}}
end
local staff={weapon=true,enchant=cfg.enchantmentId,isValid=function()return true end}
local ordinary={weapon=true,enchant='ordinary',isValid=staff.isValid}
local otherLine=I.MagicWindow.LineBuilders.MAGIC_ITEM(ordinary,true)
assert(otherLine==lastOriginal and otherLine.value().string==' WRONG/600' and otherLine.editMode)
local staffLine=I.MagicWindow.LineBuilders.MAGIC_ITEM(staff,false)
assert(staffLine.value().string==' 60/600')
assert(staffLine.onClick()==staff and staffLine.tooltip()=='native-tooltip','original row behavior lost')
hideCharge=true;assert(staffLine.value().string=='','MWE hidden-value setting ignored');hideCharge=false
local untouched=layout();local before=untouched.content.padding.content.tooltip.content
assert(callbacks.inventory(ordinary,untouched)==untouched)
assert(untouched.content.padding.content.tooltip.content==before,'unrelated item layout changed')
local view=layout();callbacks.inventory(staff,view)
local rows=view.content.padding.content.tooltip.content
assert(rows.effects and rows.charge and rows.castType,'native ENCH/charge presentation lost')
assert(not rows.castCost and rows.requiemStaffBaseCharge.props.text=='Base 60')
assert(rows.requiemStaffCharge.props.text=='600 / 600','unused nil charge is full')
-- MWE adds its own cost after the IE modifier; remove it without duplicating rows.
rows[#rows+1]={name='cost',props={text='second native cost'}}
staff.charge=480.5;callbacks.magic(staff,view)
assert(staffLine.value().string==' 60/481','magic-item row charge must be current and integer-rounded')
rows=view.content.padding.content.tooltip.content
assert(not rows.cost and rows.requiemStaffCharge.props.text=='481 / 600')
assert(#rows==7,'reused tooltip duplicated prototype rows')
staff.charge=0;callbacks.inventory(staff,view)
assert(view.content.padding.content.tooltip.content.requiemStaffCharge.props.text=='0 / 600')
local channel={weapon=true,enchant=cfg.stream.enchantmentId,isValid=staff.isValid,charge=597}
local channelLine=I.MagicWindow.LineBuilders.MAGIC_ITEM(channel,false)
assert(channelLine.value().string==' 30/s/597','channel must display sustained cost, not cost per interval')
local channelView=layout();callbacks.inventory(channel,channelView)
local channelRows=channelView.content.padding.content.tooltip.content
assert(channelRows.requiemStaffBaseCharge.props.text=='30 charge/s')
assert(channelRows.requiemStaffDescription.props.text=='StaffFiresparksEnchantDescription')
assert(channelRows.effects and channelRows.charge and channelRows.castType)
local healing={weapon=true,enchant=cfg.healing.enchantmentId,isValid=staff.isValid,charge=560}
assert(I.MagicWindow.LineBuilders.MAGIC_ITEM(healing,false).value().string==' 40/560')
local healView=layout();callbacks.inventory(healing,healView)
local healRows=healView.content.padding.content.tooltip.content
assert(healRows.requiemStaffBaseCharge.props.text=='Base 40')
assert(healRows.requiemStaffDescription.props.text=='StaffHealingEnchantDescription')
assert(healRows.effects and healRows.charge and healRows.castType)
local invalid={weapon=true,enchant=cfg.enchantmentId,isValid=function()return false end}
assert(callbacks.inventory(invalid,untouched)==untouched)
assert(callbacks.inventory(staff,{})~=nil,'missing optional UI shape must be harmless')
print('staff tooltip API registration, native rows, base cost, charge and isolation tests passed')

-- Actual bow helper, used by GLOBAL release and this read-only adapter.
local bows=require('scripts.Requiem.bow_enchantments')
local aurielEnchant=enchantments[bowCfg.auriel.enchantmentId]
local boneEnchant=enchantments[bowCfg.bonebiter.enchantmentId]
local function equal(a,b)assert(math.abs(a-b)<0.000001,tostring(a)..' ~= '..tostring(b))end
equal(bows.shotCost(aurielEnchant,0),25)
equal(bows.shotCost(aurielEnchant,.4),15)
equal(bows.shotCost(boneEnchant,0),6)
equal(bows.shotCost(boneEnchant,.4),3.6)
equal(bows.shotCost(aurielEnchant,-1),25)
equal(bows.shotCost(aurielEnchant,1),1.25) -- Existing 95% reduction cap.
equal(bows.shotCost(boneEnchant,1),1) -- Existing minimum charge cost.
equal(bows.shotCost(aurielEnchant,'0.4'),15)
equal(bows.shotCost(aurielEnchant,nil),25)

local status={fundamentals=true,weaponChargeCostReduction=.4}
I.RequiemPerks={getEnchantingStatus=function()return status end}
local function bow(profile)
    return {recordId=profile.recordId,weapon=true,weaponType=9,enchant=profile.enchantmentId,isValid=staff.isValid}
end
local auriel,bone=bow(bowCfg.auriel),bow(bowCfg.bonebiter)
local aurielLine=I.MagicWindow.LineBuilders.MAGIC_ITEM(auriel,true)
assert(aurielLine.value().string==' 15/1500')
assert(aurielLine.onClick()==auriel and aurielLine.tooltip()=='native-tooltip' and aurielLine.editMode,
    'bow row changed native callbacks or edit mode')
hideCharge=true;assert(aurielLine.value().string=='');hideCharge=false
local bowView=layout();local native=bowView.content.padding.content.tooltip.content
local effectRow,castTypeRow,chargeRow=native.effects,native.castType,native.charge
callbacks.inventory(auriel,bowView)
local bowRows=bowView.content.padding.content.tooltip.content
assert(bowRows.requiemBowChargeCost.props.text=='15 per arrow','Auriel must quote actual perk-adjusted cost')
assert(bowRows.requiemStaffCharge.props.text=='1500 / 1500')
assert(not bowRows.castCost and not bowRows.cost and not bowRows.requiemStaffBaseCharge)
assert(not bowRows.requiemStaffDescription,'CastOnStrike bow must not claim Weapon Casting activation')
assert(bowRows.effects==effectRow and bowRows.castType==castTypeRow and bowRows.charge==chargeRow,
    'native bow effect/type/charge descriptions changed')
assert(#bowRows==6)
bowRows[#bowRows+1]={name='cost',props={text='wrong native Enchant skill cost'}}
auriel.charge=1234.5;callbacks.magic(auriel,bowView)
bowRows=bowView.content.padding.content.tooltip.content
assert(#bowRows==6 and not bowRows.cost and bowRows.requiemStaffCharge.props.text=='1235 / 1500',
    'reused bow tooltip duplicated rows or retained native cost')
assert(aurielLine.value().string==' 15/1235')

-- A reused layout must also clear the previous staff-only activation description.
callbacks.inventory(bone,healView)
local boneRows=healView.content.padding.content.tooltip.content
assert(boneRows.requiemBowChargeCost.props.text=='3.6 per arrow')
assert(boneRows.requiemStaffCharge.props.text=='300 / 300' and not boneRows.requiemStaffDescription)
assert(I.MagicWindow.LineBuilders.MAGIC_ITEM(bone,false).value().string==' 3.6/300')
status={fundamentals=false,weaponChargeCostReduction=.4}
callbacks.magic(bone,healView)
assert(healView.content.padding.content.tooltip.content.requiemBowChargeCost.props.text=='6 per arrow',
    'reduction without Fundamentals must be ignored')
assert(aurielLine.value().string==' 25/1235','live perk removal left a stale line quote')
I.RequiemPerks={getEnchantingStatus=function()error('optional perk interface failed')end}
assert(I.MagicWindow.LineBuilders.MAGIC_ITEM(bone,false).value().string==' 6/300')
I.RequiemPerks={getEnchantingStatus=function()return 'invalid status' end}
callbacks.magic(bone,healView)
assert(healView.content.padding.content.tooltip.content.requiemBowChargeCost.props.text=='6 per arrow')
I.RequiemPerks=nil
assert(aurielLine.value().string==' 25/1235')

-- The branch is generic for authored/player-created CastOnStrike bows.
I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=true,weaponChargeCostReduction=.4}end}
local generic={recordId='generated-other-bow',weapon=true,weaponType=9,enchant='generic_bow',isValid=staff.isValid,charge=40}
local genericView=layout();callbacks.inventory(generic,genericView)
assert(genericView.content.padding.content.tooltip.content.requiemBowChargeCost.props.text=='6 per arrow')
assert(genericView.content.padding.content.tooltip.content.requiemStaffCharge.props.text=='40 / 100')
local passive={recordId=sanguine.recordId,weapon=true,weaponType=9,enchant=sanguine.enchantmentId,isValid=staff.isValid}
local passiveView=layout();local passiveRows=passiveView.content.padding.content.tooltip.content
callbacks.inventory(passive,passiveView)
assert(passiveView.content.padding.content.tooltip.content==passiveRows,'constant Sanguine gained a shot charge')
local passiveLine=I.MagicWindow.LineBuilders.MAGIC_ITEM(passive,false)
assert(passiveLine==lastOriginal and passiveLine.value().string==' WRONG/600')
assert(staffLine.value().string==' 60/0','bow perk quote changed existing staff base-cost behavior')
bone.unavailable=true;assert(callbacks.inventory(bone,{})~=nil)
for _,lang in ipairs({'ru','en'})do
    local file=assert(io.open('l10n/Requiem/'..lang..'.yaml'));local text=file:read('*a');file:close()
    assert(text:find('\nBowChargeCost:',1,true),lang..' missing per-arrow charge label')
end
print('bow tooltip shared cost, 25->15/6->3.6, Fundamentals/optional API guards, native rows, reused/hidden layouts and passive isolation passed')

-- Exact owned melee selectors quote the same paid-hit helper without enrolling
-- native CastOnUse weapons into the staff/middle-mouse casting profiles.
local sword={recordId=goldbrand.recordId,weapon=true,weaponType=1,enchant=goldbrand.enchantmentId,isValid=staff.isValid}
local swordView=layout()
local swordNative=swordView.content.padding.content.tooltip.content
local nativeCastType=swordNative.castType
nativeCastType.props={text='native on use',other='preserved'}
nativeCastType.extra='native row field'
local swordEffects,swordCharge=swordNative.effects,swordNative.charge
local swordLine=I.MagicWindow.LineBuilders.MAGIC_ITEM(sword,true)
assert(swordLine==lastOriginal and swordLine.editMode and swordLine.onClick()==sword
    and swordLine.tooltip()=='native-tooltip','owned melee changed native row callbacks')
assert(swordLine.value().string==' 6/1000')
hideCharge=true;assert(swordLine.value().string=='');hideCharge=false
callbacks.inventory(sword,swordView)
local swordRows=swordView.content.padding.content.tooltip.content
assert(swordRows.requiemMeleeChargeCost.props.text=='6 per hit')
assert(swordRows.requiemStaffCharge.props.text=='1000 / 1000')
assert(swordRows.requiemMeleeDescription.props.text=='30 fire on hit')
assert(not swordRows.requiemBowChargeCost and not swordRows.requiemStaffBaseCharge
    and not swordRows.requiemStaffDescription and not swordRows.castCost and not swordRows.cost)
assert(swordRows.effects==swordEffects and swordRows.charge==swordCharge,'native marker/charge rows lost')
assert(swordRows.castType~=nativeCastType and swordRows.castType.props.text=='WeaponStrikeTrigger')
assert(swordRows.castType.extra=='native row field' and swordRows.castType.props.other=='preserved')
assert(nativeCastType.props.text=='native on use','adapter mutated the dependency cast-type row')
local swordCount=#swordRows
swordRows[#swordRows+1]={name='cost',props={text='wrong native use cost'}}
sword.charge=984;callbacks.magic(sword,swordView)
swordRows=swordView.content.padding.content.tooltip.content
assert(#swordRows==swordCount and not swordRows.cost and swordLine.value().string==' 6/984')
assert(swordRows.requiemStaffCharge.props.text=='984 / 1000')
I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=false,weaponChargeCostReduction=.4}end}
callbacks.inventory(sword,swordView)
assert(swordView.content.padding.content.tooltip.content.requiemMeleeChargeCost.props.text=='10 per hit')
assert(swordLine.value().string==' 10/984')
I.RequiemPerks={getEnchantingStatus=function()error('optional perks unavailable')end}
assert(swordLine.value().string==' 10/984')
I.RequiemPerks=nil
sword.charge=0;assert(swordLine.value().string==' 10/0')

local derivative={recordId='generated-goldbrand',originalRecordId=goldbrand.recordId,
    weapon=true,weaponType=1,enchant=goldbrand.enchantmentId,isValid=staff.isValid}
local derivativeView=layout();callbacks.inventory(derivative,derivativeView)
assert(derivativeView.content.padding.content.tooltip.content.requiemMeleeChargeCost.props.text=='10 per hit')
for _,item in ipairs({
    {recordId='foreign-sword',weapon=true,weaponType=1,enchant=goldbrand.enchantmentId,isValid=staff.isValid},
    {recordId=goldbrand.recordId..'_x',weapon=true,weaponType=1,enchant=goldbrand.enchantmentId,isValid=staff.isValid},
    {recordId=goldbrand.recordId,weapon=true,weaponType=1,enchant='ordinary',isValid=staff.isValid},
}) do
    local view=layout();local before=view.content.padding.content.tooltip.content
    callbacks.inventory(item,view)
    assert(view.content.padding.content.tooltip.content==before,'unowned source gained melee tooltip')
    local line=I.MagicWindow.LineBuilders.MAGIC_ITEM(item,false)
    assert(line==lastOriginal and line.value().string==' WRONG/600','unowned source gained melee row quote')
end
-- Return the untouched native cast-type row when a layout changes source.
bone.unavailable=false
callbacks.inventory(bone,swordView)
local reused=swordView.content.padding.content.tooltip.content
assert(reused.castType==nativeCastType and reused.castType.props.text=='native on use')
assert(reused.requiemBowChargeCost and not reused.requiemMeleeChargeCost and not reused.requiemMeleeDescription)
callbacks.inventory(sword,swordView);callbacks.inventory(staff,swordView)
reused=swordView.content.padding.content.tooltip.content
assert(reused.castType==nativeCastType and reused.requiemStaffBaseCharge and reused.requiemStaffDescription)
assert(not reused.requiemMeleeChargeCost and not reused.requiemMeleeDescription)
for _,lang in ipairs({'ru','en'})do
    local file=assert(io.open('l10n/Requiem/'..lang..'.yaml'));local text=file:read('*a');file:close()
    for _,key in ipairs({'WeaponHitChargeCost','WeaponStrikeTrigger','GoldbrandEffectName','EltonbrandEffectName','GoldbrandEnchantDescription','MehrunesRazorEffectName','MehrunesRazorEnchantDescription'})do
        local _,count=text:gsub('\n'..key..':','')
        assert(count==1,lang..' missing/duplicate '..key)
    end
end
-- Reusing the Goldbrand/staff layout must replace its description with the
-- second artifact's fixed Fire while preserving the same read-only cost quote.
local elton={recordId=eltonbrand.recordId,weapon=true,weaponType=1,
    enchant=eltonbrand.enchantmentId,isValid=staff.isValid}
callbacks.inventory(elton,swordView)
local eltonRows=swordView.content.padding.content.tooltip.content
assert(eltonRows.requiemMeleeDescription.props.text=='45 fire on hit')
assert(eltonRows.requiemMeleeChargeCost.props.text=='10 per hit'
    and eltonRows.requiemStaffCharge.props.text=='1000 / 1000')
assert(not eltonRows.requiemStaffBaseCharge and not eltonRows.requiemStaffDescription and not eltonRows.castCost)
local eltonLine=I.MagicWindow.LineBuilders.MAGIC_ITEM(elton,false)
assert(eltonLine.value().string==' 10/1000' and eltonLine.onClick()==elton)
I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=true,weaponChargeCostReduction=.4}end}
callbacks.magic(elton,swordView)
assert(swordView.content.padding.content.tooltip.content.requiemMeleeChargeCost.props.text=='6 per hit')
assert(eltonLine.value().string==' 6/1000')
elton.charge=994;assert(eltonLine.value().string==' 6/994')
local eltonDerivative={recordId='generated-eltonbrand',originalRecordId=eltonbrand.recordId,
    weapon=true,weaponType=1,enchant=eltonbrand.enchantmentId,isValid=staff.isValid}
local eltonDerivativeView=layout();callbacks.inventory(eltonDerivative,eltonDerivativeView)
assert(eltonDerivativeView.content.padding.content.tooltip.content.requiemMeleeDescription.props.text=='45 fire on hit')
for _,id in ipairs({'foreign-eltonbrand',eltonbrand.recordId..'_x'})do
    local item={recordId=id,weapon=true,weaponType=1,enchant=eltonbrand.enchantmentId,isValid=staff.isValid}
    local view=layout();local previous=view.content.padding.content.tooltip.content
    callbacks.inventory(item,view)
    assert(view.content.padding.content.tooltip.content==previous,'foreign Elton source gained the owned description')
end
print('owned melee per-hit 10->6 cost, fixed30/45 fire, exact origins, native-use presentation and read-only row reuse passed')

-- The same readonly layout can switch from Fire to a probabilistic contact
-- power, with explicit chance/damage rather than the native marker template.
local dagger={recordId=razor.recordId,weapon=true,weaponType=1,enchant=razor.enchantmentId,isValid=staff.isValid}
callbacks.inventory(dagger,swordView)
local razorRows=swordView.content.padding.content.tooltip.content
assert(razorRows.requiemMeleeDescription.props.text=='10%: 500 irresistible health')
assert(razorRows.requiemMeleeChargeCost.props.text=='6 per hit'
    and razorRows.requiemStaffCharge.props.text=='1000 / 1000')
local razorLine=I.MagicWindow.LineBuilders.MAGIC_ITEM(dagger,false)
assert(razorLine.value().string==' 6/1000' and razorLine.onClick()==dagger)
callbacks.inventory(sword,swordView)
assert(swordView.content.padding.content.tooltip.content.requiemMeleeDescription.props.text=='30 fire on hit')
print('Razor chance10/damage500 read-only tooltip, shared discounted per-hit quote and Fire layout reuse passed')

-- IE creates no native effect row for an empty held selector. The real public
-- callback must still provide the complete custom description and live quote.
do
    local function withoutEffects()
        local view=layout()
        local children={}
        for _,row in ipairs(view.content.padding.content.tooltip.content)do
            if row.name~='effects'then children[#children+1]=row end
        end
        view.content.padding.content.tooltip.content=content(children)
        return view
    end
    for _,case in ipairs({{goldbrand,'30 fire on hit'},{eltonbrand,'45 fire on hit'},
        {razor,'10%: 500 irresistible health'}})do
        local profile,description=case[1],case[2]
        assert(#enchantments[profile.enchantmentId].effects==0)
        local item={recordId=profile.recordId,weapon=true,weaponType=1,
            enchant=profile.enchantmentId,isValid=staff.isValid,charge=742.5}
        local view=withoutEffects()
        callbacks.inventory(item,view)
        local rows=view.content.padding.content.tooltip.content
        assert(not rows.effects and rows.requiemMeleeDescription.props.text==description)
        assert(rows.requiemMeleeChargeCost.props.text=='6 per hit'
            and rows.requiemStaffCharge.props.text=='743 / 1000')
        local line=I.MagicWindow.LineBuilders.MAGIC_ITEM(item,false)
        assert(line.value().string==' 6/743')
        item.charge=736.5;callbacks.magic(item,view)
        rows=view.content.padding.content.tooltip.content
        assert(not rows.effects and rows.requiemMeleeDescription.props.text==description
            and rows.requiemStaffCharge.props.text=='737 / 1000')
        assert(line.value().string==' 6/737' and item.charge==736.5,'Empty selector UI changed the live pool')
    end
    assert(#aurielEnchant.effects==0)
    local item={recordId=bowCfg.auriel.recordId,weapon=true,weaponType=9,
        enchant=bowCfg.auriel.enchantmentId,isValid=staff.isValid,charge=1234.5}
    local view=withoutEffects();callbacks.inventory(item,view)
    local rows=view.content.padding.content.tooltip.content
    assert(not rows.effects and rows.requiemBowChargeCost.props.text=='15 per arrow'
        and rows.requiemStaffCharge.props.text=='1235 / 1500')
    assert(I.MagicWindow.LineBuilders.MAGIC_ITEM(item,false).value().string==' 15/1235')
    assert(#enchantments[chrysamere.enchantmentId].effects==1
        and #enchantments[scourge.enchantmentId].effects==1
        and #enchantments[bitterMercy.enchantmentId].effects==1,
        'Real activation/hybrid lifetime selectors were cleared')
end
print('Empty Goldbrand/Eltonbrand/Razor/Auriel native effect rows: actual IE/MWE callbacks retain descriptions, live charge and discounted costs; activation markers preserved')

-- Molag shares the owned contact quote and preserves all three real effect
-- rows; its native OnUse selector cannot be manually cast or charge twice.
local mace={recordId=molag.recordId,weapon=true,weaponType=1,enchant=molag.enchantmentId,isValid=staff.isValid}
local rec,ench,profile=bows.meleeProfile(mace)
assert(rec and ench.id==molag.enchantmentId and ench.effects==enchantments[molag.enchantmentId..'_payload'].effects
    and profile.generic and not profile.nativeStrike)
assert(bows.meleeSource(mace),'Molag must use the shared owned contact route')
local maceView=layout();local nativeRows=maceView.content.padding.content.tooltip.content
local nativeCast,nativeEffects,nativeCharge=nativeRows.castType,nativeRows.effects,nativeRows.charge
nativeCast.props={text='native on use'}
local nativeMweCost={name='cost',props={text='wrong native skill-adjusted quote'}}
nativeRows[#nativeRows+1]=nativeMweCost;nativeRows.cost=nativeMweCost
callbacks.inventory(mace,maceView)
local maceRows=maceView.content.padding.content.tooltip.content
assert(maceRows.castType~=nativeCast and maceRows.castType.props.text=='WeaponStrikeTrigger'
    and not maceRows.castCost and not maceRows.cost)
assert(maceRows.effects~=nativeEffects and #maceRows.effects.content==3 and maceRows.charge==nativeCharge)
for index,effect in ipairs(ench.effects)do
    assert(maceRows.effects.content[index].props.text==formatPayload(effect,false))
end
assert(maceRows.requiemMeleeChargeCost.props.text=='9 per hit'
    and maceRows.requiemStaffCharge.props.text=='1500 / 1500')
assert(maceRows.requiemMeleeDescription.props.text=='3s Soultrap; 25 Magicka; 25 Fatigue / 1s')
assert(not maceRows.requiemStaffBaseCharge and not maceRows.requiemBowChargeCost and not maceRows.requiemStaffDescription)
local maceLine=I.MagicWindow.LineBuilders.MAGIC_ITEM(mace,true)
assert(maceLine.icon()=='native.dds','descriptive native selector changed the supplied effect icon')
showIcons=false;assert(maceLine.icon()==nil);pinnedIcon=true;assert(maceLine.icon()=='pinned.dds')
showIcons=true;pinnedIcon=false
assert(maceLine.value().string==' 9/1500' and maceLine.editMode
    and maceLine.onClick()==mace and maceLine.tooltip()=='native-tooltip')
mace.charge=1485;callbacks.magic(mace,maceView)
assert(maceView.content.padding.content.tooltip.content.requiemStaffCharge.props.text=='1485 / 1500')
assert(maceLine.value().string==' 9/1485','owned Molag charge quote is stale')
hideCharge=true;assert(maceLine.value().string=='');hideCharge=false
local maceDerivative={recordId='generated-molag',originalRecordId=molag.recordId,weapon=true,
    weaponType=1,enchant=molag.enchantmentId,isValid=staff.isValid}
local derivativeView=layout();callbacks.inventory(maceDerivative,derivativeView)
assert(derivativeView.content.padding.content.tooltip.content.requiemMeleeDescription.props.text
    =='3s Soultrap; 25 Magicka; 25 Fatigue / 1s')
assert(bows.meleeSource(maceDerivative))
for _,id in ipairs({'foreign-molag',molag.recordId..'_x'})do
    local item={recordId=id,weapon=true,weaponType=1,enchant=molag.enchantmentId,isValid=staff.isValid}
    local view=layout();local previous=view.content.padding.content.tooltip.content
    callbacks.inventory(item,view)
    assert(view.content.padding.content.tooltip.content==previous,'foreign Molag source gained artifact UI')
end
callbacks.inventory(sword,maceView)
assert(maceView.content.padding.content.tooltip.content.requiemMeleeDescription.props.text=='30 fire on hit')
for _,lang in ipairs({'ru','en'})do
    local file=assert(io.open('l10n/Requiem/'..lang..'.yaml'));local text=file:read('*a');file:close()
    for _,key in ipairs({'MolagBalEffectName','MolagBalEnchantDescription'})do
        local _,count=text:gsub('\n'..key..':','');assert(count==1,lang..' missing/duplicate '..key)
    end
end
print('owned Molag exact-source UI:9 perk-adjusted per hit/live1500, real Soultrap3s/25+25 effect rows, native callbacks and derivative/foreign/reuse guards passed')

-- Generic sources keep their actual native effect rows and use the same owned
-- hit presentation without requiring an artifact-specific description key.
local ordinaryFire
for _,profile in ipairs(balance.enchantingMvp.elementalMelee.profiles)do
    if profile.recordId=='firebite dagger'then ordinaryFire=profile;break end
end
assert(ordinaryFire and ordinaryFire.cost==2 and ordinaryFire.charge==200)
enchantments[ordinaryFire.enchantmentId]={id=ordinaryFire.enchantmentId,type=2,isAutocalc=false,
    cost=ordinaryFire.cost,charge=ordinaryFire.charge,effects={{id=ordinaryFire.element,
        magnitudeMin=5,magnitudeMax=5,duration=1,range=1,area=0}}}
splitPayload(ordinaryFire.enchantmentId)
enchantments.created_melee={id='created_melee',type=2,isAutocalc=false,cost=10,charge=100,
    effects={{id='firedamage',magnitudeMin=10,magnitudeMax=10,duration=1,range=1,area=0}}}
splitPayload('created_melee')
enchantments.bound_melee={id='bound_melee',type=2,isAutocalc=false,cost=1,charge=100000,
    effects={{id='soultrap',magnitudeMin=1,magnitudeMax=1,duration=3,range=1,area=0}}}
splitPayload('bound_melee')
storageSections.RequiemEnchantingOrigins.origins['generated:tooltip-created']='iron dagger'
storageSections.RequiemEnchantingOrigins.kinds['generated:tooltip-created']='weapon'
storageSections.RequiemEnchantingOrigins.payloads['generated:tooltip-created']='created_melee_payload'
storageSections.RequiemEnchantingOrigins.enchantments['generated:tooltip-created']='created_melee'
storageSections.RequiemBoundWeaponRecords.records['generated:tooltip-bound']={
    logicalId='requiem_bound_katana',enchantmentId='bound_melee',payloadEnchantmentId='bound_melee_payload',melee=true}
local auto
for _,profile in ipairs(balance.enchantingMvp.remainingMeleeOnStrike.profiles)do
    if profile.recordId=='dagger_fang_unique_x'then auto=profile;break end
end
assert(auto and auto.isAutocalc and auto.charge==110 and auto.cost==11)
enchantments[auto.enchantmentId]={id=auto.enchantmentId,type=2,isAutocalc=false,cost=13,charge=39,effects=auto.effects}
splitPayload(auto.enchantmentId)
assert(math.abs(bows.shotCost(enchantments[auto.enchantmentId],0)-13.125)<1e-8,
    'frozen native integer cost changed the original fractional contact quote')
local genericView=maceView
for _,case in ipairs({
    {ordinaryFire.recordId,ordinaryFire.enchantmentId,'1.2','200'},
    {'Generated:tooltip-created','created_melee','6','100'},
    {'Generated:tooltip-bound','bound_melee','0','100000'},
    {auto.recordId,auto.enchantmentId,'7.9','39',auto.sourceWeaponType},
})do
    local item={recordId=case[1],weapon=true,weaponType=case[5] or 1,enchant=case[2],isValid=staff.isValid}
    local _,native,source=bows.meleeSource(item)
    assert(native.id==case[2] and native.effects==enchantments[case[2]..'_payload'].effects
        and source.generic and source.descriptionKey==nil
        and require('scripts.Requiem.equipment_display_effects').matchesContact(enchantments[case[2]].effects,native.effects))
    callbacks.inventory(item,genericView);callbacks.magic(item,genericView)
    local rows=genericView.content.padding.content.tooltip.content
    assert(#rows.effects.content==#native.effects and rows.charge and rows.castType.props.text=='WeaponStrikeTrigger')
    for index,effect in ipairs(native.effects)do assert(rows.effects.content[index].props.text==formatPayload(effect,false))end
    assert(not rows.cost and not rows.castCost and not rows.requiemMeleeDescription)
    assert(rows.requiemMeleeChargeCost.props.text==case[3]..' per hit'
        and rows.requiemStaffCharge.props.text==case[4]..' / '..case[4])
    local row=I.MagicWindow.LineBuilders.MAGIC_ITEM(item,true)
    assert(row.value().string==' '..case[3]..'/'..case[4] and row.onClick()==item
        and row.tooltip()=='native-tooltip' and row.editMode)
    item.charge=17;assert(row.value().string==' '..case[3]..'/17','generic charge quote is stale')
    hideCharge=true;assert(row.value().string=='');hideCharge=false
end
local oath
for _,profile in ipairs(balance.enchantingMvp.remainingMeleeOnStrike.profiles)do
    if profile.recordId=="king's_oath"then oath=profile;break end
end
assert(oath)
-- Retain this controlled mixed Self/Touch formatting fixture on the existing
-- authenticated created item. The original Oath now has a reviewed new power;
-- its retired private ENCH must no longer authenticate that weapon record.
enchantments.created_melee_payload.effects=oath.effects
enchantments.created_melee.effects=require('scripts.Requiem.equipment_display_effects').contactEffects(oath.effects)
local oathItem={recordId='Generated:tooltip-created',weapon=true,weaponType=2,
    enchant='created_melee',isValid=staff.isValid}
local noNativeEffects=layout();local remaining={}
for _,row in ipairs(noNativeEffects.content.padding.content.tooltip.content)do
    if row.name~='effects'then remaining[#remaining+1]=row end
end
noNativeEffects.content.padding.content.tooltip.content=content(remaining)
local helpers=I.InventoryExtender.Helpers;I.InventoryExtender.Helpers=nil
callbacks.magic(oathItem,noNativeEffects)
local restored=noNativeEffects.content.padding.content.tooltip.content.effects
assert(#restored.content==3 and restored.content[3].props.text:find('Fire Damage',1,true)
    and restored.content[3].props.text:find('20',1,true)
    and restored.content[3].props.text:find('3 ChargenEffectSeconds',1,true)
    and restored.content[3].props.text:find('ChargenEffectRangeSelf',1,true),
    'MWE-only fallback lost the genuine Self fire magnitude/duration/range')
callbacks.magic(oathItem,noNativeEffects);assert(#noNativeEffects.content.padding.content.tooltip.content.effects.content==3)
I.InventoryExtender.Helpers=helpers
callbacks.inventory(sword,noNativeEffects)
assert(not noNativeEffects.content.padding.content.tooltip.content.effects,
    'logical payload rows leaked into a reused native selector layout')
callbacks.inventory(sword,genericView)
assert(genericView.content.padding.content.tooltip.content.requiemMeleeDescription.props.text=='30 fire on hit')
print('generic reviewed/created/registered-free-Bound/autocalc melee UI: actual effect rows, fixed hit quotes, native strike capacity, read-only callbacks/live hidden rows/reuse passed')

-- A plain physical artifact adds one paragraph through the same public hooks;
-- native rows/value/callbacks remain owned by IE/MWE, with no charge API call.
local hammer={recordId=volendrung.recordId,weapon=true,weaponType=4,
    physicalArtifact=true,isValid=staff.isValid}
local function artifactView(item,modifier)
    local view=layout();local original=view.content.padding.content.tooltip.content
    local originalRows={}
    for _,row in ipairs(original)do originalRows[#originalRows+1]=row end
    local nativeCost={name='cost',props={text='native custom row'}}
    original[#original+1]=nativeCost;originalRows[#originalRows+1]=nativeCost
    modifier(item,view)
    local rows=view.content.padding.content.tooltip.content
    assert(rows.requiemArtifactImpactDescription.props.text
        =='50% impact; power knockdown / 1.5s')
    assert(rows.requiemArtifactImpactDescription.template==templates.BASE.textParagraph)
    assert(rows.requiemArtifactImpactDescription.props.autoSize)
    assert(#rows==#originalRows+1)
    for index,row in ipairs(originalRows)do assert(rows[index]==row,'physical artifact replaced a native row')end
    assert(not rows.requiemStaffCharge and not rows.requiemStaffBaseCharge
        and not rows.requiemMeleeChargeCost and not rows.requiemBowChargeCost
        and not rows.requiemMeleeCastType,'plain artifact acquired charge/cast presentation')
    modifier(item,view)
    assert(#view.content.padding.content.tooltip.content==#originalRows+1,'artifact paragraph duplicated')
    return view,originalRows
end
local hammerView=artifactView(hammer,callbacks.inventory)
callbacks.magic(hammer,hammerView)
assert(hammerView.content.padding.content.tooltip.content.requiemArtifactImpactDescription)
assert(artifactQueries[#artifactQueries]==hammer,'adapter did not use the public item profile helper')
local hammerLine=I.MagicWindow.LineBuilders.MAGIC_ITEM(hammer,true)
assert(hammerLine==lastOriginal and hammerLine.value==lastOriginalValue and hammerLine.editMode
    and hammerLine.onClick()==hammer and hammerLine.tooltip()=='native-tooltip')
hideCharge=true;assert(hammerLine.value().string=='');hideCharge=false
for _,id in ipairs({'generated-tempered-volendrung','generated-poison-volendrung'})do
    artifactView({recordId=id,weapon=true,weaponType=4,physicalArtifact=true,
        isValid=staff.isValid},callbacks.magic)
end
local uiRules=package.loaded['scripts.Requiem.enchanting_rules']
uiRules.canEnchantItem=function(item)
    if item.blankStaff then return true,nil,{},'staff' end
    return false
end
uiRules.capacity=function()return 32 end
local blankStaff={recordId='blank-staff',weapon=true,weaponType=5,blankStaff=true,isValid=staff.isValid}
for _,item in ipairs({sword,mace,staff,bone,ordinary,blankStaff})do
    local view,originalRows=artifactView(hammer,callbacks.inventory)
    callbacks.magic(item,view)
    local rows=view.content.padding.content.tooltip.content
    assert(not rows.requiemArtifactImpactDescription,'reused source retained Volendrung paragraph')
    if item==ordinary then
        assert(#rows==#originalRows)
        for index,row in ipairs(originalRows)do assert(rows[index]==row,'foreign cleanup changed native content')end
    elseif item==blankStaff then
        assert(rows.requiemStaffCapacity and not rows.requiemStaffCharge)
    end
end
local foreignHammer={recordId='foreign-hammer',weapon=true,weaponType=4,isValid=staff.isValid}
local foreignView=layout();local unchanged=foreignView.content.padding.content.tooltip.content
callbacks.inventory(foreignHammer,foreignView)
assert(foreignView.content.padding.content.tooltip.content==unchanged,'foreign plain hammer gained artifact UI')
assert(callbacks.inventory(hammer,{})~=nil,'physical artifact requires optional UI shape')
for _,lang in ipairs({'ru','en'})do
    local file=assert(io.open('l10n/Requiem/'..lang..'.yaml'));local text=file:read('*a');file:close()
    local _,count=text:gsub('\nVolendrungImpactDescription:','')
    assert(count==1,lang..' missing/duplicate physical artifact description')
end
print('Volendrung physical-only paragraph: configured50/1.5 without post-recovery immunity or chance, public profile, native rows/MWE callbacks, derivative views and all reused-source cleanup passed')

-- One authenticated hybrid shares its native pool, with distinct activation
-- and contact costs. The native OnUse trigger and both effects stay visible.
local hybrid={recordId=scourge.recordId,weapon=true,weaponType=3,
    enchant=scourge.enchantmentId,isValid=staff.isValid,charge=1234}
local hybridView=layout()
local hybridOriginal=hybridView.content.padding.content.tooltip.content
local hybridType,hybridEffects,hybridCharge=hybridOriginal.castType,hybridOriginal.effects,hybridOriginal.charge
hybridType.props={text='native on use',other='kept'}
I.RequiemPerks=nil
callbacks.inventory(hybrid,hybridView)
local hybridRows=hybridView.content.padding.content.tooltip.content
assert(hybridRows.requiemHybridChargeCost.props.text=='100 per summon; 10 per Daedra hit')
assert(hybridRows.requiemStaffCharge.props.text=='1234 / 1500')
assert(hybridRows.requiemStaffDescription.props.text=='100 pure Daedra damage; Dremora 60s')
assert(not hybridRows.requiemMeleeDescription and not hybridRows.requiemMeleeChargeCost
    and not hybridRows.requiemStaffBaseCharge and not hybridRows.castCost and not hybridRows.cost)
assert(hybridRows.castType==hybridType and hybridType.props.text=='native on use')
assert(hybridRows.effects==hybridEffects and hybridRows.charge==hybridCharge,'hybrid removed native rows')
local hybridLine=I.MagicWindow.LineBuilders.MAGIC_ITEM(hybrid,true)
assert(hybridLine.value().string==' 100 use/10 hit/1234')
assert(hybridLine.editMode and hybridLine.onClick()==hybrid and hybridLine.tooltip()=='native-tooltip')
hideCharge=true;assert(hybridLine.value().string=='');hideCharge=false
I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=true,weaponChargeCostReduction=.4}end}
callbacks.magic(hybrid,hybridView)
assert(hybridView.content.padding.content.tooltip.content.requiemHybridChargeCost.props.text
    =='100 per summon; 6 per Daedra hit','hybrid quoted native activation100 as contact cost')
assert(hybridLine.value().string==' 100 use/6 hit/1234','hybrid perk quote is stale')
local hybridCount=#hybridView.content.padding.content.tooltip.content
hybrid.charge=0;callbacks.inventory(hybrid,hybridView)
assert(#hybridView.content.padding.content.tooltip.content==hybridCount)
assert(hybridLine.value().string==' 100 use/6 hit/0')
callbacks.magic(sword,hybridView)
assert(not hybridView.content.padding.content.tooltip.content.requiemHybridChargeCost)
assert(hybridView.content.padding.content.tooltip.content.requiemMeleeChargeCost.props.text=='6 per hit')
callbacks.inventory(hybrid,hybridView)
assert(hybridView.content.padding.content.tooltip.content.castType==hybridType,
    'reused melee layout hid hybrid native OnUse trigger')
local fakeHybrid={recordId='foreign-scourge',weapon=true,weaponType=3,
    enchant=scourge.enchantmentId,isValid=staff.isValid}
local fakeView=layout();local fakeRows=fakeView.content.padding.content.tooltip.content
callbacks.inventory(fakeHybrid,fakeView)
assert(fakeView.content.padding.content.tooltip.content==fakeRows,'shared ENCH conferred hybrid identity')
for _,id in ipairs({'registered-poison-scourge','registered-temper-scourge'})do
    local derivative={recordId=id,originalRecordId=scourge.recordId,weapon=true,weaponType=3,
        enchant=scourge.enchantmentId,isValid=staff.isValid,charge=940}
    local view=layout();callbacks.magic(derivative,view)
    local rows=view.content.padding.content.tooltip.content
    assert(rows.requiemStaffDescription.props.text=='100 pure Daedra damage; Dremora 60s')
    assert(rows.requiemHybridChargeCost.props.text=='100 per summon; 6 per Daedra hit')
    assert(I.MagicWindow.LineBuilders.MAGIC_ITEM(derivative,false).value().string==' 100 use/6 hit/940')
end
for _,lang in ipairs({'ru','en'})do
    local file=assert(io.open('l10n/Requiem/'..lang..'.yaml'));local text=file:read('*a');file:close()
    for _,key in ipairs({'ScourgeEffectName','ScourgeEnchantDescription','ScourgeChargeCost','ScourgeChargeCostShort'})do
        local _,count=text:gsub('\n'..key..':','');assert(count==1,lang..' missing/duplicate '..key)
    end
end
print('Scourge hybrid UI: both effects, separate100/10->6 costs/shared1500, native OnUse/effect rows, MWE hidden/callbacks/live perks/reuse, exact identity and RU/EN passed')

for _,origin in ipairs({false,'poison','temper'})do
    assert(chrysamere.kind=='channel' and chrysamere.chargePerSecond==30
        and chrysamere.chargeCost==3 and chrysamere.tickSeconds==.1 and chrysamere.durationSeconds==nil)
    local item={recordId=origin and 'registered-'..origin..'-chrysamere' or chrysamere.recordId,
        originalRecordId=origin and chrysamere.recordId or nil,weapon=true,weaponType=2,
        enchant=chrysamere.enchantmentId,isValid=staff.isValid,charge=1200}
    local view=layout();local original=view.content.padding.content.tooltip.content
    callbacks.magic(item,view)
    local rows=view.content.padding.content.tooltip.content
    assert(rows.requiemStaffDescription.props.text=='25% fire; 100 WP; 5 HP/s while held')
    assert(rows.requiemStaffBaseCharge.props.text=='30 charge/s')
    assert(rows.requiemStaffCharge.props.text=='1200 / 1500')
    assert(rows.castType==original.castType and rows.effects==original.effects)
    assert(not rows.requiemMeleeDescription and not rows.requiemHybridChargeCost)
    local line=I.MagicWindow.LineBuilders.MAGIC_ITEM(item,false)
    assert(line.value().string==' 30/s/1200' and line.onClick()==item and line.tooltip()=='native-tooltip')
end
local foreignChrys={recordId='foreign-chrysamere',weapon=true,weaponType=2,
    enchant=chrysamere.enchantmentId,isValid=staff.isValid}
local foreignView=layout();local foreignRows=foreignView.content.padding.content.tooltip.content
callbacks.inventory(foreignChrys,foreignView)
assert(foreignView.content.padding.content.tooltip.content==foreignRows,'foreign ENCH received Chrysamere UI')
for _,lang in ipairs({'ru','en'})do
    local f=assert(io.open('l10n/Requiem/'..lang..'.yaml'));local text=f:read('*a');f:close()
    for _,key in ipairs({'ChrysamereEffectName','ChrysamereEnchantDescription'})do
        local _,count=text:gsub('\n'..key..':','');assert(count==1,lang..' missing/duplicate '..key)
    end
    local description=assert(text:match('\nChrysamereEnchantDescription: ([^\n]+)'))
    assert(not description:find('{duration}',1,true),'held effect retained a timed description')
end
print('Chrysamere UI:25% passive fire,100WP/5HPs while held,30charge/s shared1500, no timed duration; native callbacks and exact/registered transforms passed')

-- A held hybrid retains its Mirror selector and actual Shock payload, quoting
-- channel seconds separately from contact cost without treating a tick as a hit.
I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=false}end}
local mercySource=require('scripts.Requiem.bow_enchantments')
for _,origin in ipairs({false,'poison','temper'})do
    local item={recordId=origin and 'registered-'..origin..'-mercy' or bitterMercy.recordId,
        originalRecordId=origin and bitterMercy.recordId or nil,weapon=true,weaponType=6,
        enchant=bitterMercy.enchantmentId,isValid=staff.isValid,charge=1234}
    local view=layout();local original=view.content.padding.content.tooltip.content
    callbacks.inventory(item,view)
    local rows=view.content.padding.content.tooltip.content
    assert(rows.castType==original.castType,'hybrid lost its OnUse activation trigger')
    assert(rows.effects.content.requiemHybridActivationEffect.props.text
        ==bitterMercy.markerEffectId..'|-|-|0|0|-')
    assert(rows.effects.content.requiemMeleeEffect1.props.text=='shockdamage|30|30|1|1|-')
    assert(rows.requiemStaffDescription.props.text=='30 shock; 100 WP while held')
    assert(rows.requiemHybridChargeCost.props.text=='30 charge/s; 10 per hit')
    assert(rows.requiemStaffCharge.props.text=='1234 / 1500' and not rows.requiemStaffBaseCharge)
    local line=I.MagicWindow.LineBuilders.MAGIC_ITEM(item,false)
    assert(line.value().string==' 30/s channel/10 hit/1234')
    I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=true,weaponChargeCostReduction=.4}end}
    callbacks.magic(item,view)
    assert(view.content.padding.content.tooltip.content.requiemHybridChargeCost.props.text=='30 charge/s; 6 per hit')
    assert(line.value().string==' 30/s channel/6 hit/1234','contact perks changed channel upkeep')
    local count=#view.content.padding.content.tooltip.content
    item.charge=0;callbacks.inventory(item,view)
    assert(#view.content.padding.content.tooltip.content==count and line.value().string==' 30/s channel/6 hit/0')
    callbacks.magic(sword,view)
    assert(not view.content.padding.content.tooltip.content.requiemHybridChargeCost)
    I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=false}end}
end
local mercyItem={recordId=bitterMercy.recordId,weapon=true,weaponType=6,
    enchant=bitterMercy.enchantmentId,isValid=staff.isValid}
local heldMercy=enchantments[bitterMercy.enchantmentId]
local markerRows=heldMercy.effects
for _,malformed in ipairs({{},{{id='shockdamage',range=0}},
    {{id=bitterMercy.markerEffectId,range=1}},
    {{id=bitterMercy.markerEffectId,range=0,area=1}},
    {{id=bitterMercy.markerEffectId,range=0,duration=1}},
    {markerRows[1],{id='shockdamage',range=1}}})do
    heldMercy.effects=malformed
    assert(not mercySource.meleeSource(mercyItem),'malformed hybrid marker admitted contact')
end
heldMercy.effects=markerRows
assert(mercySource.meleeSource(mercyItem))
for _,id in ipairs({'foreign-mercy',bitterMercy.recordId..'_x'})do
    local item={recordId=id,weapon=true,weaponType=6,enchant=bitterMercy.enchantmentId,isValid=staff.isValid}
    local view=layout();local rows=view.content.padding.content.tooltip.content
    callbacks.inventory(item,view)
    assert(view.content.padding.content.tooltip.content==rows,'foreign ENCH acquired Mirror/channel presentation')
end
for _,lang in ipairs({'ru','en'})do
    local f=assert(io.open('l10n/Requiem/'..lang..'.yaml'));local text=f:read('*a');f:close()
    for _,key in ipairs({'BitterMercyEffectName','BitterMercyEnchantDescription',
        'WeaponChannelHitChargeCost','WeaponChannelHitChargeCostShort'})do
        local _,count=text:gsub('\n'..key..':','');assert(count==1,lang..' missing/duplicate '..key)
    end
    local description=assert(text:match('\nBitterMercyEnchantDescription: ([^\n]+)'))
    assert(description:find('{damage}',1,true) and description:find('{power}',1,true)
        and not description:find('{duration}',1,true) and not description:find('{healing}',1,true))
end
print('Mercy hybrid UI: real Shock30 plus held Mirror, separate30/s and10->6 contact/shared1500, origins, malformed selectors/foreign rejected, RU/EN passed')

-- Every new source uses the same prepared/release description and fixed reserve
-- quote through both adapters; source identity still gates private ENCH copies.
local boundView=layout()
local previousBoundText
for _,profile in ipairs(cfg.boundWeaponItems)do
    local isTanto=profile.recordId:find('tanto',1,true)~=nil
    local maximum,cost=isTanto and 150 or 300,isTanto and 10 or 20
    local initialCharge,remainingCharge=maximum-cost,maximum-2*cost
    local variantName=isTanto and 'BoundTantoName'
        or profile.recordId:find('katana',1,true) and 'BoundKatanaName'
    if variantName then
        assert(profile.effectNameKey==variantName,'tanto/katana UI must name the actual summoned archetype')
    end
    for _,origin in ipairs({false,'poison','temper'})do
        local item={recordId=origin and 'registered-'..origin..'-'..profile.key or profile.recordId,
            originalRecordId=origin and profile.recordId or nil,weapon=true,weaponType=1,
            enchant=profile.enchantmentId,isValid=staff.isValid,charge=initialCharge}
        local original=boundView.content.padding.content.tooltip.content
        local nativeEffects,nativeType,nativeCharge=original.effects,original.castType,original.charge
        callbacks.inventory(item,boundView);callbacks.magic(item,boundView)
        local rows=boundView.content.padding.content.tooltip.content
        local expectedText=profile.effectNameKey..' for 60s'
        assert(rows.requiemStaffDescription.props.text==expectedText,'wrong bound type or duration shown')
        assert(rows.requiemStaffBaseCharge.props.text=='Base '..cost
            and rows.requiemStaffCharge.props.text==initialCharge..' / '..maximum)
        assert(rows.effects==nativeEffects and rows.castType==nativeType and rows.charge==nativeCharge,
            'bound activation changed native type/effect/charge rows')
        assert(not rows.castCost and not rows.cost and not rows.requiemMeleeChargeCost
            and not rows.requiemHybridChargeCost and not rows.requiemMeleeDescription)
        local line=I.MagicWindow.LineBuilders.MAGIC_ITEM(item,true)
        assert(line.value().string==' '..cost..'/'..initialCharge and line.editMode and line.onClick()==item
            and line.tooltip()=='native-tooltip')
        hideCharge=true;assert(line.value().string=='');hideCharge=false
        item.charge=remainingCharge
        assert(line.value().string==' '..cost..'/'..remainingCharge,'bound quote did not follow live reserve')
        callbacks.magic(item,boundView)
        assert(boundView.content.padding.content.tooltip.content.requiemStaffCharge.props.text==remainingCharge..' / '..maximum)
        local rowCount=#boundView.content.padding.content.tooltip.content
        callbacks.inventory(item,boundView)
        assert(#boundView.content.padding.content.tooltip.content==rowCount,'bound descriptions duplicated on reuse')
        previousBoundText=expectedText
    end
    for _,item in ipairs({
        {recordId='foreign-'..profile.key,enchant=profile.enchantmentId},
        {recordId='unrelated-derived-'..profile.key,originalRecordId='another-source',enchant=profile.enchantmentId},
        {recordId=profile.recordId,enchant='ordinary'},
    })do
        item.weapon=true;item.weaponType=1;item.isValid=staff.isValid
        local view=layout();local before=view.content.padding.content.tooltip.content
        callbacks.inventory(item,view)
        assert(view.content.padding.content.tooltip.content==before,'unowned bound selector gained activation UI')
        local line=I.MagicWindow.LineBuilders.MAGIC_ITEM(item,false)
        assert(line==lastOriginal and line.value().string==' WRONG/600','unowned bound selector gained fixed quote')
    end
end
assert(previousBoundText=='SpellBoundBattleaxeName for 60s','all12 sources were not checked')
callbacks.inventory(bone,boundView)
assert(not boundView.content.padding.content.tooltip.content.requiemStaffDescription,
    'bow on-hit layout retained bound activation description')
for _,lang in ipairs({'ru','en'})do
    local file=assert(io.open('l10n/Requiem/'..lang..'.yaml'));local text=file:read('*a');file:close()
    local _,count=text:gsub('\nBoundWeaponEnchantDescription:','')
    assert(count==1,lang..' missing/duplicate bound description')
    local description=assert(text:match('\nBoundWeaponEnchantDescription: "([^\n]+)"'))
    assert(description:find('{effect}',1,true) and description:find('{duration}',1,true))
    local variantNames=lang=='ru' and {BoundTantoName='Призванный танто',BoundKatanaName='Призванная катана'}
        or {BoundTantoName='Bound Tanto',BoundKatanaName='Bound Katana'}
    for key,expectedName in pairs(variantNames)do
        local _,count=text:gsub('\n'..key..':','')
        assert(count==1,lang..' missing/duplicate '..key)
        assert(text:match('\n'..key..': "([^\n]+)"')==expectedName,lang..' wrong item-only bound name')
    end
    for _,profile in ipairs(cfg.boundWeaponItems)do
        local name=assert(text:match('\n'..profile.effectNameKey..': "([^\n]+)"'))
        local rendered=description:gsub('{effect}',name):gsub('{duration}','60')
        assert(rendered:find(name,1,true) and rendered:find('60',1,true) and not rendered:find('{',1,true),
            lang..' incomplete localized bound description for '..profile.recordId)
    end
end
print('all12 original bound weapon UI: named spell/fixed60s,tantos150/10 and other weapons300/20, native rows/callbacks/hidden/live/reused views, exact and registered poison/temper sources, foreign guards and RU/EN passed')

-- Magebane's equipped resistance shares the existing attribute owner, so it is
-- shown separately from the real paid Touch payload and its native charge pool.
local magebane=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey.magebane)
enchantments[magebane.enchantmentId]={id=magebane.enchantmentId,type=2,isAutocalc=false,
    charge=magebane.charge,cost=magebane.cost,effects={}}
for _,effect in ipairs(magebane.effects)do
    local rows=enchantments[magebane.enchantmentId].effects
    rows[#rows+1]={id=effect.id,range=1,area=0,duration=effect.duration,
        magnitudeMin=effect.magnitude,magnitudeMax=effect.magnitude}
end
splitPayload(magebane.enchantmentId)
I.RequiemPerks=nil
local mage={recordId=magebane.recordId,enchant=magebane.enchantmentId,
    weapon=true,weaponType=2,isValid=staff.isValid,charge=0}
local mageView=layout();callbacks.inventory(mage,mageView)
local mageRows=mageView.content.padding.content.tooltip.content
assert(#mageRows.effects.content==1 and mageRows.effects.content[1].props.text=='damagemagicka|60|60|1|1|-')
assert(mageRows.requiemMeleePassive.props.text=='EnchantingTriggerConstant: constant|resistmagicka|15|15|0|0|-',
    'equipped resistance was not rendered with the public constant-effect formatter')
assert(mageRows.requiemMeleeChargeCost.props.text=='10 per hit'
    and mageRows.requiemStaffCharge.props.text=='0 / 1000')
local count=#mageRows;callbacks.magic(mage,mageView)
assert(#mageView.content.padding.content.tooltip.content==count,'Magebane passive tooltip duplicated')
local mageDerivative={recordId='registered-magebane',originalRecordId=magebane.recordId,
    enchant=magebane.enchantmentId,weapon=true,weaponType=2,isValid=staff.isValid}
callbacks.inventory(mageDerivative,mageView)
assert(mageView.content.padding.content.tooltip.content.requiemMeleePassive)
for _,id in ipairs({'foreign-magebane',magebane.recordId..'_x'})do
    local foreign={recordId=id,enchant=magebane.enchantmentId,weapon=true,weaponType=2,isValid=staff.isValid}
    local view=layout();local original=view.content.padding.content.tooltip.content
    callbacks.inventory(foreign,view)
    assert(view.content.padding.content.tooltip.content==original,'borrowed ENCH gained Magebane passive presentation')
    callbacks.inventory(mage,mageView);callbacks.inventory(foreign,mageView)
    assert(not mageView.content.padding.content.tooltip.content.requiemMeleePassive,
        'foreign source retained the previous weapon passive on a reused layout')
end
callbacks.inventory(sword,mageView)
assert(not mageView.content.padding.content.tooltip.content.requiemMeleePassive,'reused layout kept the equipped resistance')
I.InventoryExtender.Helpers=nil
callbacks.inventory(mage,mageView)
assert(mageView.content.padding.content.tooltip.content.requiemMeleePassive.props.text:find('Resist Magicka',1,true),
    'MWE-only fallback lost the equipped resistance name')
print('Magebane shared UI: paid Magicka60 Touch plus separate constant MR15 at zero charge, public formatter, exact/derived identity, foreign guards and reusable layouts passed')

I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=false}end}
for _,origin in ipairs({false,'poison','temper'})do
    local item={recordId=origin and 'registered-'..origin..'-bipolar' or bipolar.recordId,
        originalRecordId=origin and bipolar.recordId or nil,weapon=true,weaponType=2,
        enchant=bipolar.enchantmentId,isValid=staff.isValid,charge=750}
    local view=layout();callbacks.inventory(item,view)
    local rows=view.content.padding.content.tooltip.content
    assert(rows.requiemMeleeDescription.props.text=='30 Fear then immediate Courage 15s on victim')
    assert(rows.requiemMeleeChargeCost.props.text=='10 per hit' and rows.requiemStaffCharge.props.text=='750 / 1000')
    assert(#rows.effects.content==0,'Bipolar UI invented native Fear/Rally or elemental rows')
    local line=I.MagicWindow.LineBuilders.MAGIC_ITEM(item,false)
    assert(line.value().string==' 10/750' and line.icon()=='native.dds')
    I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=true,weaponChargeCostReduction=.4}end}
    callbacks.magic(item,view)
    assert(line.value().string==' 6/750' and rows.requiemMeleeDescription.props.text:find('Fear',1,true))
    callbacks.inventory(sword,view)
    assert(not view.content.padding.content.tooltip.content.requiemMeleeDescription.props.text:find('Courage',1,true))
    I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=false}end}
end
local hunterItem={recordId=hunter.recordId,weapon=true,weaponType=6,isValid=staff.isValid,
    physicalArtifact='hunterspear',enchant=balance.enchantingMvp.reviewedUniqueMelee.byKey.hunterspear.enchantmentId}
local hunterView=layout();callbacks.inventory(hunterItem,hunterView)
local hunterRows=hunterView.content.padding.content.tooltip.content
assert(hunterRows.requiemArtifactImpactDescription.props.text=='50% stagger; 50% knockdown; 1.5s')
assert(not hunterRows.requiemMeleeChargeCost and not hunterRows.requiemStaffCharge)
callbacks.inventory(sword,hunterView)
assert(not hunterView.content.padding.content.tooltip.content.requiemArtifactImpactDescription)
for _,lang in ipairs({'ru','en'})do
    local f=assert(io.open('l10n/Requiem/'..lang..'.yaml'));local text=f:read('*a');f:close()
    for _,key in ipairs({'BipolarEnchantDescription','HunterSpearImpactDescription'})do
        local _,count=text:gsub('\n'..key..':','');assert(count==1,lang..' missing/duplicate '..key)
    end
end
print('Bipolar/Hunter UI: fixed30 Fear then immediate15s Courage on victim, no native effect rows,10->6 quote and origins; physical Hunter50/50 impact with1.5s knockdown, no charge or post-recovery immunity, RU/EN passed')

-- The fourth reviewed batch retains the generic real-payload formatter. Both
-- King's Oath records are authored sources, while constant effects keep the
-- dependency's native rows and have no paid-contact presentation.
I.InventoryExtender.Helpers={createSpellEffectString=formatPayload}
local fourthContacts={
    lightofday={1200,12,{{'firedamage',25},{'requiem_turn_undead_weapon',30}}},
    bloodskal={1000,10,{{'frostdamage',35}}},
    seasplitter={1000,10,{{'damagefatigue',40}}},
    kingsOath={1200,12,{{'firedamage',40},{'damagefatigue',30}}},
    kingsOathPc={1200,12,{{'firedamage',40},{'damagefatigue',30}}},
    blessedSpear={1000,10,{{'requiem_turn_undead_weapon',30}}},
    greed={1000,10,{{'absorbmagicka',25}}},
    airanAmmu={1000,10,{{'firedamage',25}}},
}
for key,expected in pairs(fourthContacts)do
    local p=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey[key])
    assert(p.trigger=='on_strike' and p.charge==expected[1] and p.cost==expected[2]
        and not p.passive and #p.effects==#expected[3])
    local effects={}
    for n,row in ipairs(p.effects)do
        assert(row.id==expected[3][n][1] and row.magnitude==expected[3][n][2] and row.duration==1)
        effects[n]={id=row.id,range=1,area=0,duration=row.duration,
            magnitudeMin=row.magnitude,magnitudeMax=row.magnitude}
    end
    enchantments[p.enchantmentId]={id=p.enchantmentId,type=2,isAutocalc=false,cost=p.cost,charge=p.charge,effects={}}
    enchantments[p.enchantmentId..'_payload']={id=p.enchantmentId..'_payload',type=2,
        isAutocalc=false,cost=p.cost,charge=p.charge,effects=effects}
    for _,origin in ipairs({false,'poison','temper'})do
        local item={recordId=origin and 'registered-'..origin..'-'..key or p.recordId,
            originalRecordId=origin and p.recordId or nil,weapon=true,weaponType=p.sourceWeaponType,
            enchant=p.enchantmentId,isValid=staff.isValid,charge=500}
        local view=layout();callbacks.inventory(item,view)
        local rows=view.content.padding.content.tooltip.content
        assert(#rows.effects.content==#effects and not rows.requiemMeleePassive and not rows.requiemMeleeDescription)
        for n,effect in ipairs(effects)do
            assert(rows.effects.content[n].props.text==formatPayload(effect,false))
        end
        assert(rows.requiemMeleeChargeCost.props.text==p.cost..' per hit'
            and rows.requiemStaffCharge.props.text=='500 / '..p.charge)
        I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=true,weaponChargeCostReduction=.4}end}
        callbacks.magic(item,view)
        assert(view.content.padding.content.tooltip.content.requiemMeleeChargeCost.props.text
            ==(p.cost==12 and '7.2' or '6')..' per hit')
        I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=false}end}
    end
end
local fourthConstants={
    symmachus={{'requiem_fortify_attack_speed',15},{'resistmagicka',10}},
    fury={{'requiem_fortify_attack_speed',10}},
    hunterAxe={{'requiem_fortify_two_handed_armor_penetration',25}},
}
for key,expected in pairs(fourthConstants)do
    local p=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey[key])
    assert(p.trigger=='constant' and not p.passive and p.charge==0 and p.cost==0 and #p.effects==#expected)
    local nativeEffects={}
    for n,row in ipairs(p.effects)do
        assert(row.id==expected[n][1] and row.magnitude==expected[n][2] and row.duration==0)
        nativeEffects[n]={id=row.id,range=0,area=0,duration=0,magnitudeMin=row.magnitude,magnitudeMax=row.magnitude}
    end
    enchantments[p.enchantmentId]={id=p.enchantmentId,type=3,isAutocalc=false,cost=0,charge=0,effects=nativeEffects}
    for _,origin in ipairs({false,'poison','temper'})do
        local item={recordId=origin and 'registered-'..origin..'-'..key or p.recordId,
            originalRecordId=origin and p.recordId or nil,weapon=true,weaponType=p.sourceWeaponType,
            enchant=p.enchantmentId,isValid=staff.isValid}
        local nativeRows={}
        for n,effect in ipairs(nativeEffects)do
            nativeRows[n]={name='nativeConstant'..n,props={text=formatPayload(effect,true)}}
        end
        local view=layout();local tooltip=view.content.padding.content.tooltip
        local original=content({{name='header'},{name='castType',props={text='Native Constant Effect'}},
            {name='effects',content=content(nativeRows)}})
        tooltip.content=original
        callbacks.inventory(item,view);callbacks.magic(item,view)
        assert(tooltip.content==original and #tooltip.content.effects.content==#expected,
            'native constant effects were replaced or hidden by paid-item UI: '..key)
        assert(not tooltip.content.requiemMeleeChargeCost and not tooltip.content.requiemMeleePassive)
        local line=I.MagicWindow.LineBuilders.MAGIC_ITEM(item,false)
        assert(line.value==lastOriginalValue,'constant weapon acquired a paid charge quote')
        assert(not bows.meleeSource(item),'constant weapon re-entered paid contact delivery')
    end
    if key=='hunterAxe' then
        local record={id=p.recordId,type=p.sourceWeaponType}
        local specializations=require('scripts.Requiem.weapon_specializations')
        assert(specializations.forWeaponType(record.type).skill=='twohanded'
            and specializations.penetratingAttack(record)=='chop' and not p.penetratingAttack,
            'Hunter axe changed the ordinary directed AP family')
    end
end
print('Fourth unique batch UI: eight contact records incl bothKing forms, exact payloads/no passives and quotes; nativeSymmachus15speed+10MR/Fury10speed/Hunter25AP constant rows preserved without charge, Chop family, original/poison/temper passed')

-- Paid Sunder keeps its Shock payload and adds its physical Impact explanation.
-- The other fifth-batch effects need only the existing effect-row formatter.
local fifthContacts={
    sunder={1200,12,{{'shockdamage',40,1}}},
    solvistapp={1200,12,{{'frostdamage',30,1},{'requiem_slow_movement',20,3}}},
    agustas={1200,12,{{'damagefatigue',40,1},{'requiem_slow_attacks',15,5}}},
    clutterbane={1000,10,{{'absorbfatigue',30,1}}},
    racerbeak={1000,10,{{'damagefatigue',25,1}}},
    karpal={1000,10,{{'damagefatigue',35,1}}},
    dagothDagger={1200,12,{{'absorbhealth',15,1},{'absorbfatigue',20,1}}},
}
for key,expected in pairs(fifthContacts)do
    local p=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey[key])
    assert(p.trigger=='on_strike' and p.charge==expected[1] and p.cost==expected[2]
        and not p.passive and #p.effects==#expected[3])
    local effects={}
    for n,row in ipairs(p.effects)do
        assert(row.id==expected[3][n][1] and row.magnitude==expected[3][n][2] and row.duration==expected[3][n][3])
        effects[n]={id=row.id,range=1,area=0,duration=row.duration,
            magnitudeMin=row.magnitude,magnitudeMax=row.magnitude}
    end
    enchantments[p.enchantmentId]={id=p.enchantmentId,type=2,isAutocalc=false,cost=p.cost,charge=p.charge,effects={}}
    enchantments[p.enchantmentId..'_payload']={id=p.enchantmentId..'_payload',type=2,
        isAutocalc=false,cost=p.cost,charge=p.charge,effects=effects}
    for _,origin in ipairs({false,'poison','temper'})do
        local item={recordId=origin and 'registered-'..origin..'-'..key or p.recordId,
            originalRecordId=origin and p.recordId or nil,weapon=true,weaponType=p.sourceWeaponType,
            enchant=p.enchantmentId,isValid=staff.isValid,charge=500,
            impactArtifact=key=='sunder' and 'sunder' or nil}
        local view=layout();callbacks.inventory(item,view)
        local rows=view.content.padding.content.tooltip.content
        assert(#rows.effects.content==#effects and not rows.requiemMeleePassive and not rows.requiemMeleeDescription)
        for n,effect in ipairs(effects)do assert(rows.effects.content[n].props.text==formatPayload(effect,false))end
        assert(rows.requiemMeleeChargeCost.props.text==p.cost..' per hit'
            and rows.requiemStaffCharge.props.text=='500 / '..p.charge)
        local function assertImpact()
            local count=0
            for _,row in ipairs(view.content.padding.content.tooltip.content)do
                if row.name=='requiemArtifactImpactDescription' then count=count+1 end
            end
            assert(count==(key=='sunder' and 1 or 0),'compound Impact paragraph missing/duplicated: '..key)
            if key=='sunder' then
                assert(rows.requiemArtifactImpactDescription.props.text=='50% stagger; 50% knockdown; 1.5s')
            end
        end
        assertImpact()
        local line=I.MagicWindow.LineBuilders.MAGIC_ITEM(item,false)
        assert(line.value().string==' '..p.cost..'/500' and line.onClick()==item)
        I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=true,weaponChargeCostReduction=.4}end}
        callbacks.magic(item,view);rows=view.content.padding.content.tooltip.content
        assert(rows.requiemMeleeChargeCost.props.text==(p.cost==12 and '7.2' or '6')..' per hit')
        assertImpact()
        I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=false}end}
        if key=='sunder' then
            callbacks.inventory(sword,view)
            assert(not view.content.padding.content.tooltip.content.requiemArtifactImpactDescription,
                'Sunder Impact leaked into a reused ordinary paid-source layout')
        end
    end
end
local fifthConstants={
    keening={{'requiem_fortify_attack_speed',20},{'requiem_fortify_max_magicka',50}},
    fork={},
    windAhaz={{'requiem_fortify_movement_speed',10},{'requiem_fortify_attack_speed',10}},
}
for key,expected in pairs(fifthConstants)do
    local p=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey[key])
    assert(p.trigger=='constant' and not p.passive and p.cost==0 and p.charge==0 and #p.effects==#expected)
    local effects={}
    for n,row in ipairs(p.effects)do
        assert(row.id==expected[n][1] and row.magnitude==expected[n][2] and row.duration==0)
        effects[n]={id=row.id,range=0,area=0,duration=0,magnitudeMin=row.magnitude,magnitudeMax=row.magnitude}
    end
    enchantments[p.enchantmentId]={id=p.enchantmentId,type=3,isAutocalc=false,cost=0,charge=0,effects=effects}
    for _,origin in ipairs({false,'poison','temper'})do
        local item={recordId=origin and 'registered-'..origin..'-'..key or p.recordId,
            originalRecordId=origin and p.recordId or nil,weapon=true,weaponType=p.sourceWeaponType,
            enchant=p.enchantmentId,isValid=staff.isValid}
        local nativeRows={}
        for n,effect in ipairs(effects)do nativeRows[n]={name='nativeConstant'..n,props={text=formatPayload(effect,true)}}end
        local view=layout();local tooltip=view.content.padding.content.tooltip
        local original=content({{name='header'},{name='castType',props={text='Native Constant Effect'}},
            {name='effects',content=content(nativeRows)}})
        tooltip.content=original;callbacks.inventory(item,view);callbacks.magic(item,view)
        assert(tooltip.content==original and #tooltip.content.effects.content==#expected,
            'native constant rows replaced or hidden: '..key)
        assert(not tooltip.content.requiemMeleeChargeCost and not tooltip.content.requiemArtifactImpactDescription)
        local line=I.MagicWindow.LineBuilders.MAGIC_ITEM(item,false)
        assert(line.value==lastOriginalValue and not bows.meleeSource(item),'constant weapon acquired paid-contact UI')
    end
end
for _,lang in ipairs({'ru','en'})do
    local file=assert(io.open('l10n/Requiem/'..lang..'.yaml'));local text=file:read('*a');file:close()
    local _,count=text:gsub('\nSunderImpactDescription:','');assert(count==1,lang..' Sunder Impact key missing/duplicated')
    for _,param in ipairs({'staggerBonus','knockdownBonus','duration'})do
        assert(text:match('\nSunderImpactDescription:[^\n]*{'..param..'}'),'missing Sunder Impact locale parameter '..param)
    end
end
print('Fifth unique batch UI: seven exact contact payloads/quotes, Sunder one compoundShock40+Impact50/50 paragraph; nativeKeening20speed+50MP/ForkNoMagic/Wind10+10 preserved, original/poison/temper andRU/EN passed')

-- Sixth batch uses ordinary real rows except the existing owned mental route.
-- The two faction sources' learning permission does not change their hit UI.
local sixthContacts={
    adamantiumWounds={1000,10,{{'damagefatigue',40,1}}},
    shadowsting={1200,12,{{'absorbhealth',20,1},{'requiem_slow_movement',20,3}}},
    stalhrimFlame={1000,10,{{'firedamage',35,1}}},
    herScimitar={1200,12,{{'frostdamage',30,1},{'damagefatigue',30,1}}},
    elanande={1000,10,{{'firedamage',25,1}}},
    suldreni={1000,10,{}},
    severio={1000,10,{{'firedamage',25,1}}},
    clanblade={1000,10,{{'frostdamage',30,1}}},
    uvenim={1000,10,{{'requiem_turn_undead_weapon',20,1}}},
}
for key,expected in pairs(sixthContacts)do
    local p=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey[key])
    assert(p.trigger=='on_strike' and p.charge==expected[1] and p.cost==expected[2]
        and not p.passive and #p.effects==#expected[3])
    local effects={}
    for n,row in ipairs(p.effects)do
        assert(row.id==expected[3][n][1] and row.magnitude==expected[3][n][2] and row.duration==expected[3][n][3])
        effects[n]={id=row.id,range=1,area=0,duration=row.duration,
            magnitudeMin=row.magnitude,magnitudeMax=row.magnitude}
    end
    if key=='suldreni' then
        assert(p.descriptionKey=='SuldreniEnchantDescription' and not p.mentalSequence
            and p.mentalControl.kind=='frenzy' and p.mentalControl.power==30 and p.mentalControl.durationSeconds==5)
    end
    enchantments[p.enchantmentId]={id=p.enchantmentId,type=2,isAutocalc=false,cost=p.cost,charge=p.charge,effects={}}
    enchantments[p.enchantmentId..'_payload']={id=p.enchantmentId..'_payload',type=2,
        isAutocalc=false,cost=p.cost,charge=p.charge,effects=effects}
    for _,origin in ipairs({false,'poison','temper'})do
        local item={recordId=origin and 'registered-'..origin..'-'..key or p.recordId,
            originalRecordId=origin and p.recordId or nil,weapon=true,weaponType=p.sourceWeaponType,
            enchant=p.enchantmentId,isValid=staff.isValid,charge=500}
        local view=layout();callbacks.inventory(item,view)
        local rows=view.content.padding.content.tooltip.content
        assert(#rows.effects.content==#effects and not rows.requiemMeleePassive and not rows.requiemArtifactImpactDescription)
        for n,effect in ipairs(effects)do assert(rows.effects.content[n].props.text==formatPayload(effect,false))end
        if key=='suldreni' then assert(rows.requiemMeleeDescription.props.text=='30 Frenzy for 5s')
        else assert(not rows.requiemMeleeDescription,'ordinary effect source acquired an authored mental description')end
        assert(rows.requiemMeleeChargeCost.props.text==p.cost..' per hit'
            and rows.requiemStaffCharge.props.text=='500 / '..p.charge)
        local line=I.MagicWindow.LineBuilders.MAGIC_ITEM(item,false)
        assert(line.value().string==' '..p.cost..'/500' and line.onClick()==item and line.tooltip()=='native-tooltip')
        if key=='suldreni' then
            assert(line.icon()=='native.dds','mental summary changed the supplied native icon')
            hideCharge=true;assert(line.value().string=='');hideCharge=false
        end
        I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=true,weaponChargeCostReduction=.4}end}
        callbacks.magic(item,view);rows=view.content.padding.content.tooltip.content
        assert(rows.requiemMeleeChargeCost.props.text==(p.cost==12 and '7.2' or '6')..' per hit')
        I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=false}end}
        if key=='suldreni' then
            callbacks.inventory(sword,view)
            assert(not view.content.padding.content.tooltip.content.requiemMeleeDescription.props.text:find('Frenzy',1,true),
                'mental explanation leaked into a reused paid-source layout')
        end
    end
end
local soscean=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey.soscean)
assert(soscean.trigger=='constant' and soscean.cost==0 and soscean.charge==0 and #soscean.effects==1
    and not soscean.passive and not soscean.penetratingAttack)
local ap=soscean.effects[1]
assert(ap.id=='requiem_fortify_one_handed_armor_penetration' and ap.magnitude==20 and ap.duration==0)
local nativeAP={id=ap.id,range=0,area=0,duration=0,magnitudeMin=20,magnitudeMax=20}
enchantments[soscean.enchantmentId]={id=soscean.enchantmentId,type=3,isAutocalc=false,cost=0,charge=0,effects={nativeAP}}
for _,origin in ipairs({false,'poison','temper'})do
    local item={recordId=origin and 'registered-'..origin..'-soscean' or soscean.recordId,
        originalRecordId=origin and soscean.recordId or nil,weapon=true,weaponType=soscean.sourceWeaponType,
        enchant=soscean.enchantmentId,isValid=staff.isValid}
    local view=layout();local tooltip=view.content.padding.content.tooltip
    local original=content({{name='header'},{name='castType',props={text='Native Constant Effect'}},
        {name='effects',content=content({{name='nativeConstant1',props={text=formatPayload(nativeAP,true)}}})}})
    tooltip.content=original;callbacks.inventory(item,view);callbacks.magic(item,view)
    assert(tooltip.content==original and tooltip.content.effects.content[1].props.text==formatPayload(nativeAP,true))
    assert(not tooltip.content.requiemMeleeChargeCost and not bows.meleeSource(item))
    local line=I.MagicWindow.LineBuilders.MAGIC_ITEM(item,false)
    assert(line.value==lastOriginalValue,'Soscean acquired a paid-contact cost')
end
for _,lang in ipairs({'ru','en'})do
    local file=assert(io.open('l10n/Requiem/'..lang..'.yaml'));local text=file:read('*a');file:close()
    local _,count=text:gsub('\nSuldreniEnchantDescription:','');assert(count==1,lang..' Frenzy description missing/duplicated')
    for _,param in ipairs({'power','frenzyDuration'})do
        assert(text:match('\nSuldreniEnchantDescription:[^\n]*{'..param..'}'),'missing Frenzy locale parameter '..param)
    end
end
print('Sixth reviewed UI: eight real contact payloads+one ownedFrenzy30/5s text-only source, allcosts/discounts and registeredorigins; nativeSoscean20one-handedAP constant row/nocharge; reusedlayouts, nativecallbacks/hiddenemptyicon andRU/EN passed')

-- Seventh batch needs no bespoke description: the authenticated logical
-- payload replaces every old native effect row, including cursed Paralysis.
local seventhContacts={
    bloodAxe={1200,12,{{'absorbhealth',20,1},{'damagefatigue',30,1}}},
    winterwound={1200,12,{{'frostdamage',30,1},{'requiem_slow_movement',20,3}}},
    judgementDagger={1000,10,{{'damagefatigue',30,1}}},
    flawedJinksword={1000,10,{{'damagefatigue',40,1}}},
    velothMalison={1200,12,{{'firedamage',30,1},{'damagefatigue',20,1}}},
    erudDanSpear={1000,10,{{'damagefatigue',30,1}}},
    ancientSilverDagger={1000,10,{{'damagefatigue',30,1}}},
    barDagger={1000,10,{{'firedamage',40,1}}},
    trackerSword={1000,10,{{'frostdamage',30,1}}},
    spuriusAxe={1000,10,{{'damagefatigue',40,1}}},
}
for key,expected in pairs(seventhContacts)do
    local p=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey[key])
    assert(p.trigger=='on_strike' and p.charge==expected[1] and p.cost==expected[2]
        and p.disenchantable==(key=='winterwound' or key=='trackerSword')
        and not p.passive and not p.descriptionKey and #p.effects==#expected[3])
    local effects={}
    for n,row in ipairs(p.effects)do
        assert(row.id==expected[3][n][1] and row.magnitude==expected[3][n][2] and row.duration==expected[3][n][3])
        effects[n]={id=row.id,range=1,area=0,duration=row.duration,
            magnitudeMin=row.magnitude,magnitudeMax=row.magnitude}
    end
    enchantments[p.enchantmentId]={id=p.enchantmentId,type=2,isAutocalc=false,cost=p.cost,charge=p.charge,effects={}}
    enchantments[p.enchantmentId..'_payload']={id=p.enchantmentId..'_payload',type=2,
        isAutocalc=false,cost=p.cost,charge=p.charge,effects=effects}
    for _,origin in ipairs({false,'poison','temper'})do
        local item={recordId=origin and 'registered-'..origin..'-'..key or p.recordId,
            originalRecordId=origin and p.recordId or nil,weapon=true,weaponType=p.sourceWeaponType,
            enchant=p.enchantmentId,isValid=staff.isValid,charge=500}
        local view=layout();local originalEffects=view.content.padding.content.tooltip.content.effects
        callbacks.inventory(item,view);callbacks.magic(item,view)
        local rows=view.content.padding.content.tooltip.content
        assert(#rows.effects.content==#effects and not rows.requiemMeleePassive
            and not rows.requiemMeleeDescription and not rows.requiemArtifactImpactDescription)
        for n,effect in ipairs(effects)do assert(rows.effects.content[n].props.text==formatPayload(effect,false))end
        assert(rows.requiemMeleeChargeCost.props.text==p.cost..' per hit'
            and rows.requiemStaffCharge.props.text=='500 / '..p.charge)
        local line=I.MagicWindow.LineBuilders.MAGIC_ITEM(item,false)
        assert(line.value().string==' '..p.cost..'/500' and line.onClick()==item and line.tooltip()=='native-tooltip')
        I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=true,weaponChargeCostReduction=.4}end}
        callbacks.magic(item,view)
        assert(view.content.padding.content.tooltip.content.requiemMeleeChargeCost.props.text
            ==(p.cost==12 and '7.2' or '6')..' per hit')
        I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=false}end}
        callbacks.inventory(sword,view)
        assert(view.content.padding.content.tooltip.content.effects==originalEffects,
            'new weapon rows leaked into reused existing-artifact layout')
    end
end
print('Seventh reviewed UI: ten exact paid payloads/quotes anddiscounts; Winterwound3s slow, JinkswordonlyFatigue/noParalysis andTrackerpaidFrost; no nativeoldpayload/extra passive/mental/Impact text, registeredorigins andcallbacks/reusedlayouts passed')

-- Final two original casting staves share the existing one-use charge UI and
-- inert native display rows. Their descriptions explain the ordinary owners.
for _,case in ipairs({
    {fleshChannel,'bm_ebony_staff_necro',1500,50,'Bonewalker base 60s; ordinary summon perks'},
    {luckyBreak,'lucky_break',1000,20,'One self heal; base 40; ordinary healing perks'},
})do
    local p=case[1]
    assert(p.recordId==case[2] and p.maxCharge==case[3] and p.chargeCost==case[4])
    assert(not p.hybridActivation and not p.maintainedBuff and not p.passiveFireResistance)
    for _,origin in ipairs({false,'poison','temper'})do
        local item={recordId=origin and 'registered-'..origin..'-'..p.key or p.recordId,
            originalRecordId=origin and p.recordId or nil,weapon=true,weaponType=5,
            enchant=p.enchantmentId,isValid=staff.isValid,charge=500}
        local view=layout();local nativeEffects=view.content.padding.content.tooltip.content.effects
        callbacks.inventory(item,view);callbacks.magic(item,view)
        local rows=view.content.padding.content.tooltip.content
        assert(rows.effects==nativeEffects and rows.requiemStaffBaseCharge.props.text=='Base '..case[4]
            and rows.requiemStaffCharge.props.text=='500 / '..case[3])
        assert(rows.requiemStaffDescription.props.text==case[5])
        assert(not rows.requiemMeleeChargeCost and not rows.requiemMeleeDescription
            and not rows.requiemArtifactImpactDescription and not rows.requiemHybridChargeCost)
        local line=I.MagicWindow.LineBuilders.MAGIC_ITEM(item,false)
        assert(line.value().string==' '..case[4]..'/500' and line.onClick()==item
            and line.tooltip()=='native-tooltip' and line.icon()=='native.dds')
        hideCharge=true;assert(line.value().string=='');hideCharge=false
        item.charge=500-case[4];assert(line.value().string==' '..case[4]..'/'..item.charge)
        callbacks.inventory(sword,view)
        assert(not view.content.padding.content.tooltip.content.requiemStaffDescription,
            'staff description leaked into a reused contact-source layout')
    end
    local foreign={recordId='foreign-'..p.key,weapon=true,weaponType=5,enchant=p.enchantmentId,isValid=staff.isValid}
    local view=layout();local original=view.content.padding.content.tooltip.content
    callbacks.inventory(foreign,view)
    assert(view.content.padding.content.tooltip.content==original and not bows.meleeSource(foreign),
        'private staff ENCH admitted a foreign weapon')
end
for _,lang in ipairs({'ru','en'})do
    local file=assert(io.open('l10n/Requiem/'..lang..'.yaml'));local text=file:read('*a');file:close()
    for _,key in ipairs({'StaffFleshChannelDescription','StaffLuckyBreakDescription'})do
        local _,count=text:gsub('\n'..key..':','');assert(count==1,lang..' missing/duplicate '..key)
    end
    assert(text:match('\nStaffFleshChannelDescription:[^\n]*{duration}'))
    assert(text:match('\nStaffLuckyBreakDescription:[^\n]*{healing}'))
end
print('Final castingstaff UI: Bonewalkerbase60s/1500/50 and oneHealbase40/1000/20, actual ordinary descriptions; inertnative rows/read-onlycharge, nativecallbacks/hidden/reusedlayouts, exact and registeredorigins/foreign guards/RUEN passed')

-- Native projectile effects already have their real rows. The owned weapon UI
-- must leave the native layout, callbacks and single-use source presentation.
local projectiles=assert(balance.enchantingMvp.projectileEnchantments)
assert(#projectiles.profiles==56 and projectiles.durationSeconds==1)
local projectileTypes={}
for _,p in ipairs(projectiles.profiles)do
    local row=p.effects[1]
    local effect={id=row.id,range=1,area=0,duration=row.duration,
        magnitudeMin=row.magnitude,magnitudeMax=row.magnitude}
    enchantments[p.enchantmentId]={id=p.enchantmentId,type=1,isAutocalc=false,cost=0,charge=0,effects={effect}}
    local item={recordId=p.recordId,weapon=true,weaponType=p.sourceWeaponType,enchant=p.enchantmentId,
        projectile=true,isValid=staff.isValid}
    assert(item.weaponType==11 or item.weaponType==12 or item.weaponType==13)
    projectileTypes[item.weaponType]=true
    assert(not bows.meleeSource(item) and not bows.source(item),'projectile acquired a paid weapon enchantment source')
    local view=layout();local rows=view.content.padding.content.tooltip.content
    local nativeEffects=rows.effects
    nativeEffects.content=content({{name='nativeProjectileEffect',props={text=formatPayload(effect,false)}}})
    callbacks.inventory(item,view);callbacks.magic(item,view)
    assert(view.content.padding.content.tooltip.content==rows and rows.effects==nativeEffects
        and rows.effects.content[1].props.text==formatPayload(effect,false),'owned adapter replaced native projectile rows')
    assert(not rows.requiemStaffBaseCharge and not rows.requiemStaffCharge
        and not rows.requiemMeleeChargeCost and not rows.requiemBowChargeCost and not rows.requiemMeleeDescription)
    local line=I.MagicWindow.LineBuilders.MAGIC_ITEM(item,false)
    assert(line==lastOriginal and line.value==lastOriginalValue and line.onClick()==item
        and line.tooltip()=='native-tooltip','native projectile line was wrapped by paid-item UI')
end
assert(projectileTypes[11] and projectileTypes[12] and projectileTypes[13],'native thrown/arrow/bolt UI coverage missing')
print('Native projectile UI: all56 real elemental rows/arrow+bolt+thrown classes preserved, no ownedcharge/source/cost/wrapper or callback changes')

do
    local sawStaff,sawArtifact,sawGeneric,sawBound,sawNative,sawUnknown,sawPartial=false,false,false,false,false,false,false
    for _,call in ipairs(presentationCalls)do
        local options=assert(call.options)
        if call.item==staff then sawStaff=true;assert(options.skipEffects==true and options.effects==nil)end
        if call.item==sword then sawArtifact=true;assert(options.skipEffects==true and options.effects==nil)end
        if call.item.recordId==ordinaryFire.recordId then
            sawGeneric=true
            assert(options.effects==enchantments[ordinaryFire.enchantmentId..'_payload'].effects
                and options.skipEffects==nil,'generic selector did not supply its exact real payload')
        end
        if call.item.recordId=='Generated:tooltip-bound'then
            sawBound=true;assert(options.effects==enchantments.bound_melee_payload.effects)
        end
        if call.item==auriel then
            sawNative=true;assert(type(options.chargeQuote)=='table')
            assert(options.onHit==true,'bow contact presentation lost its on-hit context')
            for key in pairs(options)do assert(key=='chargeQuote'or key=='onHit','native bow acquired effect override')end
        end
        if call.item==ordinary then
            sawUnknown=true;assert(options.chargeQuote==nil)
            for key in pairs(options)do assert(key=='chargeQuote','unknown source acquired effect override')end
        end
        if call.item.impactArtifact=='sunder'then
            sawPartial=true
            local p=balance.enchantingMvp.reviewedUniqueMelee.byKey.sunder
            assert(options.effects==enchantments[p.enchantmentId..'_payload'].effects
                and options.skipEffects==nil,'physical-only Sunder paragraph hid its magical contact payload')
        end
    end
    assert(sawStaff and sawArtifact and sawGeneric and sawBound and sawNative and sawUnknown and sawPartial,
        'inventory wrapper option coverage is incomplete')
    local sawPassive=false
    for _,call in ipairs(passivePresentationCalls)do
        if call.name=='requiemMeleePassive'then
            sawPassive=true
            assert(call.effect.id=='resistmagicka' and call.effect.magnitudeMin==15
                and call.effect.magnitudeMax==15 and call.constant==true,
                'equipped passive was not passed with its actual constant magnitude')
        end
    end
    assert(sawPassive)
    local count=#presentationCalls
    callbacks.magic(staff,layout());callbacks.magic(mage,layout())
    assert(#presentationCalls==count,'magic-menu adapter entered the inventory-only presentation module')
end
print('Inventory wrapper contract: complete staff/artifact paragraphs, exact generic/Bound payloads, native/unknown fallback and constant passive15; MWE remains separate')

do
    local function runDetailedInventoryPresentation()
    -- End-to-end inventory callbacks now use the actual formatter, rather than
    -- the spy above. The fixture mirrors IE's supported entry getter, including
    -- its MagicWindow custom-spell override, and gives records localized prose.
    local core=package.loaded['openmw.core']
    local ui=package.loaded['openmw.ui']
    ui.TYPE.Image='Image'
    package.loaded['openmw.util'].color={rgb=function(r,g,b)return {r=r,g=g,b=b}end}
    I.InventoryExtender.Constants={Colors={GOLD='gold'}}
    I.Combat={getRequiemWeaponDisplayStats=function(item)
        if not item.weapon then return nil end
        if item.weaponType==9 then
            return {kind='weapon',mode='ranged',maxDamage=88.6,
                armorPenetration={min=.35,max=.35},armorPenetrationMode='Bow'}
        end
        return {kind='weapon',mode='melee',maxDamage=999,
            directionalDamage={chop={normal=12,power=90},slash={normal=15,power=100},thrust={normal=9,power=120}},
            armorPenetration={penetratingAttack='thrust',thrust={min=.1,max=.2}}}
    end}
    local function inventoryLayout()
        local view=layout()
        local children=view.content.padding.content.tooltip.content
        local charge=children.charge
        charge.content=content({{name='value',content=content({
            {type='Image',props={relativeSize={x=1,y=1},resource='native-charge-texture'}},
            {props={text='WRONG NATIVE CHARGE'}},
        })}})
        for _,name in ipairs({'chop','slash','thrust','range','speed'})do
            children[#children+1]={name=name,template=templates.BASE.textNormal,props={text='old detailed stat'}}
        end
        children[#children+1]={name='enchantCapacity',props={text='Native capacity'}}
        -- Condensed IE mode puts the original icon pair before enchantments;
        -- the finalizer must move this exact row after the full description.
        table.insert(children,2,{name='weightValue',props={text='native weight/value icons'}})
        view.content.padding.content.tooltip.content=content(children)
        return view
    end
    local function chargeState(view)
        local children=view.content.padding.content.tooltip.content
        assert(children.charge and children.charge.content,'native blue bar was removed')
        local value=children.charge.content.value
        assert(value and value.content,'native blue value container was removed')
        local marker,count,text,fill=nil,0,nil,nil
        for _,child in ipairs(value.content)do
            if child.name=='requiemChargeCostPreview'then marker=child;count=count+1
            elseif child.type=='Image'then fill=child
            elseif child.props and child.props.text then text=child.props.text end
        end
        assert(count<=1,'charge preview overlay duplicated on reuse')
        return marker,text,fill
    end
    local function assertCharge(view,current,maximum,cost,label)
        local marker,text,fill=chargeState(view)
        local fraction=math.max(0,math.min(current,maximum))/maximum
        assert(math.abs(fill.props.relativeSize.x-fraction)<1e-9,'bar uses stale/incorrect charge pool')
        if current>0 and cost>0 then
            assert(marker and marker.props.color=='gold','actual owned quote has no cost marker')
            assert(math.abs(marker.props.relativeSize.x-math.min(current,cost)/maximum)<1e-9,
                'bar highlights wrong gameplay charge cost: '..tostring(marker.props.relativeSize.x*maximum)..' ~= '..tostring(math.min(current,cost)))
            assert(math.abs(marker.props.relativePosition.x-math.max(0,current-cost)/maximum)<1e-9,
                'cost marker is not at the filled trailing edge')
        else assert(not marker,'zero charge/cost produced a marker')end
        local expected=label or tostring(current)..'/'..tostring(maximum)
        assert(text==expected,'charge caption '..tostring(text)..' ~= '..expected)
    end
    local function assertClean(view,expectedDamage,expectedAP)
        local children=view.content.padding.content.tooltip.content
        assert(children.requiemCompactDamage.props.text=='requiemDamage: '..(expectedDamage or '15'))
        assert(children.requiemCompactPenetration.props.text==(expectedAP or 'requiemApThrust: 10%'))
        for _,name in ipairs({'chop','slash','thrust','range','speed','castType','castCost','cost',
            'requiemStaffCharge','requiemStaffBaseCharge','requiemBowChargeCost','requiemMeleeChargeCost',
            'requiemHybridChargeCost','requiemMeleeCastType','requiemCurrentAmmo'})do
            assert(not children[name],'compact inventory retained '..name)
        end
        assert(not children.enchantCapacity and not children.requiemStaffCapacity,
            'compact inventory retained enchantment capacity')
        assert(children[#children].name=='weightValue','native weight/value icons are not at the bottom')
    end
    local real=dofile('scripts/Requiem/inventory_enchantment_presentation.lua')
    package.loaded['scripts.Requiem.inventory_enchantment_presentation']=real
    local publicHelperCalls,nativeCostHelperCalls=0,0
    I.InventoryExtender.Helpers={createSpellEffectString=formatPayload,
        getModifiedSpellCost=function(enchantId,isEnchantment)
            nativeCostHelperCalls=nativeCostHelperCalls+1
            assert(enchantId=='generic_bow' and isEnchantment==true,
                'native cost helper called for an owned selector or as a spell')
            return 6 -- ENCH raw10, native Enchant-skill-adjusted debit at skill50.
        end,
        getTooltipMagicEffectEntries=function(item)
            publicHelperCalls=publicHelperCalls+1
            local record=package.loaded['openmw.types'].Weapon.record(item)
            local enchant=enchantments[record.enchant]
            local override=I.MagicWindow.Spells and I.MagicWindow.Spells.getCustomSpell(record.enchant)
            local entries={}
            if enchant then
                for _,effect in ipairs(override and override.effects or enchant.effects)do
                    entries[#entries+1]={effect=effect,visible=true,
                        text=formatPayload(effect,enchant.type==core.magic.ENCHANTMENT_TYPE.ConstantEffect)}
                end
            end
            return entries
        end}
    local function rows(view)return view.content.padding.content.tooltip.content end
    local function read(path)
        local f=assert(io.open(path));local text=f:read('*a');f:close();return text
    end
    local function localText(lang,key)
        return assert(read('l10n/Requiem/'..lang..'.yaml'):match('\n'..key..': "([^\n]*)"'),key)
    end
    -- Exercise the actual EquipmentStats enchantment finalizer, rather than a
    -- copied equivalent: either public callback can be registered last.
    local integration=read('scripts/Requiem/inventory_extender_integration.lua')
    local body=assert(integration:match('local function patchEquipmentEnchantmentDescriptions(.-)\nlocal function patchWeaponPoisonTooltip'))
    local finalizerFactory=assert(loadstring('return function'..body))
    setfenv(finalizerFactory,setmetatable({
        enchantmentPresentation=real,
        types=package.loaded['openmw.types'],
        l10n=core.l10n('Requiem'),formatWeight=tostring,
        tooltipInner=function(view)return rows(view)end,
        findNamed=function(children,name)
            for _,row in ipairs(children)do if row.name==name then return row end end
        end,
    },{__index=_G}))
    local equipmentFinalizer=finalizerFactory()
    local function paragraph(row)
        assert(row and row.template==templates.BASE.textParagraph and row.props.size.x==320
            and row.props.size.y==0 and row.props.autoSize==true and not row.content,
            'inventory effect must be bounded prose with no icon children')
        return row.props.text
    end
    I.RequiemPerks=nil
    for _,lang in ipairs({'ru','en'})do
        local fireDescription=lang=='ru' and 'Наносит урон огнём в течение указанного времени.'
            or 'Deals fire damage over the stated time.'
        core.magic.effects.records.firedamage.description=fireDescription
        core.magic.effects.records.frostdamage={name='Frost Damage',hasMagnitude=true,hasDuration=true,
            description=lang=='ru' and 'Наносит урон холодом.' or 'Deals frost damage.'}
        core.magic.effects.records.requiem_slow_movement={name=localText(lang,'MovementSlowEffectName'),
            description=localText(lang,'MovementSlowEffectDescription'),hasMagnitude=true,hasDuration=true}
        core.magic.effects.records.shockdamage.description=lang=='ru'
            and 'Наносит урон электричеством.' or 'Deals shock damage.'
        core.magic.effects.records.resistmagicka.description=lang=='ru'
            and 'Повышает сопротивление магии на указанный процент.' or 'Raises magic resistance by the stated percentage.'

        local fullView=inventoryLayout();local charge=rows(fullView).charge
        callbacks.inventory(staff,fullView)
        assert(not rows(fullView).effects and rows(fullView).requiemStaffDescription,
            'complete staff description retained its compact selector row')
        assert(rows(fullView).charge==charge)
        assertClean(fullView)
        assertCharge(fullView,staff.charge or 600,600,60)
        local mweView=layout();local mweEffects=rows(mweView).effects
        callbacks.magic(staff,mweView)
        assert(rows(mweView).effects==mweEffects and rows(mweView).requiemStaffDescription,
            'inventory-only detail policy changed the magic-menu staff rows')

        local simple={recordId=ordinaryFire.recordId,weapon=true,weaponType=1,
            enchant=ordinaryFire.enchantmentId,isValid=staff.isValid,charge=91}
        local reuse=inventoryLayout();charge=rows(reuse).charge
        local before=publicHelperCalls
        callbacks.inventory(simple,reuse)
        assert(publicHelperCalls==before,'generic empty selector queried the native visible effect list')
        assert(#rows(reuse).effects.content==1)
        assert(paragraph(rows(reuse).effects.content[1])=='Fire Damage 5')
        assert(rows(reuse).charge==charge)
        assertClean(reuse)
        assertCharge(reuse,91,200,2)
        callbacks.inventory(simple,reuse)
        assert(#rows(reuse).effects.content==1,'generic inventory description duplicated')
        assertClean(reuse);assertCharge(reuse,91,200,2)

        local slow=balance.enchantingMvp.reviewedUniqueMelee.byKey.solvistapp
        local mixed={recordId=slow.recordId,weapon=true,weaponType=slow.sourceWeaponType,
            enchant=slow.enchantmentId,isValid=staff.isValid,charge=500}
        callbacks.inventory(mixed,reuse)
        assert(#rows(reuse).effects.content==2 and not rows(reuse).requiemMeleeDescription)
        local slowText=paragraph(rows(reuse).effects.content[2])
        assert(slowText==localText(lang,'MovementSlowEffectName')..' 20%, 3 s',
            'mixed native/custom payload lost its concise magnitude/duration')

        local mercy={recordId=bitterMercy.recordId,weapon=true,weaponType=6,
            enchant=bitterMercy.enchantmentId,isValid=staff.isValid,charge=1234}
        callbacks.inventory(mercy,reuse)
        assert(not rows(reuse).effects and rows(reuse).requiemStaffDescription.props.text=='30 shock; 100 WP while held',
            'complete hybrid paragraph lost contact/held effect or retained duplicate markers')
        assertClean(reuse);assertCharge(reuse,1234,1500,10)

        callbacks.inventory(mage,reuse)
        assert(rows(reuse).effects and #rows(reuse).effects.content==1
            and not rows(reuse).requiemStaffDescription and not rows(reuse).requiemHybridChargeCost)
        local passiveText=paragraph(rows(reuse).requiemMeleePassive)
        assert(passiveText=='EnchantingTriggerConstant: Resist Magicka 15%',
            'equipped passive lost its constant trigger or actual percentage')
        callbacks.inventory(sword,reuse)
        assert(not rows(reuse).effects and not rows(reuse).requiemMeleePassive
            and rows(reuse).requiemMeleeDescription.props.text=='30 fire on hit',
            'reused artifact layout retained generic payload/passive rows')
        callbacks.inventory(simple,reuse)
        assert(#rows(reuse).effects.content==1 and not rows(reuse).requiemMeleeDescription
            and paragraph(rows(reuse).effects.content[1])=='Fire Damage 5',
            'generic source did not restore its logical detailed payload after an artifact')

        local sunderProfile=balance.enchantingMvp.reviewedUniqueMelee.byKey.sunder
        local paidSunder={recordId=sunderProfile.recordId,weapon=true,weaponType=sunderProfile.sourceWeaponType,
            enchant=sunderProfile.enchantmentId,isValid=staff.isValid,charge=500,impactArtifact='sunder'}
        callbacks.inventory(paidSunder,reuse)
        assert(#rows(reuse).effects.content==1
            and paragraph(rows(reuse).effects.content[1])=='Shock Damage 40',
            'Sunder physical paragraph hid detailed Shock40 contact damage')
        assert(rows(reuse).requiemArtifactImpactDescription.props.text=='50% stagger; 50% knockdown; 1.5s'
            and not rows(reuse).requiemMeleeDescription,'Sunder needs one physical explanation plus magical payload')

        for _,equipmentFirst in ipairs({true,false})do
            local ordered=inventoryLayout()
            local function update(item)
                if equipmentFirst then equipmentFinalizer(item,ordered);callbacks.inventory(item,ordered)
                else callbacks.inventory(item,ordered);equipmentFinalizer(item,ordered)end
            end
            for _,item in ipairs({simple,staff,simple,paidSunder,mage,sword,simple,mercy,simple})do
                update(item);update(item)
                local actual=rows(ordered)
                assertClean(ordered)
                local info=package.loaded['scripts.Requiem.enchanting_rules'].rechargeInfo(item)
                local maximum,current=info.maxCharge,info.currentCharge
                local _,_,fill=chargeState(ordered)
                assert(fill.props.relativeSize.x==current/maximum,'callback order lost live owned charge')
                if item==staff or item==sword or item==mercy then
                    assert(not actual.effects,'callback ordering restored compact duplicate selector rows')
                else
                    assert(actual.effects and #actual.effects.content==1,
                        'callback ordering erased/duplicated a native-empty selector logical payload')
                    local text=paragraph(actual.effects.content[1])
                    local expected=item==paidSunder and 'Shock Damage 40'
                        or item==mage and 'Damage Magicka 60' or 'Fire Damage 5'
                    assert(text==expected,'callback ordering left a stale source effect: '..text..' ~= '..expected)
                end
                if item==paidSunder then
                    local count=0
                    for _,row in ipairs(actual)do if row.name=='requiemArtifactImpactDescription'then count=count+1 end end
                    assert(count==1 and not actual.requiemMeleeDescription,
                        'callback ordering removed or duplicated the physical Sunder paragraph')
                else assert(not actual.requiemArtifactImpactDescription,'Sunder Impact leaked to the next source')end
                if item==mage then
                    assert(paragraph(actual.requiemMeleePassive)=='EnchantingTriggerConstant: Resist Magicka 15%')
                else assert(not actual.requiemMeleePassive,'callback ordering retained Magebane passive on another source')end
            end
        end

        local nativeView=inventoryLayout();local nativeCharge=rows(nativeView).charge
        local costCallsBeforeOwnedBow=nativeCostHelperCalls
        callbacks.inventory(generic,nativeView)
        assert(nativeCostHelperCalls==costCallsBeforeOwnedBow,
            'Requiem-owned bow was double-scaled through native Enchant skill')
        assert(paragraph(rows(nativeView).effects.content[1])=='Fire Damage 10'
            and rows(nativeView).charge==nativeCharge,'native bow description lost charge or prose')
        assertClean(nativeView,'89','ArmorPenetrationBow: 35%')
        assertCharge(nativeView,40,100,10)
        I.MagicWindow.Spells={getCustomSpell=function(id)
            if id=='generic_bow'then return {effects={{id='firedamage',magnitudeMin=77,magnitudeMax=77,
                duration=2,range=1,area=0}}}end
        end}
        callbacks.inventory(generic,nativeView)
        assert(paragraph(rows(nativeView).effects.content[1])=='Fire Damage 77/s, 2 s',
            'inventory public effect override was replaced by stale native data')
        I.MagicWindow.Spells=nil

        -- The same raw10 ENCH on an unowned nonbow weapon pays the engine's
        -- skill-adjusted6 first. Its quote must follow that public IE result.
        local nativeWeapon={recordId='foreign-engine-weapon',weapon=true,weaponType=1,
            enchant='generic_bow',isValid=staff.isValid,charge=40}
        assert(not bows.source(nativeWeapon) and not bows.meleeSource(nativeWeapon),
            'native quote fixture accidentally entered a Requiem charge owner')
        local nativeOnly=inventoryLayout()
        for _,equipmentFirst in ipairs({true,false})do
            if equipmentFirst then
                equipmentFinalizer(nativeWeapon,nativeOnly);callbacks.inventory(nativeWeapon,nativeOnly)
            else
                callbacks.inventory(nativeWeapon,nativeOnly);equipmentFinalizer(nativeWeapon,nativeOnly)
            end
            assertCharge(nativeOnly,40,100,6)
            assertClean(nativeOnly)
        end
        assert(nativeCostHelperCalls>costCallsBeforeOwnedBow,'native public cost helper was not used')
        local nativeCostHelper=I.InventoryExtender.Helpers.getModifiedSpellCost
        for _,failure in ipairs({'absent','throwing','negative','nan','infinite'})do
            if failure=='absent'then I.InventoryExtender.Helpers.getModifiedSpellCost=nil
            elseif failure=='throwing'then
                I.InventoryExtender.Helpers.getModifiedSpellCost=function()error('optional helper failed')end
            else
                I.InventoryExtender.Helpers.getModifiedSpellCost=function()
                    return failure=='negative' and -1 or failure=='nan' and 0/0 or math.huge
                end
            end
            callbacks.inventory(nativeWeapon,nativeOnly)
            local marker=chargeState(nativeOnly)
            assert(not marker and rows(nativeOnly).charge,
                'unavailable native cost left a guessed/stale marker or removed the bar')
            I.InventoryExtender.Helpers.getModifiedSpellCost=nativeCostHelper
            callbacks.inventory(nativeWeapon,nativeOnly)
            assertCharge(nativeOnly,40,100,6)
        end

        -- Active weapon perks discount contact costs; prepared staff/channel
        -- costs keep their existing owner policy. The hybrid bar previews the
        -- next contact, independently of its optional held upkeep.
        I.RequiemPerks={getEnchantingStatus=function()
            return {fundamentals=true,weaponChargeCostReduction=.4}
        end}
        for _,case in ipairs({
            {item=simple,current=91,maximum=200,cost=1.2},
            {item=generic,current=40,maximum=100,cost=6,damage='89',ap='ArmorPenetrationBow: 35%'},
            {item=staff,current=staff.charge or 600,maximum=600,cost=60},
            {item=channel,current=597,maximum=600,cost=30,label='597 / 600 · 30/s'},
            {item=mercy,current=1234,maximum=1500,cost=6},
        })do
            callbacks.inventory(case.item,reuse);callbacks.inventory(case.item,reuse)
            equipmentFinalizer(case.item,reuse)
            assertClean(reuse,case.damage,case.ap)
            assertCharge(reuse,case.current,case.maximum,case.cost,case.label)
        end
        -- The same quote owners also include actual worn charge-reduction
        -- effects. Supplying the real local actor also enables the shared
        -- local-perk path used by prepared staff/channel payments.
        local savedSelf=package.loaded['openmw.self']
        local savedPure=package.loaded['scripts.Requiem.pure_bonuses']
        local previewActor={}
        package.loaded['openmw.self']=previewActor
        package.loaded['scripts.Requiem.pure_bonuses']={effectMagnitude=function(actor,key)
            assert(actor==previewActor and key=='weaponChargeCostReduction')
            return 20
        end}
        for _,case in ipairs({
            {item=simple,current=91,maximum=200,cost=1},
            {item=generic,current=40,maximum=100,cost=4,damage='89',ap='ArmorPenetrationBow: 35%'},
            {item=nativeWeapon,current=40,maximum=100,cost=2.4},
            {item=healing,current=560,maximum=600,cost=16},
            {item=channel,current=597,maximum=600,cost=12,label='597 / 600 · 12/s'},
            {item=mercy,current=1234,maximum=1500,cost=4},
        })do
            callbacks.inventory(case.item,reuse);equipmentFinalizer(case.item,reuse)
            assertClean(reuse,case.damage,case.ap)
            assertCharge(reuse,case.current,case.maximum,case.cost,case.label)
        end
        package.loaded['openmw.self']=savedSelf
        package.loaded['scripts.Requiem.pure_bonuses']=savedPure
        I.RequiemPerks=nil

        -- Charged clothing is owned by EquipmentStats. The staff callback sees
        -- no weapon source, so either callback order must retain that exact
        -- channel/release quote rather than clear it or copy another item's.
        local nativeTypes=package.loaded['openmw.types']
        nativeTypes.Armor={objectIsInstance=function()return false end}
        nativeTypes.Clothing={objectIsInstance=function(item)return item.clothing end,
            record=function(item)return {enchant=item.enchant}end}
        enchantments.tooltip_active_apparel={type=core.magic.ENCHANTMENT_TYPE.CastOnUse,
            cost=0,charge=200,effects={{id='firedamage',magnitudeMin=3,magnitudeMax=3,duration=1,range=0}}}
        for _,equipmentFirst in ipairs({true,false})do
            local apparelView=inventoryLayout()
            for _,case in ipairs({
                {charged={castType='channel'},params={charge=87,maxCharge=200,rate=4.5},
                    cost=4.5,label='87 / 200 · 5/s'},
                {charged={castType='release'},params={charge=80,maxCharge=200,cost=12},cost=12},
            })do
                local apparel={clothing=true,enchant='tooltip_active_apparel',isValid=staff.isValid}
                for _=1,2 do
                    if equipmentFirst then
                        equipmentFinalizer(apparel,apparelView,case.charged,case.params)
                        callbacks.inventory(apparel,apparelView)
                    else
                        callbacks.inventory(apparel,apparelView)
                        equipmentFinalizer(apparel,apparelView,case.charged,case.params)
                    end
                    assertCharge(apparelView,case.params.charge,case.params.maxCharge,case.cost,case.label)
                    assert(rows(apparelView)[#rows(apparelView)].name=='weightValue')
                    assert(not rows(apparelView).castType and not rows(apparelView).castCost)
                end
            end
        end

        local unknownView=inventoryLayout();local original=rows(unknownView)
        callbacks.inventory(ordinary,unknownView)
        assert(rows(unknownView).effects==original.effects and rows(unknownView).charge==original.charge
            and rows(unknownView).weightValue==original.weightValue,
            'unavailable unknown enchantment replaced existing foreign rows')
        assertClean(unknownView)
    end
    assert(publicHelperCalls>0,'representative public IE helper path was not exercised')
    end
    runDetailedInventoryPresentation()
end
print('Real compact inventory integration: RU/EN prose, one ordinary damage/AP, perk-aware native charge overlays, footer icons, logical payload and both callback orders/reuse; unchanged MWE passed')

-- New final LOAD rows: native world summaries must not duplicate full menu
-- paragraphs, and Auriel retains a detailed inventory explanation.
do
    local display=require('scripts.Requiem.equipment_display_effects')
    local old=enchantments[bowCfg.auriel.enchantmentId].effects
    enchantments[bowCfg.auriel.enchantmentId].effects={display.descriptionEffect('aurielSunburst')}
    for _,modify in ipairs({callbacks.inventory,callbacks.magic})do
        local view=layout();modify(auriel,view)
        local rows=view.content.padding.content.tooltip.content
        assert(not rows.effects and rows.requiemBowDescription,'Sunburst summary displaced its full menu description')
        modify(auriel,view)
        local count=0
        for _,row in ipairs(view.content.padding.content.tooltip.content)do
            if row.name=='requiemBowDescription'then count=count+1 end
        end
        assert(count==1,'repeated callback duplicated the full Sunburst description')
    end
    enchantments[bowCfg.auriel.enchantmentId].effects=old
    old=enchantments[chrysamere.enchantmentId].effects
    enchantments[chrysamere.enchantmentId].effects={old[1],
        display.descriptionEffect('ItemSummaryActiveChrysamereHealing'),
        display.descriptionEffect('ItemSummaryActiveChrysamereFireResistance')}
    local item={recordId=chrysamere.recordId,weapon=true,weaponType=2,
        enchant=chrysamere.enchantmentId,isValid=staff.isValid}
    local view=layout();callbacks.magic(item,view)
    local rows=view.content.padding.content.tooltip.content
    assert(not rows.effects and rows.requiemStaffDescription,'Chrysamere summaries duplicated its full paragraph')
    enchantments[chrysamere.enchantmentId].effects=old
    local intrinsic=balance.itemWorldSummary.intrinsicItems[1]
    enchantments[intrinsic.enchantmentId]={id=intrinsic.enchantmentId,type=3,
        isAutocalc=false,cost=0,charge=0,effects={display.descriptionEffect('staggerForce'),
            display.descriptionEffect('powerKnockdown')}}
    item={recordId=intrinsic.recordId,weapon=true,weaponType=4,physicalArtifact=true,
        enchant=intrinsic.enchantmentId,isValid=staff.isValid}
    view=layout();callbacks.magic(item,view);rows=view.content.padding.content.tooltip.content
    assert(not rows.effects and rows.requiemArtifactImpactDescription,
        'intrinsic summaries duplicated full Impact description or queried charge')
end
print('PASS final world descriptors -> IE/MWE: Auriel full Sunburst prose and repeated callbacks, Chrysamere three-property paragraph without duplicate native summary group')

-- The real registered callbacks keep factual staff text local to IE. The
-- dedicated helper has its own real-owner test; this fixture verifies routing,
-- duplicate duration removal and restoration when the same layout is reused.
do
    local helperId='scripts.Requiem.staff_inventory_description'
    local savedHelper=package.loaded[helperId]
    local savedConjuration=I.RequiemConjuration
    local helperCalls,previewCalls=0,0
    local returnFacts=true
    package.loaded[helperId]={description=function(profile,translate)
        helperCalls=helperCalls+1
        assert(profile==fleshChannel and type(translate)=='function')
        if returnFacts then return 'Compact Bonewalker: 120 s.',{summonDuration=true}end
    end}
    I.RequiemConjuration={getDurationPreview=function(id)
        previewCalls=previewCalls+1
        assert(id==fleshChannel.spellId)
        return{normalDuration=120}
    end}
    local item={recordId=fleshChannel.recordId,weapon=true,weaponType=5,
        enchant=fleshChannel.enchantmentId,isValid=staff.isValid}
    local function tooltipRows(view)return view.content.padding.content.tooltip.content end
    local magicView=layout()
    callbacks.magic(item,magicView)
    local ownerText=assert(tooltipRows(magicView).requiemStaffDescription).props.text
    assert(ownerText~='Compact Bonewalker: 120 s.' and helperCalls==0,
        'MWE called equipment-only compact formatter')
    assert(tooltipRows(magicView).requiemStaffSummonDuration,
        'MWE lost its existing owner duration')
    local inventoryView=layout()
    for _=1,2 do
        callbacks.inventory(item,inventoryView)
        local current=tooltipRows(inventoryView)
        assert(current.requiemStaffDescription.props.text=='Compact Bonewalker: 120 s.',
            'IE retained the generic owner paragraph')
        assert(not current.requiemStaffSummonDuration,'IE duplicated a duration included in compact facts')
        local paragraphs=0
        for _,row in ipairs(current)do
            if row.name=='requiemStaffDescription'then paragraphs=paragraphs+1 end
        end
        assert(paragraphs==1,'repeated IE callback duplicated the staff paragraph')
    end
    local inventoryCalls=helperCalls
    callbacks.magic(item,inventoryView)
    assert(helperCalls==inventoryCalls,'MWE invoked the IE formatter on a reused layout')
    assert(tooltipRows(inventoryView).requiemStaffDescription.props.text==ownerText
        and tooltipRows(inventoryView).requiemStaffSummonDuration,
        'MWE did not restore its owner paragraph and duration after IE layout reuse')
    returnFacts=false
    callbacks.inventory(item,inventoryView)
    assert(tooltipRows(inventoryView).requiemStaffDescription.props.text==ownerText
        and tooltipRows(inventoryView).requiemStaffSummonDuration,
        'nil compact result displaced the authored description or duration')
    assert(helperCalls==inventoryCalls+1 and previewCalls>0,'targeted callbacks were not exercised')
    package.loaded[helperId]=savedHelper
    I.RequiemConjuration=savedConjuration
end
io.write('PASS: actual staff IE-only fact replacement, duration deduplication, MWE isolation/layout restoration and nil owner fallback\n')

-- OpenMW exposes a registered PLAYER script's interface, not the script's
-- private functions. Exercise the same handoff as the personal inventory.
do
    I.InventoryExtender, I.MagicWindow, I.RequiemPerks = nil, nil, nil
    I[adapter.interfaceName] = adapter.interface
    local types = require('openmw.types')
    for _, name in ipairs({'Armor','Potion'}) do
        types[name] = {objectIsInstance=function() return false end}
    end
    package.loaded['openmw.self'] = {}
    storageSections.RequiemWeaponPoisonCache = {}
    package.loaded['scripts.Requiem.item_picker_ui'] = {itemTooltipSpec=function() return {} end}
    local details = require('scripts.Requiem.inventory_window_details')
    local function card(id, enchant, weaponType)
        return details.describe({recordId=id, enchant=enchant, weapon=true, weaponType=weaponType,
            type=types.Weapon, isValid=staff.isValid}, 'weapons')
    end
    local bowText = card('generated-other-bow', 'generic_bow', types.Weapon.TYPE.MarksmanBow)
    assert(bowText:find('10 per arrow',1,true) and bowText:find('WeaponStrikeTrigger',1,true))
    local meleeText = card(goldbrand.recordId, goldbrand.enchantmentId, types.Weapon.TYPE.LongBladeOneHand)
    assert(meleeText:find('per hit',1,true) and meleeText:find('fire on hit',1,true))
    local passiveText = card(sanguine.recordId, sanguine.enchantmentId, types.Weapon.TYPE.MarksmanBow)
    assert(not passiveText:find('per arrow',1,true))
end
print('PASS: personal inventory uses the registered weapon detail provider without Extenders for enchanted bows, melee and passive weapons')
