-- Approved amulet LOAD and existing resource/combat/fall/learning owners.
-- Modeled engine APIs: native equipment, UI and save gameplay remain UNTESTED.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function copy(v)if type(v)~='table'then return v end;local out={};for k,x in pairs(v)do out[k]=copy(x)end;return out end
local function equal(a,b)
    if type(a)~=type(b)then return false end;if type(a)~='table'then return a==b end
    for k,v in pairs(a)do if not equal(v,b[k])then return false end end
    for k in pairs(b)do if a[k]==nil then return false end end;return true
end
local function compile(body,env)local f=assert(loadstring(body));setfenv(f,setmetatable(env,{__index=_G}));return f()end
local function between(s,a,b)local i=assert(s:find(a,1,true),a);local j=assert(s:find(b,i+#a,true),b);return s:sub(i,j-1)end
local function near(a,b)assert(type(a)=='number'and math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local number=function(v,f)return tonumber(v)or f or 0 end
local clamp=function(v,a,b)return math.max(a,math.min(b,v))end
local balance=require('scripts.Requiem.balance_config')
local permitted=dofile('tools/fixtures/enchantment_transfer_exclusions.lua').permitted
local learningSources=dofile('tools/fixtures/apparel_learning_sources_20261025.lua')
local defs=balance.pureBonuses.effects
local cfg=assert(balance.enchantingMvp.amuletPassives)
-- Independent approved identities/values, not generated from the config.
local expected={
    {'amulet of health',"veloth's benison_en",'requiem_amulet_health_en','maxHealth',25},
    {'amulet of stamina','stamina_en','requiem_amulet_stamina_en','maxFatigue',25},
    {'amulet of rest','rest of st. merris_en','requiem_amulet_rest_en','fatigueRegeneration',25},
    {'amulet of shield','shield_en','requiem_amulet_shield_en','shield',10},
    {'amulet of spell absorption','spell absorption_en','requiem_amulet_absorption_en','spellAbsorption',10},
    {'amulet of mighty blows',"orc's strength_en",'requiem_amulet_mighty_en','allMeleeDamage',10},
    {"amulet of balyna's antidote","balyna's antidote_en",'requiem_amulet_antidote_en','resistpoison',25},
    {"amulet of balyna's soothing bal","balyna's soothing balm_en",'requiem_amulet_balyna_en','healthRegeneration',25},
    {'balm amulet',"balyna's soothing balm_en",'requiem_amulet_balm_en','healthRegeneration',25},
    {'amulet of slowfalling','slowfall_en','requiem_amulet_slowfall_en','fallDamageReduction',50},
    {'zenithar_whispers','zenithar_whispers_en','requiem_amulet_zenithar_en','speechChecks',10},
    {'amulet of verbosity','am_verbosity_en','requiem_amulet_verbosity_en','speechChecks',10,nil,'Tribunal.esm'},
    {'maran amulet','maran blessing_en','requiem_amulet_maran_en','speechChecks',5,
        {{'spellCostReductionRestoration',5},{'spellCostReductionMysticism',5},{'spellCostReductionConjuration',5}}},
    {'linus_iulus_maran amulet','maran blessing_en','requiem_amulet_linus_maran_en','speechChecks',5,
        {{'spellCostReductionRestoration',5},{'spellCostReductionMysticism',5},{'spellCostReductionConjuration',5}}},
    {'amulet_unity_uniq','unity_amulet_en_unique','requiem_amulet_unity_en','maxMagicka',50,{{'spellCostReduction',5}}},
    {'heart_of_fire','fireheart_en','requiem_amulet_fireheart_en','resistmagicka',10,{{'resistfire',20}}},
    {'teeth','teeth_en','requiem_amulet_teeth_en','impactResistance',25},
    {'bm_amulspd1','bm_amulspd','requiem_amulet_hunter_spd_en','movementSpeed',10,
        {{'jumpHeight',25},{'fatigueRegeneration',25}},'Bloodmoon.esm'},
    {'bm_amulstr1','bm_amulstr','requiem_amulet_hunter_str_en','allMeleeDamage',15,{{'impactResistance',20}},'Bloodmoon.esm'},
    {"helseth's collar","helseth's collar_en",'requiem_amulet_helseth_en','pickpocketExpertise',5,
        {{'lockpickingPrecision',10},{'movementSpeed',5}},'Tribunal.esm'},
    {'necromancers_amulet_uniq','necromancers_amulet_en','requiem_amulet_necromancer_en','spellCostReductionConjuration',25,
        {{'magickaRegeneration',50},{'healthRegenerationPenalty',50},{'fatigueRegenerationPenalty',50}}},
    {'artifact_amulet of heartfire','ward of odros','requiem_amulet_heartfire_en','maxFatigue',50,
        {{'movementSpeed',10},{'unarmoredArmor',15}}},
    {'artifact_amulet of heartheal','ward of vemyn','requiem_amulet_heartheal_en','handToHandDamage',5,
        {{'allMeleeDamage',10},{'shield',15}}},
    {'artifact_amulet of heartrime','ward of endus','requiem_amulet_heartrime_en','maxMagicka',75,
        {{'spellCostReductionConjuration',15},{'summonDuration',25}}},
    {'artifact_amulet of heartthrum','ward of tureynul','requiem_amulet_heartthrum_en','maxMagicka',50,
        {{'spellAbsorption',15},{'resistshock',25}}},
    {'amulet_gaenor','amulet_gaenor_en','requiem_amulet_gaenor_en','barter',15,
        {{'pickpocketExpertise',5},{'lockpickingPrecision',15}},'Tribunal.esm'},
    {'amulet_salandas','amulet_salandas_en','requiem_amulet_salandas_en','bluntDamage',15,{{'staminaCostReduction',10}},'Tribunal.esm'},
    {'exquisite_amulet_arobar1','arobar_amulet_en_uniq','requiem_amulet_arobar_en','fireSpellDamage',15,{{'resistfire',25}}},
    {'amulet of frost','freezing touch_enu','requiem_amulet_frost_en','resistfrost',25},
    {'amulet_usheeja','freezing touch_enu','requiem_amulet_usheeja_en','resistfrost',25},
    {'amulet of admonition','admonition_en','requiem_amulet_admonition_en','resistfrost',25,{{'impactResistance',15}}},
    {'amulet of far silence','far silence_en','requiem_amulet_far_silence_en','spellCostReductionIllusion',15},
    {'amulet of silence','silence_enu','requiem_amulet_silence_en','spellCostReductionIllusion',10},
    {'silence charm','silence_enu','requiem_amulet_silence_charm_en','spellCostReductionIllusion',10},
    {"st. sotha's judgement",'lightning bolt_en','requiem_amulet_sotha_en','resistshock',25,{{'spellCostReductionDestruction',10}}},
    {'thunderfall','shocking touch_enu','requiem_amulet_thunderfall_en','resistshock',25,{{'maxMagicka',25}}},
    {'amulet of infectious charm','infectious charm_en','requiem_amulet_infectious_en','speechChecks',15,{{'fatigueRegenerationPenalty',25}},'Bloodmoon.esm'},
    {'doze charm','doze_en','requiem_amulet_doze_en','fatigueRegeneration',25},
    {'sleep amulet','sleep_en','requiem_amulet_sleep_en','fatigueRegeneration',50},
    {'soulpinch charm','soulpinch_en','requiem_amulet_soulpinch_en','maxMagicka',25,{{'magickaRegeneration',25}}},
    {'bonebiter charm','bonebiter_en','requiem_amulet_bonebiter_en','oneHandedArmorPenetration',5,{{'twoHandedArmorPenetration',5}}},
    {'clench charm','clench_en','requiem_amulet_clench_en','handToHandDamage',3},
    {'evil eye charm','evil eye_en','requiem_amulet_evil_eye_en','speechChecks',5},
    {'fuddle charm','fuddle_en','requiem_amulet_fuddle_en','maxMagicka',25},
    {'gripes charm','gripes_en','requiem_amulet_gripes_en','maxFatigue',25},
    {'hex charm','hex_en','requiem_amulet_hex_en','resistmagicka',10},
    {'spirit charm','spirit knife_en','requiem_amulet_spirit_en','maxHealth',25},
    {'stumble charm','stumble_en','requiem_amulet_stumble_en','impactResistance',15},
    {'woe charm','woe_en','requiem_amulet_woe_en','magickaRegeneration',25},
    {'red despair amulet','red despair_enu','requiem_amulet_red_despair_en','resistmagicka',10,{{'magickaRegeneration',25}}},
    {'amulet of igniis','am_amuletofigniis_en','requiem_amulet_igniis_en','daedraSummonDuration',25,{{'resistfire',25}}},
    {'bone charm','summon skeletal minion_en','requiem_amulet_bone_en','undeadSummonDuration',25},
    {'graveward amulet','summon skeletal minion_en','requiem_amulet_graveward_en','undeadSummonDuration',25},
    {'ghost charm','summon ancestral ghost_en','requiem_amulet_ghost_en','spellCostReductionConjuration',10},
    {'summon ancestor amulet','summon ancestral ghost_en','requiem_amulet_ancestor_en','spellCostReductionConjuration',10},
    {'amulet of shades','summon least bonewalker_en','requiem_amulet_shades_en','undeadSummonDuration',25,{{'maxMagicka',25}}},
    {'blood despair amulet','crimson despair_en','requiem_amulet_blood_despair_en','resistmagicka',15,{{'magickaRegeneration',25}}},
    {'crimson despair amulet','crimson despair_en','requiem_amulet_crimson_en','resistmagicka',15,{{'magickaRegeneration',25}}},
    {'amulet of locking','lock_en','requiem_amulet_locking_en','lockpickingPrecision',10},
    {'amulet of opening','open_en','requiem_amulet_opening_en','lockpickingPrecision',15},
    {'amulet of 6th house','corprus_amulet','requiem_amulet_sixth_house_en','maxHealth',50,{{'fatigueRegenerationPenalty',25}}},
    {'amulet of domination','greaterdomination_en','requiem_amulet_domination_en','speechChecks',10,{{'spellCostReductionConjuration',15}}},
    {'amulet of light','light_en','requiem_amulet_light_en','light',20},
    {'light amulet','light_en','requiem_amulet_light_plain_en','light',20},
    {'amulet_agustas_unique','augustusamulet_en_unique','requiem_amulet_agustus_en','oneHandedArmorPenetration',10,{{'twoHandedArmorPenetration',10},{'resistmagicka',15}}},
    {'amulet_gem_feeding','gem_feeding_en','requiem_amulet_gem_feeding_en','weaponChargeCostReduction',15},
    {'hlervu_locket_unique','lock_en','requiem_amulet_hlervu_en','lockpickingPrecision',10},
    {'thong','thong_en','requiem_amulet_thong_en','rangedDamage',10,{{'maxFatigue',25}}},
    {'amulet of shadows','am_amuletofshadows_en','requiem_amulet_shadows_en','visualDetectionReduction',25,{{'spellCostReductionIllusion',15}}},
    {'amuletfleshmadewhole_uniq','fleshmadewhole_uniq','requiem_amulet_flesh_en','healthRegeneration',100,{{'resistpoison',50},{'resistcommondisease',50},{'resistblightdisease',50}}},
    {'madstone','madstone_en','requiem_amulet_madstone_en','resistmagicka',25,{{'spellPreparationPenalty',25}}},
}
local function payload(row)
    local out={{row[4],row[5]}}
    for _,e in ipairs(row[6]or{})do out[#out+1]=e end
    return out
end
-- Authentic official source rows: ENCH type2, Self/area0, no scripts. The
-- two balm CLOT records share one source but must get separate private ENCHs.
local sourceRows={
    ["veloth's benison_en"]={'restorehealth',1,10,10,3,15},
    stamina_en={'restorefatigue',1,10,30,1,5},
    ['rest of st. merris_en']={'restorefatigue',20,1,10,6,30},
    shield_en={'shield',10,5,5,5,25},
    ['spell absorption_en']={'spellabsorption',5,10,10,25,125},
    ["orc's strength_en"]={'fortifyattribute',30,5,20,19,95,'strength'},
    ["balyna's antidote_en"]={'curepoison',1,1,1,5,25},
    ["balyna's soothing balm_en"]={'restorehealth',1,3,12,2,10},
    slowfall_en={'slowfall',10,30,30,45,225},
}
local originals={}
for id,row in pairs(sourceRows)do
    originals[id]={id=id,type=2,cost=row[5],charge=row[6],isAutocalc=true,
        effects={{id=row[1],range=0,area=0,duration=row[2],magnitudeMin=row[3],magnitudeMax=row[4],affectedAttribute=row[7]}}}
end
local function nativeEffect(id,duration,minimum,maximum,attribute,skill,range)
    return{id=id,range=range or 0,area=0,duration=duration,magnitudeMin=minimum,magnitudeMax=maximum,
        affectedAttribute=attribute,affectedSkill=skill}
end
-- Independent second-batch official payloads, including all original fields
-- which influence recognition. Native99 is Resist Paralysis, not Paralysis.
local secondSources={
    zenithar_whispers_en={id='zenithar_whispers_en',type=2,effects={nativeEffect('charm',5,30,30,nil,nil,1)}},
    am_verbosity_en={id='am_verbosity_en',type=2,effects={nativeEffect('fortifyskill',30,20,30,nil,'speechcraft')}},
    ['maran blessing_en']={id='maran blessing_en',type=2,effects={nativeEffect('fortifyskill',30,5,5,nil,'speechcraft'),
        nativeEffect('fortifyskill',30,5,5,nil,'restoration'),nativeEffect('fortifyskill',30,5,5,nil,'mysticism'),
        nativeEffect('fortifyskill',30,5,5,nil,'conjuration')}},
    unity_amulet_en_unique={id='unity_amulet_en_unique',type=2,effects={nativeEffect('fortifyattribute',120,10,10,'intelligence'),
        nativeEffect('fortifyattribute',120,10,10,'willpower'),nativeEffect('fortifyskill',120,5,5,nil,'alteration'),
        nativeEffect('fortifyskill',120,5,5,nil,'conjuration'),nativeEffect('fortifyskill',120,5,5,nil,'destruction'),
        nativeEffect('fortifyskill',120,5,5,nil,'illusion'),nativeEffect('fortifyskill',120,5,5,nil,'mysticism'),
        nativeEffect('fortifyskill',120,5,5,nil,'restoration')}},
    fireheart_en={id='fireheart_en',type=2,effects={nativeEffect('fortifyattribute',15,20,30,'willpower')}},
    teeth_en={id='teeth_en',type=3,effects={nativeEffect('resistparalysis',1,10,10)}},
    bm_amulspd={id='bm_amulspd',type=3,effects={nativeEffect('fortifyattribute',1,10,10,'speed'),
        nativeEffect('fortifyskill',1,15,15,nil,'acrobatics'),nativeEffect('fortifyskill',1,15,15,nil,'athletics')}},
    bm_amulstr={id='bm_amulstr',type=3,effects={nativeEffect('fortifyattribute',1,10,10,'strength'),nativeEffect('fortifyattack',1,15,15)}},
    ["helseth's collar_en"]={id="helseth's collar_en",type=3,effects={nativeEffect('fortifyskill',1,10,10,nil,'sneak'),
        nativeEffect('fortifyskill',1,10,10,nil,'security'),nativeEffect('fortifyattribute',1,5,5,'speed')}},
}
for id,record in pairs(secondSources)do originals[id]=record end
originals.necromancers_amulet_en={id='necromancers_amulet_en',type=3,cost=0,charge=0,isAutocalc=false,effects={
    nativeEffect('resistnormalweapons',1,25,25),nativeEffect('fortifyattribute',1,25,25,'intelligence'),
    nativeEffect('restorehealth',1,1,1),nativeEffect('spellabsorption',1,25,25)}}
-- Authentic remaining nine sources. Heartfire skill17 is Unarmored;
-- Heartrime skill13 is Conjuration; neither is inferred from the new payload.
local remainingSources={
    ['ward of odros']={id='ward of odros',type=2,effects={nativeEffect('fortifyattribute',30,10,20,'agility'),
        nativeEffect('fortifyskill',30,10,20,nil,'unarmored'),nativeEffect('chameleon',30,20,20),
        nativeEffect('fortifyattribute',30,10,20,'speed'),nativeEffect('fortifyfatigue',30,20,40)}},
    ['ward of vemyn']={id='ward of vemyn',type=2,effects={nativeEffect('fortifyattribute',30,10,20,'strength'),
        nativeEffect('fortifyskill',30,10,20,nil,'handtohand'),nativeEffect('shield',30,10,20),nativeEffect('levitate',30,20,20)}},
    ['ward of endus']={id='ward of endus',type=2,effects={nativeEffect('fortifymagicka',30,30,60),
        nativeEffect('sanctuary',30,10,20),nativeEffect('fortifyskill',30,20,20,nil,'conjuration')}},
    ['ward of tureynul']={id='ward of tureynul',type=2,effects={nativeEffect('fortifymagicka',30,40,40),
        nativeEffect('spellabsorption',30,10,20),nativeEffect('lightningshield',30,20,20)}},
    amulet_gaenor_en={id='amulet_gaenor_en',type=3,effects={nativeEffect('fortifyattribute',1,15,15,'luck')}},
    amulet_salandas_en={id='amulet_salandas_en',type=2,effects={nativeEffect('fortifyattack',30,5,10),nativeEffect('fortifyskill',20,1,10,nil,'bluntweapon')}},
    arobar_amulet_en_uniq={id='arobar_amulet_en_uniq',type=2,effects={nativeEffect('firedamage',5,5,15,nil,nil,2),nativeEffect('fireshield',5,50,100)}},
    ['freezing touch_enu']={id='freezing touch_enu',type=2,effects={nativeEffect('frostdamage',1,1,25,nil,nil,1)}},
}
remainingSources.arobar_amulet_en_uniq.effects[1].area=3
for id,record in pairs(remainingSources)do originals[id]=record end
-- Fourth-batch source facts: Doze is Damage Fatigue, Sleep is Drain Fatigue;
-- Infectious Charm's new drawback must not retain its native disease weakness.
local fourthSources={
    admonition_en={id='admonition_en',type=2,effects={nativeEffect('paralyze',30,1,1,nil,nil,2),nativeEffect('frostdamage',30,1,2,nil,nil,2)}},
    ['far silence_en']={id='far silence_en',type=2,effects={nativeEffect('silence',10,1,1,nil,nil,2)}},
    silence_enu={id='silence_enu',type=2,effects={nativeEffect('silence',5,1,1,nil,nil,2)}},
    ['lightning bolt_en']={id='lightning bolt_en',type=2,effects={nativeEffect('shockdamage',1,1,25,nil,nil,2)}},
    ['shocking touch_enu']={id='shocking touch_enu',type=2,effects={nativeEffect('shockdamage',1,1,25,nil,nil,1)}},
    ['infectious charm_en']={id='infectious charm_en',type=2,effects={nativeEffect('fortifyattribute',30,30,30,'personality'),
        nativeEffect('weaknesstocommondisease',30,30,30),nativeEffect('drainfatigue',30,30,30)}},
    doze_en={id='doze_en',type=2,effects={nativeEffect('damagefatigue',1,1,20,nil,nil,1)}},
    sleep_en={id='sleep_en',type=2,effects={nativeEffect('drainfatigue',3,1,15,nil,nil,2)}},
    soulpinch_en={id='soulpinch_en',type=2,effects={nativeEffect('damagemagicka',1,1,20,nil,nil,1)}},
}
for id,record in pairs(fourthSources)do originals[id]=record end
local fourthHistoricalTeaching={['amulet of admonition']='frost_damage',["st. sotha's judgement"]='shock_damage',
    thunderfall='shock_damage',['doze charm']='damage_stamina',['soulpinch charm']='damage_magicka'}
local fifthSources={
    bonebiter_en={id='bonebiter_en',type=2,effects={nativeEffect('damageattribute',1,20,20,'agility',nil,2)}},
    clench_en={id='clench_en',type=2,effects={nativeEffect('damageattribute',1,1,20,'speed',nil,1)}},
    ['evil eye_en']={id='evil eye_en',type=2,effects={nativeEffect('damageattribute',1,1,20,'personality',nil,1)}},
    fuddle_en={id='fuddle_en',type=2,effects={nativeEffect('damageattribute',1,1,20,'intelligence',nil,1)}},
    gripes_en={id='gripes_en',type=2,effects={nativeEffect('damageattribute',1,1,20,'endurance',nil,1)}},
    hex_en={id='hex_en',type=2,effects={nativeEffect('damageattribute',1,1,20,'luck',nil,1)}},
    ['spirit knife_en']={id='spirit knife_en',type=2,effects={nativeEffect('damagehealth',1,1,20,nil,nil,1)}},
    stumble_en={id='stumble_en',type=2,effects={nativeEffect('damageattribute',1,1,20,'agility',nil,1)}},
    woe_en={id='woe_en',type=2,effects={nativeEffect('damageattribute',1,1,20,'willpower',nil,1)}},
    ['red despair_enu']={id='red despair_enu',type=2,effects={nativeEffect('absorbattribute',5,4,8,'willpower',nil,2)}},
}
for id,record in pairs(fifthSources)do originals[id]=record end
local sixthSources={
    am_amuletofigniis_en={id='am_amuletofigniis_en',type=2,effects={nativeEffect('summonflameatronach',60,1,1)}},
    ['summon skeletal minion_en']={id='summon skeletal minion_en',type=2,effects={nativeEffect('summonskeletalminion',60,1,1)}},
    ['summon ancestral ghost_en']={id='summon ancestral ghost_en',type=2,effects={nativeEffect('summonancestralghost',60,1,1)}},
    ['summon least bonewalker_en']={id='summon least bonewalker_en',type=2,effects={nativeEffect('summonbonewalker',60,1,1)}},
    ['crimson despair_en']={id='crimson despair_en',type=2,effects={nativeEffect('absorbattribute',5,5,10,'willpower',nil,2)}},
    lock_en={id='lock_en',type=2,effects={nativeEffect('lock',1,5,5,nil,nil,1)}},
    open_en={id='open_en',type=2,effects={nativeEffect('open',1,20,20,nil,nil,1)}},
}
for id,record in pairs(sixthSources)do originals[id]=record end
-- Authentic seventh-batch native ENCH payloads. Light originally targets
-- another actor; the approved replacement deliberately becomes worn Self20.
-- CLOT 6thHouse has flag0x2000 but no script; it is not a disease payload.
local seventhSources={
    corprus_amulet={id='corprus_amulet',type=2,cost=5,charge=25,isAutocalc=true,
        effects={nativeEffect('drainattribute',5,20,20,'personality')}},
    greaterdomination_en={id='greaterdomination_en',type=2,cost=675,charge=3375,isAutocalc=true,
        effects={nativeEffect('commandcreature',30,10,10,nil,nil,2),nativeEffect('commandhumanoid',30,10,10,nil,nil,2)}},
    light_en={id='light_en',type=2,cost=5,charge=25,isAutocalc=true,effects={nativeEffect('light',15,20,20,nil,nil,2)}},
    augustusamulet_en_unique={id='augustusamulet_en_unique',type=2,cost=232,charge=1160,isAutocalc=true,
        effects={nativeEffect('blind',30,25,50,nil,nil,2),nativeEffect('silence',30,1,1,nil,nil,2),
            nativeEffect('disintegratearmor',30,1,3,nil,nil,2),nativeEffect('disintegrateweapon',30,1,3,nil,nil,2)}},
    gem_feeding_en={id='gem_feeding_en',type=2,cost=9,charge=45,isAutocalc=true,effects={nativeEffect('soultrap',60,1,1,nil,nil,2)}},
    thong_en={id='thong_en',type=2,cost=28,charge=140,isAutocalc=true,effects={nativeEffect('detectanimal',5,150,150)}},
}
for _,effect in ipairs(seventhSources.augustusamulet_en_unique.effects)do effect.area=2 end
seventhSources.gem_feeding_en.effects[1].area=1
for id,record in pairs(seventhSources)do originals[id]=record end
local finalSources={
    am_amuletofshadows_en={id='am_amuletofshadows_en',type=2,cost=240,charge=1200,isAutocalc=true,effects={nativeEffect('chameleon',60,80,80)}},
    fleshmadewhole_uniq={id='fleshmadewhole_uniq',type=2,cost=282,charge=285,isAutocalc=false,effects={
        nativeEffect('restorehealth',1,1,150),nativeEffect('curepoison',1,1,1),nativeEffect('curecommondisease',1,1,1),nativeEffect('cureblightdisease',1,1,1),
        nativeEffect('restoreattribute',1,5,15,'agility'),nativeEffect('restoreattribute',1,5,15,'endurance'),
        nativeEffect('restoreattribute',1,5,15,'strength'),nativeEffect('restoreattribute',1,5,15,'personality')}},
    madstone_en={id='madstone_en',type=2,cost=150,charge=750,isAutocalc=true,effects={nativeEffect('sound',20,50,50,nil,nil,1)}},
}
for id,record in pairs(finalSources)do originals[id]=record end
assert(#cfg.profiles==71 and #expected==71,'all seventy-one approved amulet profiles must be present')
local profiles={}
for _,p in ipairs(cfg.profiles)do assert(not profiles[p.recordId]);profiles[p.recordId]=p end
for _,row in ipairs(expected)do
    local p=assert(profiles[row[1]])
    assert(p.sourceClothingType==9 and p.sourceFile==row[7] and p.sourceEnchantmentId==row[2] and p.enchantmentId==row[3])
    local effects=payload(row);assert(#p.effects==#effects)
    for index,effect in ipairs(effects)do
        assert((p.effects[index].key or p.effects[index].id)==effect[1] and p.effects[index].magnitude==effect[2])
        assert((defs[effect[1]]~=nil)==(p.effects[index].key~=nil),'native resistance/Shield retain their existing owners')
    end
    if row[4]=='shield'then
        assert(p.disenchantable and p.reason=='reviewed-amulet-passive' and p.trigger=='constant' and p.teaches=='shield')
    elseif learningSources[row[1]]then
        local configured=type(p.teaches)=='table'and p.teaches or{p.teaches}
        assert(p.disenchantable and p.reason=='reviewed-ordinary-passive'and p.trigger=='constant'
            and equal(configured,learningSources[row[1]]))
    else assert(p.disenchantable==false and p.reason=='amulet-passive' and not p.teaches)end
end
local source=read('scripts/Requiem/content.lua')
local pureBody=assert(source:match('(local function registerPureEffect%b().-)\nlocal function registerWornItemPassives'))
local wornBody=assert(source:match('(local function registerWornItemPassives%b().-)\nlocal function registerSanguineArtifacts'))
local wrappers=assert(source:match('(local function registerSanguineArtifacts%b().-)\nlocal function registerTestSpell'))
local loadBody=assert(source:match('local function onContentFilesLoaded%b()(.*)'))
assert(assert(loadBody:find('registerPureEffect(key, def)',1,true))<assert(loadBody:find('registerAmuletPassives()',1,true)))
local localization=compile('return '..assert(source:match('local effectLocalization = (%b{})')), {})
local function strings(lang)
    local out={};for key,value in ('\n'..read('l10n/Requiem/'..lang..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not out[key],lang..' duplicate '..key);out[key]=value
    end;return out
end
local english=strings('en')
local visible,magic
for _,lang in ipairs({'ru','en'})do
    local text=strings(lang)
    local templates={}
    for _,id in ipairs({'shield','resistpoison','resistfire','resistfrost','resistshock','resistmagicka','light','resistcommondisease','resistblightdisease'})do templates[id]={id=id,name='Native '..id,icon='native-'..id}end
    for _,def in pairs(defs)do local id=def.template or 'fortifymagicka';templates[id]=templates[id]or{id=id,name='Native '..id,icon='native-'..id}end
    local nativeBefore=copy(templates)
    local enchants=copy(originals)
    local foreign={id='foreign_amulet',effects={{id='resistfire',magnitudeMin=7,magnitudeMax=7}}}
    enchants.foreign_amulet=foreign
    local previous={}
    -- Existing worn families are not enrolled or altered by the new wrapper.
    for _,family in ipairs({'robePassives','beltPassives','glovePassives','shoePassives','sanguineArtifacts'})do
        local p=balance.enchantingMvp[family].profiles[1]
        local sentinel={id=p.enchantmentId,effects={{id='resistfire',magnitudeMin=3,magnitudeMax=3}}}
        previous[p.enchantmentId]=sentinel;enchants[p.enchantmentId]=sentinel
    end
    local before=copy(enchants)
    local content={magicEffects={records=templates},enchantments={records=enchants,TYPE={ConstantEffect=3}},
        spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
    local env={content=content,balance=balance,pureEffects=defs,effectLocalization=localization,
        L=function(key)return assert(english[key])end,LPreferred=function(key)return assert(text[key])end,
        requiemDebugEnabled=function()return false end}
    local registerPure=compile(pureBody..'\nreturn registerPureEffect',env)
    for key,def in pairs(defs)do registerPure(key,def)end
    for _,key in ipairs({'maxHealth','maxFatigue','fatigueRegeneration','spellAbsorption','allMeleeDamage','healthRegeneration','fallDamageReduction',
        'speechChecks','maxMagicka','spellCostReduction','spellCostReductionRestoration','spellCostReductionMysticism','spellCostReductionConjuration',
        'impactResistance','movementSpeed','jumpHeight','pickpocketExpertise','lockpickingPrecision','magickaRegeneration',
        'healthRegenerationPenalty','fatigueRegenerationPenalty','unarmoredArmor','summonDuration','barter','handToHandDamage',
        'bluntDamage','staminaCostReduction','fireSpellDamage','spellCostReductionIllusion','spellCostReductionDestruction',
        'oneHandedArmorPenetration','twoHandedArmorPenetration','daedraSummonDuration','undeadSummonDuration','weaponChargeCostReduction','rangedDamage','visualDetectionReduction','spellPreparationPenalty'})do
        local mapping=assert(localization[key]);local definition=defs[key];local translated=definition.preferredLocale and text or english
        local effect=assert(templates[definition.id])
        assert(effect.name==translated[mapping.name] and effect.description==translated[mapping.description],key..' '..lang)
    end
    for key,id in pairs({visualDetectionReduction='requiem_visual_detection_reduction',spellPreparationPenalty='requiem_spell_prepare_penalty'})do
        local def=assert(defs[key]);local effect=assert(templates[id])
        assert(def.id==id and def.unit=='percent'and def.preferredLocale and def.allowsEnchanting==false and def.allowsSpellmaking==false)
        assert(effect.hasMagnitude and effect.hasDuration and not effect.hasSkill and not effect.hasAttribute and not effect.harmful)
        assert(not effect.allowsEnchanting and not effect.allowsSpellmaking)
    end
    for key,id in pairs({healthRegenerationPenalty='requiem_health_regen_penalty',fatigueRegenerationPenalty='requiem_fatigue_regen_penalty'})do
        local definition=assert(defs[key]);local effect=assert(templates[id])
        assert(definition.id==id and definition.unit=='percent'and definition.template=='drainattribute'and definition.preferredLocale)
        assert(definition.allowsEnchanting==false and definition.allowsSpellmaking==false)
        assert(effect.hasMagnitude and effect.hasDuration and not effect.hasAttribute and not effect.hasSkill and not effect.harmful)
        assert(effect.allowsEnchanting==false and effect.allowsSpellmaking==false,'penalties are owned carriers, never new native crafting permissions')
    end
    local register=compile(wornBody..'\n'..wrappers..'\nreturn registerAmuletPassives',env)
    assert(register()==71)
    local installed={}
    for _,row in ipairs(expected)do
        local record=assert(enchants[row[3]]);installed[row[3]]=record
        assert(record.template==enchants[row[2]] and record.type==3 and record.cost==0 and record.charge==0 and not record.isAutocalc)
        local effects=payload(row);assert(#record.effects==#effects)
        for index,effect in ipairs(effects)do
            local e=record.effects[index]
            assert(e.id==(defs[effect[1]]and defs[effect[1]].id or effect[1]) and e.magnitudeMin==effect[2] and e.magnitudeMax==effect[2])
            assert(e.range==0 and e.area==0 and e.duration==0 and not e.affectedSkill and not e.affectedAttribute)
            assert(e.id~='reflect' and e.id~='spellabsorption' and e.id~='slowfall' and e.id~='fortifyattribute' and e.id~='fortifyskill')
        end
        assert(equal(enchants[row[2]],before[row[2]]),'shared source changed '..row[2])
    end
    assert(enchants.foreign_amulet==foreign)
    for id,record in pairs(previous)do assert(enchants[id]==record,id)end
    for _,id in ipairs({'shield','resistpoison','resistfire','resistfrost','resistshock','resistmagicka','light','resistcommondisease','resistblightdisease'})do assert(equal(templates[id],nativeBefore[id]))end
    package.loaded['openmw.content']=content
    package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
    dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
    for id,record in pairs(installed)do assert(enchants[id]==record,'later migration replaced private amulet '..id)end
    for id in pairs(originals)do
        local native=before[id]
        if id=='spell absorption_en'or id=='necromancers_amulet_en'then
            local index=id=='spell absorption_en'and 1 or 4
            assert(enchants[id].template and equal(enchants[id].template,native) and enchants[id].effects[index].id==defs.spellAbsorption.id)
        elseif id=='am_verbosity_en'or id=='maran blessing_en'then
            assert(enchants[id].template and equal(enchants[id].template,native) and enchants[id].effects[1].id==defs.speechChecks.id)
        elseif id=='ward of odros'or id=='ward of endus'or id=='ward of tureynul'then
            assert(enchants[id].template and equal(enchants[id].template,native))
            if id=='ward of odros'then assert(enchants[id].effects[5].id==defs.maxFatigue.id)
            else assert(enchants[id].effects[1].id==defs.maxMagicka.id)end
        else assert(equal(enchants[id],native),'unrelated shared source changed '..id)end
    end
    visible,magic=enchants,templates
end
report('PASS: seventy-one exact amulet profiles; RU/EN effects including regeneration penalties, typed summon lifetimes and handed AP, private CE/Self/duration0/cost0/charge0, native resistance/Shield and original shared sources retained, distinct targets, prior worn families/foreign records and later pure migration isolated')

local Player,NPC,Creature,Armor={},{},{},{}
local actor={effects={},equipment={},type=Player,inRange=true}
local Actor={objectIsInstance=function(a)return a==actor end,EQUIPMENT_SLOT={},getEquipment=function(a)return a.equipment end,
    activeEffects=function(a)return{getEffect=function(_,id)return{magnitude=a.effects[id]or 0}end}end,
    activeSpells=function()return{}end,isInActorsProcessingRange=function(a)return a.inRange end}
NPC.objectIsInstance=function(a)return a==actor end;Creature.objectIsInstance=function()return false end
Armor.objectIsInstance=function(o)return o and o.armor end
package.loaded['openmw.types']={Actor=Actor,Player=Player,NPC=NPC,Creature=Creature,Armor=Armor}
package.loaded['openmw.self']=actor
local pure=require('scripts.Requiem.pure_bonuses')
local derived=require('scripts.Requiem.derived_attributes')
local resources={health={base=100,modifier=7,current=60},magicka={base=100,modifier=5,current=40},fatigue={base=100,modifier=9,current=60}}
Actor.stats={dynamic={}}
for key,stat in pairs(resources)do Actor.stats.dynamic[key]=function()return stat end end
local attrSource=read('scripts/Requiem/attribute_effects.lua')
local knockout={isActive=function()return false end,snapshot=function()return{offset=0}end}
local maxOwner=compile(between(attrSource,'local function applyMaximumResourceBonus','local function applyCarryReplacement')
    ..'\nreturn applyPureMaximumResources',{Actor=Actor,self=actor,ownedResourceModifier={},EPSILON=1e-7,number=number,nativeKnockout=knockout})
for _,key in ipairs({'maxHealth','maxFatigue'})do
    actor.effects={[defs[key].id]=25}
    local result=maxOwner(pure.get(actor));near(result[key=='maxHealth'and'health'or'fatigue'],key=='maxHealth'and 132 or 134)
    local stat=resources[key=='maxHealth'and'health'or'fatigue'];near(stat.current,85)
    maxOwner(pure.get(actor));near(stat.current,85);near(resources.magicka.current,40)
    actor.effects={};maxOwner(pure.get(actor));near(stat.current,60)
    near(resources.health.modifier,7);near(resources.fatigue.modifier,9)
end

local multiplier=1
local interfaces={RequiemResourceRegen={getMultiplier=function()return multiplier end}}
package.loaded['openmw.interfaces']=interfaces
local fatigue=compile(between(attrSource,'local function getFatigueRegenCap','local function printSpellCostCapabilityStatus')
    ..'\nreturn {snapshot=fatigueRegenSnapshot,apply=applyFatigueRegenCorrection}',{
    Actor=Actor,self=actor,Player=Player,I=interfaces,balance=balance,derived=derived,number=number,EPSILON=1e-7,
    nativeKnockout=knockout,core={getGMST=function(id)return id=='fFatigueReturnBase'and 2.5 or .02 end}})
for _,role in ipairs({Player,NPC})do
    actor.type=role
    for _,rest in ipairs({1,2})do
        multiplier=rest;actor.effects={}
        local baseline=fatigue.snapshot(30,pure.get(actor))
        actor.effects={[defs.fatigueRegeneration.id]=25}
        local boosted=fatigue.snapshot(30,pure.get(actor))
        near(boosted.bonusPercent,baseline.bonusPercent+25)
        near(boosted.finalPercentPerSecond,boosted.basePercentPerSecond*(1+boosted.bonusPercent/100)*(role==Player and rest or 1))
        near(boosted.pointsPerSecond,109*boosted.finalPercentPerSecond/100)
        resources.fatigue.current=60
        local native,target,correction=fatigue.apply(30,pure.get(actor),1)
        near(target,boosted.pointsPerSecond);near(correction,target-native);near(resources.fatigue.current,60+correction)
        actor.effects={};near(fatigue.snapshot(30,pure.get(actor)).pointsPerSecond,baseline.pointsPerSecond)
    end
end
actor.type=Player
local corrections={}
local absorption=compile(between(attrSource,'local function spellAbsorptionSnapshot','local function combineReductionPercent')
    ..'\nreturn applyPooledSpellAbsorption',{pure=pure,self=actor,number=number,capCfg=balance.characterSheet.caps,
    EFFECT={SpellAbsorption='spellabsorption'},modifyEffectTo=function(key,id,value)corrections[key]={id=id,value=value}end})
for _,amount in ipairs({10,35,100,0})do
    actor.effects={[defs.spellAbsorption.id]=amount};local result=absorption()
    near(result.raw,amount);near(result.effective,math.min(amount,80))
    assert(corrections.spellAbsorptionOwned.id=='spellabsorption');near(corrections.spellAbsorptionOwned.value,math.min(amount,80))
end
local restore=require('scripts.Requiem.spell_absorption')
resources.magicka.current=40;near(restore.restore(actor,restore.value('requiem_fireball',false)),60);near(resources.magicka.current,100)
near(restore.restore(actor,100),5);near(resources.magicka.current,105)
local resistance=compile(between(attrSource,'local function rawPositiveEffectMagnitude','local function getOrdinaryElementalResistance')
    ..'\nreturn resistanceSnapshot',{number=number,applied={},
    EFFECT={ResistFire='resistfire',ResistFrost='resistfrost',ResistShock='resistshock'},
    effectMagnitude=function(id)return actor.effects[id]or 0 end,
    positiveEffectMagnitude=function(id)return math.max(0,actor.effects[id]or 0)end})
for _,case in ipairs({{25,0,25},{25,40,-15},{150,0,100},{0,0,0}})do
    actor.effects={resistpoison=case[1],weaknesstopoison=case[2]}
    local result=resistance('resistpoison','weaknesstopoison','capPoison','postPoison',balance.characterSheet.caps.poisonResistancePercent)
    near(result.effective,case[3])
end
report('PASS: actual maximum-resource owners apply/remove25HP/25Fatigue without duplication; Fatigue regeneration25 uses common percentage/correction and player rest multiplier; pooled absorption10/common80% cap/capped spell refund; Poison25/common cap/weaknesses')

local combatSource=read('scripts/Requiem/combat.lua')
local W={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,BluntOneHand=3,BluntTwoClose=4,
    BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13}
local meleeProfiles={};for kind=0,8 do meleeProfiles[kind]={}end
local attributes=compile(between(combatSource,'local function getMeleeAttributeDamageData','local function resolveArmorRecord')
    ..'\nreturn {melee=getMeleeAttributeDamageData,ranged=getRangedAttributeDamageData,unarmed=getHandToHandFlatBonus}',{
    pure=pure,derived=derived,Weapon={TYPE=W},MELEE_DAMAGE_PROFILES=meleeProfiles,getStrength=function()return 30 end,getAgility=function()return 30 end})
local unarmed=compile(between(combatSource,'local function getHandToHandDamageForCharge','local function normalizeHumanUnarmedDamage')
    ..'\nreturn getHandToHandDamageForCharge',{pure=pure,clamp=clamp,getWeaponSkillValue=function()return 10 end,
    UNARMED_REFERENCE_SKILL_EQUIVALENT=assert(tonumber(balance.combat.handToHand.referenceSkillEquivalent)),
    core={getGMST=function(id)return id=='fMinHandToHandMult'and .1 or .5 end},
    require=function(name)assert(name=='scripts.Requiem.explicit_skill_effects');return{attackDamageMultiplier=function()return 1 end}end})
for _,role in ipairs({Player,NPC})do
    for _,value in ipairs({10,15})do
        actor.type=role;actor.effects={};local baseUnarmed=unarmed(actor,1)
        actor.effects={[defs.allMeleeDamage.id]=value}
        for kind=0,8 do near(attributes.melee(actor,kind),1+value/100)end
        near(attributes.ranged(actor),1);near(attributes.unarmed(actor),0);near(unarmed(actor,1),baseUnarmed*(1+value/100))
        actor.effects={};for kind=0,8 do near(attributes.melee(actor,kind),1)end;near(unarmed(actor,1),baseUnarmed)
    end
end
local armorEnv={Actor=Actor,NPC=NPC,Creature=Creature,Armor=Armor,self=actor,pure=pure,
    core={magic={EFFECT_TYPE={Shield='shield'}}},baseCombat={getArmorRating=function()return 0 end},ARMOR_RATING_SLOTS={},I={Combat={}},
    mageArmorRuntime={getRating=function()return 0 end},require=function(name)assert(name=='scripts.Requiem.mage_armor_state');return{armored=function()return false end}end,
    DAMAGE_REDUCTION_PER_AR=balance.combat.armorRating.damageReductionPerAR,
    MAX_DAMAGE_REDUCTION=balance.characterSheet.caps.physicalDamageReductionPercent/100,
    MAX_ARMOR_PENETRATION=balance.characterSheet.caps.armorPenetrationPercent/100}
local armor=compile(between(combatSource,'local function getArmorRating(actor','local function getRequiemDefenseDisplayStats')..'\nreturn getArmorRating',armorEnv)
armorEnv.getArmorRating=armor
local defense=compile(between(combatSource,'local function getRequiemDefenseDisplayStats','local function getAttackTypeName')..'\nreturn getRequiemDefenseDisplayStats',armorEnv)
actor.type=Player;actor.effects={shield=10};near(armor(actor),10)
near(defense(actor).damageReductionPercent,10*balance.combat.armorRating.damageReductionPerAR*100)
actor.effects={};near(armor(actor),0)

-- Both balms use the complete existing Health regeneration owner. Combat/rest
-- has no effect on its0.05% rate, and enlarged live maxima remain authoritative.
interfaces.RequiemResourceRegen.getMultiplier=function()error('health regeneration must ignore resource rest multiplier')end
local regen=dofile('scripts/Requiem/health_regen.lua')
for _,row in ipairs({expected[8],expected[9]})do
    for _,role in ipairs({Player,NPC})do
        actor.type=role;actor.inRange=true;actor.effects={}
        local e=visible[row[3]].effects[1];actor.effects[e.id]=e.magnitudeMin
        for _,max in ipairs({100,200})do
            resources.health.base=max;resources.health.modifier=0;resources.health.current=50
            local result=regen.interface.getBreakdown();near(result.externalBonusPercent,25);near(result.finalPercentPerSecond,.05)
            near(result.finalPointsPerSecond,max*.0005);regen.engineHandlers.onUpdate(1);near(resources.health.current,50+max*.0005)
        end
    end
end
resources.health.base=100;resources.health.modifier=0;resources.health.current=99.99
regen.engineHandlers.onUpdate(1);near(resources.health.current,100)
resources.health.current=0;regen.engineHandlers.onUpdate(1);near(resources.health.current,0)
resources.health.current=50;actor.effects={};regen.engineHandlers.onUpdate(1);near(resources.health.current,50)
actor.effects={[defs.healthRegeneration.id]=25};actor.type=NPC;actor.inRange=false
regen.engineHandlers.onUpdate(1);near(resources.health.current,50)
actor.inRange=true;regen.engineHandlers.onUpdate(1);near(resources.health.current,50.05)

-- Execute the same landing-damage function as physical falls. This is damage
-- reduction, not native Slowfall and not a second trajectory controller.
local perk,mobility=1,1
local fall=compile(between(read('scripts/Requiem/fall_damage.lua'),'local function applyLandingDamage','local function actorRelevant')
    ..'\nreturn applyLandingDamage',{cfg=balance.fallDamage,number=number,self=actor,Player=Player,Actor=Actor,pure=pure,
    jumpSafeDistance=function()return 0 end,I={RequiemPerks={fallDamageMultiplier=function()return perk end}},
    mobility={get=function()return{fallMultiplier=mobility}end},requiemDebugEnabled=function()return false end})
for _,role in ipairs({Player,NPC})do
    actor.type=role
    for _,weight in ipairs({1,1.5})do
        mobility=weight
        for _,value in ipairs({1,.5})do
            perk=value;actor.effects={};resources.health.current=1000
            fall(balance.fallDamage.safeDistance+100);local baseline=1000-resources.health.current
            actor.effects={[defs.fallDamageReduction.id]=50};resources.health.current=1000
            fall(balance.fallDamage.safeDistance+100);near(1000-resources.health.current,baseline*.5)
            resources.health.current=1000;fall(balance.fallDamage.safeDistance);near(resources.health.current,1000)
        end
    end
end
report('PASS: actual all-melee10/15 affects nine weapon types and unarmed reference, preserves flat H2H and ranged; native Shield adds10ordinaryAR; both balm payloads give0.05% live-maxHP/s with removal/death/NPC gates; landing damage50% composes with existing perk/load and preserves safe distance')

local nativeRecords,sections={},{}
package.loaded['openmw.storage']={globalSection=function(name)
    sections[name]=sections[name]or{};return{get=function(_,key)return sections[name][key]end,getCopy=function(_,key)return copy(sections[name][key])end}
end}
local function typeApi(kind)return{objectIsInstance=function(item)return nativeRecords[item.recordId]and nativeRecords[item.recordId].kind==kind end,
    record=function(item)return nativeRecords[item.recordId]end,TYPE={}}end
local types=package.loaded['openmw.types']
types.Weapon=typeApi('weapon');types.Armor=typeApi('armor');types.Clothing=typeApi('clothing')
types.Book=typeApi('book');types.Miscellaneous=typeApi('misc');types.Item={}
types.Weapon.TYPE=W;types.Clothing.TYPE={Ring=8,Amulet=9,Robe=4,LGlove=6,RGlove=5,Belt=3}
package.loaded['openmw.core']={magic={enchantments={records=visible},effects={records=magic},ENCHANTMENT_TYPE={ConstantEffect=3},RANGE={Self=0,Touch=1,Target=2}}}
local catalog=require('scripts.Requiem.enchantment_catalog')
local catalogBefore=table.concat(catalog.learnableKeys(),'|')
local rules=require('scripts.Requiem.enchanting_rules')
local overrides=require('scripts.Requiem.enchanting_item_overrides').overrides
local function plan(id,record,known)nativeRecords[id]=record;return assert(rules.disenchantPlan({recordId=id,isValid=function()return true end},known))end
local function record(row,id,enchant)return{id=id or row[1],kind='clothing',type=9,enchant=enchant or row[3],mwscript='',enchantCapacity=60}end
local baseline=copy(originals)
package.loaded['openmw.core'].magic.enchantments.records=baseline
local function auditBaseline(migrated)
    for _,row in ipairs(expected)do
        local profile=overrides[row[1]];overrides[row[1]]=nil
        local p=plan(row[1],record(row,nil,row[2]));overrides[row[1]]=profile
        if row[4]=='shield'then assert(p.allowed and p.reason=='ok'and#p.teaches==1 and p.teaches[1]=='shield')
        else
            local reason=row[4]=='allMeleeDamage'and'removed-effect'or'unsupported-effect'
            if secondSources[row[2]]then
                reason=(row[1]=='zenithar_whispers'or row[1]=='teeth')and'unsupported-effect'or'removed-effect'
                if row[2]=='am_verbosity_en'or row[2]=='maran blessing_en'then reason=migrated and'nontransferable-effect'or'removed-effect'end
            end
            if row[1]=='necromancers_amulet_uniq'then reason='removed-effect'end
            if remainingSources[row[2]]then
                if row[1]:find('artifact',1,true)then reason='unique-or-quest-id'
                elseif row[1]=='amulet_gaenor'or row[1]=='amulet_salandas'then reason='removed-effect'
                else
                    local taught=row[1]=='exquisite_amulet_arobar1'and'fire_damage'or'frost_damage'
                    assert(p.allowed and p.reason=='ok'and#p.teaches==1 and p.teaches[1]==taught,
                        row[1]..' formerly taught damage; its new non-damage payload intentionally ends that permission')
                    reason=nil
                end
            end
            if fourthSources[row[2]]then
                local taught=fourthHistoricalTeaching[row[1]]
                if taught then
                    assert(p.allowed and p.reason=='ok'and#p.teaches==1 and p.teaches[1]==taught,
                        row[1]..' formerly taught damage; its approved passive replacement intentionally ends that permission')
                    reason=nil
                else reason=row[1]=='sleep amulet'and'unsupported-effect'or'removed-effect'end
            end
            if fifthSources[row[2]]then reason='removed-effect'end
            if sixthSources[row[2]]then reason=row[2]=='crimson despair_en'and'removed-effect'or'unsupported-effect'end
            if seventhSources[row[2]]or row[1]=='hlervu_locket_unique'then
                if row[1]=='amulet_gem_feeding'then
                    reason='nontransferable-effect'
                elseif row[1]=='amulet_agustas_unique'or row[1]=='hlervu_locket_unique'then reason='unique-or-quest-id'
                else reason=row[1]=='amulet of domination'and'removed-effect'or'unsupported-effect'end
            end
            if row[2]=='light_en'then reason='nontransferable-effect'end
            if finalSources[row[2]]then reason=row[1]=='amulet of shadows'and'removed-effect'or'unsupported-effect'end
            if migrated and(row[1]=='amulet of spell absorption'or row[1]=='necromancers_amulet_uniq')then
                assert(not p.allowed and p.reason=='nontransferable-effect')
                reason=nil
            end
            if reason then assert(not p.allowed and p.reason==reason,row[1]..' native/migrated baseline: '..tostring(p.reason))end
        end
    end
end
auditBaseline(false)
package.loaded['openmw.content']={enchantments={records=baseline},magicEffects={records={}},spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
auditBaseline(true);assert(baseline['spell absorption_en'].effects[1].id==defs.spellAbsorption.id)
package.loaded['openmw.core'].magic.enchantments.records=visible
local allowedCount=0
for _,row in ipairs(expected)do
    local rec=record(row);local p=plan(row[1],rec)
    local wanted=permitted(learningSources[row[1]])
    if learningSources[row[1]] and #wanted==0 then
        assert(not p.allowed and p.reason=='nontransferable-effect')
    elseif #wanted>0 then
        allowedCount=allowedCount+1
        assert(p.allowed and p.reason=='ok'and equal(p.teaches,wanted))
        local knownKeys={};for _,key in ipairs(wanted)do knownKeys[key]=true end
        local known=plan(row[1],rec,knownKeys);assert(not known.allowed and known.reason=='already-known')
        local installed=visible[row[3]]
        for _,change in ipairs({'id','range','minimum','maximum','duration','trigger','drop','extra'})do
            local altered=copy(installed)
            if change=='id'then altered.effects[1].id='fixture-invalid-effect'
            elseif change=='range'then altered.effects[1].range=1
            elseif change=='minimum'then altered.effects[1].magnitudeMin=altered.effects[1].magnitudeMin+1
            elseif change=='maximum'then altered.effects[1].magnitudeMax=altered.effects[1].magnitudeMax+1
            elseif change=='duration'then altered.effects[1].duration=1
            elseif change=='trigger'then altered.type=2
            elseif change=='drop'then altered.effects={}
            else altered.effects[#altered.effects+1]=copy(altered.effects[1])end
            visible[row[3]]=altered;local bad=plan(row[1],rec)
            assert(not bad.allowed, row[1]..' accepted '..change)
        end
        visible[row[3]]=installed
        local bad=plan(row[1],record(row,nil,row[2]));assert(not bad.allowed and bad.reason=='item-blocked')
    else assert(not p.allowed and p.reason=='amulet-passive',row[1]..' '..tostring(p.reason))end
    local derived='Generated:amulet:'..row[1]
    sections.RequiemSmithingUpgradeCache.variants=sections.RequiemSmithingUpgradeCache.variants or{}
    sections.RequiemSmithingUpgradeCache.variants[derived:lower()]={originalRecordId=row[1],multiplier=1.05}
    local inherited=plan(derived,record(row,derived));assert(inherited.allowed==p.allowed and inherited.reason==p.reason)
    local foreign='foreign:'..row[1];local copied=plan(foreign,record(row,foreign))
    assert(not copied.allowed and copied.reason=='item-blocked','foreign-owned ENCH copied permission')
end
assert(allowedCount==33 and table.concat(catalog.learnableKeys(),'|')==catalogBefore,
    'reviewed source analysis changed the expanded catalogue or exact source count')
for _,family in ipairs({'robePassives','beltPassives','glovePassives','shoePassives','sanguineArtifacts'})do
    local p=balance.enchantingMvp[family].profiles[1];assert(overrides[p.recordId]==p,'prior family policy lost')
end
nativeRecords.blank_amulet={id='blank_amulet',kind='clothing',type=9,enchant='',mwscript='',enchantCapacity=60}
local allowed,reason=rules.canEnchantItem({recordId='blank_amulet',isValid=function()return true end})
assert(allowed and reason=='ok','blank amulet authoring remains in existing clothing scope')
report('PASS: authentic native/migrated source evidence with expanded resistance/absorption catalogue;33 current ordinary amulets teach their transferable components, preserving Hearts/Necromancer and source identity; old damage/SoulTrap payloads stay removed; exact payload/known/source/provenance guards, previous families and blank amulets retained')

local function wear(index)
    actor.effects={}
    for _,e in ipairs(visible[expected[index][3]].effects)do actor.effects[e.id]=e.magnitudeMin end
end
actor.type=Player;actor.equipment={}
local silver=false
local speech=compile(between(read('scripts/Requiem/speechcraft.lua'),'local function effectiveDialogueSpeech','local function playerCombatThreat')
    ..'\nreturn effectiveDialogueSpeech',{self=actor,balance=balance,cfg=balance.speechcraft,pureBonuses=pure,number=number,clamp=clamp,
    playerSkill=function(id)assert(id=='speechcraft');return 30 end,speechcraftPerks=function()return{silverTongue=silver}end})
for index=11,14 do
    wear(index)
    for _,owned in ipairs({false,true})do
        silver=owned
        local total,raw,skill,perk,magicBonus=speech()
        near(raw,30);near(skill,owned and 30 or 0);near(magicBonus,index<=12 and 10 or 5);near(total,skill+perk+magicBonus)
        near(pure.effectMagnitude(actor,'barter'),0)
    end
end
actor.effects={};near(select(5,speech()),0)
resources.magicka.current=40
wear(15);near(maxOwner(pure.get(actor)).magicka,155);near(resources.magicka.current,90)
maxOwner(pure.get(actor));near(resources.magicka.current,90)
actor.effects={};near(maxOwner(pure.get(actor)).magicka,105);near(resources.magicka.current,40)
for _,element in ipairs({'fire','magicka'})do
    for _,case in ipairs({{element=='fire'and 20 or 10,0},{element=='fire'and 20 or 10,30},{150,0},{0,0}})do
        actor.effects={['resist'..element]=case[1],['weaknessto'..element]=case[2]}
        local cap=balance.characterSheet.caps[element=='fire'and'elementalResistancePercent'or'magicResistancePercent']or 90
        near(resistance('resist'..element,'weaknessto'..element,'cap','post',cap).effective,math.min(cap,case[1]-case[2]))
    end
end

for index,key in ipairs({'Helmet','Cuirass','Greaves','Boots','LeftPauldron','RightPauldron','LeftGauntlet','RightGauntlet'})do Actor.EQUIPMENT_SLOT[key]=index end
Player.objectIsInstance=function(a)return a==actor and a.type==Player end
local impact=compile('local M={}\n'..between(read('scripts/Requiem/impact_model.lua'),'local IMPACT_BODY_SLOTS','local function targetSizeMultiplier')
    ..'\nreturn M.calculateImpactResistance',{Actor=Actor,Armor=types.Armor,Player=Player,NPC=NPC,I={},cfg=balance.combat.impact,number=number,clamp=clamp,
    armorWeightModel={getItemBreakdown=function()error('fixture has no armor')end}})
for _,value in ipairs({15,20,25,100,0})do
    actor.effects={[defs.impactResistance.id]=value};local result=impact(actor)
    near(result.externalResistance,value/100);near(result.resistance,math.min(.75,value/100));near(result.forceMultiplier,1-math.min(.75,value/100))
end
local movement=compile(between(read('scripts/Requiem/movement.lua'),'local function calculateMovementTarget','local function npcExternalSpeedComponents')
    ..'\nreturn calculateMovementTarget',{Actor=Actor,self=actor,types={Creature=Creature},pure=pure,derived=derived,cfg=balance.movement,
    speedCfg=balance.derivedAttributes.speed,number=number,clamp=clamp,EPSILON=1e-7,
    core={getGMST=function(id)return id:find('Min',1,true)and 100 or 200 end},armorSpeedMultiplier=function()return 1 end,
    evasionMovementSpeedBonusPercent=function()return 0 end,intoxicationMovementMultipliers=function()return 1,1 end})
for _,role in ipairs({Player,NPC})do
    actor.type=role
    for _,sprinting in ipairs({false,true})do
        actor.effects={};local _,_,_,_,baseline=movement(30,0,sprinting,false)
        for _,value in ipairs({5,10})do
            actor.effects={[defs.movementSpeed.id]=value};local _,_,_,_,boosted=movement(30,0,sprinting,false);near(boosted,baseline*(1+value/100))
        end
        actor.effects={};near(select(5,movement(30,0,sprinting,false)),baseline)
    end
end

-- Execute the passive refresh of the existing native jump adapter. It derives
-- velocity from a HEIGHT multiplier; no cast, charge or raw Acrobatics bonus.
actor.type=Player;actor.controls={run=false};resources.fatigue.base=100;resources.fatigue.modifier=0;resources.fatigue.current=100
local ground=true
Actor.canMove=function()return true end;Actor.isOnGround=function()return ground end;Actor.isSwimming=function()return false end
Actor.getCapacity=function()return 500 end;Actor.getEncumbrance=function()return 100 end
Actor.activeEffects=function(a)return{getEffect=function(_,id)return{magnitude=a.effects[id]or 0}end,
    modify=function(_,value,id)a.effects[id]=(a.effects[id]or 0)+value end}end
NPC.stats={skills={acrobatics=function()return{modified=20}end}}
Player.CONTROL_SWITCH={Jumping=1,Controls=2};Player.getControlSwitch=function()return true end
local gmst={fJumpAcroMultiplier=2,fJumpAcrobaticsBase=128,fJumpEncumbranceBase=1,fJumpEncumbranceMultiplier=0,
    fJumpRunMultiplier=1.25,fFatigueBase=1.25,fFatigueMult=.5}
local jumpRules=require('scripts.Requiem.jump_charge_rules')
local jump=compile('local charge,applied=nil,0\n'..between(read('scripts/Requiem/jump_charge_player.lua'),'local function effect(id)','local function release(')
    ..'\nreturn refresh',{Actor=Actor,NPC=NPC,Player=Player,self=actor,I={},pure=pure,rules=jumpRules,
    mobility={get=function()return{jumpMultiplier=1}end},core={getGMST=function(key)return assert(gmst[key])end},log=function()end})
actor.effects={};jump();near(actor.effects.jump or 0,0)
wear(18);jump();local heightMagnitude=actor.effects.jump;assert(heightMagnitude>0)
local base=128+(20/15)^2;local factor=1.25;local gravity=balance.fallDamage.gravityUnits
near(((base+heightMagnitude*64)*factor+gravity)^2/(base*factor+gravity)^2,1.25)
jump();near(actor.effects.jump,heightMagnitude)
ground=false;jump();near(actor.effects.jump,0);ground=true;jump();near(actor.effects.jump,heightMagnitude)
actor.effects[defs.jumpHeight.id]=nil;jump();near(actor.effects.jump,0)

local precision=compile(between(read('scripts/Requiem/security_lockpicking_global.lua'),'local function lockpickingPrecision','local function applyStrain')
    ..'\nreturn strainDamageRate',{pure=pure,number=number,mini=balance.security.overhaul.minigame,valid=function(a)return a==actor end})
local expertise=compile(between(read('scripts/Requiem/pickpocket_player.lua'),'local function pickpocketExpertise()','local function threatInCombat')
    ..'\nreturn pickpocketExpertise',{pure=pure,self=actor,number=number})
local pickRules=require('scripts.Requiem.pickpocket_rules')
local session={player=actor,tier=2,record={quality=1}}
actor.effects={};local baselineStrain=precision(session);near(expertise(),0)
wear(20);near(expertise(),5);near(precision(session),baselineStrain*.9)
for tier=1,3 do
    local baseRequirement=pickRules.baseRequirement(tier)
    near(pickRules.requiredSkill(tier,1,expertise()),baseRequirement)
    near(pickRules.requiredSkill(tier,100,expertise()),baseRequirement+5)
    assert(pickRules.requiredPerkId(tier)~=''and pickRules.perkTier({})==0,'expertise must not grant a required perk')
end
actor.effects[defs.pickpocketExpertise.id]=nil;near(expertise(),0);near(precision(session),baselineStrain*.9)
actor.effects[defs.lockpickingPrecision.id]=nil;near(precision(session),baselineStrain);near(pure.effectMagnitude(actor,'movementSpeed'),5)
actor.effects={};near(pure.effectMagnitude(actor,'movementSpeed'),0)
report('PASS: second-batch actual speech bonuses preserve raw skill/perk gates; MP50 applies once; Heartfire MR10/Fire20 common resistance/weakness caps; Impact20/25/common75% cap; movement5/10 player/NPC; native jump refresh gives25% height with no feedback and airborne/removal handling; Helseth expertise5 cannot bypass tier/perks and Precision10 changes strain independently')

-- All six schools use the shared real spell-cost reader and public API. Maran
-- affects its three named schools only; Unity is global; both compose with an
-- unrelated global effect under the existing80% reduction cap.
local spellCatalog=require('scripts.Requiem.spell_catalog')
local spellRecords={};for _,meta in ipairs(spellCatalog.spells)do spellRecords[meta.id]={id=meta.id,name=meta.id,cost=100}end
package.loaded['openmw.core'].magic.spells={records=spellRecords}
Actor.stats.attributes={intelligence=function()return{modified=30}end}
types.Armor.objectIsInstance=function()return false end
package.loaded['scripts.Requiem.armor_weight']={}
interfaces.RequiemActorPerks={hasMagicMastery=function()return false end,isActive=function()return false end}
local costs=require('scripts.Requiem.magic_cost_rules')
local costApi=dofile('scripts/Requiem/magic_cost_api.lua').interface
local schools={{'requiem_alt_jump','spellCostReductionAlteration'},{'requiem_rest_heal_self_1','spellCostReductionRestoration'},
    {'requiem_firebolt','spellCostReductionDestruction'},{'requiem_illusion_night_eye','spellCostReductionIllusion'},
    {'requiem_conj_summon_scamp','spellCostReductionConjuration'},{'requiem_absorb_magicka','spellCostReductionMysticism'}}
for _,index in ipairs({13,14,15,21,24,32,33,34,35,54,55,62,69})do
    for _,school in ipairs(schools)do
        for _,global in ipairs({0,20,100})do
            wear(index);actor.effects[defs.spellCostReduction.id]=(actor.effects[defs.spellCostReduction.id]or 0)+global
            local reduction=global
            for _,effect in ipairs(payload(expected[index]))do if effect[1]=='spellCostReduction'or effect[1]==school[2]then reduction=reduction+effect[2]end end
            reduction=math.min(80,reduction)
            local result=assert(costs.getCostBreakdown(school[1]));near(result.spellCostReductionEffectPercent,reduction)
            near(result.finalCostRaw,100-reduction);near(costApi.getFinalCost(school[1]),100-reduction)
            near(costs.getChannelCost(school[1],.2),.2*(1-reduction/100));near(costApi.getChannelCost(school[1],.2),.2*(1-reduction/100))
        end
    end
end
actor.effects={}
for _,school in ipairs(schools)do near(costs.getCostBreakdown(school[1]).spellCostReductionEffectPercent,0);near(costApi.getFinalCost(school[1]),100)end
report('PASS: installed Maran5/Unity5/Necromancer25/Heartrime15, Ghost/Ancestor Conjuration10, Silence Illusion10/15 and Sotha Destruction10 use matching schools only; actual six-school cost/UI/ordinary/channel owners, global addition/80% cap and removal preserved')

-- The Necromancer artifact has exactly the approved four effects. The new
-- penalty readers are exercised here for identity; their final-rate arithmetic
-- and native correction/flat-restoration boundaries have a focused owner test.
wear(21)
local necromancer=pure.get(actor)
near(necromancer.magickaRegenerationPercent,50)
near(necromancer.healthRegenerationPenaltyPercent,50);near(necromancer.fatigueRegenerationPenaltyPercent,50)
local selected=pure.get(actor,'healthRegenerationPenaltyPercent','fatigueRegenerationPenaltyPercent')
near(selected.healthRegenerationPenaltyPercent,50);near(selected.fatigueRegenerationPenaltyPercent,50)
for _,field in ipairs({'maxMagicka','maxHealth','maxFatigue','spellAbsorptionPercent'})do near(necromancer[field],0)end
for _,id in ipairs({'shield','resistnormalweapons','restorehealth','fortifyattribute','resistmagicka','spellabsorption',defs.healthRegeneration.id})do
    near(actor.effects[id]or 0,0,'Necromancer retained an unapproved original effect')
end
local healthBefore,fatigueBefore=resources.health.current,resources.fatigue.current
near(maxOwner(necromancer).magicka,105)
near(resources.health.current,healthBefore);near(resources.fatigue.current,fatigueBefore)
Actor.stats.attributes.willpower=function()return{modified=30}end
interfaces.RequiemResourceRegen.getMultiplier=function()return multiplier end
local magickaRegen=dofile('scripts/Requiem/magicka_regen.lua')
local unchangedRate
for _,role in ipairs({Player,NPC})do
    actor.type=role;actor.inRange=true
    for _,rest in ipairs({1,2})do
        multiplier=rest
        for _,health in ipairs({1,100})do
            resources.health.current=health
            for _,fatigueCurrent in ipairs({0,100})do
                resources.fatigue.current=fatigueCurrent
                for _,magickaCurrent in ipairs({0,105})do
                    wear(21);resources.magicka.current=magickaCurrent
                    local detail=magickaRegen.interface.getBreakdown()
                    near(detail.externalBonusPercent,50);near(detail.willpowerBonusPercent,0)
                    local expectedRate=balance.magickaRegen.basePercentMaxMagickaPerSecond*1.5*(role==Player and rest or 1)
                    near(detail.finalPercentPerSecond,expectedRate)
                    magickaRegen.engineHandlers.onUpdate(1)
                    near(resources.magicka.current,math.min(105,magickaCurrent+105*expectedRate/100))
                    near(resources.health.current,health);near(resources.fatigue.current,fatigueCurrent)
                    local conj=assert(costs.getCostBreakdown('requiem_conj_summon_scamp'))
                    near(conj.spellCostReductionEffectPercent,25);near(conj.finalCostRaw,75)
                    unchangedRate=expectedRate
                end
            end
        end
    end
end
actor.effects={};local removed=pure.get(actor)
near(removed.healthRegenerationPenaltyPercent,0);near(removed.fatigueRegenerationPenaltyPercent,0)
near(magickaRegen.interface.getBreakdown().externalBonusPercent,0)
near(magickaRegen.interface.getBreakdown().finalPercentPerSecond,unchangedRate/1.5)
report('PASS: Necromancer new pure penalty identities/selected reads and RU/EN non-harmful unlearnable carriers; no original DR/Intelligence/heal/absorption or maximum resources; actual Magicka regeneration50 and Conjuration cost25 work independently of low/full Health/Fatigue/Magicka for player/NPC, retain normal rest multiplier/cap and remove cleanly')

-- Remaining nine reuse the same live owners. Legal summon-duration totals and
-- LOAD alternative enumeration are covered by the shared typed-duration model.
actor.type=Player;actor.equipment={};actor.effects={}
resources.magicka.base=100;resources.magicka.modifier=5;resources.magicka.current=40
resources.fatigue.base=100;resources.fatigue.modifier=0;resources.fatigue.current=50
for _,case in ipairs({{24,75},{25,50}})do
    wear(case[1]);near(maxOwner(pure.get(actor)).magicka,105+case[2]);near(resources.magicka.current,40+case[2])
    maxOwner(pure.get(actor));near(resources.magicka.current,40+case[2]);near(resources.fatigue.current,50)
end
wear(22);local heartfireMaximum=maxOwner(pure.get(actor))
near(heartfireMaximum.magicka,105);near(resources.magicka.current,40)
near(heartfireMaximum.fatigue,150);near(resources.fatigue.current,100)
actor.effects={};maxOwner(pure.get(actor));near(resources.fatigue.current,50);near(resources.fatigue.modifier,0)
actor.effects={};local _,_,_,_,plainWalk=movement(30,0,false,false)
wear(22);near(select(5,movement(30,0,false,false)),plainWalk*1.1)
wear(24);near(pure.effectMagnitude(actor,'summonDuration'),25)

-- The qualifier includes every body-armor slot and a physical shield, even
-- when the item's own AR is zero. Cloth/robe equipment remains eligible.
Actor.EQUIPMENT_SLOT.CarriedLeft=9;Actor.EQUIPMENT_SLOT.CarriedRight=10
types.Armor.objectIsInstance=function(item)return item and item.armor==true end
local armorState=dofile('scripts/Requiem/mage_armor_state.lua')
armorEnv.ARMOR_RATING_SLOTS=armorState.slots;armorEnv.Armor=types.Armor
armorEnv.require=function(name)assert(name=='scripts.Requiem.mage_armor_state');return armorState end
armorEnv.I.Combat.getEffectiveArmorRating=function(item)return item.rating or 0 end
for _,index in ipairs({22})do
    for _,role in ipairs({Player,NPC})do
        actor.type=role;wear(index);actor.equipment={};near(armor(actor),15)
        actor.equipment[Actor.EQUIPMENT_SLOT.Cuirass]={clothing=true};near(armor(actor),15)
        for _,entry in ipairs(armorState.slots)do
            actor.equipment={[entry.slot]={armor=true,rating=0}};near(armor(actor),0)
            actor.equipment={};near(armor(actor),15)
        end
        actor.effects={};near(armor(actor),0)
    end
end
-- Heartheal instead grants ordinary native Shield AR. It remains present
-- with body armor or a physical shield and joins their existing AR/AP layer.
local penetration=0
armorEnv.clamp=clamp;armorEnv.currentAttack={};armorEnv.logArmorHit=function()end
armorEnv.buildPenetrationInfo=function()return{finalPen=penetration}end
armorEnv.mageArmorRuntime.specialPhysicalReduction=function()return 0,0,0 end
armorEnv.I.Combat.getArmorRating=armor
local adjustArmor=compile(between(combatSource,'local function adjustDamageForArmor','local function applyArmor')
    ..'\nreturn adjustDamageForArmor',armorEnv)
for _,role in ipairs({Player,NPC})do
    actor.type=role;wear(23);actor.equipment={};near(armor(actor),15)
    near(pure.effectMagnitude(actor,'unarmoredArmor'),0)
    for _,entry in ipairs(armorState.slots)do
        actor.equipment={[entry.slot]={armor=true,rating=0}};near(armor(actor),15)
        actor.equipment={[entry.slot]={armor=true,rating=100}};near(armor(actor),15+100*entry.weight)
    end
    actor.equipment={};near(defense(actor).armorRating,15)
    near(defense(actor).damageReductionPercent,15*balance.combat.armorRating.damageReductionPerAR*100)
    for _,ap in ipairs({0,.5,.8})do
        penetration=ap
        near(adjustArmor(100,actor),100*(1-15*balance.combat.armorRating.damageReductionPerAR*(1-ap)))
    end
    actor.effects.shield=1000;near(defense(actor).damageReductionPercent,80)
    for _,ap in ipairs({0,.5,.8})do penetration=ap;near(adjustArmor(100,actor),100*(1-.8*(1-ap)))end
    actor.effects={};near(armor(actor),0)
end

local normalizeEnv={pure=pure,derived=derived,number=number,clamp=clamp,
    getHandToHandFlatBonus=attributes.unarmed,getHandToHandDamageForCharge=unarmed,
    isHumanUnarmedAttack=function(attack)return attack.attacker==actor and not attack.weapon end,
    rescuedAttacks={},glancingAttacks={},DEBUG_LOGGING=false,classifyMeleeAttack=function()return'NORMAL',1,.5 end}
normalizeEnv.UNARMED_HEALTH_DAMAGE_SCALE=assert(tonumber(balance.combat.handToHand.healthDamageScale))
normalizeEnv.UNARMED_FATIGUE_DAMAGE_SCALE=assert(tonumber(combatSource:match('local UNARMED_FATIGUE_DAMAGE_SCALE = ([%d%.]+)')))
local normalizeUnarmed=compile(between(combatSource,'local function normalizeHumanUnarmedDamage','local function convertFailedUnarmedAttack')
    ..'\nreturn normalizeHumanUnarmedDamage',normalizeEnv)
for _,role in ipairs({Player,NPC})do
    actor.type=role;actor.effects={};local ordinaryUnarmed=unarmed(actor,1)
    wear(23);near(attributes.unarmed(actor),5);near(unarmed(actor,1),ordinaryUnarmed*1.1)
    for kind=0,8 do near(attributes.melee(actor,kind),1.1)end
    near(attributes.ranged(actor),1)
    for _,resource in ipairs({'health','fatigue'})do
        local attack={attacker=actor,successful=true,strength=.2,damage={[resource]=10}}
        normalizeUnarmed(attack)
        local scale=normalizeEnv.UNARMED_HEALTH_DAMAGE_SCALE
        near(attack.damage.fatigue,0)
        near(attack.damage.health,ordinaryUnarmed*1.1*scale+5,'flat H2H5 must remain outside the10% reference bonus')
    end
    wear(27)
    for kind=0,8 do near(attributes.melee(actor,kind),(kind>=3 and kind<=5)and 1.15 or 1)end
    near(attributes.unarmed(actor),0);near(attributes.ranged(actor),1)
end
local spend=compile(between(read('scripts/Requiem/combat_stamina.lua'),'local function racialStaminaCostMultiplier','local function refundFatigue')
    ..'\nreturn spendFatigue',{self=actor,pure=pure,I={},number=number,EPSILON=1e-7,nativeKnockout=knockout,
    getFatigue=function()return resources.fatigue end})
actor.type=Player;wear(27);resources.fatigue.current=500
near(spend(100,{weapon=true}),90);near(resources.fatigue.current,410)
near(spend(100,{weapon=false}),100);near(resources.fatigue.current,310)
actor.effects={};near(spend(100,{weapon=true}),100)

wear(25);near(absorption().raw,15);near(absorption().effective,15)
actor.effects[defs.spellAbsorption.id]=actor.effects[defs.spellAbsorption.id]+20
near(absorption().effective,35);actor.effects[defs.spellAbsorption.id]=150;near(absorption().effective,80)
for _,case in ipairs({{25,'shock',25},{28,'fire',25},{29,'frost',25},{30,'frost',25}})do
    wear(case[1])
    near(resistance('resist'..case[2],'weaknessto'..case[2],'cap','post',90).effective,case[3])
    actor.effects['weaknessto'..case[2]]=40
    near(resistance('resist'..case[2],'weaknessto'..case[2],'cap','post',90).effective,case[3]-40)
    actor.effects['resist'..case[2]]=150;actor.effects['weaknessto'..case[2]]=0
    near(resistance('resist'..case[2],'weaknessto'..case[2],'cap','post',90).effective,90)
    actor.effects={};near(resistance('resist'..case[2],'weaknessto'..case[2],'cap','post',90).effective,0)
end

NPC.stats.skills.destruction=function()return{base=0}end
local fireCaster=dofile('scripts/Requiem/elemental_caster_profile.lua')
wear(28)
for _,spellId in ipairs({'requiem_firebolt','requiem_icy_shard','requiem_lightning_bolt'})do
    local damage,resource,profile=fireCaster.payload(spellId,100,50)
    near(damage,spellId=='requiem_firebolt'and 115 or 100);near(resource,50)
    near(profile.fireSpellDamagePercent or 0,spellId=='requiem_firebolt'and 15 or 0)
    near(costs.getCostBreakdown(spellId).spellCostReductionEffectPercent,0)
end
actor.effects={};near(fireCaster.payload('requiem_firebolt',100,50),100)

-- Gaenor supplies independent barter/expertise/precision stats. It does not
-- raise raw Speechcraft, unlock a Pickpocket tier or add dialogue points.
local economySource=read('scripts/Requiem/economy_barter_probe.lua')
local economy=compile(between(economySource,'local function dispositionTo','local function baseValue')
    ..'\n'..between(economySource,'local function priceFor','local function quoteSpellPurchase')..'\nreturn{factor=tradeFactor,price=priceFor}',{
    self=actor,NPC=NPC,Creature=Creature,pureBonuses=pure,balance=balance,tradeCfg=balance.economy.trade,
    clamp=clamp,number=number,haggleMath=require('scripts.Requiem.economy_haggling'),playerSpeechcraft=function()return 30 end,
    speechcraftPerks=function()return{}end,oppositeSexMerchant=function()return false end})
NPC.getDisposition=function()return 50 end
actor.effects={};local baseFactor,baseSpeech,baseHaggle,_,basePerks,baseOpposite,baseBarter=economy.factor(actor)
local buy=economy.price(1000,baseFactor,true,basePerks,baseOpposite,baseBarter)
local sell=economy.price(1000,baseFactor,false,basePerks,baseOpposite,baseBarter)
local plainStrain=precision(session)
wear(26);local factor,raw,haggle,_,perks,opposite,barter=economy.factor(actor)
near(raw,baseSpeech);assert(haggle==baseHaggle);near(factor,baseFactor);near(barter,15)
assert(economy.price(1000,factor,true,perks,opposite,barter)<buy)
assert(economy.price(1000,factor,false,perks,opposite,barter)>sell)
near(precision(session),plainStrain*.85);near(expertise(),5);near(select(5,speech()),0)
for tier=1,3 do
    near(pickRules.requiredSkill(tier,1,expertise()),pickRules.baseRequirement(tier))
    near(pickRules.requiredSkill(tier,100,expertise()),pickRules.baseRequirement(tier)+5)
    assert(pickRules.requiredPerkId(tier)~=''and pickRules.perkTier({})==0)
end
actor.effects[defs.barter.id]=nil;near(select(7,economy.factor(actor)),0);near(precision(session),plainStrain*.85);near(expertise(),5)
actor.effects[defs.pickpocketExpertise.id]=nil;near(expertise(),0);near(precision(session),plainStrain*.85)
actor.effects={};near(precision(session),plainStrain);near(select(7,economy.factor(actor)),0)
report('PASS: remaining nine actual consumers: Fatigue50/Magicka75/50 owned maxima, Heartfire strict armor-free/no-shield AR15 and Heartheal ordinaryAR15 with armor/shield under commoncap, flatH2H5 plus reference10% as Health from either native resource input and nine weapon types, three blunt families15%/weapon costs-10%, pooled absorption15/common80% cap, Shock/Fire/Frost25 common weaknesses/caps, Fire-spell Health15% with resource/other-element/cost isolation, Gaenor barter15/expertise5/precision15 boundaries and independent removal')

-- Fourth-batch defenses share the ordinary resistance and Impact owners.
actor.equipment={};actor.type=Player
for _,case in ipairs({{31,'frost'},{35,'shock'},{36,'shock'}})do
    wear(case[1]);near(resistance('resist'..case[2],'weaknessto'..case[2],'cap','post',90).effective,25)
    actor.effects['weaknessto'..case[2]]=40
    near(resistance('resist'..case[2],'weaknessto'..case[2],'cap','post',90).effective,-15)
    actor.effects={};near(resistance('resist'..case[2],'weaknessto'..case[2],'cap','post',90).effective,0)
end
wear(31);near(impact(actor).externalResistance,.15);near(impact(actor).forceMultiplier,.85)
actor.effects[defs.impactResistance.id]=100;near(impact(actor).resistance,.75)
actor.effects={};near(impact(actor).resistance,0)

-- Infectious Charm now has only Speech15 and a final-rate Fatigue penalty25.
-- Its positive dialogue contribution never mutates raw Personality/Speechcraft.
wear(37)
for _,id in ipairs({'weaknesstocommondisease','fortifyattribute','drainfatigue','damagefatigue','restorefatigue'})do near(actor.effects[id]or 0,0)end
near(pure.get(actor).healthRegenerationPenaltyPercent,0);near(pure.get(actor).maxFatigue,0)
for _,owned in ipairs({false,true})do
    silver=owned;local total,raw,skill,perk,bonus=speech()
    near(raw,30);near(skill,owned and 30 or 0);near(bonus,15);near(total,skill+perk+15)
end
resources.health.current=60;resources.fatigue.base=100;resources.fatigue.modifier=0
for _,role in ipairs({Player,NPC})do
    actor.type=role
    for _,rest in ipairs({1,2})do
        multiplier=rest;wear(37)
        actor.effects[defs.fatigueRegeneration.id]=50
        actor.effects.restorefatigue=7 -- independent native flat restoration
        local penalized=fatigue.snapshot(30,pure.get(actor))
        near(penalized.penaltyPercent,25);near(penalized.penaltyMultiplier,.75)
        near(penalized.bonusPercent,50)
        near(penalized.resourceMultiplier,role==Player and rest or 1)
        actor.effects[defs.fatigueRegenerationPenalty.id]=nil
        local unpenalized=fatigue.snapshot(30,pure.get(actor))
        near(penalized.pointsPerSecond,unpenalized.pointsPerSecond*.75)
        near(pure.effectMagnitude(actor,'speechChecks'),15)
        actor.effects[defs.fatigueRegenerationPenalty.id]=25
        -- Model the engine's natural baseline and independent Restore Fatigue
        -- before Requiem's existing correction runs. Only natural regen changes.
        local nativeRate=2.5+.02*30
        resources.fatigue.current=40+nativeRate+7
        local native,target,correction=fatigue.apply(30,pure.get(actor),1)
        near(native,nativeRate);near(target,penalized.pointsPerSecond);near(correction,target-native)
        near(resources.fatigue.current,40+7+target);near(resources.health.current,60)
        actor.effects[defs.fatigueRegenerationPenalty.id]=nil
        near(fatigue.snapshot(30,pure.get(actor)).pointsPerSecond,unpenalized.pointsPerSecond)
        actor.effects={};near(pure.effectMagnitude(actor,'speechChecks'),0)
        for _,case in ipairs({{38,25},{39,50}})do
            wear(case[1]);local snapshot=fatigue.snapshot(30,pure.get(actor))
            near(snapshot.bonusPercent,case[2]);near(snapshot.penaltyPercent,0)
            near(snapshot.finalPercentPerSecond,snapshot.basePercentPerSecond*(1+case[2]/100)*(role==Player and rest or 1))
            resources.fatigue.current=40+nativeRate
            local ordinary,targetRate=fatigue.apply(30,pure.get(actor),1)
            near(ordinary,nativeRate);near(targetRate,snapshot.pointsPerSecond);near(resources.fatigue.current,40+targetRate)
            actor.effects={};near(pure.get(actor).fatigueRegenerationPercent,0)
        end
    end
end

-- Thunderfall and Soulpinch add the same25 maximum Magicka without repeated
-- payments. Only Soulpinch adds25% regeneration; both keep normal rest/NPC rules.
actor.effects={};maxOwner(pure.get(actor))
resources.magicka.base=100;resources.magicka.modifier=5;resources.magicka.current=40
for _,case in ipairs({{36,0},{40,25}})do
    for _,role in ipairs({Player,NPC})do
        actor.type=role;actor.inRange=true
        for _,rest in ipairs({1,2})do
            multiplier=rest;wear(case[1]);local maximum=maxOwner(pure.get(actor))
            near(maximum.magicka,130);local paidCurrent=resources.magicka.current
            maxOwner(pure.get(actor));near(resources.magicka.current,paidCurrent)
            local detail=magickaRegen.interface.getBreakdown()
            near(detail.externalBonusPercent,case[2])
            local rate=balance.magickaRegen.basePercentMaxMagickaPerSecond*(1+case[2]/100)*(role==Player and rest or 1)
            near(detail.finalPercentPerSecond,rate)
            resources.magicka.current=40
            local hp,fp=resources.health.current,resources.fatigue.current
            magickaRegen.engineHandlers.onUpdate(1);near(resources.magicka.current,40+130*rate/100)
            near(resources.health.current,hp);near(resources.fatigue.current,fp)
            actor.effects={};near(maxOwner(pure.get(actor)).magicka,105)
            near(magickaRegen.interface.getBreakdown().externalBonusPercent,0)
        end
    end
end
report('PASS: fourth-batch actual Frost/Shock25 common weaknesses/removal and Impact15/cap75; Infectious Speech15 preserves raw skill/perk gates with no native disease/Personality/Fatigue drain, Fatigue penalty25 scales the final bonus/rest rate for player/NPC while independent flat Restore Fatigue remains additive; Doze/Sleep regeneration25/50; Thunderfall/Soulpinch maxMagicka25 once/removal and Soulpinch regeneration25 under ordinary rest/NPC rules')

do
    -- Bonebiter uses the actual generic AP reader, canonical penetrating
    -- directions, full combat resolver and its existing inventory tooltip.
    local specs=require('scripts.Requiem.weapon_specializations')
    local apProfiles={}
    for _,spec in pairs(specs.all())do
        apProfiles[spec.weaponType]={name=spec.name,skill=spec.skill,subtype=spec.id}
    end
    apProfiles[W.MarksmanBow]={name='Bow',skill='marksman',ranged=true,useCharge=false}
    local apInterface={Combat={ATTACK_SOURCE_TYPES={Melee='melee',Ranged='ranged',Magic='magic'},ATTACK_TYPES={Chop=0,Slash=1,Thrust=2}}}
    local apEnv={self=actor,Player=Player,Creature=Creature,pure=pure,I=apInterface,WEAPON_PROFILES=apProfiles,
        damageInfoByAttack={},rescuedAttacks={},glancingAttacks={},attackModeCfg=balance.combat.attackModes,
        NORMAL_MELEE_AP_MULTIPLIER=balance.combat.armorPenetration.normalMeleeMultiplier,
        POWER_MELEE_AP_MULTIPLIER=balance.combat.armorPenetration.powerMeleeMultiplier,
        MAX_ARMOR_PENETRATION=balance.characterSheet.caps.armorPenetrationPercent/100,ARMOR_PENETRATION_ENABLED=true,
        UNKNOWN_WEAPON_PENETRATION=0,UNARMED_PENETRATION=0,CREATURE_UNARMED_PENETRATION=0,
        clamp=clamp,getSourceTypeName=tostring,getAttackTypeName=tostring,
        tryGetLiveWeaponRecord=function(item)return item and types.Weapon.record(item)end,
        resolveRangedWeaponRecord=function(attack)return types.Weapon.record(attack.weapon)end,
        getRangedPenetrationData=function()return{ammoPen=0,launcherFactor=1,ammoName='fixture',ammoId='fixture',ammoMaterialName='fixture'}end,
        getRangedExpertise=function()return 1,0,30,'fixture'end,getNominalPenetration=function()return 0 end,
        getWeaponSkillValue=function()return 0 end,getAgility=function()return 30 end,getBoundDisruptionPercent=function()return 0 end}
    local apCode=between(combatSource,'local function getExpertise(','local function getRangedExpertise')
        ..'\n'..between(combatSource,'local function getMeleeTooltipAP','local function getAmmoTooltipAP')
        ..'\n'..between(combatSource,'local function getMeleeArmorPenetrationMode','local function logFailedMeleeAttack_UNUSED')
    local ap=compile(apCode..'\nreturn{hit=buildPenetrationInfo,tooltip=getMeleeTooltipAP}',apEnv)
    local function apItem(kind)
        local id='amulet_ap_fixture_'..kind
        nativeRecords[id]={id=id,kind='weapon',name=id,type=kind,enchant=''}
        return{recordId=id},nativeRecords[id]
    end
    interfaces.RequiemPerks=nil
    for _,role in ipairs({Player,NPC})do
        actor.type=role;wear(41)
        for kind=0,8 do
            local item,rec=apItem(kind)
            local direction=assert(specs.forWeaponType(kind)).penetratingAttack
            local ui=ap.tooltip(rec,item)
            near(ui.magicPercent,5);near(ui.perkPercent,0);near(ui.totalPercent,5)
            for keyIndex,key in ipairs({'chop','slash','thrust'})do
                local matched=key==direction
                near(ui[key].min,matched and .025 or 0);near(ui[key].max,matched and .05 or 0)
                for _,power in ipairs({false,true})do
                    local info=ap.hit({attacker=actor,weapon=item,sourceType='melee',type=keyIndex-1,strength=power and 1 or .5})
                    near(info.magicPenPercent,5);near(info.perkPenPercent,0);near(info.totalExplicitPenPercent,5)
                    assert(info.attackMatchesPenetratingDirection==matched and info.penetratingAttack==direction)
                    near(info.nominalPen,matched and .05 or 0)
                    near(info.finalPen,matched and(power and .05 or .025)or 0)
                    near(info.finalPen,ui[key][power and'max'or'min'])
                end
            end
        end
        local bow,bowRecord=apItem(W.MarksmanBow)
        near(ap.hit({attacker=actor,weapon=bow,sourceType='ranged',type=0,strength=1}).magicPenPercent,0)
        near(ap.hit({attacker=actor,weapon=bow,sourceType='ranged',type=0,strength=1}).finalPen,0)
        assert(ap.tooltip(bowRecord,bow)==nil)
        near(ap.hit({attacker=actor,sourceType='melee',type=0,strength=1}).finalPen,0)
        near(ap.hit({attacker=actor,sourceType='magic',type=0,strength=1}).finalPen,0)
        for _,kind in ipairs({W.ShortBladeOneHand,W.LongBladeTwoHand})do
            local item=apItem(kind)
            actor.effects[defs.oneHandedArmorPenetration.id]=200
            actor.effects[defs.twoHandedArmorPenetration.id]=200
            for _,power in ipairs({false,true})do
                local info=ap.hit({attacker=actor,weapon=item,sourceType='melee',type=2,strength=power and 1 or .5})
                near(info.finalPen,.8);assert(info.penetrationCapped)
            end
        end
        wear(41);actor.effects[defs.oneHandedArmorPenetration.id]=nil
        local one=apItem(W.ShortBladeOneHand);local two=apItem(W.LongBladeTwoHand)
        near(ap.hit({attacker=actor,weapon=one,sourceType='melee',type=2,strength=1}).finalPen,0)
        near(ap.hit({attacker=actor,weapon=two,sourceType='melee',type=2,strength=1}).finalPen,.05)
        actor.effects={};near(ap.hit({attacker=actor,weapon=two,sourceType='melee',type=2,strength=1}).finalPen,0)
    end
    -- Agustus reuses the same actual combat/tooltip AP path at nominal10.
    for _,role in ipairs({Player,NPC})do
        actor.type=role;wear(65)
        for _,kind in ipairs({W.ShortBladeOneHand,W.LongBladeTwoHand})do
            local item,rec=apItem(kind)
            local direction=assert(specs.forWeaponType(kind)).penetratingAttack
            local ui=ap.tooltip(rec,item);near(ui.magicPercent,10);near(ui.perkPercent,0)
            for attackIndex,name in ipairs({'chop','slash','thrust'})do
                for _,power in ipairs({false,true})do
                    local matched=name==direction
                    local info=ap.hit({attacker=actor,weapon=item,sourceType='melee',type=attackIndex-1,strength=power and 1 or .5})
                    near(info.magicPenPercent,10);near(info.finalPen,matched and(power and .10 or .05)or 0)
                    near(info.finalPen,ui[name][power and'max'or'min'])
                end
            end
        end
        actor.effects={};local item=apItem(W.ShortBladeOneHand)
        near(ap.hit({attacker=actor,weapon=item,sourceType='melee',type=2,strength=1}).finalPen,0)
    end
end

-- Clench adds flat3 Health from either native human H2H input, never a
-- percentage multiplier or an additional weapon/ranged damage bonus.
for _,role in ipairs({Player,NPC})do
    actor.type=role
    for _,resource in ipairs({'health','fatigue'})do
        actor.effects={};local plain={attacker=actor,successful=true,strength=.2,damage={[resource]=10}}
        normalizeUnarmed(plain)
        wear(42);local boosted={attacker=actor,successful=true,strength=.2,damage={[resource]=10}}
        normalizeUnarmed(boosted);near(boosted.damage.health,plain.damage.health+3)
        near(plain.damage.fatigue,0);near(boosted.damage.fatigue,0)
        near(attributes.unarmed(actor),3)
        for kind=0,8 do near(attributes.melee(actor,kind),1)end
        near(attributes.ranged(actor),1)
        actor.effects={};near(attributes.unarmed(actor),0)
    end
end
actor.type=Player;actor.effects={};maxOwner(pure.get(actor))
resources.health.base=100;resources.health.modifier=7;resources.health.current=40
resources.magicka.base=100;resources.magicka.modifier=5;resources.magicka.current=40
resources.fatigue.base=100;resources.fatigue.modifier=9;resources.fatigue.current=40
for _,case in ipairs({{44,'magicka',105},{45,'fatigue',109},{47,'health',107}})do
    wear(case[1]);near(maxOwner(pure.get(actor))[case[2]],case[3]+25)
    near(resources[case[2]].current,65);maxOwner(pure.get(actor));near(resources[case[2]].current,65)
    for _,key in ipairs({'health','magicka','fatigue'})do if key~=case[2]then near(resources[key].current,40)end end
    actor.effects={};near(maxOwner(pure.get(actor))[case[2]],case[3]);near(resources[case[2]].current,40)
end
wear(43)
for _,owned in ipairs({false,true})do
    silver=owned;local total,raw,skill,perk,bonus=speech()
    near(raw,30);near(skill,owned and 30 or 0);near(bonus,5);near(total,skill+perk+5)
end
actor.effects={};near(select(5,speech()),0)
for _,index in ipairs({46,50})do
    wear(index);near(resistance('resistmagicka','weaknesstomagicka','cap','post',90).effective,10)
    actor.effects.weaknesstomagicka=25;near(resistance('resistmagicka','weaknesstomagicka','cap','post',90).effective,-15)
    actor.effects.resistmagicka=150;actor.effects.weaknesstomagicka=0
    near(resistance('resistmagicka','weaknesstomagicka','cap','post',90).effective,90)
    actor.effects={};near(resistance('resistmagicka','weaknesstomagicka','cap','post',90).effective,0)
end
wear(48);near(impact(actor).externalResistance,.15);near(impact(actor).resistance,.15)
actor.effects={};near(impact(actor).resistance,0)
for _,index in ipairs({49,50})do
    for _,role in ipairs({Player,NPC})do
        actor.type=role;actor.inRange=true
        for _,rest in ipairs({1,2})do
            multiplier=rest;wear(index);near(maxOwner(pure.get(actor)).magicka,105)
            local detail=magickaRegen.interface.getBreakdown();near(detail.externalBonusPercent,25)
            local rate=balance.magickaRegen.basePercentMaxMagickaPerSecond*1.25*(role==Player and rest or 1)
            near(detail.finalPercentPerSecond,rate)
            resources.magicka.current=40
            local hp,fp=resources.health.current,resources.fatigue.current
            magickaRegen.engineHandlers.onUpdate(1);near(resources.magicka.current,40+105*rate/100)
            near(resources.health.current,hp);near(resources.fatigue.current,fp)
            actor.effects={};near(magickaRegen.interface.getBreakdown().externalBonusPercent,0)
        end
    end
end
report('PASS: fifth-batch actual Bonebiter AP5 without perks for player/NPC, all9 canonical directions, normal2.5/power5, matching tooltip, ranged/unarmed/magic isolation, handed-source removal and80% cap; Clench flatH2H3 Health from either native resource input with weapon/ranged isolation; three independent resource25 owners once/removal; Speech5 raw-skill/perk gates; MR10 weakness/cap and Impact15; Woe/RedDespair Magicka regeneration25 retains base/rest/NPC rules and removal')

do
    local durationRules=require('scripts.Requiem.conjuration_duration')
    local undead=assert(spellCatalog.get('requiem_conj_summon_ancestral_ghost'))
    local daedra=assert(spellCatalog.get('requiem_conj_summon_scamp'))
    actor.type=Player;actor.equipment={}
    for _,index in ipairs({51,52,53,54,55,56})do
        wear(index)
        for _,e in ipairs(visible[expected[index][3]].effects)do assert(not e.id:find('summonflame',1,true)and not e.id:find('summonskeletal',1,true)
            and not e.id:find('summonancestral',1,true)and not e.id:find('summonbonewalker',1,true),'native summon survived its passive replacement')end
        local function magnitude(key)return pure.effectMagnitude(actor,key)end
        near(durationRules.summonBonusPercent(undead,magnitude),(index==52 or index==53 or index==56)and 25 or 0)
        near(durationRules.summonBonusPercent(daedra,magnitude),index==51 and 25 or 0)
    end
    wear(51);near(resistance('resistfire','weaknesstofire','cap','post',90).effective,25)
    actor.effects.weaknesstofire=40;near(resistance('resistfire','weaknesstofire','cap','post',90).effective,-15)
    actor.effects={};maxOwner(pure.get(actor))
    resources.magicka.base=100;resources.magicka.modifier=5;resources.magicka.current=40
    wear(56);near(maxOwner(pure.get(actor)).magicka,130);near(resources.magicka.current,65)
    maxOwner(pure.get(actor));near(resources.magicka.current,65)
    actor.effects={};near(maxOwner(pure.get(actor)).magicka,105);near(resources.magicka.current,40)
    for _,index in ipairs({57,58})do
        for _,role in ipairs({Player,NPC})do
            actor.type=role;actor.inRange=true;wear(index)
            near(resistance('resistmagicka','weaknesstomagicka','cap','post',90).effective,15)
            actor.effects.weaknesstomagicka=30;near(resistance('resistmagicka','weaknesstomagicka','cap','post',90).effective,-15)
            actor.effects.resistmagicka=150;actor.effects.weaknesstomagicka=0
            near(resistance('resistmagicka','weaknesstomagicka','cap','post',90).effective,90)
            for _,rest in ipairs({1,2})do
                multiplier=rest;wear(index)
                local detail=magickaRegen.interface.getBreakdown();near(detail.externalBonusPercent,25)
                local rate=balance.magickaRegen.basePercentMaxMagickaPerSecond*1.25*(role==Player and rest or 1)
                near(detail.finalPercentPerSecond,rate);resources.magicka.current=40
                magickaRegen.engineHandlers.onUpdate(1);near(resources.magicka.current,40+105*rate/100)
                actor.effects={};near(magickaRegen.interface.getBreakdown().externalBonusPercent,0)
                near(resistance('resistmagicka','weaknesstomagicka','cap','post',90).effective,0)
            end
        end
    end
    local securityRules=require('scripts.Requiem.security_rules')
    local lockSession={player=actor,tier=2,skill=30,lockLevel=40,record={quality=1}}
    local sweet=compile(between(read('scripts/Requiem/security_lockpicking_player.lua'),'local function tierWidth','local function maxTurnForPick')
        ..'\nreturn{sweet=sweetWidthRadians,partial=partialWidthRadians}',{
        session=lockSession,mini=balance.security.overhaul.minigame,number=number,self=actor,pure=pure})
    actor.type=Player;actor.effects={}
    local ordinaryStrain=precision(lockSession);local ordinarySweet,ordinaryPartial=sweet.sweet(),sweet.partial()
    local tier=securityRules.lockTier(lockSession.lockLevel,'amulet_lock_fixture','')
    local requiredPerk=securityRules.requiredPerkTier(tier)
    for _,case in ipairs({{59,10},{60,15}})do
        wear(case[1]);near(precision(lockSession),ordinaryStrain*(1-case[2]/100))
        near(sweet.sweet(),ordinarySweet);near(sweet.partial(),ordinaryPartial)
        near(lockSession.skill,30);near(lockSession.lockLevel,40)
        assert(securityRules.lockTier(lockSession.lockLevel,'amulet_lock_fixture','')==tier)
        assert(securityRules.requiredPerkTier(tier)==requiredPerk and securityRules.securityPerkTier({})<requiredPerk)
        near(pure.effectMagnitude(actor,'pickpocketExpertise'),0)
        near(actor.effects.open or 0,0);near(actor.effects.lock or 0,0)
        actor.effects={};near(precision(lockSession),ordinaryStrain)
    end
end
report('PASS: sixth-batch real typed-duration reader applies only undead/daedra matches with no native summon payload; Ghost/Ancestor use common Conjuration10 cost; Shades maximumMagicka25 once/removal; both Despair MR15/weakness/cap and Magicka regeneration25 keep player/NPC/rest rules; Locking/Opening Precision10/15 only reduce strain while native Open/Lock, skill, perk requirement, lock tier/difficulty and sweet/partial width remain unchanged')

-- Final eight use the same already-tested owners with their installed payloads.
do
    actor.type=Player;actor.effects={};maxOwner(pure.get(actor))
    resources.health.base=100;resources.health.modifier=7;resources.health.current=40
    resources.magicka.base=100;resources.magicka.modifier=5;resources.magicka.current=40
    resources.fatigue.base=100;resources.fatigue.modifier=9;resources.fatigue.current=40
    for _,role in ipairs({Player,NPC})do
        actor.type=role;wear(61)
        near(maxOwner(pure.get(actor)).health,157);near(resources.health.current,90)
        maxOwner(pure.get(actor));near(resources.health.current,90)
        near(resources.magicka.current,40);near(resources.fatigue.current,40)
        near(pure.effectMagnitude(actor,'healthRegeneration'),0);near(pure.get(actor).healthRegenerationPenaltyPercent,0)
        for _,id in ipairs({'drainattribute','drainfatigue','damagefatigue','restorefatigue','corprus'})do near(actor.effects[id]or 0,0)end
        for _,rest in ipairs({1,2})do
            multiplier=rest;wear(61);actor.effects[defs.fatigueRegeneration.id]=50
            local penalized=fatigue.snapshot(30,pure.get(actor))
            near(penalized.penaltyPercent,25);near(penalized.penaltyMultiplier,.75)
            near(penalized.resourceMultiplier,role==Player and rest or 1)
            actor.effects[defs.fatigueRegenerationPenalty.id]=nil
            near(penalized.pointsPerSecond,fatigue.snapshot(30,pure.get(actor)).pointsPerSecond*.75)
        end
        actor.effects={};near(maxOwner(pure.get(actor)).health,107);near(resources.health.current,40)
    end
    actor.type=Player;wear(62)
    for _,owned in ipairs({false,true})do
        silver=owned;local total,raw,skill,perk,bonus=speech()
        near(raw,30);near(skill,owned and 30 or 0);near(bonus,10);near(total,skill+perk+10)
    end
    near(pure.effectMagnitude(actor,'spellCostReductionConjuration'),15)
    near(actor.effects.commandcreature or 0,0);near(actor.effects.commandhumanoid or 0,0)
    actor.effects={};near(select(5,speech()),0)
    -- Both separate private ENCHs give native continuous Self Light20. Engine
    -- light rendering is not recreated in Lua or claimed to be game-tested.
    for _,index in ipairs({63,64})do
        wear(index);near(actor.effects.light,20);near(pure.get(actor).magickaRegenerationPercent,0)
        assert(#visible[expected[index][3]].effects==1 and visible[expected[index][3]].type==3)
        actor.effects={};near(actor.effects.light or 0,0)
    end
    assert(expected[63][3]~=expected[64][3])
    for _,role in ipairs({Player,NPC})do
        actor.type=role;wear(65)
        near(resistance('resistmagicka','weaknesstomagicka','cap','post',90).effective,15)
        actor.effects.weaknesstomagicka=30;near(resistance('resistmagicka','weaknesstomagicka','cap','post',90).effective,-15)
        actor.effects.resistmagicka=150;actor.effects.weaknesstomagicka=0
        near(resistance('resistmagicka','weaknesstomagicka','cap','post',90).effective,90)
        actor.effects={};near(resistance('resistmagicka','weaknesstomagicka','cap','post',90).effective,0)
    end
    local charge=require('scripts.Requiem.weapon_charge_cost')
    for _,role in ipairs({Player,NPC})do
        actor.type=role;wear(66)
        near(charge.reduction(actor,0),.15);near(charge.cost(100,actor,0),85)
        near(charge.cost(100,actor,.25),60);near(charge.cost(100,actor,.99),5)
        near(charge.cost(1,actor,.99),1)
        near(pure.get(actor).maxMagicka,0);near(actor.effects.soultrap or 0,0)
        actor.effects={};near(charge.cost(100,actor,0),100)
    end
    local lockSession={player=actor,tier=2,skill=30,lockLevel=40,record={quality=1}}
    actor.effects={};local strain=precision(lockSession)
    wear(67);near(precision(lockSession),strain*.9);near(lockSession.skill,30);near(lockSession.lockLevel,40)
    near(pure.effectMagnitude(actor,'pickpocketExpertise'),0);near(actor.effects.lock or 0,0);near(actor.effects.open or 0,0)
    actor.effects={};near(precision(lockSession),strain)
    for _,role in ipairs({Player,NPC})do
        actor.type=role;actor.effects={};maxOwner(pure.get(actor))
        resources.fatigue.current=40
        local plain=attributes.ranged(actor)
        wear(68);near(attributes.ranged(actor),plain+.10)
        near(maxOwner(pure.get(actor)).fatigue,134);near(resources.fatigue.current,65)
        maxOwner(pure.get(actor));near(resources.fatigue.current,65)
        near(pure.get(actor).maxHealth,0);near(pure.get(actor).maxMagicka,0)
        near(attributes.unarmed(actor),0);for kind=0,8 do near(attributes.melee(actor,kind),1)end
        near(actor.effects.detectanimal or 0,0)
        actor.effects={};near(attributes.ranged(actor),plain)
        near(maxOwner(pure.get(actor)).fatigue,109);near(resources.fatigue.current,40)
    end
end
report('PASS: seventh-batch actual HP50 once/removal + final Fatigue-regen penalty25 after positive/rest bonuses for Player/NPC; Domination Speech10 raw/perk isolation and Conjuration15 shared six-school cost; two native Self Light20/private CE identities; Agustus AP10 actual normal5/power10/direction/tooltip + MR15 weakness/cap; weapon charge savings15 additive/common95% cap/min1/no SoulTrap; Hlervu Precision10 only tool wear; Thong ranged10 + Fatigue25 once/removal with melee/H2H/resource isolation')

do
    actor.type=Player;actor.equipment={};actor.inRange=true;actor.effects={};maxOwner(pure.get(actor))
    resources.health.base=100;resources.health.modifier=7;resources.health.current=50
    wear(69);near(pure.get(actor).visualDetectionReductionPercent,25)
    near(pure.effectMagnitude(actor,'muffle'),0);near(actor.effects.chameleon or 0,0)
    actor.effects={};near(pure.get(actor).visualDetectionReductionPercent,0)
    for _,role in ipairs({Player,NPC})do
        actor.type=role;wear(70);resources.health.current=50
        regen.engineHandlers.onUpdate(1);near(resources.health.current,50+107*.002)
        near(pure.effectMagnitude(actor,'healthRegeneration'),100)
        for _,kind in ipairs({'poison','commondisease','blightdisease'})do
            local cap=kind=='poison'and 90 or 100
            near(resistance('resist'..kind,'weaknessto'..kind,'cap'..kind,nil,cap).effective,50)
            actor.effects['weaknessto'..kind]=25
            near(resistance('resist'..kind,'weaknessto'..kind,'cap'..kind,nil,cap).effective,25)
        end
        for _,id in ipairs({'restorehealth','curepoison','curecommondisease','cureblightdisease','curecorprusdisease','restoreattribute'})do near(actor.effects[id]or 0,0)end
        actor.effects={};resources.health.current=50;regen.engineHandlers.onUpdate(1);near(resources.health.current,50)
        wear(71);near(pure.get(actor).spellPreparationPenaltyPercent,25)
        near(resistance('resistmagicka','weaknesstomagicka','cap','post',90).effective,25)
        near(actor.effects.sound or 0,0);near(pure.get(actor).magickaRegenerationPercent,0)
        actor.effects={};near(pure.get(actor).spellPreparationPenaltyPercent,0)
    end
end
report('PASS: final worn trio actual sources/readers: Shadows visual25 + matching Illusion15 with no Muffle/nativeChameleon; Flesh healthregen100 equals0.2%maxHP/s for Player/NPC and poison/common/blight50 preserve weaknesses/removal without cure/Corprus payload; Madstone MR25 + ownedpreparation25 with no nativeSound or MPregen')
