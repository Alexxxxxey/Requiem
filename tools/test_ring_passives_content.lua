-- One hundred thirteen reviewed worn rings: actual LOAD, learning and owners.
-- Engine active-effect/equipment aggregation is modeled; gameplay is UNTESTED.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function copy(v)if type(v)~='table'then return v end;local r={};for k,x in pairs(v)do r[k]=copy(x)end;return r end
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
local cfg=assert(balance.enchantingMvp.ringPassives)
assert(#balance.channelItems.profiles==14,'selected charged apparel sources must stay separate')
local selectedKnock={}
for _,profile in ipairs(balance.channelItems.profiles)do
    if profile.knockMaxTier~=nil then selectedKnock[profile.recordId]=profile end
end
assert(selectedKnock['hawkshaw ring'].knockMaxTier==1 and selectedKnock["ondusi's key"].knockMaxTier==2)
assert(selectedKnock['hawkshaw ring'].enchantmentId=='requiem_ring_hawkshaw_en'
    and selectedKnock["ondusi's key"].enchantmentId=='requiem_ring_ondusi_en')
-- Independent approved identities and values, not derived from authored config.
local expected={
    {'life ring',"veloth's benison_en",'requiem_ring_life_en',{{'maxHealth',25}}},
    {'cl_ringofregeneration','cl_ringofregeneration_en','requiem_ring_regeneration_en',{{'healthRegeneration',50}}},
    {'feather ring','feather_en','requiem_ring_feather_en',{{'carryWeight',25}}},
    {'first barrier ring','first barrier_en','requiem_ring_barrier_1_en',{{'shield',3}}},
    {'second barrier ring','second barrier_en','requiem_ring_barrier_2_en',{{'shield',6}}},
    {'third barrier ring','third barrier_en','requiem_ring_barrier_3_en',{{'shield',9}}},
    {'mage_ring','mage_en','requiem_ring_mage_en',{{'maxMagicka',25},{'magickaRegeneration',25}}},
    {'fighter_ring','fighter_en','requiem_ring_fighter_en',{{'allMeleeDamage',5},{'maxFatigue',25}}},
    {'thief_ring','thief_en','requiem_ring_thief_en',{{'pickpocketExpertise',10},{'lockpickingPrecision',10}}},
    {"ancestor's ring",'summon ancestral ghost_en','requiem_ring_ancestor_en',{{'undeadSummonDuration',25}}},
    {'ring of shadow form','shadow form_en','requiem_ring_shadow_form_en',{{'visualDetectionReduction',5}}},
    {'chameleon ring','chameleon_en','requiem_ring_chameleon_en',{{'visualDetectionReduction',10}}},
    {'eye-maze ring',"golanar's eye-maze_en",'requiem_ring_eye_maze_en',{{'visualDetectionReduction',15}}},
    {'shadowweave ring','shadowweave_en','requiem_ring_shadowweave_en',{{'visualDetectionReduction',15},{'impactResistance',10}}},
    {'shadowmask ring','shadowmask_en','requiem_ring_shadowmask_en',{{'visualDetectionReduction',25}}},
    {'ring of transcendent wisdom','dynamic transcendant wisdom_en','requiem_ring_transcendent_en',{{'spellCostReductionConjuration',10}}},
    {'ring of transfiguring wisdom','dynamic transfiguring wisdom_e','requiem_ring_transfiguring_en',{{'weaponChargeCostReduction',10}}},
    {'juicedaw ring',"ulms juicedaw's feather_en",'requiem_ring_juicedaw_en',{{'carryWeight',50}}},
    {'lifestone','vitality_en','requiem_ring_lifestone_en',{{'maxHealth',25}}},
    {'heartstone','fortitude_en','requiem_ring_heartstone_en',{{'maxFatigue',25}}},
    {'ring of night-eye','night-eye_en','requiem_ring_night_eye_en',{{'spellCostReductionIllusion',10}}},
    {'light ring','light_en','requiem_ring_light_en',{{'light',20}}},
    {'hoptoad ring',"tinur's hoptoad_en",'requiem_ring_hoptoad_en',{{'jumpHeight',25}}},
    {'caius_ring',"caius' sloppy luck",'requiem_ring_caius_en',{{'lockpickingPrecision',20},{'pickpocketExpertise',10}}},
    {'akatosh ring',"akatosh's blessing_en",'requiem_ring_akatosh_en',{{'spellCostReductionConjuration',10},{'spellCostReductionMysticism',10},{'spellCostReductionRestoration',10},{'weaponChargeCostReduction',10}}},
    {'septim ring',"septim's blessing_en",'requiem_ring_septim_en',{{'allMeleeDamage',10},{'unarmoredArmor',10},{'speechChecks',10}}},
    {'ring_denstagmer_unique',"denstagmer's ward",'requiem_ring_denstagmer_en',{{'resistfire',30},{'resistfrost',30},{'resistshock',30}}},
    {'ring_phynaster_unique',"phynaster's barrier",'requiem_ring_phynaster_en',{{'resistpoison',20},{'resistmagicka',20},{'resistshock',20}}},
    {'ring_mentor_unique',"the master's circle",'requiem_ring_mentor_en',{{'maxMagicka',50},{'magickaRegeneration',50}}},
    {'ring_wind_unique','wind whisper','requiem_ring_wind_en',{{'movementSpeed',10},{'impactResistance',15}}},
    {'ring_warlock_unique',"warlock's sphere",'requiem_ring_warlock_en',{{'resistmagicka',20},{'movementSpeed',5}}},
    {'ring_keley','heal_minor','requiem_ring_keley_en',{{'maxHealth',10}}},
    {"mother's ring","mother's kiss_en",'requiem_ring_mother_en',{{'healthRegeneration',25}}},
    {'hortatorring','hortatorring_uniq','requiem_ring_hortator_en',{{'maxHealth',50},{'impactResistance',10}}},
    {'expensive_ring_01_hrdt','summon ancestral ghost_en','requiem_ring_nervion_en',{{'undeadSummonDuration',25}}},
    {'witch charm','far silence_en','requiem_ring_witch_en',{{'spellCostReductionIllusion',10}}},
    {'ring of azura',"azura's ring",'requiem_ring_azura_en',{{'fatigueRegeneration',50},{'magickaRegeneration',25}}},
    {'ring_khajiit_unique','aura of khajiit','requiem_ring_khajiit_en',{{'visualDetectionReduction',25},{'movementSpeed',5}}},
    {'ring_marara_unique',"marara's boon",'requiem_ring_marara_en',{{'jumpHeight',25},{'shield',15},{'resistmagicka',15}}},
    {'ring_fathasa_unique','fire_fathasa_unique_en','requiem_ring_fathasa_en',{{'resistfire',30},{'shield',5}}},
    {'blood ring','ward of gilvoth','requiem_ring_blood_en',{{'maxHealth',50},{'resistfire',20},{'resistmagicka',10}}},
    {'heart ring','ward of dagoth','requiem_ring_heart_en',{{'shield',20},{'resistfire',20},{'resistfrost',20},{'resistshock',20}}},
    {'soul ring','ward of araynys','requiem_ring_soul_en',{{'maxMagicka',50},{'resistshock',20}}},
    {"sheogorath's signet ring","sheogorath's seal",'requiem_ring_sheogorath_en',{{'speechChecks',25},{'spellCostReductionIllusion',20},{'weaknesstomagicka',10}}},
    {'nuccius_ring','nuccius_curse_en','requiem_ring_nuccius_en',{{'movementSpeed',5},{'fatigueRegenerationPenalty',25}}},
    {'murdrum ring',"sanil's murdrum_en",'requiem_ring_murdrum_en',{{'visualDetectionReduction',20},{'pickpocketExpertise',10}}},
    {'foe-grinder','foe-grinder_en','requiem_ring_foe_grinder_en',{{'bluntDamage',15}}},
    {'foe-quern','foe-quern_en','requiem_ring_foe_quern_en',{{'bluntDamage',5}}},
    {'ring_surrounding_unique','chameleon dance','requiem_ring_surrounding_en',{{'visualDetectionReduction',30}}},
    {'ring_equity_uniq','equity_ring_en_unique','requiem_ring_equity_en',{{'spellAbsorption',15},{'resistmagicka',15}}},
    {'ring_vampiric_unique',"vampire's touch",'requiem_ring_vampiric_en',{{'vampiricAura',5}}},
    {'ring_blackjinx_uniq','black_jinx_en_unique','requiem_ring_blackjinx_en',{{'spellCostReductionIllusion',15},{'spellCostReductionMysticism',10}}},
    {'ring_dahrkmezalf_uniq','dahrk_mezalf_en_unique','requiem_ring_dahrk_mezalf_en',{{'oneHandedArmorPenetration',10},{'twoHandedArmorPenetration',10}}},
    {'ring_shashev_unique',"devil's bite_en",'requiem_ring_shashev_en',{{'spellCostReductionIllusion',20},{'resistpoison',50}}},
    {"warden's ring","almalexia's grace_en",'requiem_ring_warden_en',{{'resistmagicka',15},{'impactResistance',15}}},
    {"ring of medusa's gaze","medusa's gaze_en",'requiem_ring_medusa_en',{{'shield',10},{'impactResistance',25}}},
    {'ring of aversion',"brevusa's averted eyes_en",'requiem_ring_aversion_en',{{'visualDetectionReduction',20}}},
    {'heartbite ring','heartbite_en','requiem_ring_heartbite_en',{{'maxHealth',25},{'meleeDamage',5},{'shortBladeDamage',5}}},
    {'sacrifice ring','blood sacrifice_en','requiem_ring_sacrifice_en',{{'meleeDamage',10},{'shortBladeDamage',10}}},
    {"st. felm's fire","god's fire_en",'requiem_ring_felm_en',{{'fireSpellDamage',15},{'resistfire',15}}},
    {'ring of fleabite','fleabite_en','requiem_ring_fleabite_en',{{'handToHandDamage',2}}},
    {'ring of hornhand','hornhand_en','requiem_ring_hornhand_en',{{'handToHandDamage',4}}},
    {'ring of ironhand','ironhand_en','requiem_ring_ironhand_en',{{'handToHandDamage',6}}},
    {'ring of knuckle luck','knuckle luck_en','requiem_ring_knuckle_luck_en',{{'handToHandDamage',5},{'fatigueRegeneration',25}}},
    {'ring of exhaustion','exhaustion_en','requiem_ring_exhaustion_en',{{'maxFatigue',25},{'fatigueRegeneration',25}}},
    {'ring of nullification','ri_drainmagicka_en','requiem_ring_nullification_en',{{'maxMagicka',25}}},
    {'spiritstrike ring','flay spirit [ranged]_en','requiem_ring_spiritstrike_en',{{'maxMagicka',25},{'magickaRegeneration',25}}},
    {"ring of vampire's kiss","vampire's kiss_en",'requiem_ring_vampire_kiss_en',{{'healthRegeneration',25}}},
    {'ring of the black hand','black hand_en','requiem_ring_black_hand_en',{{'shortBladeDamage',10},{'resistpoison',20}}},
    {'ring of the five fingers of pai','five fingers of pain_en','requiem_ring_five_fingers_en',{{'handToHandDamage',3},{'resistfire',10},{'resistfrost',10},{'resistshock',10}}},
    {'firestone','burning touch_enu','requiem_ring_firestone_en',{{'fireSpellDamage',5}}},
    {'ring of fireball','fireball_en','requiem_ring_fireball_en',{{'fireSpellDamage',10}}},
    {'ring of fireballs','fireball_en','requiem_ring_fireballs_en',{{'fireSpellDamage',10}}},
    {'ring of fire storm','fire storm_en','requiem_ring_fire_storm_en',{{'fireSpellDamage',10},{'resistfire',20}}},
    {'ring of ice bolts','ice bolt_en','requiem_ring_ice_bolts_en',{{'spellCostReductionDestruction',5},{'resistfrost',15}}},
    {'ring of ice storm','ice storm_en','requiem_ring_ice_storm_en',{{'spellCostReductionDestruction',10},{'resistfrost',20}}},
    {'ring of lightning bolt','lightning bolt_en','requiem_ring_lightning_bolt_en',{{'spellCostReductionDestruction',5},{'resistshock',15}}},
    {'ring of lightning storm','lightning storm_en','requiem_ring_lightning_storm_en',{{'spellCostReductionDestruction',10},{'resistshock',20}}},
    {'ring of shockballs','shockball_en','requiem_ring_shockballs_en',{{'spellCostReductionDestruction',5},{'maxMagicka',25}}},
    {'ring of wildfire','wild fire_en','requiem_ring_wildfire_en',{{'fireSpellDamage',15},{'weaknesstofire',10}}},
    {'flamebolt ring','flamebolt_enu','requiem_ring_flamebolt_en',{{'resistfire',5}}},
    {'dire flamebolt ring','dire flamebolt_en','requiem_ring_dire_flamebolt_en',{{'resistfire',10}}},
    {'cruel flamebolt ring','cruel flamebolt_enu','requiem_ring_cruel_flamebolt_en',{{'resistfire',15}}},
    {'shardbolt ring','shardbolt_en','requiem_ring_shardbolt_en',{{'resistfrost',5}}},
    {'dire shardbolt ring','dire shardbolt_en','requiem_ring_dire_shardbolt_en',{{'resistfrost',10}}},
    {'cruel shardbolt ring','cruel shardbolt_enu','requiem_ring_cruel_shardbolt_en',{{'resistfrost',15}}},
    {'sparkbolt ring','sparkbolt_en','requiem_ring_sparkbolt_en',{{'resistshock',5}}},
    {'dire sparkbolt ring','dire sparkbolt_en','requiem_ring_dire_sparkbolt_en',{{'resistshock',10}}},
    {'cruel sparkbolt ring','cruel sparkbolt_enu','requiem_ring_cruel_sparkbolt_en',{{'resistshock',15}}},
    {'ring of shocking touch','shocking touch_enu','requiem_ring_shocking_touch_en',{{'resistshock',15},{'maxMagicka',25}}},
    {'blind ring','blind_enu','requiem_ring_blind_en',{{'visualDetectionReduction',5}}},
    {'caliginy ring',"alad's caliginy_en",'requiem_ring_caliginy_en',{{'visualDetectionReduction',10}}},
    {'crying ring','crying eye_enu','requiem_ring_crying_en',{{'spellCostReductionIllusion',5}}},
    {'ring of tears','crying eye_enu','requiem_ring_tears_en',{{'spellCostReductionIllusion',5}}},
    {'wild sty ring',"erelvam's wild sty_en",'requiem_ring_wild_sty_en',{{'visualDetectionReduction',15}}},
    {'distraction ring','distraction_en','requiem_ring_distraction_en',{{'pickpocketExpertise',5}}},
    {'shame ring','weariness_en','requiem_ring_shame_en',{{'fatigueRegeneration',25}}},
    {'ring of wounds','weeping wound_en','requiem_ring_wounds_en',{{'maxHealth',15}}},
    {'ring of sphere of negation','sphere of negation_en','requiem_ring_sphere_negation_en',{{'resistmagicka',10}}},
    {"ring of wizard's fire","wizard's fire_en",'requiem_ring_wizards_fire_en',{{'spellCostReductionDestruction',10}}},
    {'viperbolt ring','viperbolt_en','requiem_ring_viperbolt_en',{{'resistpoison',5}}},
    {'dire viperbolt ring','dire viperbolt_en','requiem_ring_dire_viperbolt_en',{{'resistpoison',10}}},
    {'cruel viperbolt ring','cruel viperbolt_enu','requiem_ring_cruel_viperbolt_en',{{'resistpoison',15}}},
    {'ring of poisonblooms','poisonbloom_en','requiem_ring_poisonblooms_en',{{'resistpoison',20},{'resistcommondisease',25}}},
    {'ring of toxic cloud','toxic cloud_en','requiem_ring_toxic_cloud_en',{{'resistpoison',25},{'resistblightdisease',25}}},
    {'ring of firefist','firefist_en','requiem_ring_firefist_en',{{'handToHandDamage',3},{'resistfire',15}}},
    {'ring of icegrip','icegrip_en','requiem_ring_icegrip_en',{{'handToHandDamage',3},{'resistfrost',15}}},
    {'ring of stormhand','stormhand_en','requiem_ring_stormhand_en',{{'handToHandDamage',3},{'resistshock',15}}},
    {"fenrick's doorjam ring","fenrick's doorjam_en",'requiem_ring_fenrick_en',{{'lockpickingPrecision',15}}},
    {"helseth's ring",'helseth_ring_en','requiem_ring_helseth_en',{{'resistmagicka',25},{'resistpoison',75},{'healthRegeneration',100}},'Tribunal.esm'},
    {"variner's ring",'love_en','requiem_ring_variner_en',{{'speechChecks',15},{'barter',10}},'Tribunal.esm'},
    {'bm_ring_aesliip','bm_aesliip','requiem_ring_aesliip_en',{{'maxMagicka',75},{'magickaRegeneration',25}},'Bloodmoon.esm'},
    {'bm_ring_marksman','deadlyslay_en','requiem_ring_raven_eye_en',{{'rangedDamage',15},{'bowDrawSpeed',10}},'Bloodmoon.esm'},
}
local teachings={[4]='shield',[5]='shield',[6]='shield',[19]='fortify_health'}
local uniqueSources={hortatorring=true,['blood ring']=true,bm_ring_aesliip=true}
local priorTeachings={[34]='fortify_health',[41]='fortify_health',[112]='fortify_magicka',
    [60]='fire_damage',[61]='damage_stamina',[62]='damage_stamina',[63]='damage_stamina',[64]='damage_stamina',
    [71]='fire_damage',[72]='fire_damage',[73]='fire_damage',[74]='fire_damage',[75]='frost_damage',[76]='frost_damage',
    [77]='shock_damage',[78]='shock_damage',[79]='shock_damage',[80]='fire_damage',
    [81]='fire_damage',[82]='fire_damage',[83]='fire_damage',[84]='frost_damage',[85]='frost_damage',[86]='frost_damage',
    [87]='shock_damage',[88]='shock_damage',[89]='shock_damage',[90]='shock_damage',
    [106]='fire_damage',[107]='frost_damage',[108]='shock_damage'}
local scripts={[32]='CharGen_ring_keley',[37]='ringAzuraScript'}
assert(#cfg.profiles==#expected)
local byId,targets={},{}
for _,p in ipairs(cfg.profiles)do
    assert(not byId[p.recordId]and not targets[p.enchantmentId]);byId[p.recordId]=p;targets[p.enchantmentId]=true
end
for index,row in ipairs(expected)do
    local p=assert(byId[row[1]],row[1])
    assert(p.sourceEnchantmentId==row[2]and p.enchantmentId==row[3]and p.sourceClothingType==8)
    assert((p.sourceFile or'Morrowind.esm')==(row[5]or'Morrowind.esm'))
    assert(#p.effects==#row[4])
    for i,e in ipairs(row[4])do assert((p.effects[i].key or p.effects[i].id)==e[1]and p.effects[i].magnitude==e[2])end
    if learningSources[row[1]]then
        local configured=type(p.teaches)=='table'and p.teaches or{p.teaches}
        assert(p.disenchantable==true and p.reason==(teachings[index]and'reviewed-ring-passive'or'reviewed-ordinary-passive')
            and p.trigger=='constant'and equal(configured,learningSources[row[1]]))
    else assert(p.disenchantable==false and p.teaches==nil
        and p.reason==(uniqueSources[row[1]]and'special-unique'or'ring-passive'))end
end
local function e(id,duration,minimum,maximum,attribute,skill)
    return{id=id,range=0,area=0,duration=duration,magnitudeMin=minimum,magnitudeMax=maximum,affectedAttribute=attribute,affectedSkill=skill}
end
-- Authentic official source payloads; preserve the two actual CLOT scripts.
local originals={
    ["veloth's benison_en"]={type=2,cost=3,charge=15,isAutocalc=true,effects={e('restorehealth',1,10,10)}},
    cl_ringofregeneration_en={type=2,cost=30,charge=150,isAutocalc=true,effects={e('restorehealth',120,1,1)}},
    feather_en={type=2,cost=10,charge=50,isAutocalc=true,effects={e('feather',10,20,20)}},
    ['first barrier_en']={type=2,cost=5,charge=25,isAutocalc=true,effects={e('shield',10,5,5)}},
    ['second barrier_en']={type=2,cost=30,charge=150,isAutocalc=true,effects={e('shield',30,10,10)}},
    ['third barrier_en']={type=2,cost=15,charge=75,isAutocalc=true,effects={e('shield',10,15,15)}},
    mage_en={type=2,cost=15,charge=75,isAutocalc=true,effects={e('fortifyattribute',30,5,5,'intelligence'),e('fortifyattribute',30,5,5,'willpower')}},
    fighter_en={type=2,cost=15,charge=75,isAutocalc=true,effects={e('fortifyattribute',30,5,5,'endurance'),e('fortifyattribute',30,5,5,'strength')}},
    thief_en={type=2,cost=23,charge=115,isAutocalc=true,effects={e('fortifyattribute',30,5,5,'agility'),e('fortifyattribute',30,5,5,'speed'),e('fortifyattribute',30,5,5,'personality')}},
    ['summon ancestral ghost_en']={type=2,cost=21,charge=105,isAutocalc=true,effects={e('summonancestralghost',60,1,1)}},
    ['shadow form_en']={type=2,cost=3,charge=15,isAutocalc=true,effects={e('chameleon',5,6,15)}},
    chameleon_en={type=2,cost=5,charge=25,isAutocalc=true,effects={e('chameleon',10,10,10)}},
    ["golanar's eye-maze_en"]={type=2,cost=13,charge=65,isAutocalc=true,effects={e('chameleon',10,10,40)}},
    shadowweave_en={type=2,cost=20,charge=100,isAutocalc=true,effects={e('chameleon',10,20,20),e('sanctuary',10,20,20)}},
    shadowmask_en={type=2,cost=28,charge=140,isAutocalc=true,effects={e('chameleon',10,40,70)}},
    ['dynamic transcendant wisdom_en']={type=2,cost=15,charge=75,isAutocalc=true,effects={e('fortifyskill',30,10,10,nil,'conjuration')}},
    ['dynamic transfiguring wisdom_e']={type=2,cost=11,charge=55,isAutocalc=true,effects={e('fortifyskill',30,7,7,nil,'enchant')}},
    ["ulms juicedaw's feather_en"]={type=2,cost=25,charge=125,isAutocalc=true,effects={e('feather',10,50,50)}},
    vitality_en={type=2,cost=19,charge=95,isAutocalc=true,effects={e('fortifyhealth',30,5,20)}},
    fortitude_en={type=2,cost=19,charge=95,isAutocalc=true,effects={e('fortifyattribute',30,5,20,'endurance')}},
    ['night-eye_en']={type=2,cost=6,charge=30,isAutocalc=true,effects={e('nighteye',30,20,20)}},
    light_en={type=2,cost=5,charge=25,isAutocalc=true,effects={e('light',15,20,20)}},
    ["tinur's hoptoad_en"]={type=2,cost=30,charge=150,isAutocalc=true,effects={e('jump',10,20,20)}},
    ["caius' sloppy luck"]={type=2,cost=60,charge=300,isAutocalc=true,effects={e('fortifyattribute',30,20,20,'luck'),e('fortifyskill',30,20,20,nil,'security')}},
    ["akatosh's blessing_en"]={type=2,cost=120,charge=600,isAutocalc=true,effects={e('fortifyskill',60,10,10,nil,'conjuration'),e('fortifyskill',60,10,10,nil,'mysticism'),e('fortifyskill',60,10,10,nil,'restoration'),e('fortifyskill',60,10,10,nil,'enchant')}},
    ["septim's blessing_en"]={type=2,cost=120,charge=600,isAutocalc=true,effects={e('fortifyattack',60,10,10),e('fortifyskill',60,10,10,nil,'unarmored'),e('fortifyskill',60,10,10,nil,'handtohand'),e('fortifyskill',60,10,10,nil,'speechcraft')}},
    ["denstagmer's ward"]={type=3,cost=0,charge=0,isAutocalc=false,effects={e('resistfire',1,30,30),e('resistfrost',1,30,30),e('resistshock',1,30,30)}},
    ["phynaster's barrier"]={type=3,cost=0,charge=0,isAutocalc=false,effects={e('resistpoison',1,20,20),e('resistmagicka',1,20,20),e('resistshock',1,20,20)}},
    ["the master's circle"]={type=3,cost=0,charge=0,isAutocalc=false,effects={e('fortifyattribute',1,10,10,'intelligence'),e('fortifyattribute',1,10,10,'willpower')}},
    ['wind whisper']={type=3,cost=0,charge=0,isAutocalc=false,effects={e('fortifyattribute',1,30,30,'agility')}},
    ["warlock's sphere"]={type=2,cost=248,charge=1240,isAutocalc=true,effects={e('reflect',30,10,20),e('fortifyattribute',30,10,20,'speed')}},
    heal_minor={type=2,cost=5,charge=20,isAutocalc=false,effects={e('restorehealth',1,1,5)}},
    ["mother's kiss_en"]={type=2,cost=4,charge=20,isAutocalc=true,effects={e('restorehealth',1,10,20)}},
    hortatorring_uniq={type=2,cost=17,charge=85,isAutocalc=true,effects={e('fortifyhealth',30,8,15)}},
    ['far silence_en']={type=2,cost=30,charge=150,isAutocalc=true,effects={e('silence',10,1,1)}},
    ["azura's ring"]={type=3,cost=0,charge=0,isAutocalc=false,effects={e('nighteye',1,20,20),e('restorefatigue',1,3,3)}},
    ['aura of khajiit']={type=2,cost=53,charge=265,isAutocalc=true,effects={e('invisibility',30,1,1),e('fortifyattribute',30,10,20,'speed')}},
    ["marara's boon"]={type=3,cost=0,charge=0,isAutocalc=false,effects={e('reflect',1,20,20),e('fortifyskill',1,10,10,nil,'acrobatics'),e('resistnormalweapons',1,40,40)}},
    fire_fathasa_unique_en={type=3,cost=0,charge=0,isAutocalc=false,effects={e('fireshield',1,15,15)}},
    ['ward of gilvoth']={type=2,cost=184,charge=920,isAutocalc=true,effects={e('fortifyhealth',30,10,20),e('fireshield',30,10,20),
        e('resistfire',30,10,20),e('resistmagicka',30,10,20),e('dispel',1,10,20)}},
    ['ward of dagoth']={type=2,cost=568,charge=2840,isAutocalc=true,effects={e('dispel',1,20,50),e('lightningshield',30,10,20),
        e('resistfrost',30,30,50),e('resistfire',30,30,50),e('resistmagicka',30,30,50),e('resistshock',30,30,50),e('resistparalysis',30,30,50)}},
    ['ward of araynys']={type=2,cost=98,charge=490,isAutocalc=true,effects={e('dispel',1,10,20),e('fortifymagicka',30,10,20),
        e('fortifyhealth',30,10,20),e('resistshock',30,10,20),e('resistparalysis',30,10,20)}},
    ["sheogorath's seal"]={type=3,cost=0,charge=0,isAutocalc=false,effects={e('drainattribute',0,10,10,'willpower'),e('fortifyattribute',0,10,10,'personality')}},
    nuccius_curse_en={type=2,cost=19,charge=95,isAutocalc=true,effects={e('damagehealth',1,10,10),e('fortifyskill',60,5,5,nil,'athletics')}},
    ["sanil's murdrum_en"]={type=2,cost=45,charge=225,isAutocalc=true,effects={e('fortifyskill',30,10,10,nil,'sneak'),e('invisibility',30,1,1)}},
    ['foe-grinder_en']={type=2,cost=120,charge=600,isAutocalc=true,effects={e('fortifyskill',120,20,20,nil,'bluntweapon')}},
    ['foe-quern_en']={type=2,cost=30,charge=150,isAutocalc=true,effects={e('fortifyskill',120,5,5,nil,'bluntweapon')}},
    ['chameleon dance']={type=2,cost=38,charge=190,isAutocalc=true,effects={e('chameleon',30,20,30)}},
    equity_ring_en_unique={type=2,cost=1530,charge=3060,isAutocalc=false,effects={e('spellabsorption',30,100,100),e('reflect',30,70,70)}},
    ["vampire's touch"]={type=2,cost=150,charge=300,isAutocalc=false,effects={e('absorbfatigue',10,20,30),e('absorbhealth',10,20,30)}},
    black_jinx_en_unique={type=2,cost=735,charge=3675,isAutocalc=true,effects={e('absorbattribute',120,10,50,'luck'),e('burden',120,25,100)}},
    dahrk_mezalf_en_unique={type=2,cost=347,charge=1735,isAutocalc=true,effects={e('demoralizecreature',60,1,50),e('demoralizehumanoid',60,1,50),
        e('disintegratearmor',10,1,25),e('disintegrateweapon',10,1,25)}},
    ["devil's bite_en"]={type=2,cost=121,charge=605,isAutocalc=true,effects={e('paralyze',15,1,1),e('poison',15,5,10)}},
    ["almalexia's grace_en"]={type=2,cost=28,charge=140,isAutocalc=true,effects={e('dispel',1,50,100)}},
    ["medusa's gaze_en"]={type=2,cost=15,charge=75,isAutocalc=true,effects={e('paralyze',5,1,1)}},
    ["brevusa's averted eyes_en"]={type=2,cost=10,charge=50,isAutocalc=true,effects={e('invisibility',10,1,1)}},
    heartbite_en={type=2,cost=12,charge=60,isAutocalc=true,effects={e('damagehealth',1,10,50)}},
    ['blood sacrifice_en']={type=2,cost=10,charge=50,isAutocalc=true,effects={e('damagehealth',1,10,40)}},
    ["god's fire_en"]={type=2,cost=13,charge=65,isAutocalc=true,effects={e('firedamage',1,11,60)}},
    fleabite_en={type=2,cost=3,charge=15,isAutocalc=true,effects={e('damagefatigue',1,9,18)}},
    hornhand_en={type=2,cost=5,charge=25,isAutocalc=true,effects={e('damagefatigue',1,15,36)}},
    ironhand_en={type=2,cost=6,charge=30,isAutocalc=true,effects={e('damagefatigue',1,21,42)}},
    ['knuckle luck_en']={type=2,cost=12,charge=60,isAutocalc=true,effects={e('damagefatigue',1,3,120)}},
    exhaustion_en={type=2,cost=56,charge=280,isAutocalc=true,effects={e('drainfatigue',30,5,20)}},
    ri_drainmagicka_en={type=2,cost=2,charge=10,isAutocalc=true,effects={e('drainmagicka',1,3,7)}},
    ['flay spirit [ranged]_en']={type=2,cost=68,charge=340,isAutocalc=true,effects={e('drainmagicka',30,5,10)}},
    ["vampire's kiss_en"]={type=2,cost=2,charge=10,isAutocalc=true,effects={e('absorbhealth',1,1,10)}},
    ['black hand_en']={type=2,cost=7,charge=35,isAutocalc=true,effects={e('damagehealth',1,5,12),e('poison',1,5,12)}},
    ['five fingers of pain_en']={type=2,cost=5,charge=25,isAutocalc=true,effects={e('damagehealth',1,3,5),e('firedamage',1,3,5),e('frostdamage',1,3,5),e('shockdamage',1,3,5)}},
    ['burning touch_enu']={type=2,cost=3,charge=15,isAutocalc=true,effects={e('firedamage',1,1,25)}},
    fireball_en={type=2,cost=9,charge=45,isAutocalc=true,effects={e('firedamage',1,1,25)}},
    ['fire storm_en']={type=2,cost=66,charge=330,isAutocalc=true,effects={e('firedamage',10,1,50)}},
    ['ice bolt_en']={type=2,cost=5,charge=25,isAutocalc=true,effects={e('frostdamage',1,1,25)}},
    ['ice storm_en']={type=2,cost=6,charge=30,isAutocalc=true,effects={e('frostdamage',1,1,25)}},
    ['lightning bolt_en']={type=2,cost=7,charge=35,isAutocalc=true,effects={e('shockdamage',1,1,25)}},
    ['lightning storm_en']={type=2,cost=77,charge=385,isAutocalc=true,effects={e('shockdamage',10,2,40)}},
    shockball_en={type=2,cost=9,charge=45,isAutocalc=true,effects={e('shockdamage',1,1,15)}},
    ['wild fire_en']={type=2,cost=20,charge=100,isAutocalc=true,effects={e('firedamage',5,6,15)}},
    flamebolt_enu={type=2,cost=1,charge=5,isAutocalc=true,effects={e('firedamage',1,1,4)}},
    ['dire flamebolt_en']={type=2,cost=3,charge=15,isAutocalc=true,effects={e('firedamage',1,5,11)}},
    ['cruel flamebolt_enu']={type=2,cost=5,charge=25,isAutocalc=true,effects={e('firedamage',1,8,16)}},
    shardbolt_en={type=2,cost=1,charge=5,isAutocalc=true,effects={e('frostdamage',1,1,4)}},
    ['dire shardbolt_en']={type=2,cost=3,charge=15,isAutocalc=true,effects={e('frostdamage',1,5,11)}},
    ['cruel shardbolt_enu']={type=2,cost=2,charge=10,isAutocalc=true,effects={e('frostdamage',1,3,7)}},
    sparkbolt_en={type=2,cost=1,charge=5,isAutocalc=true,effects={e('shockdamage',1,1,4)}},
    ['dire sparkbolt_en']={type=2,cost=4,charge=20,isAutocalc=true,effects={e('shockdamage',1,5,11)}},
    ['cruel sparkbolt_enu']={type=2,cost=3,charge=15,isAutocalc=true,effects={e('shockdamage',1,3,7)}},
    ['shocking touch_enu']={type=2,cost=5,charge=25,isAutocalc=true,effects={e('shockdamage',1,1,25)}},
    blind_enu={type=2,cost=1,charge=5,isAutocalc=true,effects={e('blind',5,1,10)}},
    ["alad's caliginy_en"]={type=2,cost=10,charge=50,isAutocalc=true,effects={e('blind',10,10,30)}},
    ['crying eye_enu']={type=2,cost=2,charge=10,isAutocalc=true,effects={e('blind',5,1,10)}},
    ["erelvam's wild sty_en"]={type=2,cost=10,charge=50,isAutocalc=true,effects={e('blind',10,1,40)}},
    distraction_en={type=2,cost=4,charge=20,isAutocalc=true,effects={e('drainattribute',10,1,10,'intelligence')}},
    weariness_en={type=2,cost=1,charge=5,isAutocalc=true,effects={e('drainfatigue',1,1,10)}},
    ['weeping wound_en']={type=2,cost=5,charge=25,isAutocalc=true,effects={e('drainhealth',3,1,10)}},
    ['sphere of negation_en']={type=2,cost=9,charge=45,isAutocalc=true,effects={e('drainhealth',1,15,26)}},
    ["wizard's fire_en"]={type=2,cost=8,charge=40,isAutocalc=true,effects={e('drainhealth',1,16,35)}},
    viperbolt_en={type=2,cost=2,charge=10,isAutocalc=true,effects={e('poison',1,1,4)}},
    ['dire viperbolt_en']={type=2,cost=5,charge=25,isAutocalc=true,effects={e('poison',1,5,11)}},
    ['cruel viperbolt_enu']={type=2,cost=3,charge=15,isAutocalc=true,effects={e('poison',1,3,7)}},
    poisonbloom_en={type=2,cost=6,charge=30,isAutocalc=true,effects={e('poison',1,3,6)}},
    ['toxic cloud_en']={type=2,cost=144,charge=720,isAutocalc=true,effects={e('poison',10,2,60)}},
    firefist_en={type=2,cost=6,charge=30,isAutocalc=true,effects={e('damagehealth',1,5,12),e('firedamage',1,5,12)}},
    icegrip_en={type=2,cost=6,charge=30,isAutocalc=true,effects={e('damagehealth',1,5,12),e('frostdamage',1,5,12)}},
    stormhand_en={type=2,cost=6,charge=30,isAutocalc=true,effects={e('damagehealth',1,5,12),e('shockdamage',1,5,12)}},
}
originals.light_en.effects[1].range=2 -- The old ring targets another actor.
originals['far silence_en'].effects[1].range=2
for _,effect in ipairs(originals["vampire's touch"].effects)do effect.range=1 end
for _,effect in ipairs(originals.black_jinx_en_unique.effects)do effect.range=1;effect.area=1 end
for _,effect in ipairs(originals.dahrk_mezalf_en_unique.effects)do effect.range=2;effect.area=1 end
for _,id in ipairs({"devil's bite_en","almalexia's grace_en","medusa's gaze_en","god's fire_en"})do
    for _,effect in ipairs(originals[id].effects)do effect.range=2 end
end
originals.heartbite_en.effects[1].range=1;originals['blood sacrifice_en'].effects[1].range=1
for _,id in ipairs({'fleabite_en','hornhand_en','ironhand_en','knuckle luck_en','black hand_en','five fingers of pain_en'})do
    for _,effect in ipairs(originals[id].effects)do effect.range=1 end
end
for _,id in ipairs({'exhaustion_en','ri_drainmagicka_en','flay spirit [ranged]_en'})do originals[id].effects[1].range=2 end
for _,id in ipairs({'burning touch_enu','fire storm_en','ice storm_en','lightning storm_en'})do originals[id].effects[1].range=1 end
for _,id in ipairs({'fireball_en','ice bolt_en','lightning bolt_en','shockball_en','wild fire_en'})do originals[id].effects[1].range=2 end
for _,id in ipairs({'fireball_en','fire storm_en','ice storm_en','lightning storm_en','shockball_en'})do originals[id].effects[1].area=20 end
for _,id in ipairs({'flamebolt_enu','dire flamebolt_en','cruel flamebolt_enu','shardbolt_en','dire shardbolt_en','cruel shardbolt_enu',
    'sparkbolt_en','dire sparkbolt_en','cruel sparkbolt_enu'})do originals[id].effects[1].range=2 end
originals['shocking touch_enu'].effects[1].range=1
for _,id in ipairs({'blind_enu',"alad's caliginy_en","erelvam's wild sty_en"})do originals[id].effects[1].range=1 end
for _,id in ipairs({'crying eye_enu','distraction_en','weariness_en','weeping wound_en','sphere of negation_en',"wizard's fire_en"})do originals[id].effects[1].range=2 end
originals['sphere of negation_en'].effects[1].area=20
for _,id in ipairs({'viperbolt_en','dire viperbolt_en','cruel viperbolt_enu','poisonbloom_en'})do originals[id].effects[1].range=2 end
originals.poisonbloom_en.effects[1].area=10
originals['toxic cloud_en'].effects[1].range=1;originals['toxic cloud_en'].effects[1].area=20
for _,id in ipairs({'firefist_en','icegrip_en','stormhand_en'})do for _,effect in ipairs(originals[id].effects)do effect.range=1 end end
originals["fenrick's doorjam_en"]={type=2,cost=1,charge=5,isAutocalc=true,effects={e('lock',1,10,10)}}
originals["fenrick's doorjam_en"].effects[1].range=1
originals.helseth_ring_en={type=3,cost=0,charge=0,isAutocalc=false,effects={
    e('reflect',1,100,100),e('resistmagicka',1,100,100),e('resistparalysis',1,100,100),
    e('restorehealth',1,10,10),e('restorefatigue',1,10,10)}}
originals.love_en={type=2,cost=32,charge=160,isAutocalc=true,effects={e('charm',5,1,50)}}
originals.love_en.effects[1].range=1
originals.bm_aesliip={type=3,cost=0,charge=0,isAutocalc=false,effects={e('fortifyattribute',1,10,10,'willpower'),e('fortifymagicka',1,75,75)}}
originals.deadlyslay_en={type=3,cost=0,charge=0,isAutocalc=false,effects={e('fortifyskill',1,20,20,nil,'marksman'),e('nighteye',1,20,20)}}
for id,record in pairs(originals)do record.id=id end
local source=read('scripts/Requiem/content.lua')
local pureBody=assert(source:match('(local function registerPureEffect%b().-)\nlocal function registerWornItemPassives'))
local wornBody=assert(source:match('(local function registerWornItemPassives%b().-)\nlocal function registerSanguineArtifacts'))
local wrappers=assert(source:match('(local function registerSanguineArtifacts%b().-)\nlocal function registerTestSpell'))
local loadBody=assert(source:match('local function onContentFilesLoaded%b()(.*)'))
assert(assert(loadBody:find('registerPureEffect(key, def)',1,true))<assert(loadBody:find('registerRingPassives()',1,true)))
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
    local effects={}
    for _,id in ipairs({'shield','light','resistfire','resistfrost','resistshock','resistpoison','resistmagicka','resistcommondisease','resistblightdisease','resistcorprusdisease','weaknesstomagicka','weaknesstofire'})do effects[id]={id=id,name='Native '..id,icon='native-'..id}end
    for _,def in pairs(defs)do local id=def.template or'fortifymagicka';effects[id]=effects[id]or{id=id,name='Native '..id,icon='native-'..id}end
    local nativeBefore=copy(effects)
    local records=copy(originals)
    local previous={}
    for _,family in ipairs({'amuletPassives','robePassives','beltPassives','glovePassives','shoePassives','sanguineArtifacts'})do
        local p=balance.enchantingMvp[family].profiles[1]
        local sentinel={id=p.enchantmentId,effects={{id='resistfire',magnitudeMin=3,magnitudeMax=3}}}
        previous[p.enchantmentId]=sentinel;records[p.enchantmentId]=sentinel
    end
    local foreign={id='foreign_ring',effects={{id='resistfire',magnitudeMin=7,magnitudeMax=7}}};records.foreign_ring=foreign
    local before=copy(records)
    local content={magicEffects={records=effects},enchantments={records=records,TYPE={ConstantEffect=3}},
        spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
    local env={content=content,balance=balance,pureEffects=defs,effectLocalization=localization,
        L=function(key)return assert(english[key])end,LPreferred=function(key)return assert(text[key])end,
        requiemDebugEnabled=function()return false end}
    local registerPure=compile(pureBody..'\nreturn registerPureEffect',env)
    for key,def in pairs(defs)do registerPure(key,def)end
    local register=compile(wornBody..'\n'..wrappers..'\nreturn registerRingPassives',env)
    assert(register()==113)
    local installed={}
    for _,row in ipairs(expected)do
        local record=assert(records[row[3]]);installed[row[3]]=record
        assert(record.template==records[row[2]]and record.type==3 and record.cost==0 and record.charge==0 and not record.isAutocalc)
        assert(#record.effects==#row[4])
        for index,wanted in ipairs(row[4])do
            local actual=record.effects[index];local definition=defs[wanted[1]]
            assert(actual.id==(definition and definition.id or wanted[1])and actual.magnitudeMin==wanted[2]and actual.magnitudeMax==wanted[2])
            assert(actual.range==0 and actual.area==0 and actual.duration==0 and not actual.affectedSkill and not actual.affectedAttribute)
            assert(actual.id~='reflect'and actual.id~='fortifyattribute'and actual.id~='fortifyskill'and actual.id~='restorehealth'and actual.id~='nighteye')
            if definition then
                local loc=assert(localization[wanted[1]])
                local localized=(definition.preferredLocale or wanted[1]=='bowDrawSpeed')and text or english
                assert(effects[definition.id].name==localized[loc.name]and effects[definition.id].description==localized[loc.description],row[1]..' '..wanted[1]..' locale')
            end
        end
        assert(equal(records[row[2]],before[row[2]]),'shared source mutated '..row[2])
    end
    assert(records.foreign_ring==foreign)
    for _,id in ipairs({'shield','light','resistfire','resistfrost','resistshock','resistpoison','resistmagicka','resistcommondisease','resistblightdisease','resistcorprusdisease','weaknesstomagicka','weaknesstofire'})do assert(equal(effects[id],nativeBefore[id]),id..' native definition mutated')end
    for _,index in ipairs({27,28,29,30,37,39,40,44})do assert(records[expected[index][3]].template.type==3,'original source was already constant')end
    -- The Absorb Health template supplies presentation only: this private pure
    -- marker has no native drain payload and cannot enter authoring catalogs.
    local aura=assert(effects.requiem_vampiric_aura)
    assert(aura.template==effects.absorbhealth and aura.school=='mysticism'and aura.harmful==false)
    assert(aura.hasMagnitude and aura.hasDuration and not aura.isAppliedOnce and not aura.casterLinked)
    assert(aura.allowsSpellmaking==false and aura.allowsEnchanting==false)
    assert(defs.vampiricAura.id=='requiem_vampiric_aura'and defs.vampiricAura.template=='absorbhealth')
    assert(balance.equipmentAuras.profiles.vampiric.wearerVisual==false)
    local ring=records.requiem_ring_vampiric_en
    assert(#ring.effects==1 and ring.effects[1].id=='requiem_vampiric_aura'and ring.effects[1].magnitudeMin==5)
    for id,record in pairs(previous)do assert(records[id]==record,'prior worn family mutated '..id)end
    package.loaded['openmw.content']=content
    package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
    dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
    for id,record in pairs(installed)do assert(records[id]==record,'later migration replaced ring '..id)end
    assert(records.feather_en.template and records.feather_en.effects[1].id==defs.carryWeight.id)
    assert(records["ulms juicedaw's feather_en"].template and records["ulms juicedaw's feather_en"].effects[1].id==defs.carryWeight.id)
    assert(records.vitality_en.template and records.vitality_en.effects[1].id==defs.maxHealth.id)
    visible,magic=records,effects
end
report('PASS:113 exact worn Ring8 profiles with correct Morrowind/Tribunal/Bloodmoon sources and private CE/Self/cost0/charge0 payloads; RU/EN/native definitions and authentic source ENCHs/prior families/later migration preserved; shared sources, Vampiric marker5/visual-off and separate14 selected charged profiles/Knock ceilings retained')

local Player,NPC,Creature,Armor={},{},{},{}
local actor={effects={},equipment={},type=Player,inRange=true}
local nativeRecords,sections={},{}
local Actor={objectIsInstance=function(a)return a==actor end,getEquipment=function(a)return a.equipment end,EQUIPMENT_SLOT={},
    activeEffects=function(a)return{getEffect=function(_,id)return{magnitude=a.effects[id]or 0}end}end,
    activeSpells=function()return{}end,isInActorsProcessingRange=function(a)return a.inRange end}
NPC.objectIsInstance=function(a)return a==actor and(a.type==Player or a.type==NPC)end
Creature.objectIsInstance=function(a)return a==actor and a.type==Creature end
Armor.objectIsInstance=function(item)return item and item.armor end
local function api(kind)return{objectIsInstance=function(item)return nativeRecords[item.recordId]and nativeRecords[item.recordId].kind==kind end,
    record=function(item)return nativeRecords[item.recordId]end,TYPE={}}end
local W={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,BluntOneHand=3,BluntTwoClose=4,
    BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13}
local types={Actor=Actor,Player=Player,NPC=NPC,Creature=Creature,Armor=api('armor'),Weapon=api('weapon'),Clothing=api('clothing'),Book=api('book'),Miscellaneous=api('misc'),Item={}}
types.Weapon.TYPE=W;types.Clothing.TYPE={Ring=8,Amulet=9,Robe=4,LGlove=6,RGlove=5,Belt=3}
package.loaded['openmw.types']=types;package.loaded['openmw.self']=actor
package.loaded['openmw.storage']={globalSection=function(name)
    sections[name]=sections[name]or{};return{get=function(_,key)return sections[name][key]end,getCopy=function(_,key)return copy(sections[name][key])end}
end}
package.loaded['openmw.core']={magic={enchantments={records=visible},effects={records=magic},ENCHANTMENT_TYPE={ConstantEffect=3},RANGE={Self=0,Touch=1,Target=2}}}
local catalog=require('scripts.Requiem.enchantment_catalog')
local catalogBefore=table.concat(catalog.learnableKeys(),'|')
package.loaded['openmw.interfaces']={}
local rules=require('scripts.Requiem.enchanting_rules')
local overrides=require('scripts.Requiem.enchanting_item_overrides').overrides
local function record(row,id,enchant)
    local script='';for index,entry in ipairs(expected)do if entry[1]==row[1]then script=scripts[index]or'';break end end
    return{id=id or row[1],kind='clothing',type=8,enchant=enchant or row[3],mwscript=script,enchantCapacity=60}
end
local function plan(id,rec,known)nativeRecords[id]=rec;return assert(rules.disenchantPlan({recordId=id,isValid=function()return true end},known))end
local baseline=copy(originals)
package.loaded['openmw.core'].magic.enchantments.records=baseline
local function auditBaseline(migrated)
    for index,row in ipairs(expected)do
        local saved=overrides[row[1]];overrides[row[1]]=nil
        local p=plan(row[1],record(row,nil,row[2]));overrides[row[1]]=saved
        local priorTeaching=teachings[index]or priorTeachings[index]
        -- Native MR/carry/absorption are newly recognizable generic kinds.
        -- The real private-profile source guards are exercised separately.
        if index==41 then priorTeaching=nil end
        if index==110 then priorTeaching='resistmagicka' end
        if migrated and(index==3 or index==18)then priorTeaching='carry_weight'end
        if priorTeaching then
            assert(p.allowed and p.reason=='ok'and#p.teaches==1 and p.teaches[1]==priorTeaching)
            if index>=106 and index<=108 then assert(p.removed==1 and#p.recognized==1,'mixed fist source keeps one valid elemental teaching')end
        else
            local reason=((index>=7 and index<=9)or(index>=11 and index<=17)or index==20 or index==21 or(index>=24 and index<=26))and'removed-effect'or'unsupported-effect'
            if index==26 and migrated then reason='nontransferable-effect'end
            if index==22 then reason='nontransferable-effect'end
            if index>=27 and index<=31 or index>=38 and index<=40 or index==49 then reason='unique-or-quest-id'end
            if index==51 then reason='unique-or-quest-id'end
            if index==52 or index==53 or index>=55 and index<=59 then reason='removed-effect'end
            if index==54 then reason='unique-or-quest-id'end
            if index==68 then reason='unique-effect'end
            if index==69 then reason='removed-effect'end
            if index==70 then reason='ambiguous-multi-effect'end
            if index>=91 and index<=95 then reason='removed-effect'end
            if index==110 or index==113 then reason='removed-effect'end
            if index==36 then reason='removed-effect'end
            if index==43 then reason='ambiguous-multi-effect'end
            if index==42 or index>=44 and index<=48 or index==50 then reason='removed-effect'end
            if index==41 or index==42 then reason='ambiguous-multi-effect'end
            if migrated and index==50 then reason='nontransferable-effect'end
            if scripts[index]then reason='script-sensitive'end
            assert(not p.allowed and p.reason==reason,row[1]..' baseline '..tostring(p.reason))
        end
    end
end
auditBaseline(false)
package.loaded['openmw.content']={enchantments={records=baseline},magicEffects={records={}},spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded();auditBaseline(true)
package.loaded['openmw.core'].magic.enchantments.records=visible
local allowedCount=0
for index,row in ipairs(expected)do
    local rec=record(row);local p=plan(row[1],rec)
    local keys=permitted(learningSources[row[1]])
    if learningSources[row[1]] and #keys==0 then
        assert(not p.allowed and p.reason=='nontransferable-effect')
    elseif #keys>0 then
        assert(p.allowed and p.reason=='ok'and equal(p.teaches,keys),row[1])
        allowedCount=allowedCount+1
        local knownKeys={};for _,key in ipairs(keys)do knownKeys[key]=true end
        assert(plan(row[1],rec,knownKeys).reason=='already-known')
        local installed=visible[row[3]]
        for _,change in ipairs({'id','range','minimum','maximum','duration','trigger','drop','extra'})do
            local altered=copy(installed)
            if change=='id'then altered.effects[1].id='fixture-invalid-effect'
            elseif change=='range'then altered.effects[1].range=1
            elseif change=='minimum'then altered.effects[1].magnitudeMin=99
            elseif change=='maximum'then altered.effects[1].magnitudeMax=99
            elseif change=='duration'then altered.effects[1].duration=1
            elseif change=='trigger'then altered.type=2
            elseif change=='drop'then altered.effects={}
            else altered.effects[#altered.effects+1]=copy(altered.effects[1])end
            visible[row[3]]=altered;local denied=plan(row[1],rec)
            assert(not denied.allowed and denied.reason=='unsupported-effect',row[1]..' accepted '..change)
        end
        visible[row[3]]=installed
        assert(plan(row[1],record(row,nil,row[2])).reason=='item-blocked')
    elseif uniqueSources[row[1]]then
        assert(not p.allowed and p.reason=='special-unique',row[1])
        local known=plan(row[1],rec,{fortify_health=true,fortify_magicka=true,magicka_regeneration=true})
        assert(not known.allowed and known.reason=='special-unique','known effects must not replace unique-source protection')
        assert(plan(row[1],record(row,nil,row[2])).reason=='special-unique','old source link must not reopen a unique reward')
        local installed=visible[row[3]]
        for _,change in ipairs({'id','range','minimum','maximum','duration','trigger','drop','extra'})do
            local altered=copy(installed)
            if change=='id'then altered.effects[1].id='firedamage'
            elseif change=='range'then altered.effects[1].range=1
            elseif change=='minimum'then altered.effects[1].magnitudeMin=99
            elseif change=='maximum'then altered.effects[1].magnitudeMax=99
            elseif change=='duration'then altered.effects[1].duration=1
            elseif change=='trigger'then altered.type=2
            elseif change=='drop'then altered.effects={}
            else altered.effects[#altered.effects+1]=copy(altered.effects[1])end
            visible[row[3]]=altered
            local denied=plan(row[1],rec)
            assert(not denied.allowed and denied.reason=='special-unique',row[1]..' accepted '..change)
        end
        visible[row[3]]=installed
        local derived='Generated:unique-ring:'..row[1]
        local inherited=record(row,derived)
        sections.RequiemSmithingUpgradeCache.variants=sections.RequiemSmithingUpgradeCache.variants or{}
        sections.RequiemSmithingUpgradeCache.variants[derived:lower()]={originalRecordId=row[1],multiplier=1.05}
        local denied=plan(derived,inherited)
        assert(not denied.allowed and denied.reason=='special-unique','registered derivative reopened a unique ring')
    else assert(not p.allowed and p.reason==(scripts[index]and'script-sensitive'or'ring-passive'),row[1]..' '..tostring(p.reason))end
    local foreign='foreign:'..row[1];local foreignRecord=record(row,foreign);foreignRecord.mwscript=''
    local denied=plan(foreign,foreignRecord)
    assert(not denied.allowed and denied.reason=='item-blocked','foreign copy gained owned teaching')
end
assert(allowedCount==72 and table.concat(catalog.learnableKeys(),'|')==catalogBefore)
for _,family in ipairs({'amuletPassives','robePassives','beltPassives','glovePassives','shoePassives','sanguineArtifacts'})do
    local p=balance.enchantingMvp[family].profiles[1];assert(overrides[p.recordId]==p)
end
nativeRecords.blank_ring={id='blank_ring',kind='clothing',type=8,enchant='',mwscript='',enchantCapacity=60}
local allowed,reason=rules.canEnchantItem({recordId='blank_ring',isValid=function()return true end});assert(allowed and reason=='ok')
report('PASS: authentic raw/migrated source evidence uses expanded ordinary catalogue;72 reviewed rings teach their permitted components; Hortator/Blood/Aesliip deny before known-state, payload/source changes, registered derivatives and foreign copies; catalogue stable during analysis and blank-ring authoring preserved')

local pure=require('scripts.Requiem.pure_bonuses')
local derived=require('scripts.Requiem.derived_attributes')
-- Model the native sum of two physical ring slots. Consumers receive only
-- that live native aggregate; no Requiem equipment scan/reapplication occurs.
local function wear(a,b)
    actor.effects={};actor.equipment={}
    for slot,index in pairs({[1]=a,[2]=b})do
        actor.equipment[slot]={recordId=expected[index][1]}
        for _,effect in ipairs(visible[expected[index][3]].effects)do actor.effects[effect.id]=(actor.effects[effect.id]or 0)+effect.magnitudeMin end
    end
end
local resources={health={base=100,modifier=7,current=60},magicka={base=100,modifier=5,current=40},fatigue={base=100,modifier=9,current=60}}
Actor.stats={dynamic={},attributes={willpower=function()return{modified=30}end}}
for key,value in pairs(resources)do Actor.stats.dynamic[key]=function()return value end end
local attrSource=read('scripts/Requiem/attribute_effects.lua')
local maximum=compile(between(attrSource,'local function applyMaximumResourceBonus','local function applyCarryReplacement')..'\nreturn applyPureMaximumResources',{
    Actor=Actor,self=actor,ownedResourceModifier={},EPSILON=1e-7,number=number,nativeKnockout={isActive=function()return false end,snapshot=function()return{offset=0}end}})
for _,role in ipairs({Player,NPC})do
actor.type=role
for _,case in ipairs({{1,'health',7,60,25},{7,'magicka',5,40,25},{8,'fatigue',9,60,25},{19,'health',7,60,25},{20,'fatigue',9,60,25},{29,'magicka',5,40,50},{32,'health',7,60,10},{34,'health',7,60,50},{41,'health',7,60,50},{43,'magicka',5,40,50},{58,'health',7,60,25},{65,'fatigue',9,60,25},{66,'magicka',5,40,25},{67,'magicka',5,40,25},{79,'magicka',5,40,25},{90,'magicka',5,40,25},{98,'health',7,60,15},{112,'magicka',5,40,75}})do
    for _,count in ipairs({1,2})do
        wear(case[1],count==2 and case[1]or nil)
        near(maximum(pure.get(actor))[case[2]],100+case[3]+case[5]*count)
        near(resources[case[2]].current,case[4]+case[5]*count)
        maximum(pure.get(actor));near(resources[case[2]].current,case[4]+case[5]*count)
        wear();near(maximum(pure.get(actor))[case[2]],100+case[3]);near(resources[case[2]].current,case[4])
    end
end
end
actor.type=Player
local corrections={}
local carry=compile(between(attrSource,'local function applyCarryReplacement','local function applyResistances')..'\nreturn applyCarryReplacement',{
    self=actor,Player=Player,number=number,derived=derived,EFFECT={Feather='feather',Burden='burden'},core={getGMST=function()return 5 end},
    modifyEffectTo=function(key,id,value)corrections[key]=value end,
    require=function(name)assert(name=='scripts.Requiem.armor_weight');return{getInventoryTotals=function()return{totalCorrection=0}end}end})
wear();local baseCarry=carry(30,pure.get(actor))
wear(3,3);near(carry(30,pure.get(actor)),baseCarry+50);local correction=corrections.feather-corrections.burden
carry(30,pure.get(actor));near(corrections.feather-corrections.burden,correction)
wear();near(carry(30,pure.get(actor)),baseCarry)
wear(18);near(carry(30,pure.get(actor)),baseCarry+50)
wear(18,18);near(carry(30,pure.get(actor)),baseCarry+100)
wear(3,18);near(carry(30,pure.get(actor)),baseCarry+75)
wear();near(carry(30,pure.get(actor)),baseCarry)
local restMultiplier=1
local interfaces={RequiemResourceRegen={getMultiplier=function()return restMultiplier end}}
package.loaded['openmw.interfaces']=interfaces
local health=dofile('scripts/Requiem/health_regen.lua')
local magicka=dofile('scripts/Requiem/magicka_regen.lua')
for _,role in ipairs({Player,NPC})do
    actor.type=role
    for _,count in ipairs({1,2})do
        for _,profile in ipairs({{2,.1},{33,.05},{68,.05},{110,.2}})do
            wear(profile[1],count==2 and profile[1]or nil);resources.health.base=100;resources.health.modifier=0;resources.health.current=50
            near(health.interface.getBreakdown().finalPercentPerSecond,profile[2]*count)
            health.engineHandlers.onUpdate(1);near(resources.health.current,50+profile[2]*count)
        end
        for _,index in ipairs({7,37,67,112})do
        wear(index,count==2 and index or nil)
        for _,rest in ipairs({1,2})do
            restMultiplier=rest;local result=magicka.interface.getBreakdown()
            near(result.externalBonusPercent,25*count)
            near(result.finalPercentPerSecond,balance.magickaRegen.basePercentMaxMagickaPerSecond*(1+.25*count)*(role==Player and rest or 1))
        end
        end
    end
end
actor.type=Player;wear();near(health.interface.getBreakdown().finalPointsPerSecond,0);near(magicka.interface.getBreakdown().externalBonusPercent,0)
local combatSource=read('scripts/Requiem/combat.lua')
local meleeProfiles={};for kind=0,8 do meleeProfiles[kind]={}end
local damage=compile(between(combatSource,'local function getMeleeAttributeDamageData','local function resolveArmorRecord')..'\nreturn {melee=getMeleeAttributeDamageData,ranged=getRangedAttributeDamageData,unarmed=getHandToHandFlatBonus}',{
    pure=pure,derived=derived,Weapon={TYPE=W},MELEE_DAMAGE_PROFILES=meleeProfiles,getStrength=function()return 30 end,getAgility=function()return 30 end})
for _,count in ipairs({1,2})do
    wear(8,count==2 and 8 or nil);for kind=0,8 do near(damage.melee(actor,kind),1+.05*count)end;near(damage.ranged(actor),1)
end
wear();near(damage.melee(actor,0),1)
local armor=compile(between(combatSource,'local function getArmorRating(actor)','local function getRequiemDefenseDisplayStats')..'\nreturn getArmorRating',{
    Actor=Actor,NPC=NPC,Creature=Creature,Armor=Armor,self=actor,pure=pure,core={magic={EFFECT_TYPE={Shield='shield'}}},
    baseCombat={getArmorRating=function()return 20 end},ARMOR_RATING_SLOTS={},I={Combat={}},mageArmorRuntime={getRating=function()return 0 end},
    require=function(name)assert(name=='scripts.Requiem.mage_armor_state');return{armored=function()return false end}end})
wear(4,6);near(armor(actor),12);wear(5,5);near(armor(actor),12);wear();near(armor(actor),0)
local precision=compile(between(read('scripts/Requiem/security_lockpicking_global.lua'),'local function lockpickingPrecision','local function applyStrain')..'\nreturn strainDamageRate',{
    pure=pure,number=number,mini=balance.security.overhaul.minigame,valid=function(a)return a==actor end})
local expertise=compile(between(read('scripts/Requiem/pickpocket_player.lua'),'local function pickpocketExpertise()','local function threatInCombat')..'\nreturn pickpocketExpertise',{pure=pure,self=actor,number=number})
local session={player=actor,tier=2,record={quality=1}}
wear();local baseStrain=precision(session)
wear(9);near(expertise(),10);near(precision(session),baseStrain*.9)
wear(9,9);near(expertise(),20);near(precision(session),baseStrain*.8)
wear();near(expertise(),0);near(precision(session),baseStrain)
for _,copies in ipairs({1,2})do
    wear(109,copies==2 and 109 or nil)
    near(pure.effectMagnitude(actor,'lockpickingPrecision'),15*copies)
    near(precision(session),baseStrain*(1-.15*copies))
    near(expertise(),0);near(actor.effects.lock or 0,0);near(actor.effects.open or 0,0)
end
wear();near(precision(session),baseStrain)
local duration=require('scripts.Requiem.conjuration_duration')
local spellCatalog=require('scripts.Requiem.spell_catalog')
local ghost=assert(spellCatalog.get('requiem_conj_summon_ancestral_ghost'))
local scamp=assert(spellCatalog.get('requiem_conj_summon_scamp'))
for _,pair in ipairs({{10,10},{35,35},{10,35}})do
 wear(pair[1],pair[2]);near(duration.summonBonusPercent(ghost,function(key)return pure.effectMagnitude(actor,key)end),50)
 near(duration.summonBonusPercent(scamp,function(key)return pure.effectMagnitude(actor,key)end),0)
end
near(duration.summonBonusPercent(scamp,function(key)return pure.effectMagnitude(actor,key)end),0)
wear();near(duration.summonBonusPercent(ghost,function(key)return pure.effectMagnitude(actor,key)end),0)
-- LOAD must preload timers for both legal ring slots, including two copies.
local saved={}
for _,family in ipairs({'glovePassives','beltPassives','robePassives','amuletPassives'})do
    saved[family]=balance.enchantingMvp[family].profiles;balance.enchantingMvp[family].profiles={}
end
assert(table.concat(duration.possibleSummonBonuses(ghost),',')=='0,25,50','both physical ring slots must contribute to LOAD status enumeration')
assert(table.concat(duration.possibleSummonBonuses(scamp),',')=='0','ancestor bonus must not enroll daedra timers')
for family,profiles in pairs(saved)do balance.enchantingMvp[family].profiles=profiles end
local possibilities=duration.possibleSummonBonuses(ghost);near(possibilities[#possibilities],140)
report('PASS: two-ring native sums/removal feed existing maximum/carry owners once, regeneration0.1% and Magicka25%/rest, all-melee5 without ranged, ordinary Shield3/6/9, expertise/precision10 and typed Ancestor/Nervion summon25; LOAD includes two-copy timers')

-- The second batch reuses the same school-cost/weapon-charge/Impact owners.
-- Compare actual installed payloads, including two physical ring instances,
-- rather than granting effects directly to a separate arithmetic model.
local spellRecords={};for _,meta in ipairs(spellCatalog.spells)do spellRecords[meta.id]={id=meta.id,name=meta.id,cost=100}end
package.loaded['openmw.core'].magic.spells={records=spellRecords}
Actor.stats.attributes.intelligence=function()return{modified=30}end
interfaces.RequiemActorPerks={hasMagicMastery=function()return false end,isActive=function()return false end}
package.loaded['scripts.Requiem.armor_weight']={}
local costs=require('scripts.Requiem.magic_cost_rules')
local costApi=dofile('scripts/Requiem/magic_cost_api.lua').interface
local schools={{'requiem_alt_jump','alteration'},{'requiem_rest_heal_self_1','restoration'},
    {'requiem_firebolt','destruction'},{'requiem_illusion_night_eye','illusion'},
    {'requiem_conj_summon_scamp','conjuration'},{'requiem_absorb_magicka','mysticism'}}
local costProfiles={{16,{conjuration=10}},{21,{illusion=10}},{25,{conjuration=10,mysticism=10,restoration=10}},
    {36,{illusion=10}},{44,{illusion=20}},{52,{illusion=15,mysticism=10}},{54,{illusion=20}},
    {75,{destruction=5}},{76,{destruction=10}},{77,{destruction=5}},{78,{destruction=10}},{79,{destruction=5}},
    {93,{illusion=5}},{94,{illusion=5}},{100,{destruction=10}}}
for _,role in ipairs({Player,NPC})do
actor.type=role
for _,profile in ipairs(costProfiles)do
 for _,count in ipairs({1,2})do
    for _,global in ipairs({0,20,100})do
        wear(profile[1],count==2 and profile[1]or nil);actor.effects[defs.spellCostReduction.id]=global
        for _,school in ipairs(schools)do
            local reduction=math.min(80,global+(profile[2][school[2]]or 0)*count)
            near(costs.getCostBreakdown(school[1]).spellCostReductionEffectPercent,reduction)
            near(costApi.getFinalCost(school[1]),100-reduction)
            near(costApi.getChannelCost(school[1],.2),.2*(1-reduction/100))
        end
    end
 end
end
wear();for _,school in ipairs(schools)do near(costApi.getFinalCost(school[1]),100)end
wear(75,78)
for _,school in ipairs(schools)do near(costApi.getFinalCost(school[1]),school[2]=='destruction'and 85 or 100)end
actor.effects[defs.spellCostReduction.id]=70
near(costApi.getFinalCost('requiem_firebolt'),20);near(costApi.getChannelCost('requiem_firebolt',1),.2)
wear();near(costApi.getFinalCost('requiem_firebolt'),100)
wear(93,94)
for _,school in ipairs(schools)do near(costApi.getFinalCost(school[1]),school[2]=='illusion'and 90 or 100)end
wear();near(costApi.getFinalCost('requiem_illusion_night_eye'),100)
end
actor.type=Player
local weaponCosts=require('scripts.Requiem.weapon_charge_cost')
for _,index in ipairs({17,25})do
 for _,count in ipairs({1,2})do
    wear(index,count==2 and index or nil)
    near(weaponCosts.reduction(actor,0),.1*count)
    near(weaponCosts.cost(10,actor,0),10-count)
    near(weaponCosts.cost(10,actor,.4),10*(1-.4-.1*count))
    near(weaponCosts.cost(100,actor,.9),5)
    near(weaponCosts.cost(1,actor,0),1)
    near(weaponCosts.cost(1,actor,0,0),1-.1*count)
    -- Akatosh explicitly shares three spell economies; the charge component
    -- must not add a second school discount or affect the remaining schools.
    for _,school in ipairs(schools)do
        local matched=index==25 and(school[2]=='conjuration'or school[2]=='mysticism'or school[2]=='restoration')
        near(costApi.getFinalCost(school[1]),100-(matched and 10*count or 0))
    end
 end
end
wear(16);near(weaponCosts.cost(10,actor,0),10)
wear();near(weaponCosts.cost(10,actor,0),10)
for index,key in ipairs({'Helmet','Cuirass','Greaves','Boots','LeftPauldron','RightPauldron','LeftGauntlet','RightGauntlet'})do Actor.EQUIPMENT_SLOT[key]=index end
Player.objectIsInstance=function(a)return a==actor and a.type==Player end
local impact=compile('local M={}\n'..between(read('scripts/Requiem/impact_model.lua'),'local IMPACT_BODY_SLOTS','local function targetSizeMultiplier')..'\nreturn M.calculateImpactResistance',{
    Actor=Actor,Armor=types.Armor,Player=Player,NPC=NPC,I=interfaces,cfg=balance.combat.impact,number=number,clamp=clamp,
    armorWeightModel={getItemBreakdown=function()error('fixture has no body armor')end}})
for _,role in ipairs({Player,NPC})do
    actor.type=role
    for _,profile in ipairs({{14,.1},{30,.15},{34,.1},{55,.15},{56,.25}})do
     for _,count in ipairs({1,2})do
        wear(profile[1],count==2 and profile[1]or nil)
        local result=impact(actor);near(result.externalResistance,profile[2]*count);near(result.resistance,profile[2]*count);near(result.forceMultiplier,1-profile[2]*count)
        actor.effects[defs.impactResistance.id]=actor.effects[defs.impactResistance.id]+80
        result=impact(actor);near(result.resistance,.75);near(result.forceMultiplier,.25)
     end
    end
    wear();near(impact(actor).externalResistance,0);near(impact(actor).resistance,0)
end
report('PASS: Wisdom/NightEye/Akatosh10/20 matching schools only via ordinary/channel/UI owners and80% cap; Transfiguring/Akatosh10/20 shared weapon quote/perks/minimum95%cap; Shadowweave10/Wind15 one/two-copy common75% Impact cap for Player/NPC/removal')

-- Third-batch utility, Septim and artifact bonuses keep their original owners.
actor.type=Player
wear(22);near(actor.effects.light,20);wear(22,22);near(actor.effects.light,40)
wear();near(actor.effects.light or 0,0)
wear(24);near(expertise(),10);near(precision(session),baseStrain*.8)
wear(24,24);near(expertise(),20);near(precision(session),baseStrain*.6)
wear();near(expertise(),0);near(precision(session),baseStrain)
for _,role in ipairs({Player,NPC})do
    actor.type=role
    for _,copies in ipairs({1,2})do
        wear(29,copies==2 and 29 or nil)
        for _,rest in ipairs({1,2})do
            restMultiplier=rest;local result=magicka.interface.getBreakdown()
            near(result.externalBonusPercent,50*copies)
            near(result.finalPercentPerSecond,balance.magickaRegen.basePercentMaxMagickaPerSecond*(1+.5*copies)*(role==Player and rest or 1))
        end
    end
    wear();near(magicka.interface.getBreakdown().externalBonusPercent,0)
end
Actor.EQUIPMENT_SLOT.CarriedLeft=9;Actor.EQUIPMENT_SLOT.CarriedRight=10
types.Armor.objectIsInstance=Armor.objectIsInstance
local armorState=dofile('scripts/Requiem/mage_armor_state.lua')
local ordinaryArmor=compile(between(combatSource,'local function getArmorRating(actor)','local function getRequiemDefenseDisplayStats')..'\nreturn getArmorRating',{
    Actor=Actor,NPC=NPC,Creature=Creature,Armor=types.Armor,self=actor,pure=pure,core={magic={EFFECT_TYPE={Shield='shield'}}},
    baseCombat={getArmorRating=function()return 0 end},ARMOR_RATING_SLOTS=armorState.slots,I={Combat={getEffectiveArmorRating=function(item)return item.rating or 0 end}},
    mageArmorRuntime={getRating=function()return 0 end},require=function(name)assert(name=='scripts.Requiem.mage_armor_state');return armorState end})
local silver=false
local speech=compile(between(read('scripts/Requiem/speechcraft.lua'),'local function effectiveDialogueSpeech','local function playerCombatThreat')..'\nreturn effectiveDialogueSpeech',{
    self=actor,balance=balance,cfg=balance.speechcraft,pureBonuses=pure,number=number,clamp=clamp,
    playerSkill=function(id)assert(id=='speechcraft');return 30 end,speechcraftPerks=function()return{silverTongue=silver}end})
for _,role in ipairs({Player,NPC})do
 actor.type=role
 for _,copies in ipairs({1,2})do
    wear(26,copies==2 and 26 or nil);actor.equipment={}
    near(ordinaryArmor(actor),10*copies)
    for kind=0,8 do near(damage.melee(actor,kind),1+.1*copies)end;near(damage.ranged(actor),1)
    for _,owned in ipairs({false,true})do silver=owned;near(select(5,speech()),10*copies)end
    -- Native CLOT/robe/torch are eligible; every actual ARMO piece, including
    -- a zero-rated physical shield, disqualifies the unarmored component.
    actor.equipment={[Actor.EQUIPMENT_SLOT.Cuirass]={clothing=true},[Actor.EQUIPMENT_SLOT.CarriedLeft]={torch=true}}
    near(ordinaryArmor(actor),10*copies)
    actor.effects.shield=7;near(ordinaryArmor(actor),10*copies+7)
    for _,entry in ipairs(armorState.slots)do
        actor.equipment={[entry.slot]={armor=true,rating=0}};near(ordinaryArmor(actor),7)
        actor.equipment={[entry.slot]={armor=true,rating=100}};near(ordinaryArmor(actor),7+100*entry.weight)
    end
    actor.equipment={};near(ordinaryArmor(actor),10*copies+7)
    wear();near(ordinaryArmor(actor),0);near(damage.melee(actor,0),1);near(select(5,speech()),0)
 end
end

-- Run the actual resistance owner, including its MR->Fire/Frost/Shock bridge,
-- ordinary weakness/cap corrections and repeated refresh/removal accounting.
local EFFECT={ResistCommonDisease='resistcommondisease',ResistBlightDisease='resistblightdisease',ResistPoison='resistpoison',ResistMagicka='resistmagicka',
    ResistFire='resistfire',ResistFrost='resistfrost',ResistShock='resistshock',SpellAbsorption='spellabsorption',
    WeaknessToCommonDisease='weaknesstocommondisease',WeaknessToBlightDisease='weaknesstoblightdisease',WeaknessToPoison='weaknesstopoison',WeaknessToMagicka='weaknesstomagicka',
    WeaknessToFire='weaknesstofire',WeaknessToFrost='weaknesstofrost',WeaknessToShock='weaknesstoshock'}
local owned={}
local applyResistances=compile(between(attrSource,'local function rawPositiveEffectMagnitude','local function combineReductionPercent')..'\n'
    ..between(attrSource,'local function applyResistances','local function suppressNativeReflect')..'\nreturn applyResistances',{
    self=actor,pure=pure,derived=derived,number=number,clamp=clamp,applied=owned,EFFECT=EFFECT,
    cfg=balance.derivedAttributes,capCfg=balance.characterSheet.caps,
    effectMagnitude=function(id)return actor.effects[id]or 0 end,positiveEffectMagnitude=function(id)return math.max(0,actor.effects[id]or 0)end,
    modifyEffectTo=function(key,id,value)actor.effects[id]=(actor.effects[id]or 0)+value-(owned[key]or 0);owned[key]=value end,
    buildDamageTakenSnapshot=function()return{effective={}}end})
for _,role in ipairs({Player,NPC})do
 actor.type=role
for _,index in ipairs({27,28,31,39,40,41,42,43,44,50,54,55,60,69,70,74,75,76,77,78,80,99,110})do
  for _,copies in ipairs({1,2})do
   for _,weakness in ipairs({0,35})do
    wear(index,copies==2 and index or nil);for key in pairs(owned)do owned[key]=nil end
    for _,name in ipairs({'fire','frost','shock','poison','magicka'})do actor.effects['weaknessto'..name]=(actor.effects['weaknessto'..name]or 0)+weakness end
    local _,_,_,_,defenses=applyResistances(30,30,{})
    local expected=index==27 and{fire=30*copies,frost=30*copies,shock=30*copies,poison=0,magic=0}
        or index==28 and{fire=20*copies,frost=20*copies,shock=40*copies,poison=20*copies,magic=20*copies}
        or index==31 and{fire=20*copies,frost=20*copies,shock=20*copies,poison=0,magic=20*copies}
        or index==39 and{fire=15*copies,frost=15*copies,shock=15*copies,poison=0,magic=15*copies}
        or index==40 and{fire=30*copies,frost=0,shock=0,poison=0,magic=0}
        or index==41 and{fire=30*copies,frost=10*copies,shock=10*copies,poison=0,magic=10*copies}
        or index==42 and{fire=20*copies,frost=20*copies,shock=20*copies,poison=0,magic=0}
        or index==43 and{fire=0,frost=0,shock=20*copies,poison=0,magic=0}
        or index==44 and{fire=0,frost=0,shock=0,poison=0,magic=-10*copies}
        or index==50 and{fire=15*copies,frost=15*copies,shock=15*copies,poison=0,magic=15*copies}
        or index==54 and{fire=0,frost=0,shock=0,poison=50*copies,magic=0}
        or index==55 and{fire=15*copies,frost=15*copies,shock=15*copies,poison=0,magic=15*copies}
        or index==60 and{fire=15*copies,frost=0,shock=0,poison=0,magic=0}
        or index==69 and{fire=0,frost=0,shock=0,poison=20*copies,magic=0}
        or index==70 and{fire=10*copies,frost=10*copies,shock=10*copies,poison=0,magic=0}
        or index==74 and{fire=20*copies,frost=0,shock=0,poison=0,magic=0}
        or index==75 and{fire=0,frost=15*copies,shock=0,poison=0,magic=0}
        or index==76 and{fire=0,frost=20*copies,shock=0,poison=0,magic=0}
        or index==77 and{fire=0,frost=0,shock=15*copies,poison=0,magic=0}
        or index==78 and{fire=0,frost=0,shock=20*copies,poison=0,magic=0}
        or index==80 and{fire=-10*copies,frost=0,shock=0,poison=0,magic=0}
        or index==110 and{fire=25*copies,frost=25*copies,shock=25*copies,poison=75*copies,magic=25*copies}
        or{fire=10*copies,frost=10*copies,shock=10*copies,poison=0,magic=10*copies}
    for key,value in pairs(expected)do near(defenses[key].effective,math.min(value-weakness,key=='poison'and 100 or 90))end
    local _,_,_,_,repeated=applyResistances(30,30,{})
    for key,value in pairs(expected)do near(repeated[key].effective,math.min(value-weakness,key=='poison'and 100 or 90))end
    near(defenses.spellAbsorption.effective,index==50 and 15*copies or 0)
    near(actor.effects.spellabsorption or 0,index==50 and 15*copies or 0)
    -- Overcap sources remain useful against Weakness; ordinary limits stay.
    for _,name in ipairs({'fire','frost','shock','poison','magicka'})do actor.effects['resist'..name]=(actor.effects['resist'..name]or 0)+200 end
    local _,_,_,_,capped=applyResistances(30,30,{})
    for _,key in ipairs({'fire','frost','shock'})do near(capped[key].effective,balance.characterSheet.caps.elementalResistancePercent)end
    near(capped.magic.effective,balance.characterSheet.caps.magicResistancePercent);near(capped.poison.effective,balance.characterSheet.caps.poisonResistancePercent)
    wear();for key,value in pairs(owned)do local id=EFFECT[({magicFire='ResistFire',magicFrost='ResistFrost',magicShock='ResistShock',magic='ResistMagicka',poison='ResistPoison',
        diseaseCommon='ResistCommonDisease',diseaseBlight='ResistBlightDisease',capMagic='ResistMagicka',capFire='ResistFire',capFrost='ResistFrost',capShock='ResistShock',capPoison='ResistPoison',
        capDiseaseCommon='ResistCommonDisease',capDiseaseBlight='ResistBlightDisease',postMagic='ResistMagicka',postFire='ResistFire',postFrost='ResistFrost',postShock='ResistShock',postPoison='ResistPoison',spellAbsorptionOwned='SpellAbsorption'})[key]]
        if id then actor.effects[id]=(actor.effects[id]or 0)+value end end
    local _,_,_,_,removed=applyResistances(30,30,{})
    for _,key in ipairs({'fire','frost','shock','poison','magic'})do near(removed[key].effective,0)end
    near(removed.spellAbsorption.effective,0);near(actor.effects.spellabsorption or 0,0)
   end
  end
 end
end
report('PASS: Light20Self, Caius Precision20/Expertise10; Mentor50MP/regen50 with native two-copy/current/removal/rest owners; Septim melee10/Speech10 and unarmoredAR10 rejects all physicalARMO slots/zeroARshield, preserves CLOT/torch/nativeShield; Denstagmer30/Phynaster20/WarlockMR20 realMR bridge/caps/weakness/repeat/removal PlayerNPC')

-- Fourth-batch Armor is ordinary native Shield, including while actual armor
-- or a physical shield is worn. It does not use Septim's unarmored gate.
for _,role in ipairs({Player,NPC})do
 actor.type=role
for _,profile in ipairs({{39,15},{40,5},{42,20},{56,10}})do
  for _,copies in ipairs({1,2})do
   wear(profile[1],copies==2 and profile[1]or nil)
   near(ordinaryArmor(actor),profile[2]*copies)
   for _,slot in ipairs({Actor.EQUIPMENT_SLOT.Cuirass,Actor.EQUIPMENT_SLOT.CarriedLeft})do
    actor.equipment[slot]={armor=true,rating=100}
    local weight
    for _,entry in ipairs(armorState.slots)do if entry.slot==slot then weight=entry.weight end end
    near(ordinaryArmor(actor),profile[2]*copies+100*assert(weight))
    actor.equipment[slot]=nil
   end
   wear();near(ordinaryArmor(actor),0)
  end
 end
 wear(39,40);near(ordinaryArmor(actor),20);wear();near(ordinaryArmor(actor),0)
end
-- Azura uses the real percentage Stamina regen owner. Player rest multiplies
-- it; NPC regen has no player-rest multiplier. A regen penalty still applies.
local fatigueSnapshot=compile(between(attrSource,'local function getFatigueRegenCap','local function applyFatigueRegenCorrection')..'\nreturn fatigueRegenSnapshot',{
 Actor=Actor,self=actor,Player=Player,I=interfaces,derived=derived,balance=balance,number=number,
 core={getGMST=function(id)return id=='fFatigueReturnBase'and 2.5 or .02 end}})
interfaces.RequiemLeveling={getResourceBreakdown=function()return{fatigue={startingBase=100}}end}
for _,role in ipairs({Player,NPC})do
 actor.type=role
 for _,rest in ipairs({1,2})do
  restMultiplier=rest;wear();local baseline=fatigueSnapshot(30,pure.get(actor))
  for _,profile in ipairs({{37,50},{64,25},{65,25},{97,25}})do
   for _,copies in ipairs({1,2})do
    wear(profile[1],copies==2 and profile[1]or nil)
    local actual=fatigueSnapshot(30,pure.get(actor));near(actual.bonusPercent,profile[2]*copies)
    near(actual.pointsPerSecond,baseline.pointsPerSecond*(1+profile[2]*copies/100))
    near(actual.resourceMultiplier,role==Player and rest or 1)
    near(pure.get(actor).staminaCostReductionPercent,0)
    actor.effects[defs.fatigueRegenerationPenalty.id]=100
    near(fatigueSnapshot(30,pure.get(actor)).pointsPerSecond,0)
   end
  end
  wear();near(fatigueSnapshot(30,pure.get(actor)).pointsPerSecond,baseline.pointsPerSecond)
 end
end
interfaces.RequiemLeveling=nil;actor.type=Player;restMultiplier=1;wear()
report('PASS: fourth-batch Keley10/Hortator50 maximum owners, Mother0.05%HPs, Nervion25 mixed undead timers, Witch10 school-only80cap, Azura25MP/50Stamina regen and rest/penalty/removal, Hortator10IR75cap, Marara15/Fathasa5 native Shield through worn armor+shield; native MR15/Fire30 bridge/caps; authentic scripts preserve learning guards')

-- Fifth-batch curse/security/defense/weapon effects use those same owners.
-- Positive sources compose normally; a drawback changes only its named stat.
local pickRules=require('scripts.Requiem.pickpocket_rules')
actor.type=Player
for _,copies in ipairs({1,2})do
 wear(46,copies==2 and 46 or nil);near(expertise(),10*copies)
 near(precision(session),baseStrain)
 for tier=1,3 do
  local base=pickRules.baseRequirement(tier)
  near(pickRules.requiredSkill(tier,1,expertise()),base)
  near(pickRules.requiredSkill(tier,100,expertise()),base)
  assert(pickRules.requiredPerkId(tier)~=''and pickRules.perkTier({})==0)
 end
 actor.effects[defs.pickpocketExpertise.id]=nil
 near(expertise(),0);near(pure.effectMagnitude(actor,'visualDetectionReduction'),20*copies)
end
wear();near(expertise(),0)
for _,copies in ipairs({1,2})do
 wear(96,copies==2 and 96 or nil);near(expertise(),5*copies)
 near(precision(session),baseStrain)
 for tier=1,3 do
  local base=pickRules.baseRequirement(tier)
  near(pickRules.requiredSkill(tier,1,expertise()),base)
  near(pickRules.requiredSkill(tier,100,expertise()),base+(copies==1 and 5 or 0))
  assert(pickRules.requiredPerkId(tier)~=''and pickRules.perkTier({})==0)
 end
 near(actor.effects.fortifyskill or 0,0);near(actor.effects.fortifyattribute or 0,0)
end
wear();near(expertise(),0)
for _,copies in ipairs({1,2})do
 wear(44,copies==2 and 44 or nil)
 for _,ownedPerk in ipairs({false,true})do
  silver=ownedPerk
  local total,raw,skill,perk,bonus=speech()
  near(raw,30);near(skill,ownedPerk and 30 or 0);near(bonus,25*copies)
  near(total,skill+perk+bonus)
 end
 near(pure.effectMagnitude(actor,'magickaRegeneration'),0)
 near(pure.get(actor).spellPreparationPenaltyPercent,0)
end
wear();near(select(5,speech()),0)
do
 local barter=compile(between(read('scripts/Requiem/economy_barter_probe.lua'),'local function fortifyBarterPercent','local function tradeFactor')
    ..'\nreturn fortifyBarterPercent',{self=actor,pureBonuses=pure,tradeCfg=balance.economy.trade,number=number,clamp=clamp})
 for _,copies in ipairs({1,2})do
  wear(111,copies==2 and 111 or nil)
  for _,ownedPerk in ipairs({false,true})do
   silver=ownedPerk;local total,raw,skill,perk,bonus=speech()
   near(raw,30);near(bonus,15*copies);near(total,skill+perk+bonus)
  end
  near(barter(),10*copies);near(actor.effects.charm or 0,0)
 end
 wear();near(barter(),0);near(select(5,speech()),0)
end

for _,role in ipairs({Player,NPC})do
 actor.type=role
 for _,profile in ipairs({{47,15},{48,5}})do
  for _,copies in ipairs({1,2})do
   wear(profile[1],copies==2 and profile[1]or nil)
   for kind=0,8 do near(damage.melee(actor,kind),kind>=3 and kind<=5 and 1+profile[2]*copies/100 or 1)end
   near(damage.ranged(actor),1);near(damage.unarmed(actor),0)
   actor.effects[defs.allMeleeDamage.id]=10
   for kind=0,8 do near(damage.melee(actor,kind),1.1+(kind>=3 and kind<=5 and profile[2]*copies/100 or 0))end
   near(damage.ranged(actor),1);near(damage.unarmed(actor),0)
  end
 end
 wear(47,48)
 for kind=0,8 do near(damage.melee(actor,kind),kind>=3 and kind<=5 and 1.2 or 1)end
 wear();near(damage.melee(actor,W.BluntOneHand),1)
end

local fatigueOwner=compile(between(attrSource,'local function getFatigueRegenCap','local function printSpellCostCapabilityStatus')
 ..'\nreturn {snapshot=fatigueRegenSnapshot,apply=applyFatigueRegenCorrection}',{
 Actor=Actor,self=actor,Player=Player,I=interfaces,derived=derived,balance=balance,number=number,EPSILON=1e-7,
 nativeKnockout={isActive=function()return false end},core={getGMST=function(id)return id=='fFatigueReturnBase'and 2.5 or .02 end}})
interfaces.RequiemLeveling={getResourceBreakdown=function()return{fatigue={startingBase=100}}end}
resources.health.current=60;resources.fatigue.base=100;resources.fatigue.modifier=0
for _,role in ipairs({Player,NPC})do
 actor.type=role
 for _,rest in ipairs({1,2})do
  restMultiplier=rest
  for _,copies in ipairs({1,2})do
   wear(45,copies==2 and 45 or nil)
   near(pure.get(actor).movementSpeedPercent,5*copies)
   for _,id in ipairs({'damagehealth','drainfatigue','damagefatigue','fortifyskill','fortifyattribute'})do near(actor.effects[id]or 0,0)end
   actor.effects[defs.fatigueRegeneration.id]=50
   actor.effects.restorefatigue=7
   local penalized=fatigueOwner.snapshot(30,pure.get(actor))
   near(penalized.penaltyPercent,25*copies);near(penalized.penaltyMultiplier,1-.25*copies)
   near(penalized.bonusPercent,50);near(penalized.resourceMultiplier,role==Player and rest or 1)
   actor.effects[defs.fatigueRegenerationPenalty.id]=nil
   local unpenalized=fatigueOwner.snapshot(30,pure.get(actor))
   near(penalized.pointsPerSecond,unpenalized.pointsPerSecond*(1-.25*copies))
   actor.effects[defs.fatigueRegenerationPenalty.id]=25*copies
   local nativeRate=2.5+.02*30
   resources.fatigue.current=40+nativeRate+7
   local native,target,correction=fatigueOwner.apply(30,pure.get(actor),1)
   near(native,nativeRate);near(target,penalized.pointsPerSecond);near(correction,target-native)
   near(resources.fatigue.current,40+7+target);near(resources.health.current,60)
   actor.effects[defs.fatigueRegenerationPenalty.id]=nil
   near(fatigueOwner.snapshot(30,pure.get(actor)).pointsPerSecond,unpenalized.pointsPerSecond)
   near(pure.effectMagnitude(actor,'movementSpeed'),5*copies)
  end
  wear();near(fatigueOwner.snapshot(30,pure.get(actor)).penaltyPercent,0)
 end
end
interfaces.RequiemLeveling=nil;restMultiplier=1;actor.type=Player;wear()

-- Keep the real native corrections when replacing/removing a ring source.
-- The one pooled absorption writer must not feed its own output back as input.
local nativeCorrectionIds={magicFire='resistfire',magicFrost='resistfrost',magicShock='resistshock',magic='resistmagicka',poison='resistpoison',
 diseaseCommon='resistcommondisease',diseaseBlight='resistblightdisease',capMagic='resistmagicka',capFire='resistfire',capFrost='resistfrost',capShock='resistshock',
 capPoison='resistpoison',capDiseaseCommon='resistcommondisease',capDiseaseBlight='resistblightdisease',postMagic='resistmagicka',postFire='resistfire',
 postFrost='resistfrost',postShock='resistshock',postPoison='resistpoison',spellAbsorptionOwned='spellabsorption'}
local function resistanceWear(a,b,foreignAbsorption)
 wear(a,b)
 if foreignAbsorption then actor.effects[defs.spellAbsorption.id]=(actor.effects[defs.spellAbsorption.id]or 0)+foreignAbsorption end
 for key,value in pairs(owned)do local id=nativeCorrectionIds[key];if id then actor.effects[id]=(actor.effects[id]or 0)+value end end
end
for _,role in ipairs({Player,NPC})do
 actor.type=role
 for _,copies in ipairs({1,2})do
  resistanceWear(50,copies==2 and 50 or nil,60)
  local expectedAbsorption=copies==1 and 75 or 80
  for _=1,2 do
   local _,_,_,_,defenses=applyResistances(30,30,{})
   near(defenses.spellAbsorption.raw,60+15*copies);near(defenses.spellAbsorption.effective,expectedAbsorption)
   near(actor.effects.spellabsorption,expectedAbsorption)
   near(defenses.magic.effective,15*copies)
   for _,element in ipairs({'fire','frost','shock'})do near(defenses[element].effective,15*copies)end
  end
  resistanceWear(50,nil,60);local _,_,_,_,single=applyResistances(30,30,{})
  near(single.spellAbsorption.effective,75);near(single.magic.effective,15)
  resistanceWear(nil,nil,60);local _,_,_,_,foreign=applyResistances(30,30,{})
  near(foreign.spellAbsorption.effective,60);near(foreign.magic.effective,0)
  resistanceWear();local _,_,_,_,removed=applyResistances(30,30,{})
  near(removed.spellAbsorption.effective,0);near(actor.effects.spellabsorption,0)
 end
 -- Weakness reduces current ordinary MR once, without changing raw attributes
 -- or the three independent elemental sources supplied by the existing bridge.
 resistanceWear(44,50);local _,_,_,_,mixed=applyResistances(30,30,{})
 near(mixed.magic.effective,5);near(mixed.fire.effective,15)
 applyResistances(30,30,{});near(actor.effects.weaknesstomagicka,10)
 resistanceWear(50);local _,_,_,_,uncursed=applyResistances(30,30,{})
 near(uncursed.magic.effective,15);near(uncursed.spellAbsorption.effective,15)
 resistanceWear();applyResistances(30,30,{})
end
actor.type=Player;wear()
report('PASS: fifth-batch loaded BloodHP50 and SoulMP50 owned maxima; HeartAR20 while armored; Fire/Shock20 and MR10/15 weaknesses/caps/bridge; Signet Speech25 raw/perk isolation, school-only Illusion20 and native Weakness10 without attribute drift; Murdrum Expertise10 only offsets target penalty; Foe15/5 affects only three blunt families with additive mixed/all-melee/removal; Nuccius speed5 and final Fatigue penalty25 preserve rest/positive/flat restoration and cause no HP loss; Equity15 pooled once with foreign60/common80cap, two-copy/removal and no native Reflect')

-- Wildfire is an ordinary wearer weakness, not a native attribute curse or
-- extra outgoing damage packet. Opposing Fire resistance and the MR bridge
-- remain separate positive sources in the existing correction owner.
do
 local resolver=require('scripts.Requiem.elemental_hit_resolver')
 local function incomingFire()
  return resolver.resolve(100,0,actor.effects.resistfire or 0,actor.effects.weaknesstofire or 0,0,0,nil,false).health
 end
 for _,role in ipairs({Player,NPC})do
  actor.type=role
  for _,copies in ipairs({1,2})do
   resistanceWear(80,copies==2 and 80 or nil)
   for _=1,2 do
    local _,_,_,_,defenses=applyResistances(30,30,{})
    near(defenses.fire.effective,-10*copies);near(incomingFire(),100+10*copies)
    near(defenses.frost.effective,0);near(defenses.shock.effective,0);near(defenses.magic.effective,0)
    near(actor.effects.weaknesstofire,10*copies)
   end
  end
  resistanceWear(74,80);local _,_,_,_,opposed=applyResistances(30,30,{})
  near(opposed.fire.effective,10);near(incomingFire(),90)
  resistanceWear(80);actor.effects.resistmagicka=20
  local _,_,_,_,bridged=applyResistances(30,30,{})
  near(bridged.magic.effective,20);near(bridged.fire.effective,10)
  near(bridged.frost.effective,20);near(bridged.shock.effective,20)
  near(actor.effects.weaknesstofire,10);near(incomingFire(),90)
  resistanceWear();local _,_,_,_,removed=applyResistances(30,30,{})
  near(removed.fire.effective,0);near(incomingFire(),100)
 end
 actor.type=Player;wear()
end

-- Defensive bolt rings are ordinary elemental resistance, including against
-- owned spell packets. Exercise the actual correction writer repeatedly so
-- the shared MR contribution cannot feed back or be counted a second time.
do
 local resolver=require('scripts.Requiem.elemental_hit_resolver')
 for _,role in ipairs({Player,NPC})do
  actor.type=role
  for _,profile in ipairs({{81,'fire',5},{82,'fire',10},{83,'fire',15},{84,'frost',5},{85,'frost',10},
   {86,'frost',15},{87,'shock',5},{88,'shock',10},{89,'shock',15},{90,'shock',15},
   {106,'fire',15},{107,'frost',15},{108,'shock',15}})do
   for _,copies in ipairs({1,2})do
    for _,foreignMR in ipairs({0,20,200})do
     for _,weakness in ipairs({0,35})do
      resistanceWear(profile[1],copies==2 and profile[1]or nil)
      actor.effects.resistmagicka=(actor.effects.resistmagicka or 0)+foreignMR
      for _,element in ipairs({'fire','frost','shock'})do actor.effects['weaknessto'..element]=weakness end
      for _=1,2 do
       local _,_,_,_,defenses=applyResistances(30,30,{})
       near(defenses.magic.effective,math.min(foreignMR,90))
       near(defenses.poison.effective,0);near(defenses.spellAbsorption.effective,0)
       for _,element in ipairs({'fire','frost','shock'})do
        local expectedResistance=math.min(90,foreignMR+(profile[2]==element and profile[3]*copies or 0)-weakness)
        near(defenses[element].effective,expectedResistance)
        local hit=resolver.resolve(100,0,actor.effects['resist'..element]or 0,actor.effects['weaknessto'..element]or 0,0,0,nil,false)
        near(hit.health,100*(1-expectedResistance/100))
       end
      end
     end
    end
   end
  end
  resistanceWear(99,81)
  for _=1,2 do
   local _,_,_,_,sphere=applyResistances(30,30,{})
   near(sphere.magic.effective,10);near(sphere.fire.effective,15)
   near(sphere.frost.effective,10);near(sphere.shock.effective,10)
  end
  resistanceWear(nil,81);local _,_,_,_,sphereRemoved=applyResistances(30,30,{})
  near(sphereRemoved.magic.effective,0);near(sphereRemoved.fire.effective,5)
  near(sphereRemoved.frost.effective,0);near(sphereRemoved.shock.effective,0)
  resistanceWear(81,86);local _,_,_,_,mixed=applyResistances(30,30,{})
  near(mixed.fire.effective,5);near(mixed.frost.effective,15);near(mixed.shock.effective,0)
  resistanceWear(nil,86);local _,_,_,_,single=applyResistances(30,30,{})
  near(single.fire.effective,0);near(single.frost.effective,15)
  resistanceWear();local _,_,_,_,removed=applyResistances(30,30,{})
  for _,element in ipairs({'fire','frost','shock'})do near(removed[element].effective,0)end
 end

 -- Load the current saved owned modifier into a fresh copy of the real
 -- resource owner. Native maximum/current already contain the prior bonus;
 -- refreshing after load must preserve both and removal must subtract once.
 local function resourceOwner()
  return compile(between(attrSource,'local function applyMaximumResourceBonus','local function applyCarryReplacement')
   ..'\n'..between(attrSource,'local function onSave()','\nreturn {\n    interfaceName')
   ..'\nreturn{apply=applyPureMaximumResources,save=onSave,load=onLoad}',{
   Actor=Actor,self=actor,ownedResourceModifier={health=0,magicka=0,fatigue=0},ownedAttributeModifier={},applied={},
   EPSILON=1e-7,number=number,nativeKnockout={isActive=function()return false end,snapshot=function()return{offset=0}end}})
 end
 for _,role in ipairs({Player,NPC})do
  actor.type=role
  for _,profile in ipairs({{90,'magicka',5,40,25},{98,'health',7,60,15},{112,'magicka',5,40,75}})do
   for _,copies in ipairs({1,2})do
    local resource=resources[profile[2]];resource.modifier=profile[3];resource.current=profile[4]
    local owner=resourceOwner();wear(profile[1],copies==2 and profile[1]or nil)
    near(owner.apply(pure.get(actor))[profile[2]],100+profile[3]+profile[5]*copies)
    near(resource.current,profile[4]+profile[5]*copies)
    resource.current=resource.current-5
    local saved=copy(owner.save());local loaded=resourceOwner();loaded.load(saved)
    near(loaded.apply(pure.get(actor))[profile[2]],100+profile[3]+profile[5]*copies)
    near(resource.current,profile[4]-5+profile[5]*copies)
    loaded.apply(pure.get(actor));near(resource.current,profile[4]-5+profile[5]*copies)
    wear();near(loaded.apply(pure.get(actor))[profile[2]],100+profile[3]);near(resource.current,profile[4]-5)
   end
  end
  for _,startingHP in ipairs({1,0})do
   resources.health.modifier=7;resources.health.current=60
   local owner=resourceOwner();wear(98);owner.apply(pure.get(actor));resources.health.current=startingHP
   wear();near(owner.apply(pure.get(actor)).health,107);near(resources.health.current,startingHP)
   wear(98);owner.apply(pure.get(actor));near(resources.health.current,startingHP==0 and 0 or 16)
   wear();owner.apply(pure.get(actor))
  end
 end
 resources.health.modifier=7;resources.health.current=60
 resources.magicka.modifier=5;resources.magicka.current=40;actor.type=Player;wear()
end

-- Poison and the two disease resistances have separate native100% caps.
-- MR contributes only to the ordinary elemental bridge, never to these three.
do
 for _,role in ipairs({Player,NPC})do
  actor.type=role
  for _,profile in ipairs({{101,5,0,0},{102,10,0,0},{103,15,0,0},{104,20,25,0},{105,25,0,25}})do
   for _,copies in ipairs({1,2})do
    for _,weakness in ipairs({0,35})do
     for _,foreign in ipairs({0,200})do
      for _,foreignMR in ipairs({0,20})do
       resistanceWear(profile[1],copies==2 and profile[1]or nil)
       actor.effects.resistmagicka=(actor.effects.resistmagicka or 0)+foreignMR
       for _,name in ipairs({'poison','commondisease','blightdisease'})do
        actor.effects['resist'..name]=(actor.effects['resist'..name]or 0)+foreign
        actor.effects['weaknessto'..name]=weakness
       end
       for _=1,2 do
        local _,_,_,_,defenses=applyResistances(30,30,{})
        near(defenses.poison.effective,math.min(100,profile[2]*copies+foreign-weakness))
        near(defenses.diseaseCommon.effective,math.min(100,profile[3]*copies+foreign-weakness))
        near(defenses.diseaseBlight.effective,math.min(100,profile[4]*copies+foreign-weakness))
        near(defenses.magic.effective,foreignMR)
        for _,element in ipairs({'fire','frost','shock'})do near(defenses[element].effective,foreignMR)end
        for _,id in ipairs({'resistcorprusdisease','curecommondisease','cureblightdisease','curecorprusdisease'})do near(actor.effects[id]or 0,0)end
       end
      end
     end
    end
   end
  end
  resistanceWear(104,105);local _,_,_,_,mixed=applyResistances(30,30,{})
  near(mixed.poison.effective,45);near(mixed.diseaseCommon.effective,25);near(mixed.diseaseBlight.effective,25)
  resistanceWear(nil,105);local _,_,_,_,single=applyResistances(30,30,{})
  near(single.poison.effective,25);near(single.diseaseCommon.effective,0);near(single.diseaseBlight.effective,25)
  resistanceWear();local _,_,_,_,removed=applyResistances(30,30,{})
  near(removed.poison.effective,0);near(removed.diseaseCommon.effective,0);near(removed.diseaseBlight.effective,0)
 end
 actor.type=Player;wear()
end

do
 -- These two profiles use separate Strength-weapon and Agility-Short-Blade
 -- owners. Unlike allMeleeDamage they must not multiply the H2H reference.
 local unarmed=compile(between(combatSource,'local function getHandToHandDamageForCharge','local function normalizeHumanUnarmedDamage')
  ..'\nreturn getHandToHandDamageForCharge',{pure=pure,clamp=clamp,getWeaponSkillValue=function()return 10 end,
  UNARMED_REFERENCE_SKILL_EQUIVALENT=assert(tonumber(balance.combat.handToHand.referenceSkillEquivalent)),
  core={getGMST=function(id)return id=='fMinHandToHandMult'and .1 or .5 end},
  require=function(name)assert(name=='scripts.Requiem.explicit_skill_effects');return{attackDamageMultiplier=function()return 1 end}end})
 for _,role in ipairs({Player,NPC})do
  actor.type=role;wear();local baseline=unarmed(actor,1)
  for _,profile in ipairs({{58,5},{59,10}})do
   for _,copies in ipairs({1,2})do
    wear(profile[1],copies==2 and profile[1]or nil)
    for kind=0,8 do near(damage.melee(actor,kind),1+profile[2]*copies/100)end
    near(damage.ranged(actor),1);near(damage.unarmed(actor),0);near(unarmed(actor,1),baseline)
    near(pure.effectMagnitude(actor,'allMeleeDamage'),0)
    actor.effects[defs.meleeDamage.id]=nil
    near(damage.melee(actor,W.ShortBladeOneHand),1+profile[2]*copies/100)
    for kind=1,8 do near(damage.melee(actor,kind),1)end
   end
  end
  wear(58,59);for kind=0,8 do near(damage.melee(actor,kind),1.15)end
  near(unarmed(actor,1),baseline);wear();near(damage.melee(actor,0),1);near(unarmed(actor,1),baseline)
 end

 -- Seventh-batch fists enter the actual Normal/Power normalizer as flat
 -- Health additions from either native H2H resource input, before target defenses.
 local classify=compile(between(combatSource,'local attackModeCfg = balance.combat.attackModes','local function getActorAttribute')
  ..'\nreturn classifyMeleeAttack',{balance=balance,clamp=clamp})
 NPC.isWerewolf=function()return false end
 local normalizeEnv={NPC=NPC,I={Combat={ATTACK_SOURCE_TYPES={Melee='melee'}}},pure=pure,clamp=clamp,
  getHandToHandFlatBonus=damage.unarmed,getHandToHandDamageForCharge=unarmed,
  rescuedAttacks={},glancingAttacks={},DEBUG_LOGGING=false,classifyMeleeAttack=classify}
 normalizeEnv.UNARMED_HEALTH_DAMAGE_SCALE=assert(tonumber(balance.combat.handToHand.healthDamageScale))
 normalizeEnv.UNARMED_FATIGUE_DAMAGE_SCALE=assert(tonumber(combatSource:match('local UNARMED_FATIGUE_DAMAGE_SCALE = ([%d%.]+)')))
 local normalize=compile(between(combatSource,'local function isHumanUnarmedAttack','local function getHandToHandDamageForCharge')
  ..'\n'..between(combatSource,'local function normalizeHumanUnarmedDamage','local function convertFailedUnarmedAttack')
  ..'\nreturn normalizeHumanUnarmedDamage',normalizeEnv)
 local armorEnv={self=actor,I={Combat={getArmorRating=ordinaryArmor}},clamp=clamp,currentAttack={},
  DAMAGE_REDUCTION_PER_AR=balance.combat.armorRating.damageReductionPerAR,
  MAX_DAMAGE_REDUCTION=balance.characterSheet.caps.physicalDamageReductionPercent/100,
  buildPenetrationInfo=function()return{finalPen=0}end,logArmorHit=function()end,
  mageArmorRuntime={specialPhysicalReduction=function()return 0,0,0 end},DEBUG_LOGGING=false}
 local defend=compile(between(combatSource,'local function adjustDamageForArmor','local function applyArmor')
  ..'\nreturn adjustDamageForArmor',armorEnv)
 local function punch(resource,power,weapon,source)
  local attack={attacker=actor,successful=true,strength=power and 1 or 0,sourceType=source or'melee',weapon=weapon,damage={[resource]=100}}
  normalize(attack)
  assert(not attack.requiemResolvedElemental and not attack.elementalProfile,'no separate elemental punch')
  if not weapon and (source==nil or source=='melee')then
   for key in pairs(attack.damage)do
    assert(key=='health'or key=='fatigue','human fists added an unrelated damage resource')
   end
   near(attack.damage.fatigue,0)
   assert(type(attack.damage.health)=='number'and attack.damage.health>0,'human fists must resolve as Health')
   return attack.damage.health
  end
  for key in pairs(attack.damage)do assert(key==resource,'excluded source changed its native resource')end
  return attack.damage[resource]
 end
 for _,role in ipairs({Player,NPC})do
  actor.type=role
  for _,profile in ipairs({{61,2},{62,4},{63,6},{64,5},{70,3},{106,3},{107,3},{108,3}})do
   for _,copies in ipairs({1,2})do
    for _,resource in ipairs({'health','fatigue'})do
     for _,power in ipairs({false,true})do
      wear();local baseline=punch(resource,power);near(baseline,punch('health',power))
      wear(profile[1],copies==2 and profile[1]or nil)
      local _,multiplier=classify(power and 1 or 0)
      local actual=punch(resource,power)
      near(actual,baseline+profile[2]*copies*multiplier)
      near(damage.unarmed(actor),profile[2]*copies)
      -- A weapon, projectile, spell or on-strike packet cannot borrow fists.
      near(punch(resource,power,{}),100)
      for _,source in ipairs({'ranged','magic','enchantment'})do near(punch(resource,power,nil,source),100)end
      for kind=0,8 do near(damage.melee(actor,kind),1)end;near(damage.ranged(actor),1)
      if resource=='health'then
       actor.effects.shield=40
       near(defend(actual,actor),(baseline+profile[2]*copies*multiplier)*.8)
       actor.effects.shield=1000
       near(defend(actual,actor),(baseline+profile[2]*copies*multiplier)*.2)
      end
     end
    end
   end
  end
  wear(61,63);near(damage.unarmed(actor),8)
  wear();near(damage.unarmed(actor),0)
  for _,resource in ipairs({'health','fatigue'})do
   for _,power in ipairs({false,true})do
    wear();local baseline=punch(resource,power);near(baseline,punch('health',power))
    wear(106,108);near(punch(resource,power),baseline+(power and 9 or 6))
    wear(108);near(punch(resource,power),baseline+(power and 4.5 or 3))
    wear();near(punch(resource,power),baseline)
   end
  end
  for _,copies in ipairs({1,2})do
   wear(69,copies==2 and 69 or nil)
   for kind=0,8 do near(damage.melee(actor,kind),kind==W.ShortBladeOneHand and 1+.1*copies or 1)end
   near(damage.unarmed(actor),0);near(damage.ranged(actor),1)
   near(pure.effectMagnitude(actor,'staminaCostReduction'),0)
  end
  wear();near(damage.melee(actor,W.ShortBladeOneHand),1)
 end

 -- Execute the combat AP resolver and its inventory tooltip against actual
 -- native-summed ring effects, all weapon families and each attack direction.
 local specs=require('scripts.Requiem.weapon_specializations')
 local apProfiles={}
 for _,spec in pairs(specs.all())do apProfiles[spec.weaponType]={name=spec.name,skill=spec.skill,subtype=spec.id}end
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
 local ap=compile(between(combatSource,'local function getExpertise(','local function getRangedExpertise')
  ..'\n'..between(combatSource,'local function getMeleeTooltipAP','local function getAmmoTooltipAP')
  ..'\n'..between(combatSource,'local function getMeleeArmorPenetrationMode','local function logFailedMeleeAttack_UNUSED')
  ..'\nreturn{hit=buildPenetrationInfo,tooltip=getMeleeTooltipAP}',apEnv)
 local function apItem(kind)
  local id='ring_ap_fixture_'..kind
  nativeRecords[id]={id=id,kind='weapon',name=id,type=kind,enchant=''}
  return{recordId=id},nativeRecords[id]
 end
 interfaces.RequiemPerks=nil
 for _,role in ipairs({Player,NPC})do
  actor.type=role
  for _,copies in ipairs({1,2})do
   wear(53,copies==2 and 53 or nil)
   for kind=0,8 do
    local item,rec=apItem(kind);local direction=assert(specs.forWeaponType(kind)).penetratingAttack
    local ui=ap.tooltip(rec,item);near(ui.magicPercent,10*copies);near(ui.perkPercent,0)
    for attackIndex,name in ipairs({'chop','slash','thrust'})do
     for _,power in ipairs({false,true})do
      local matched=name==direction
      local info=ap.hit({attacker=actor,weapon=item,sourceType='melee',type=attackIndex-1,strength=power and 1 or .5})
      near(info.magicPenPercent,10*copies);near(info.finalPen,matched and(power and .1 or .05)*copies or 0)
      assert(info.attackMatchesPenetratingDirection==matched)
      near(info.finalPen,ui[name][power and'max'or'min'])
     end
    end
   end
   local bow,bowRecord=apItem(W.MarksmanBow)
   near(ap.hit({attacker=actor,weapon=bow,sourceType='ranged',type=0,strength=1}).finalPen,0)
   assert(ap.tooltip(bowRecord,bow)==nil)
   near(ap.hit({attacker=actor,sourceType='melee',type=0,strength=1}).finalPen,0)
   near(ap.hit({attacker=actor,sourceType='magic',type=0,strength=1}).finalPen,0)
   actor.effects[defs.oneHandedArmorPenetration.id]=200;actor.effects[defs.twoHandedArmorPenetration.id]=200
   for kind=0,8 do
    local item=apItem(kind);local direction=assert(specs.forWeaponType(kind)).penetratingAttack
    local attackType=({chop=0,slash=1,thrust=2})[direction]
    for _,power in ipairs({false,true})do
     local info=ap.hit({attacker=actor,weapon=item,sourceType='melee',type=attackType,strength=power and 1 or .5})
     near(info.finalPen,.8);assert(info.penetrationCapped)
    end
   end
   wear(53);actor.effects[defs.oneHandedArmorPenetration.id]=nil
   local one=apItem(W.ShortBladeOneHand);local two=apItem(W.LongBladeTwoHand)
   near(ap.hit({attacker=actor,weapon=one,sourceType='melee',type=2,strength=1}).finalPen,0)
   near(ap.hit({attacker=actor,weapon=two,sourceType='melee',type=2,strength=1}).finalPen,.1)
   wear();near(ap.hit({attacker=actor,weapon=two,sourceType='melee',type=2,strength=1}).finalPen,0)
  end
 end
end

do
 NPC.stats=NPC.stats or{};NPC.stats.skills=NPC.stats.skills or{}
 local skill=0;NPC.stats.skills.destruction=function()return{base=skill}end
 local caster=dofile('scripts/Requiem/elemental_caster_profile.lua')
 local scroll=require('scripts.Requiem.channel_scroll_rules').bySpell('requiem_firebolt')
 assert(scroll and scroll.recordId)
 local castSource={kind='scroll',recordId=scroll.recordId}
 for _,role in ipairs({Player,NPC})do
  actor.type=role
  for _,itemProfile in ipairs({{60,15},{71,5},{72,10},{73,10},{74,10},{80,15}})do
  for _,copies in ipairs({1,2})do
   local itemPower=itemProfile[2]*copies
   for _,sourceSkill in ipairs({0,100})do
    skill=sourceSkill;wear(itemProfile[1],copies==2 and itemProfile[1]or nil)
    for _,id in ipairs({'requiem_firebolt','requiem_firesparks','requiem_fire_cloak','requiem_fireball'})do
     local health,resource,profile=caster.payload(id,100,50)
     near(health,100+itemPower);near(resource,50);near(profile.baseSkill,sourceSkill)
     near(costs.getCostBreakdown(id).spellCostReductionEffectPercent,0)
    end
    for _,id in ipairs({'requiem_icy_shard','requiem_lightning_bolt','requiem_rest_sunfire',balance.enchantingMvp.weaponOnStrike.goldbrand.hitSpellId})do
     local health,resource=caster.payload(id,100,50);near(health,100);near(resource,50)
    end
    local health,resource,profile=caster.payload('requiem_firebolt',100,50,castSource)
    near(health,100+itemPower);near(resource,50);near(profile.baseSkill,25)
    for kind=0,8 do near(damage.melee(actor,kind),1)end;near(damage.ranged(actor),1);near(damage.unarmed(actor),0)
    near(actor.effects.firedamage or 0,0)
    local snapshot={element='fire',fireSpellDamagePercent=itemPower}
    wear();near(caster.payload('requiem_firebolt',100,50),100)
    near(caster.payload('requiem_firebolt',100,50,nil,snapshot),100+itemPower)
   end
  end
  end
  wear(71,80);near(caster.payload('requiem_firebolt',100,50),120)
  wear(72,73);near(caster.payload('requiem_firebolt',100,50),120)
  wear();near(caster.payload('requiem_firebolt',100,50),100)
  for index=81,90 do
   for _,copies in ipairs({1,2})do
    wear(index,copies==2 and index or nil)
    for _,id in ipairs({'requiem_firebolt','requiem_icy_shard','requiem_lightning_bolt','requiem_rest_sunfire',balance.enchantingMvp.weaponOnStrike.goldbrand.hitSpellId})do
     local health,resource=caster.payload(id,100,50);near(health,100);near(resource,50)
    end
    for _,school in ipairs(schools)do near(costApi.getFinalCost(school[1]),100)end
    for kind=0,8 do near(damage.melee(actor,kind),1)end
    near(damage.unarmed(actor),0);near(damage.ranged(actor),1)
   end
  end
  for index=101,113 do
   for _,copies in ipairs({1,2})do
    wear(index,copies==2 and index or nil)
    for _,id in ipairs({'requiem_firebolt','requiem_icy_shard','requiem_lightning_bolt','requiem_rest_sunfire',balance.enchantingMvp.weaponOnStrike.goldbrand.hitSpellId})do
     local health,resource=caster.payload(id,100,50);near(health,100);near(resource,50)
    end
    for _,school in ipairs(schools)do near(costApi.getFinalCost(school[1]),100)end
    for kind=0,8 do near(damage.melee(actor,kind),1)end
    near(damage.ranged(actor),index==113 and 1+.15*copies or 1)
   end
  end
  wear()
 end
 actor.type=Player;wear()
end
report('PASS: sixth-batch Blackjinx15Illusion/10Mysticism and Shashev20Illusion matching-school economy/cap/removal; ShashevPoison50, WardenMR15/Impact15, MedusaShield10/Impact25 use native resistance/armor/75%Impact owners; Dahrk nominalAP10/20 all nine weapon families, canonical directions Normal5/Power10, combat-tooltip agreement/cap80/handed source removal and no ranged/H2H/magic; HeartbiteHP25/weapon5 and Sacrificeweapon10 stack across all nine armed types while H2H reference/flat/ranged are unchanged; FelmFireSpellHealth15/30 preserves secondary resources, Frost/Shock/Sun/weapon enchantments/physical damage/costs and virtual scroll skill25, launch snapshot and source removal')
report('PASS: seventh-batch Fleabite2/Hornhand4/Ironhand6/Knuckle5/FiveFingers3 use actual flat Health-only H2H normalization from either native resource input and Normal/Power1.5 before common armor/cap defenses, one/two-copy/mixed/removal and no armed/ranged/magic/enchantment bonus; Knuckle/Exhaustion25% Fatigue regeneration uses rest/penalty owner without claiming cheaper punches; ExhaustionFatigue25 and Nullification/SpiritstrikeMP25 use owned maxima, Spiritstrike25%MP regeneration, Kiss0.05%maximumHP/s through existing regen owner; BlackHand10% Short Blade only/Poison20 and FiveFingers elemental10 share ordinary weakness/cap/removal rules')
report('PASS: eighth-batch actual Fire spell Health5/10/10/10/15 sources, two-copy/mixed and launch snapshot preserve virtual scroll25, secondary resources/nonFire/Sun/weapons/strike-enchantments and cost isolation; Frost/Shock rings use only Destruction5/10 with mixed/additive80cap/removal; Fire20/Frost15,20/Shock15,20 use native weaknesses/caps; WildfireWeakness10/20 increases incomingFire10/20%, composes with FireStorm20 and real MR bridge without erasing the weakness; ShockballsMP25 uses ordinary owned maximum')
report('PASS: ninth-batch actual Player/NPC native Fire/Frost/Shock resistance5/10/15, two copies, mixed elements/removal and ordinary90cap/Weakness; repeated MR0/20/200 source composes once without feedback, preserves other defenses and matches incoming spell damage; no outgoing spell/resource/weapon/H2H/strike-enchantment amplification or school discount; ShockingTouchMP25/50 owned maximum/current survive actual current-save/load hooks and remove once after spending')
report('PASS: tenth-batch distinct Crying/Tears Illusion5 with mixed10 and WizardsFireDestruction10 use matching-school/additive80cap/two-slot/removal owners; DistractionExpertise5/10 offsets target penalty only, leaves base requirements/perk gates/lockpick strain/native skills unchanged; ShameFatigue25/50 is ordinary percentage regen with rest/penalty and no attack discount; WoundsHP15/30 owned maximum/current save-load/removal preserves spent Health, minimum1 and dead0; SphereMR10/20 uses native90cap/weakness and one elemental bridge, mixed Fire5/removal without feedback; three new visual5/10/15 payloads join actual all-stance stealth isolation below')
report('PASS: eleventh eight Poison/Common/Blight100caps/noMR/noCorprus and H2H3/Power4.5/elemental15 ordinary owners; final Fenrick Precision15/30 modifies actual strain wear only and removes cleanly, no Lock/Open/Expertise/damage/cost change; prior108 worn and14 selected charged profiles remain')

do
 -- Feed the actual ranged animation callback and the actual stamina draw-time
 -- owner the same equipped bow/crossbow/thrown source and real ring effects.
 local rightSlot=Actor.EQUIPMENT_SLOT.CarriedRight or 90
 Actor.EQUIPMENT_SLOT.CarriedRight=rightSlot
 local oldEquipment=Actor.getEquipment
 local rangedItem,hook,perks
 Actor.getEquipment=function(a,slot)if slot==rightSlot then return rangedItem end;return oldEquipment(a)end
 local localI={AnimationController={addPlayBlendedAnimationHandler=function(fn)hook=fn end},
    RequiemMarksmanActor={getStatus=function()return{quickShot=perks,rapidReload=perks}end}}
 local modules={['openmw.interfaces']=localI,['openmw.self']=actor,['openmw.types']=types,
    ['scripts.Requiem.balance_config']=balance,['scripts.Requiem.pure_bonuses']=pure,
    ['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end},
    ['scripts.Requiem.marksman_weapon_class']={classify=function(item)return item.rangedClass end}}
 local loader=assert(loadfile('scripts/Requiem/ranged_handling.lua'))
 setfenv(loader,setmetatable({require=function(name)return assert(modules[name],name)end},{__index=_G}));loader()
 assert(hook)
 local drawTime=compile(between(read('scripts/Requiem/combat_stamina.lua'),'local function rangedFullDrawSeconds','local function rangedInitialCosts')
    ..'\nreturn rangedFullDrawSeconds',{cfg=balance.combat.attackStamina,balance=balance,self=actor,pure=pure,number=number,
    marksmanStatus=function()return{quickShot=perks}end})
 local phases={{'shoot start','shoot max attack'},{'shoot max attack','shoot release'},{'shoot follow start','shoot follow stop'}}
 for _,role in ipairs({Player,NPC})do
  actor.type=role
  for _,copies in ipairs({0,1,2})do
   wear(copies>0 and 113 or nil,copies==2 and 113 or nil)
   near(damage.ranged(actor),1+.15*copies)
   for kind=0,8 do near(damage.melee(actor,kind),1)end;near(damage.unarmed(actor),0)
   near(actor.effects.nighteye or 0,0);near(actor.effects.fortifyskill or 0,0)
   for _,row in ipairs({{9,'bow','light',1.1},{9,'bow','heavy',.8},{10,'crossbow','light',1},{10,'crossbow','heavy',.75},{11,'thrown','thrown',1}})do
    local id='raven-eye-test:'..row[2]..':'..row[3]
    nativeRecords[id]={id=id,kind='weapon',type=row[1],speed=1}
    rangedItem={recordId=id,rangedClass=row[3]}
    for _,hasPerks in ipairs({false,true})do
     perks=hasPerks
     for phase,keys in ipairs(phases)do
      local options={speed=1,startKey=keys[1],stopKey=keys[2],startPoint=.2}
      hook(row[2],options)
      local draw=row[2]=='bow'and phase==1
      local perk=hasPerks and(draw or row[2]=='crossbow'and phase==3)and 1.5 or 1
      near(options.speed,row[4]*perk*(draw and 1+.1*copies or 1));near(options.startPoint,.2)
     end
     local actual=drawTime({rangedKind=row[2],rangedClass=row[3]})
     local expected=balance.combat.attackStamina.rangedFullDrawSeconds
     if row[2]=='bow'then expected=expected/(row[4]*(hasPerks and 1.5 or 1)*(1+.1*copies))end
     near(actual,expected)
    end
   end
  end
 end
 Actor.getEquipment=oldEquipment;actor.type=Player;wear();near(damage.ranged(actor),1)
end
report('PASS: DLC Helseth MR25/Poison75 native caps/weakness/bridge and0.2%maxHP/s without old Reflect/Paralysis/Restore payload; Variner actual Speech15/Barter10 owners; Aesliip MP75/regen25 one/two-copy and owned maximum/current save-load/removal without refill and with unique-source learning denied; RavenEye actual Player/NPC ranged15 and bow-draw10/20 animation/stamina phases preserve class/perk factors, crossbow/release/recovery/throw and raw skill/NightEye isolation')

local movement=compile(between(read('scripts/Requiem/movement.lua'),'local function calculateMovementTarget','local function npcExternalSpeedComponents')..'\nreturn calculateMovementTarget',{
    Actor=Actor,self=actor,types={Creature=Creature},pure=pure,derived=derived,cfg=balance.movement,speedCfg=balance.derivedAttributes.speed,
    number=number,clamp=clamp,EPSILON=1e-7,core={getGMST=function(id)return id:find('Min',1,true)and 100 or 200 end},
    armorSpeedMultiplier=function()return 1 end,evasionMovementSpeedBonusPercent=function()return 0 end,intoxicationMovementMultipliers=function()return 1,1 end})
for _,role in ipairs({Player,NPC})do
 actor.type=role
 for _,sprinting in ipairs({false,true})do
  for _,swimming in ipairs({false,true})do
    wear();local _,_,_,_,baseline=movement(30,0,sprinting,swimming)
    for _,profile in ipairs({{30,.1},{31,.05},{38,.05},{45,.05}})do
     for _,copies in ipairs({1,2})do
        wear(profile[1],copies==2 and profile[1]or nil)
        near(select(5,movement(30,0,sprinting,swimming)),baseline*(1+profile[2]*copies))
        near(select(5,movement(30,0,sprinting,swimming)),baseline*(1+profile[2]*copies))
     end
    end
    wear();near(select(5,movement(30,0,sprinting,swimming)),baseline)
  end
 end
end
actor.type=Player;actor.controls={run=false}
resources.fatigue.base=100;resources.fatigue.modifier=0;resources.fatigue.current=100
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
for _,role in ipairs({Player,NPC})do
actor.type=role
for _,index in ipairs({23,39})do
for _,copies in ipairs({1,2})do
    local jump=compile('local charge,applied=nil,0\n'..between(read('scripts/Requiem/jump_charge_player.lua'),'local function effect(id)','local function release(')..'\nreturn refresh',{
        Actor=Actor,NPC=NPC,Player=Player,self=actor,I={},pure=pure,rules=jumpRules,mobility={get=function()return{jumpMultiplier=1}end},
        core={getGMST=function(key)return assert(gmst[key])end},log=function()end})
    wear(index,copies==2 and index or nil);actor.effects.jump=5 -- Existing native Jump remains a separate source.
    jump();local total=actor.effects.jump;assert(total>5)
    local base=128+(20/15)^2;local factor=1.25;local gravity=balance.fallDamage.gravityUnits
    near(((base+total*64)*factor+gravity)^2/((base+5*64)*factor+gravity)^2,1+.25*copies)
    jump();near(actor.effects.jump,total)
    ground=false;jump();near(actor.effects.jump,5);ground=true;jump();near(actor.effects.jump,total)
    actor.effects[defs.jumpHeight.id]=nil;jump();near(actor.effects.jump,5)
end
end
end
actor.type=Player;wear()
report('PASS: Wind10/20 and Warlock5/10 existing Player/NPC walk/sprint/swim targets compose once and remove; Hoptoad/Marara25/50 PlayerNPC height uses native jump adapter, preserves prior nativeJump5, no feedback, airborne suppression and clean source removal')

-- Execute the actual stealth controller with its existing complete fixture.
-- Authored visual rings scale notice in every stance; hearing, emitted
-- noise, source skill/perk/armor gates and native magical hiding stay intact.
local prefix=assert(read('tools/test_stealth_native_gate.lua'):match('^(.-)local player=dofile'))
local fixture=assert(loadstring(prefix..[[
local effects={}
local types=package.loaded['openmw.types']
types.Actor.activeEffects=function()return{getEffect=function(_,id)return{magnitude=effects[id]or 0}end}end
local player=dofile('scripts/Requiem/stealth_player.lua');interfaces.RequiemStealth=player.interface
player.engineHandlers.onInit()
return{player=player,effects=effects,self=package.loaded['openmw.self'],setMastery=function(v)mastered=v end,setArmor=function(v)heavy=v end}
]]))()
local visualId=defs.visualDetectionReduction.id
local function stealthWear(a,b,external)
    fixture.effects[visualId]=external or 0
    for _,index in pairs({a,b})do
        for _,effect in ipairs(visible[expected[index][3]].effects)do
            if effect.id==visualId then fixture.effects[visualId]=fixture.effects[visualId]+effect.magnitudeMin end
        end
    end
end
for _,sneaking in ipairs({false,true})do
 for _,mastered in ipairs({false,true})do
  for _,heavy in ipairs({false,true})do
   fixture.self.controls.sneak=sneaking;fixture.setMastery(mastered);fixture.setArmor(heavy)
   stealthWear();fixture.player.engineHandlers.onUpdate(1);local ordinary=fixture.player.interface.getProfile()
   for _,index in ipairs({11,12,13,14,15,38,46,49,57,91,92,95})do
    for _,copies in ipairs({1,2})do
     stealthWear(index,copies==2 and index or nil);fixture.player.engineHandlers.onUpdate(1)
     local worn=fixture.player.interface.getProfile();local percent=expected[index][4][1][2]*copies
     near(worn.visualDetectionReductionPercent,percent);near(worn.visualDetectionMultiplier,ordinary.visualDetectionMultiplier*(1-percent/100))
     for _,key in ipairs({'hearingDetectionMultiplier','emittedNoiseMultiplier','displayNoiseModifier','skillDetectionMultiplier',
         'stanceDetectionMultiplier','unperkedPenaltyMultiplier','nativeChameleonMagnitude','muffleMagicPercent','baseSkill','effectiveSkill'})do near(worn[key],ordinary[key])end
     assert(worn.sneakMastery==ordinary.sneakMastery and worn.skillScalingBlockedByHeavyArmor==ordinary.skillScalingBlockedByHeavyArmor)
     assert(not worn.invisibilityActive and not worn.nativeMagicalHidden)
    end
   end
   stealthWear(15,15,60);near(fixture.player.interface.getProfile().visualDetectionMultiplier,0)
   stealthWear(11,15);near(fixture.player.interface.getProfile().visualDetectionMultiplier,ordinary.visualDetectionMultiplier*.7)
   stealthWear();near(fixture.player.interface.getProfile().visualDetectionMultiplier,ordinary.visualDetectionMultiplier)
  end
 end
end
stealthWear(15);local saved=fixture.player.engineHandlers.onSave();fixture.player.engineHandlers.onLoad(saved)
near(fixture.player.interface.getProfile().itemVisualDetectionMultiplier,.75)
stealthWear();fixture.player.engineHandlers.onLoad(saved);near(fixture.player.interface.getProfile().itemVisualDetectionMultiplier,1)
report('PASS: all twelve visual ring payloads5/10/15/15/25/25/20/30/20/5/10/15, two-copy/mixed/native-summed bonuses and100% clamp in actual stealth owner across stance/mastery/heavyarmor; hearing/noise/skills/hidden remain unchanged, removal and current-load recompute')
