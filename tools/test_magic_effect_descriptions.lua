-- Real Active Effects collector, formatter and presentation; only engine data
-- is modeled. Explanations must not change source identity, clocks or admission.
local function read(path)
    local f=assert(io.open(path));local text=f:read('*a');f:close();return text
end
local language='ru'
local labels={}
for _,lang in ipairs({'ru','en'})do
    labels[lang]={}
    for _,namespace in ipairs({'Requiem','RequiemMagic'})do
        local values={};labels[lang][namespace]=values
        for key,value in ('\n'..read('l10n/'..namespace..'/'..lang..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"')do
            assert(values[key]==nil,'Duplicate '..lang..' '..key)
            values[key]=value:gsub('\\n','\n')
        end
    end
end
local function translate(namespace)
    return function(key,params)
        return (assert(labels[language][namespace][key],language..' missing '..key):gsub('{([%w_]+)}',function(param)
            return tostring(assert(params and params[param],'Missing parameter '..param))
        end))
    end
end
local active,aggregate={},{}
local records={}
local function record(id,magnitude,description)
    records[id]={id=id,name='Visible '..id,hasMagnitude=magnitude,description=description}
end
for _,id in ipairs({'silence','sound','blind','poison','damagehealth','frostshield','fortifyskill',
    'requiem_frost_cloak_selector','requiem_fire_cloak_selector','requiem_lightning_cloak_selector',
    'requiem_fortify_max_health','requiem_slow_movement','requiem_illusion_blind_penalty',
    'requiem_food_marker','foreign_effect'})do record(id,true)end
records.silence.hasMagnitude=false
records.silence.harmful=true
records.blind.harmful=true
records.foreign_effect.description='An independent mod explanation.'
local types={Actor={activeSpells=function()return active end,activeEffects=function()return aggregate end},
    Player={getBirthSign=function()return ''end},Potion={records={}},Ingredient={records={}},Book={records={}}}
local core={l10n=translate,magic={EFFECT_TYPE={Silence='silence',Sound='sound',Blind='blind',Poison='poison',
    DamageHealth='damagehealth',FrostShield='frostshield',FortifySkill='fortifyskill'},
    effects={records=records},spells={records={caster_spell={name='Source spell',type=1}}},
    SPELL_TYPE={Spell=1},RANGE={Self=0,Touch=1,Target=2}},stats={Skill={records={blade={name='Blade'}}}}}
local interfaces={}
package.loaded['openmw.core']=core
package.loaded['openmw.types']=types
package.loaded['openmw.self']={}
package.loaded['openmw.interfaces']=interfaces
package.loaded['openmw.ui']={}
package.loaded['openmw.util']={}
local presentation=require('scripts.Requiem.magic_effect_presentation')
local collector=require('scripts.Requiem.magic_active_effects')
local balance=require('scripts.Requiem.balance_config')
local L=translate('Requiem')
for _,lang in ipairs({'ru','en'})do
    for key,text in pairs(labels[lang].Requiem)do
        if key:match('^ActiveEffect')then
            assert(labels[lang=='ru'and'en'or'ru'].Requiem[key],key..' needs both languages')
            assert(not text:find('{',1,true) and not text:find('Requiem',1,true),
                'Short outcome prose must not contain unresolved parameters or implementation names')
        end
    end
end
local function source(id,magnitude,instance)
    return {id='caster_spell',name='Source spell',activeSpellId=instance or id,temporary=true,
        effects={{id=id,index=0,durationLeft=21.2,magnitudeThisFrame=magnitude}}}
end
local function rows()local result={};collector.collect(result);return result end
local function includes(text,part)assert(text:find(part,1,true),text..' missing '..part)end
for _,lang in ipairs({'ru','en'})do
    language=lang
    -- Every public localization used by the curated mapping must resolve in
    -- both languages, including maintained aliases and equipment bonuses.
    for _,id in pairs(core.magic.EFFECT_TYPE)do presentation.effectDetail(id,'Amount 7',L)end
    for key,def in pairs(balance.pureBonuses.effects)do
        presentation.effectDetail(def.id,'Amount 7',L)
        for _,id in ipairs(require('scripts.Requiem.timed_self_buff').effectAliases(key))do
            assert(presentation.effectDetail(id,'Amount 7',L)==presentation.effectDetail(def.id,'Amount 7',L))
        end
    end
    for _,def in pairs(balance.illusion.controls)do
        assert(presentation.statusDescription(def.kind,L))
        for _,id in pairs({def.markerEffectId,def.humanoidEffectId,def.creatureEffectId})do
            presentation.effectDetail(id,'Amount 1',L)
        end
    end
    for _,kind in ipairs({'burning','jolt','freeze','shock','light'})do
        assert(presentation.statusDescription(kind,L))
    end
    assert(presentation.statusDescription('foreign_status',L)==nil)
    active={source('requiem_frost_cloak_selector',1),source('silence',1),source('damagehealth',7),
        source('foreign_effect',9),source('requiem_food_marker',1),source('frostshield',8)}
    local result=rows();assert(#result==5)
    local byId={};for _,row in ipairs(result)do byId[row.id]=row end
    local frost=byId['effect:requiem_frost_cloak_selector:0']
    includes(frost.detail,L('FrostCloakDescription'))
    includes(frost.detail,'Source spell')
    assert(not frost.detail:find('selector',1,true) and not frost.detail:find('1',1,true),
        'Cloak transport magnitude must not masquerade as gameplay strength')
    assert(frost.cells.remaining==22 and frost.cellText.remaining=='0:22' and not frost.tint)
    local silence=byId['effect:silence:0']
    includes(silence.detail,L('ActiveEffectSilence'));assert(silence.tint==presentation.adverseColor)
    local damage=byId['effect:damagehealth:0']
    includes(damage.detail,'7');includes(damage.detail,L('ActiveEffectDamageHealth'))
    includes(byId['effect:foreign_effect:0'].detail,records.foreign_effect.description)
    assert(not byId['effect:frostshield:0'].detail:find(L('FrostCloakDescription'),1,true),
        'An arbitrary native Frost Shield must not be described as our cloak')
    for _,element in ipairs({'fire','frost','lightning'})do
        active={source('requiem_'..element..'_cloak_selector',1)}
        local detail=rows()[1].detail
        assert(not detail:find('selector',1,true) and not detail:find('1',1,true))
    end
    -- Exact source replacement keeps one accepted status, not an extra native
    -- carrier; the owner remains the only authority for expiry and duration.
    active={source('silence',1,'private-silence')}
    local status={kind='silence',key='confirmed-silence',nameKey='SpellSilenceTargetName',
        spellId='caster_spell',iconId='silence',remaining=2.3,duration=5,nativeId='private-silence'}
    interfaces.RequiemIllusionControl={getActiveStatuses=function()return {status}end}
    result=rows();assert(#result==1 and result[1].id=='scripted:confirmed-silence')
    includes(result[1].detail,L('ActiveEffectSilence'))
    assert(result[1].cellText.remaining=='0:03' and result[1].tint==presentation.adverseColor)
    status.remaining=0
    active={}
    assert(#rows()==0 and not collector.collect())
    interfaces.RequiemIllusionControl=nil
    local skooma=require('scripts.Requiem.balance_config').alchemyMvp.skooma
    local drugDetail=presentation.effectDetail(skooma.effectId,'Euphoria1',L)
    includes(drugDetail,'500');includes(drugDetail,'25');assert(not drugDetail:find('{',1,true))
    record(skooma.effectId,true)
    active={source(skooma.effectId,1,'native-skooma-carrier')}
    aggregate={{id=skooma.effectId,magnitudeBase=1,magnitudeModifier=1}}
    local benefits={}
    for _,bonus in ipairs(require('scripts.Requiem.skooma_rules').bonusEffects)do
        local id=balance.pureBonuses.effects[bonus.key].id
        benefits[#benefits+1]={kind=id,key='skooma:'..bonus.key,nameKey=bonus.nameKey,
            effectId=id,hiddenEffectId=skooma.effectId,sourceKey='Potion',sourceName='Skooma',
            power=skooma.bonuses[bonus.key],iconId=id,remaining=201.5,duration=300}
    end
    interfaces.RequiemPotionPriority={getActiveStatuses=function()return benefits end}
    local benefitRows=rows();assert(#benefitRows==5,'Hide both native and aggregate euphoria carrier')
    for i,row in ipairs(benefitRows)do
        assert(row.name==L(benefits[i].nameKey) and row.cellText.remaining=='3:22' and row.tint==nil)
        assert(row.cells.source==translate('RequiemMagic')('Potion'))
        includes(row.detail,'Skooma');includes(row.detail,tostring(benefits[i].power))
        assert(not row.detail:find('{',1,true))
    end
    active={};aggregate={}
    interfaces.RequiemPotionPriority={getActiveStatuses=function()return {{kind='skoomaLethargy',
        key='skoomaLethargy',nameKey='SkoomaLethargyName',sourceKey='Potion',sourceName='Skooma',
        remaining=901,duration=1800,power=50,iconId='stuntedmagicka'}}end}
    local drugRows=rows();assert(#drugRows==1 and drugRows[1].cells.source==translate('RequiemMagic')('Potion'))
    assert(drugRows[1].cellText.remaining=='15:01')
    assert(drugRows[1].tint==presentation.adverseColor)
    includes(drugRows[1].detail,L('SkoomaLethargyDescription',{percent=50,minutes=30}))
    interfaces.RequiemPotionPriority=nil
    aggregate={{id='requiem_illusion_blind_penalty',magnitudeBase=20,magnitudeModifier=0}}
    local blind=rows()[1]
    includes(blind.detail,'20');includes(blind.detail,L('ActiveEffectBlind'))
    aggregate={}
    local text=L('ActiveEffectSound')
    assert(presentation.effectDetail('sound','Amount 50\n'..text,L)=='Amount 50\n'..text,
        'Existing prose should not be duplicated')
    assert(presentation.effectDetail('foreign_effect','Keep independent description',L)=='Keep independent description')
    includes(presentation.effectDetail('invisibility','Concealed',L),L('AlchemyPotionInvisibilityEffectDescription'))
    -- The card requests live numbers for the exact owned source. Formatting
    -- retains short prose and adds separate numeric lines in both locales.
    for _,element in ipairs({'fire','frost','lightning'})do
        local id='requiem_'..element..'_cloak'
        core.magic.spells.records[id]={name='Selected cloak',type=1}
        active={source(id..'_selector',1,'exact-native-source')}
        active[1].id=id
        local details={healthDps=16.126,resistance=10.5}
        if element=='frost'then details.fatigueDps=16.126
        elseif element=='lightning'then details.magickaDps=8.25
        else details.burnDps=2.75;details.burnDuration=3 end
        local requests=0
        interfaces.RequiemElementalCloak={getActiveDetails=function(spellId,nativeId)
            assert(spellId==id and nativeId=='exact-native-source');requests=requests+1
            return details
        end}
        local detail=rows()[1].detail
        assert(requests==1)
        includes(detail,L('ActiveCloakBeforeProtection'))
        local damageKey=element=='fire'and'ActiveCloakFireDamage'
            or element=='frost'and'ActiveCloakFrostDamage'or'ActiveCloakShockDamage'
        local resistanceKey=element=='fire'and'ActiveCloakFrostResistance'
            or element=='frost'and'ActiveCloakFireResistance'or'ActiveCloakShockResistance'
        includes(detail,L(damageKey,{value='16.13'}))
        includes(detail,L(resistanceKey,{value='10.5'}))
        if details.fatigueDps then includes(detail,L('ActiveCloakFatigueDamage',{value='16.13'}))end
        if details.magickaDps then includes(detail,L('ActiveCloakMagickaDamage',{value='8.25'}))end
        if details.burnDps then includes(detail,L('ActiveCloakBurning',{value='2.75',duration='3'}))end
        aggregate={{id=id..'_selector',magnitudeBase=1,magnitudeModifier=0}}
        active={}
        detail=rows()[1].detail
        assert(requests==1 and not detail:find(L('ActiveCloakBeforeProtection'),1,true),
            'An aggregate without owned source identity must not invent cloak numbers')
        aggregate={}
    end
    interfaces.RequiemElementalCloak=nil
    -- Boots' custom Blind100 explains actual isolated miss/veil consequences,
    -- with shared config caps rather than presenting the carrier as a % hit rate.
    active={source(balance.illusion.blindPenalty.effectId,100,'worn-boots')}
    active[1].fromEquipment=true;active[1].name='Boots of Blinding Speed'
    local blindRow=rows()[1]
    includes(blindRow.detail,L('ActiveNumericBlindMiss',{value='75',cap='75'}))
    includes(blindRow.detail,L('ActiveNumericBlindDarkness',{value='60'}))
    includes(blindRow.detail,'Boots of Blinding Speed')
    assert(blindRow.tint==presentation.adverseColor and blindRow.cells.source==translate('RequiemMagic')('EnchantedItem'))
    assert(not blindRow.detail:find(records[balance.illusion.blindPenalty.effectId].name..' 100',1,true))
    local cap=balance.combat.avoidance.maxChance
    balance.combat.avoidance.maxChance=.5
    includes(rows()[1].detail,L('ActiveNumericBlindMiss',{value='50',cap='50'}))
    balance.combat.avoidance.maxChance=cap
    active[1].effects[1].magnitudeThisFrame=20
    includes(rows()[1].detail,L('ActiveNumericBlindMiss',{value='20',cap='75'}))
    includes(rows()[1].detail,L('ActiveNumericBlindDarkness',{value='26.83'}))
    -- The data-defined pure catalogue, including timed aliases, keeps explicit
    -- signed units. Known metadata is allowed; unknown mods keep their formatter.
    local count=0
    for key,def in pairs(balance.pureBonuses.effects)do
        if key~='dialogueSkillUnlock'then
            local context={magnitude=7,name='Named effect'}
            local detail=presentation.effectDetail(def.id,'Bare 7',L,nil,context)
            assert(detail~='Bare 7' and not detail:find('{',1,true),key)
            for _,alias in ipairs(require('scripts.Requiem.timed_self_buff').effectAliases(key))do
                local aliased=presentation.effectDetail(alias,'Bare 7',L,nil,context)
                assert(aliased~='Bare 7' and not aliased:find('{',1,true),alias)
            end
            count=count+1
        end
    end
    assert(count>80)
    local absorption=balance.pureBonuses.effects.spellAbsorption.id
    record(absorption,true);active={source(absorption,100)}
    includes(rows()[1].detail,L('ActiveNumericAbsorption',{value='80',cap='80'}))
    active={source('damagehealth',7)}
    includes(rows()[1].detail,L('ActiveNumericRate',{name=records.damagehealth.name,value='7'}))
    local healthRegen=balance.pureBonuses.effects.healthRegeneration.id
    record(healthRegen,true)
    active={source(healthRegen,100)}
    includes(rows()[1].detail,L('ActiveNumericHealthRegeneration',{value='0.2'}))
    local penalty=balance.pureBonuses.effects.maxMagickaPenalty.id
    record(penalty,true)
    active={source(penalty,25)}
    includes(rows()[1].detail,L('ActiveNumericFlat',{name=records[penalty].name,value='−25'}))
    active={source('foreign_effect',9)}
    includes(rows()[1].detail,records.foreign_effect.description)
    assert(not rows()[1].detail:find('/s',1,true),'Unknown magnitudes must not be assigned invented units')
    active={}
    -- Accepted scripted owners expose effective power/DPS, not a lifetime
    -- marker's technical1. No new source or saved state is created by the view.
    for _,case in ipairs({
        {kind='sound',power=37.5,key='ActiveNumericPreparation',params={value='37.5'}},
        {kind='blind',power=40,key='ActiveNumericBlindMiss',params={value='40',cap='75'}},
        {kind='nightmare',power=3.25,key='ActiveNumericHealthLoss',params={value='3.25'}},
        {kind='charm',power=12,key='ActiveNumericCharm',params={value='+12'}},
        {kind='sleep',power=15,key='ActiveNumericControlLevel',params={value='15'}},
    })do
        case.keyName='accepted-'..case.kind
        interfaces.RequiemIllusionControl={getActiveStatuses=function()
            return {{kind=case.kind,power=case.power,key=case.keyName,remaining=10,duration=20,
                nameKey='SpellSoundTargetName',iconId='sound',spellId='caster_spell'}}
        end}
        local result=rows();assert(#result==1)
        includes(result[1].detail,L(case.key,case.params))
    end
    interfaces.RequiemIllusionControl=nil
    interfaces.RequiemElementalControl={getActiveStatuses=function()
        return {{kind='jolt',key='accepted-jolt',healthDps=2.5,magickaDps=1.25,
            remaining=10,duration=20,nameKey='LightningJoltName',iconId='shockdamage',spellId='caster_spell'}}
    end}
    local jolt=rows()[1]
    includes(jolt.detail,L('ActiveNumericHealthLoss',{value='2.5'}))
    includes(jolt.detail,L('ActiveNumericMagickaLoss',{value='1.25'}))
    interfaces.RequiemElementalControl=nil
end
print('PASS: RU/EN short active-effect explanations, real formatter/collector, cloak marker suppression, source/timer identity, owned-status replacement and unknown-effect preservation')
