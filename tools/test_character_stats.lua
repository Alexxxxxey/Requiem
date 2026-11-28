-- The actual Requiem-owned reader must provide precisely the screenshot rows
-- with SWE absent. Values still come from the established gameplay owners.
local function locale(name)
    local f=assert(io.open('l10n/Requiem/'..name..'.yaml'));local source=f:read('*a');f:close()
    local strings={}
    for key,value in source:gmatch('\n([%w_]+): "([^\n]*)"')do strings[key]=value end
    local block,lines
    local function finish()
        if block then strings[block]=table.concat(lines,'\n');block=nil end
    end
    for line in (source..'\n'):gmatch('([^\n]*)\n')do
        if block and line:sub(1,2)=='  'then lines[#lines+1]=line:sub(3)
        else finish();block=line:match('^([%w_]+): |%-$');if block then lines={}end end
    end
    finish()
    for key,value in pairs(strings)do strings[key]=value:gsub('\\n','\n'):gsub('\\"','"')end
    return function(key,params)return (assert(strings[key],name..':'..key):gsub('{([%w_]+)}',function(param)
        return assert(params and params[param],key..':'..param)
    end))end
end
local expected={'StatsHealthFormula','StatsMagickaFormula','StatsFatigueFormula',
    'StatsDamageMeleeLabel','StatsDamageShortLabel','StatsDamageRangedLabel','StatsDamageUnarmedLabel',
    'StatsAP_shortblade_1h','StatsAP_sword_1h','StatsAP_waraxe_1h','StatsAP_mace_1h',
    'StatsAP_greatsword_2h','StatsAP_battleaxe_2h','StatsAP_warhammer_2h','StatsAP_staff_2h','StatsAP_spear_2h',
    'StatsAP_bow','StatsAP_crossbow','StatsAP_thrown',
    'StatsArmorRatingLabel','StatsPhysicalReductionLabel','StatsCurrentImpactResistance',
    'StatsDefenseMagicLabel','StatsDefenseAbsorptionLabel','StatsDefenseFireLabel','StatsDefenseFrostLabel',
    'StatsDefenseShockLabel','StatsDefensePoisonLabel','StatsDefenseCommonDiseaseLabel','StatsDefenseBlightDiseaseLabel',
    'StatsSpecialPhysicalReductionLabel','StatsSpecialMagicReductionLabel','StatsSpecialElementalReductionLabel',
    'StatsSpecialFireReductionLabel','StatsSpecialFrostReductionLabel','StatsSpecialShockReductionLabel','StatsSpecialPoisonReductionLabel',
    'StatsHealthRegenerationLabel','StatsMagickaRegenerationLabel','StatsFatigueRegenerationLabel',
    'StatsMovementSpeedLabel','StatsCarryCapacityLabel','StatsCurrentMovementNoise'}
for _,language in ipairs({'ru','en'})do
    local L=locale(language)
    local resourceNames=language=='ru'and{'Здоровье','Магия','Запас сил'}or{'Health','Magicka','Fatigue'}
    assert(L('StatsHealthFormula')==resourceNames[1]and L('StatsMagickaFormula')==resourceNames[2]
        and L('StatsFatigueFormula')==resourceNames[3],'Resource headings use plain names without Formula')
    assert(L('PerkCharacterStatisticsHoverHint')~='','The Statistics hover instruction is localized')
    assert(not L('PerkCharacterBack'):lower():find('esc',1,true),'Escape belongs only in the adjacent keycap')
    local actor={}
    local scans,resourceScans,combatScans,noiseScans,apScans=0,0,0,0,0
    local derived={strength={value=60,meleeDamagePercent=17.5,attributeMeleeDamagePercent=15,pureMeleeDamagePercent=2.5,
            handToHandFlatBonus=6,attributeHandToHandFlatBonus=4,pureHandToHandFlatBonus=2,carryCapacity=180,
            carryBaseCapacity=150,attributeCarryBonus=20,pureCarryBonus=5,perkCarryBonus=5},
        agility={value=65,shortBladeDamagePercent=20,attributeShortBladeDamagePercent=18,pureShortBladeDamagePercent=2,
            rangedDamagePercent=12,attributeRangedDamagePercent=14,pureRangedDamagePercent=-2},
        endurance={value=60,attributeFatigueRegenPercent=50,pureFatigueRegenPercent=8,mutationFatigueRegenPercent=3},
        speed={value=60,attributeMovementPercent=5,pureMovementPercent=5},runtime={
            maxResources={health=110,magicka=140,fatigue=180},
            resourceMaximums={health={base=70,fortify=40,penalty=0,other=0,total=110},
                magicka={base=80,fortify=60,penalty=0,other=0,total=140},fatigue={base=100,fortify=80,penalty=0,other=0,total=180}},
            defenses={magic={effective=33},spellAbsorption={effective=12},fire={effective=25},
                frost={effective=-10},shock={effective=40},poison={effective=50},
                diseaseCommon={effective=60},diseaseBlight={effective=70}},
            damageTaken={sources={},effective={physical=0,magic=10,fire=0,frost=0,shock=0,poison=0}},
            regeneration={skoomaPenaltyPercent=0,fatiguePercentPerSecond=1.58,fatigueBasePercentPerSecond=1,fatigueBonusPercent=58,
                resourceMultiplier=1,fatiguePenaltyPercent=0,fatiguePenaltyMultiplier=1,fatigueMaximum=180,fatiguePointsPerSecond=2.844},
            movement={speedBonusPercent=10,armorSpeedPenaltyPercent=20,equippedArmorWeight=40,mobilityLoad=45},
        }}
    for _,key in ipairs({'physical','magic','elemental','fire','frost','shock','poison'})do
        derived.runtime.damageTaken.sources[key]={sources=key=='magic'and{10}or{},
            remainingMultiplier=key=='magic'and .9 or 1,reductionPercent=key=='magic'and 10 or 0}
    end
    derived.runtime.damageTaken.sources.guardElementalProtection={reductionPercent=0,remainingMultiplier=1}
    for key,d in pairs(derived.runtime.defenses)do
        d.raw=math.max(0,d.effective);d.weakness=math.max(0,-d.effective);d.rawNet=d.effective
        d.cap=key=='spellAbsorption'and 80 or (key=='poison'or key=='diseaseCommon'or key=='diseaseBlight')and 100 or 90
        d.overcap=0;d.specialReductionPercent=key=='magic'and 10 or 0
        d.finalProtectionPercent=100-(100-d.effective)*(1-d.specialReductionPercent/100)
        d.sourceContributions={{'StatsOtherResistanceSources',d.raw}}
        if key=='fire'or key=='frost'or key=='shock'then
            d.elementalProtectionPercent=d.finalProtectionPercent;d.magicResistancePercent=33
            d.finalProtectionPercent=100-(100-d.finalProtectionPercent)*.67
        end
    end
    derived.runtime.defenses.magic.sourceContributions={{'AttributeWillpower',20},{'StatsPerksSource',5},
        {'StatsEquipmentSource',3},{'StatsOtherResistanceSources',5}}
    local I={UI={getMode=function()return 'Interface'end},
        RequiemLeveling={getState=function()return {}end,getResourceBreakdown=function()
            resourceScans=resourceScans+1
            return {health={startingBase=65,racialModifier=10,investments=1,pointsPerInvestment=5,investmentContribution=5,finalBase=70},
                magicka={startingBase=80,finalBase=80,investments=0,pointsPerInvestment=5,investmentContribution=0},
                fatigue={startingBase=100,finalBase=100,investments=0,pointsPerInvestment=5,investmentContribution=0}}
        end},
        RequiemDerivedAttributes={getBreakdown=function()scans=scans+1;return derived end},
        RequiemHealthRegen={getBreakdown=function()return {skoomaPenaltyPercent=0,finalPercentPerSecond=.02,basePercentPerSecond=.01,
            externalBonusPercent=100,mutationPercentPerSecond=.01,penaltyPercent=0,penaltyMultiplier=1,maximumHealth=110,finalPointsPerSecond=.022}end},
        RequiemMagickaRegen={getBreakdown=function()return {skoomaPenaltyPercent=0,finalPercentPerSecond=.6,basePercentPerSecond=.3,
            willpower=60,willpowerBonusPercent=50,externalBonusPercent=50,totalBonusPercent=100,
            resourceMultiplier=1,focusedMindMultiplier=1,stuntedMagicka=false}end},
        Combat={getRequiemDefenseDisplayStats=function(target)
            assert(target==actor);combatScans=combatScans+1;return {armorRating=42,rawDamageReductionPercent=35,
                damageReductionPercent=35,damageReductionCapPercent=80,damageReductionOvercapPercent=0,reductionPercentPerArmorRating=35/42,
                armorContributions={physical=20,shield=5,perPiece=2,unarmored=0,mageArmorRaw=10,mageArmorMultiplier=1.5,mageArmor=15,total=42}}
        end,getRequiemArmorPenetrationSummary=function(target)
            assert(target==actor);apScans=apScans+1;local data={enabled=true,capPercent=80,
                melee={onehanded={min=.1,max=.2,profiles={{subtype='sword_1h',perkPercent=15,magicPercent=5,totalPercent=20,
                    normalMultiplier=.5,powerMultiplier=1,normalPercent=10,powerPercent=20}}},
                twohanded={min=.3,max=.3,profiles={{subtype='greatsword_2h',perkPercent=20,magicPercent=10,totalPercent=30,
                    normalMultiplier=1,powerMultiplier=1,normalPercent=30,powerPercent=30}}}},
                ranged={bow={min=.15,max=.25,basePercent=20,expertiseMultiplier=1,magicPercent=5,rawMaxPercent=25,normalMultiplier=.6,capPercent=80},
                    crossbow={min=.2,max=.4,basePercent=30,expertiseMultiplier=1,magicPercent=10,rawMaxPercent=40,normalMultiplier=.5,capPercent=80},
                    thrown={min=.3,max=.3,basePercent=20,expertiseMultiplier=1,magicPercent=10,rawMaxPercent=30,normalMultiplier=1,capPercent=80}}}
            for _,entry in ipairs(require('scripts.Requiem.character_stat_tooltips').apFamilies)do
                if entry[2]~='ranged'then
                    local profiles=data.melee[entry[2]].profiles
                    if entry[1]~=profiles[1].subtype then
                        local template=profiles[1];local p={}
                        for key,value in pairs(template)do p[key]=value end
                        p.subtype=entry[1];profiles[#profiles+1]=p
                    end
                end
            end
            return data
        end},
    }
    local modules={['openmw.interfaces']=I,['openmw.self']=actor,
        ['openmw.types']={Actor={stats={attributes={}}},Weapon={}},
        ['openmw.core']={l10n=function()return L end},
        ['scripts.Requiem.balance_config']={pureBonuses=require('scripts.Requiem.balance_config').pureBonuses,characterSheet={caps={armorPenetrationPercent=80}},
            combat={impact={impactResistance={maximum=.75}}},stealthPrototype={noiseWalkMultiplier=.5,noiseRunMultiplier=1,noiseSprintMultiplier=1.35}},
        ['scripts.Requiem.skill_model']={},
        ['scripts.Requiem.character_stat_tooltips']=require('scripts.Requiem.character_stat_tooltips'),
        ['scripts.Requiem.timed_self_buff']=require('scripts.Requiem.timed_self_buff'),
        ['scripts.Requiem.character_attribute_presentation']=require('scripts.Requiem.character_attribute_presentation'),
        ['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end},
        ['scripts.Requiem.impact_model']={calculateImpactResistance=function(target)
            assert(target==actor);return {resistance=.42,coverageResistance=.1,massResistance=.1,trainingResistance=.12,
                externalResistance=.1,weightedArmorMass=50,armoredPieces=4,juggernaut=false}
        end},
        ['scripts.Requiem.stealth_noise']={baseNoiseProfile=function(target)
            assert(target==actor);noiseScans=noiseScans+1;return {percent=45,armorWeight=30,armorMultiplier=1.5,
                displayNoiseModifier=.3,sneakMultiplier=.5,swimMultiplier=.55}
        end},
    }
    local chunk=assert(loadfile('scripts/Requiem/stats_window_integration.lua'))
    setfenv(chunk,setmetatable({require=function(name)return assert(modules[name],name)end},{__index=_G}))
    local owner=chunk()
    assert(owner.interfaceName=='RequiemCharacterStats' and I.StatsWindow==nil)
    owner.engineHandlers.onUpdate(1)
    assert(scans==0 and resourceScans==0,'No background stats scan without a legacy SWE consumer')
    local rows=owner.interface.getSnapshot()
    assert(#rows==#expected)
    local byId={}
    for index,row in ipairs(rows)do
        assert(row.id==expected[index] and row.title==L(row.id) and row.text~='—')
        assert(row.hasTooltip,'Every actual statistic retains its canonical description')
        assert(not row.text:find('|',1,true)and not row.text:find('\n',1,true),'Each row contains only one value')
        byId[row.id]=row.text
    end
    assert(scans==1 and resourceScans==1 and combatScans==1 and noiseScans==1 and apScans==1)
    assert(not byId.StatsCurrentBonusesHeader and not byId.StatsCurrentDamage,'Summary/status rows are absent')
    assert(byId.StatsHealthFormula=='110.0' and byId.StatsMagickaFormula=='140.0' and byId.StatsFatigueFormula=='180.0')
    assert(byId.StatsDamageMeleeLabel=='+17.5%'and byId.StatsDamageShortLabel=='+20.0%'
        and byId.StatsDamageRangedLabel=='+12.0%'and byId.StatsDamageUnarmedLabel=='+6.0')
    assert(byId.StatsAP_sword_1h=='10.0–20.0%'and byId.StatsAP_greatsword_2h=='30.0%'
        and byId.StatsAP_bow=='15.0–25.0%'and byId.StatsAP_crossbow=='20.0–40.0%'and byId.StatsAP_thrown=='30.0%')
    assert(not byId.StatsArmorPenetrationOneHandedLabel,'AP families replace combined weapon-skill rows')
    assert(byId.StatsArmorRatingLabel=='42.0'and byId.StatsPhysicalReductionLabel=='35.0%')
    assert(byId.StatsCurrentImpactResistance=='42.0%')
    assert(byId.StatsDefenseMagicLabel=='+33.0%'and byId.StatsDefenseAbsorptionLabel=='+12.0%'
        and byId.StatsDefenseFireLabel=='+25.0%'and byId.StatsDefenseFrostLabel=='-10.0%'
        and byId.StatsDefenseShockLabel=='+40.0%'and byId.StatsDefensePoisonLabel=='+50.0%'
        and byId.StatsDefenseCommonDiseaseLabel=='+60.0%'and byId.StatsDefenseBlightDiseaseLabel=='+70.0%')
    assert(byId.StatsSpecialMagicReductionLabel=='-10.0%'and byId.StatsSpecialPhysicalReductionLabel=='0.0%')
    assert(byId.StatsHealthRegenerationLabel==L('StatsPercentPerSecond',{value='0.020'})
        and byId.StatsMagickaRegenerationLabel==L('StatsPercentPerSecond',{value='0.600'})
        and byId.StatsFatigueRegenerationLabel==L('StatsPercentPerSecond',{value='1.580'}))
    assert(byId.StatsMovementSpeedLabel=='-12.0%'and byId.StatsCarryCapacityLabel=='180.0')
    assert(byId.StatsCurrentMovementNoise=='45%')
    local descriptions={}
    for index,id in ipairs(expected)do
        local before,resourceBefore=scans,resourceScans
        local description=owner.interface.getTooltip(id)
        assert(type(description)=='string' and description~='' and description~=L('StatsUnavailable'),id)
        assert(not description:find('{[%w_]+}'),'All localized tooltip parameters must resolve')
        assert(not description:find('≈',1,true)and not description:find('−',1,true)
            and not description:find('_',1,true),'Statistics math must not use missing native-font glyphs or raw IDs')
        assert(scans==before+1 and resourceScans==resourceBefore+1,'One owner snapshot per hovered description')
        descriptions[id]=description
    end
    for _,description in pairs(descriptions)do
        assert(not description:find('=',1,true)and not description:find('×',1,true)
            and not description:find('min(',1,true)and not description:find('max(',1,true),
            'Player tooltips contain prose and source rows rather than formulas')
        assert(description:find(L('StatsSourcesHeading'),1,true))
    end
    assert(L('PerkCharacterStatistics')==(language=='ru'and'Показатели'or'Stats'))
    assert(descriptions.StatsHealthFormula:find(L('StatsStartingValueSource')..': +55',1,true)
        and descriptions.StatsHealthFormula:find(L('StatsLevelInvestmentsSource')..': +5',1,true)
        and descriptions.StatsHealthFormula:find(L('StatsStartingRaceSource')..': +10',1,true))
    local damageCases={
        {'StatsDamageMeleeLabel','AttributeStrength','+15%'},
        {'StatsDamageShortLabel','AttributeAgility','+18%'},
        {'StatsDamageRangedLabel','AttributeAgility','+14%'},
        {'StatsDamageUnarmedLabel','AttributeStrength','+4'},
    }
    for _,entry in ipairs(damageCases)do
        assert(descriptions[entry[1]]:find(L(entry[2])..': '..entry[3],1,true))
    end
    assert(not descriptions.StatsDamageUnarmedLabel:find('%%'),'Flat damage must never become a percentage')
    assert(descriptions.StatsAP_sword_1h:find(L('StatsPerksSource')..': +15%',1,true)
        and descriptions.StatsAP_sword_1h:find('10%',1,true)and descriptions.StatsAP_sword_1h:find('20%',1,true))
    assert(descriptions.StatsDefenseMagicLabel:find(L('AttributeWillpower')..': +20%',1,true)
        and descriptions.StatsDefenseMagicLabel:find('90%',1,true))
    assert(not descriptions.StatsDefenseFireLabel:find(L('AttributeWillpower'),1,true),
        'Ordinary elemental sources must not include the independent MR layer')
    local fire=derived.runtime.defenses.fire
    fire.nativeProtectionPercent=49
    assert(owner.interface.getTooltip('StatsDefenseFireLabel'):find(L('StatsNativeProtectionNote',{value='49'}),1,true))
    fire.nativeProtectionPercent=nil
    local naturalRegen=I.RequiemMagickaRegen.getBreakdown
    I.RequiemMagickaRegen.getBreakdown=function()
        local r=naturalRegen();r.castingSuppressed=true;r.finalPercentPerSecond=0;return r
    end
    assert(owner.interface.getTooltip('StatsMagickaRegenerationLabel'):find(L('StatsCastingPausesRegeneration'),1,true))
    I.RequiemMagickaRegen.getBreakdown=naturalRegen
    derived.runtime.damageTaken.sources.elemental={sources={15,15},remainingMultiplier=.7225,reductionPercent=27.75}
    derived.runtime.damageTaken.sources.fire={sources={10},remainingMultiplier=.9,reductionPercent=10}
    derived.runtime.damageTaken.sources.guardElementalProtection={remainingMultiplier=.8,reductionPercent=20}
    derived.runtime.damageTaken.effective.fire=47.98
    local special=owner.interface.getTooltip('StatsSpecialFireReductionLabel')
    assert(special:find(L('StatsOtherEffectSources')..': +15%',1,true)
        and special:find(L('StatsRaisedShieldSource')..': +20%',1,true))
    local current=owner.interface.getSnapshot()
    for _,row in ipairs(current)do
        if row.id=='StatsSpecialFireReductionLabel'then assert(row.text=='-48.0%')end
    end
    local sources=derived.runtime.defenses.magic.sourceContributions
    derived.runtime.defenses.magic.sourceContributions=nil
    assert(owner.interface.getTooltip('StatsDefenseMagicLabel')==L('StatsUnavailable'),'Unknown resistance sources cannot fabricate a calculation')
    derived.runtime.defenses.magic.sourceContributions=sources
    assert(owner.interface.getTooltip('not-a-statistic')==nil)
    I.RequiemCharacterStats=owner.interface
    local forbidden=setmetatable({},{__index=function()error('Statistics must not read another Character page')end})
    local page=require('scripts.Requiem.perk_character_model').snapshot{
        page='statistics',interfaces=I,actor=actor,state=forbidden,types=forbidden,l10n=L}
    assert(#page.statistics==43 and page.statistics[1].text=='110.0' and page.profile==nil)
    derived.runtime.maxResources.health=125
    derived.runtime.resourceMaximums.health.fortify=55;derived.runtime.resourceMaximums.health.total=125
    assert(owner.interface.getSnapshot()[1].text=='125.0','A new read must see current owner data')
    assert(owner.interface.getTooltip('StatsHealthFormula'):find('+55',1,true),'Hover reflects live source values')
    assert(rows[1].text=='110.0','Snapshot rows are not mutable owner records')
    local str=derived.strength
    str.meleeDamagePercent=30;str.attributeMeleeDamagePercent=20;str.pureMeleeDamagePercent=10
    local liveDamage=owner.interface.getTooltip('StatsDamageMeleeLabel')
    assert(liveDamage:find(L('AttributeStrength')..': +20%',1,true)
        and liveDamage:find(L('StatsOtherEffectSources')..': +10%',1,true)
        and owner.interface.getSnapshot()[4].text=='+30.0%')
    local defs=require('scripts.Requiem.balance_config').pureBonuses.effects
    local effectId=defs.meleeDamage.id
    local function payload(value,left)return {{id=effectId,magnitudeThisFrame=value,durationLeft=left}}end
    actor.sources={
        {id='source_potion',name='Battle tonic',effects=payload(4,20)},
        {id='ring_enchantment',name='Enchantment',fromEquipment=true,
            item={type={record=function()return {name='Simple ring'}end}},effects=payload(1)},
        {id='born_ability',name='Born ability',effects=payload(2)},
        {id='expired_potion',name='Expired tonic',effects=payload(99,0)},
    }
    modules['openmw.types'].Actor.activeSpells=function(target)assert(target==actor);return actor.sources end
    modules['openmw.types'].Potion={records={source_potion={},expired_potion={}}}
    modules['openmw.types'].Player={getBirthSign=function()return 'born'end,
        birthSigns={records={born={name='Warrior',spells={'born_ability'}}}}}
    local namedSources=owner.interface.getTooltip('StatsDamageMeleeLabel')
    for _,line in ipairs({L('StatsSource_Potion')..' (Battle tonic): +4%',
        L('StatsSource_EnchantedItem')..' (Simple ring): +1%',
        L('StatsSource_Birthsign')..' (Warrior): +2%',L('StatsOtherEffectSources')..': +3%'})do
        assert(namedSources:find(line,1,true),'Missing independently named source '..line)
    end
    assert(not namedSources:find('Expired tonic',1,true))
    -- Overlapping/technical native carriers must not be falsely attributed.
    actor.sources[1].effects[1].magnitudeThisFrame=40
    local untraceable=owner.interface.getTooltip('StatsDamageMeleeLabel')
    assert(not untraceable:find('Battle tonic',1,true)and untraceable:find(L('StatsOtherEffectSources')..': +10%',1,true))
    actor.sources={}
    str.meleeDamagePercent=.009;str.attributeMeleeDamagePercent=.004;str.pureMeleeDamagePercent=.005
    local tiny=owner.interface.getTooltip('StatsDamageMeleeLabel')
    assert(tiny:find('+0.004%',1,true)and tiny:find('+0.005%',1,true))
    str.meleeDamagePercent=0;str.attributeMeleeDamagePercent=0;str.pureMeleeDamagePercent=0
    assert(owner.interface.getTooltip('StatsDamageMeleeLabel'):find(L('StatsNoBonusSources'),1,true))
    actor.sources={{id='source_potion',name='Positive tonic',effects=payload(7,20)},
        {id='other_source',name='Penalty',effects=payload(-7,20)}}
    local cancelled=owner.interface.getTooltip('StatsDamageMeleeLabel')
    assert(cancelled:find('Positive tonic): +7%',1,true)and cancelled:find('Penalty): -7%',1,true),
        'Opposite known sources remain visible even when their total is zero')
    actor.sources={}
    for _,invalid in ipairs({false,0/0,math.huge,-math.huge})do
        str.attributeMeleeDamagePercent=invalid
        assert(owner.interface.getTooltip('StatsDamageMeleeLabel')==L('StatsUnavailable'),
            'Invalid components must not be invented as zero')
    end
    str.attributeMeleeDamagePercent=nil
    assert(owner.interface.getTooltip('StatsDamageMeleeLabel')==L('StatsUnavailable'),'Missing decomposition cannot fabricate a calculation')
    str.meleeDamagePercent=17.5;str.attributeMeleeDamagePercent=15;str.pureMeleeDamagePercent=2.5
    assert(rows[4].text=='+17.5%'and str.attributeMeleeDamagePercent==15,'Tooltip reads never mutate source or previous snapshot values')
    assert(owner.interface.getTooltip('StatsCurrentBonusesHeader')==nil,'Removed service rows have no hover entry')
    I.Combat.getRequiemArmorPenetrationSummary=function()return{enabled=false,capPercent=80}end
    local disabled=owner.interface.getSnapshot()
    assert(disabled[8].text=='0.0%'and disabled[9].text=='0.0%'and disabled[10].text=='0.0%',
        'Separate AP fields preserve the existing explicit-sources disabled result')
    I.Combat.getRequiemArmorPenetrationSummary=nil
    local noAP=owner.interface.getSnapshot()
    assert(noAP[8].text=='—'and noAP[9].text=='—'and noAP[10].text=='—'and noAP[4].text=='+17.5%',
        'Missing AP API affects its family fields only')
    I.RequiemDerivedAttributes.getBreakdown=function()error('Temporarily unavailable owner')end
    local absent=owner.interface.getSnapshot()
    assert(absent[1].text=='70.0' and absent[5].text=='—','Unavailable data must not invent a current bonus')
    assert(owner.interface.getTooltip('StatsDamageMeleeLabel')==L('StatsUnavailable'))
end
print('PASS owned Statistics without SWE: 43 separate RU/EN indicators, 12 weapon AP families, plain descriptions/caps and separate source rows without formulas, flat unarmed units, signed/precise/zero/live/unavailable components, canonical lazy hovers and batched reads')
