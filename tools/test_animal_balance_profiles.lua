-- Approved animal table and exact-source policy through the shared resolver.
-- Pure model only; native records, animations and gameplay are not exercised.
local balance=require('scripts.Requiem.balance_config')
local rules=require('scripts.Requiem.creature_balance_rules')
local cfg=balance.creatures.animalBalance
assert(cfg.enabled==true and cfg.blighted.levelBonus==4
    and cfg.blighted.healthMultiplier==1.4 and cfg.blighted.damageMultiplier==1.45)

local fields={'level','health','fatigue','naturalArmor','damage'}
local function expect(id,values,family,variant)
    local descriptor,profile,base=rules.animalProfile(id)
    assert(descriptor and descriptor.family==family and descriptor.variant==variant,id..' source identity')
    assert(base==cfg.families[family],id..' family authority')
    for n,key in ipairs(fields)do
        assert(profile[key]==values[n],id..' '..key..': '..tostring(profile[key])..' ~= '..values[n])
    end
    return profile
end

-- Representative approved endpoints, special rows and nonintegral blight
-- rounding. Common diseases retain the ordinary family's physical profile.
expect('shalk',{10,120,250,30,25},'shalk')
for _,id in ipairs({'guar','guar_feral','guar_pack'}) do expect(id,{6,250,300,10,0},'guar') end
expect('shalk_diseased',{10,120,250,30,25},'shalk')
expect('shalk_blighted',{14,168,250,30,36},'shalk','blighted')
expect('rat',{1,25,50,0,10},'rat')
expect('rat_diseased',{1,25,50,0,10},'rat')
expect('rat_blighted',{5,35,50,0,15},'rat','blighted')
expect('nix-hound',{2,125,200,0,55},'nixHound')
expect('nix-hound blighted',{6,175,200,0,80},'nixHound','blighted')
expect('kagouti_blighted',{16,630,350,20,131},'kagouti','blighted')
expect('kwama queen',{12,600,400,80,0},'kwamaQueen')
expect('kwama queen_gnisis',{16,840,400,80,0},'kwamaQueen','blighted')
expect('kwama queen_mudan_c',{12,600,400,80,0},'kwamaQueen')
expect('kwama queen_shurdan_c',{12,600,400,80,0},'kwamaQueen')
expect('mudcrab_hrmudcrabnest',{2,100,100,80,30},'mudcrab')
expect('durzog_wild',{10,350,300,10,80},'durzogWild')
expect('durzog_diseased',{10,350,300,10,80},'durzogWild')
expect('durzog_war_trained',{15,500,350,10,95},'durzogTrained')
expect('durzog_war',{20,650,400,20,110},'durzogWar')
expect('bm_wolf_grey_lvl_1',{1,80,150,0,35},'wolfYoung')
expect('bm_wolf_grey',{2,125,200,0,55},'wolf')
expect('bm_wolf_grey_summon',{2,125,200,0,55},'wolf')
expect('bm_wolf_red',{6,175,200,0,80},'wolfRed')
expect('bm_wolf_snow_unique',{6,150,230,0,65},'wolfSnow')
expect('bm_bear_black_summon',{12,650,400,20,110},'bear')
expect('bm_bear_brown',{15,700,400,20,120},'bearBrown')
expect('bm_bear_snow_unique',{20,800,500,20,130},'bearSnow')
expect('bm_horker_large',{6,700,250,0,65},'horker')
expect('bm_frost_boar',{10,300,250,20,75},'bristleback')
expect('netch_bull',{25,1500,800,40,90},'netchBull')
expect('netch_betty_ranched',{30,2000,1000,40,110},'netchBetty')

-- Every separately approved living special now follows the same resolver.
-- These are exact record permissions; unique names never imply another tier.
local specialCases={
    {"bm_bear_be_unique",{15,900,450,20,120},"goodBeast","The Good Beast"},
    {"bm_bear_spr_unique",{25,1200,600,40,150},"spiritBear","Spirit Bear"},
    {"bm_bear_black_claw_uniq",{12,650,400,20,110},"bear","Grizzly Bear"},
    {"bm_wolf_caenlorn1",{20,800,500,0,95},"caenlornWolf","Caenlorn Wolf"},
    {"bm_wolf_caenlorn2",{20,800,500,0,95},"caenlornWolf","Caenlorn Wolf"},
    {"bm_wolf_caenlorn3",{20,800,500,0,95},"caenlornWolf","Caenlorn Wolf"},
    {"bm_wolf_hroldar",{5,175,250,0,65},"hroldarWolf","Wolf"},
    {"bm_horker_swim_unique",{10,900,350,0,75},"swimmer","The Swimmer"},
    {"guar_llovyn_unique",{4,200,250,10,40},"corkyGuar","Corky"},
    {"guar_rollie_unique",{6,300,350,10,50},"traderGuar","Rollie the Guar"},
    {"guar_pack_tarvyn_unique",{6,300,350,10,50},"traderGuar","Tarvyn's Guar"},
    {"guar_white_unique",{10,400,400,10,60},"whiteGuar","The White Guar"},
    {"netch_bull_ilgn",{25,1500,800,40,90},"netchBull","Bull Netch"},
    {"netch_betty_ilgn",{30,2000,1000,40,110},"netchBetty","Betty Netch"},
    {"netch_giant_unique",{35,2500,1200,60,140},"giantNetch","Giant Bull Netch"},
    {"rat_rerlas",{3,75,150,0,15},"rerlasRat","Rat"},
    {"rat_pack_rerlas",{3,75,150,0,15},"rerlasRat","Pack Rat"},
    {"scrib_rerlas",{3,80,150,10,15},"rerlasScrib","Scrib"},
    {"rat_telvanni_unique",{2,35,75,0,10},"telvanniRat","Telvanni Sewer Rat"},
    {"rat_telvanni_unique_2",{2,35,75,0,10},"telvanniRat","Telvanni Sewer Rat"},
    {"scrib_vaba-amus",{1,30,75,10,10},"scrib","Vaba-Amus"},
    {"dreugh_koal",{25,1000,600,120,120},"chiefDreugh","Dreugh Warlord"},
    {"slaughterfish_hr_sfavd",{8,250,200,0,45},"oldBluefin","Old Blue Fin"},
    {"mudcrab_unique",{2,100,100,80,30},"mudcrab","Mudcrab"},
    {"kagouti_hrk",{16,600,450,20,105},"kagoutiLeader","Kagouti"},
    {"kagouti_mating",{12,450,350,20,90},"kagouti","Mating Kagouti"},
    {"shalk_diseased_hram",{5,48,150,30,15},"weakShalk","Diseased Shalk"},
    {"durzog_wild_weaker",{5,180,200,10,50},"weakDurzog","Wild Durzog"},
}
for _,case in ipairs(specialCases)do
    expect(case[1],case[2],case[3])
    local descriptor=cfg.sourceProfiles[case[1]]
    assert(descriptor.englishName==case[4],case[1]..' verified canonical English name')
    assert(descriptor.variant==nil and not cfg.excludedRecords[case[1]],
        case[1]..' special approval became a blight multiplier or exclusion')
end
assert(cfg.families.goodBeast.health>800,'The Good Beast must pass its native quest Health threshold')

local familyCount,sourceCount,blightedCount,queenCount,blightedQueens=0,0,0,0,0
local used={}
for key,family in pairs(cfg.families)do
    familyCount=familyCount+1
    for _,field in ipairs(fields)do
        assert(type(family[field])=='number' and family[field]%1==0,key..' noninteger '..field)
        assert(family[field]>=((field=='naturalArmor' or ((key=='guar' or key=='kwamaQueen') and field=='damage')) and 0 or 1),key..' invalid '..field)
    end
    assert(family.speed==nil and family.scale==nil and family.attackSpeedMultiplier==nil,
        'The stat pass must not change animal locomotion or attack animations')
end
for id,descriptor in pairs(cfg.sourceProfiles)do
    sourceCount=sourceCount+1;used[descriptor.family]=true
    assert(id==id:lower() and not id:match('^t_') and not id:match('^ab_'),id..' widened source scope')
    assert(not cfg.excludedRecords[id],id..' both approved and excluded')
    assert(type(descriptor.englishName)=='string' and descriptor.englishName~=''
        and not descriptor.englishName:find('[\128-\255]'),id..' missing English metadata')
    assert(descriptor.variant==nil or descriptor.variant=='blighted',id..' unknown variant')
    local _,profile,family=rules.animalProfile({recordId=id:upper()})
    assert(profile and family==cfg.families[descriptor.family],id..' actor identity failed')
    assert(profile.fatigue==family.fatigue and profile.naturalArmor==family.naturalArmor,
        id..' blight changed the approved fatigue/armor')
    if descriptor.variant=='blighted'then blightedCount=blightedCount+1 end
    if descriptor.family=='kwamaQueen'then
        queenCount=queenCount+1
        if descriptor.variant=='blighted'then blightedQueens=blightedQueens+1 end
    end
end
for key in pairs(cfg.families)do assert(used[key],key..' has no approved actual source')end
assert(familyCount==47 and sourceCount==115 and blightedCount==28)
assert(queenCount==20 and blightedQueens==16,'Mine-queen disease/cured identities changed')

local excludedCount,corpseCount=0,0
for id,reason in pairs(cfg.excludedRecords)do
    excludedCount=excludedCount+1
    assert(type(reason)=='string' and reason~='' and not cfg.sourceProfiles[id],id)
    assert(rules.animalProfile(id)==nil,id..' acquired an unapproved stat profile')
    if reason=='corpse-record'then corpseCount=corpseCount+1 end
end
assert(excludedCount==10 and corpseCount==10,'Only authored corpse templates remain excluded')
for _,id in ipairs({'bm_wolf_skeleton','bm_wolf_bone_summon','bm_hircine_spdaspect',
    'bm_hircine_straspect','bm_ice_troll','bm_spriggan','bm_riekling_mounted',
    'ancestor_guardian_fgdd','dremora_gothren_guard1','dagoth rather','vivec_god',
    't_dae_cre_drem_01','ab_dae_darkseducer','othermod_wolf','Generated:animal',
    'bm_bear_be_unique_x','bm_wolf_caenlorn4','guar_white_unique_other','Generated:special'})do
    assert(rules.animalProfile({recordId=id,name='Wolf',tags={animal=true}})==nil,
        id..' borrowed a profile from tags/name/native type/generated identity')
end

-- The shared family is the sole physical-stat authority for both hounds.
for _,id in ipairs({'nix-hound','nix-hound blighted'})do
    local behavior=balance.creatures.byRecordId[id]
    assert(behavior.health==nil and behavior.fatigue==nil
        and behavior.attackMin==nil and behavior.attackMax==nil,id..' repeats animal stats')
    assert(behavior.scale==0.8 and behavior.speed==55 and behavior.fight==0 and behavior.flee==0
        and behavior.attackSpeedMultiplier==1.2 and behavior.responseProfile=='territorial'
        and behavior.tacticsProfile=='pack_predator' and behavior.territorialHostile==true,
        id..' preexisting behavior changed')
end
local family=cfg.families.nixHound
assert(family.level==2 and family.health==125 and family.damage==55,'Resolution mutated its family')
local saved=cfg.excludedRecords.rat;cfg.excludedRecords.rat='temporary-policy-conflict'
assert(rules.animalProfile('rat')==nil,'Explicit exclusion must precede a source entry')
cfg.excludedRecords.rat=saved
cfg.enabled=false;assert(rules.animalProfile('rat')==nil,'Disabled animal pass remained active');cfg.enabled=true
print('PASS: 47 approved animal profiles, 115 exact sources/28 blighted, 28 living specials/6 existing-profile reuses, 20 mine queens/16 blighted, 10 untouched corpses; shared endpoints/rounding, verified English names, existing hound behavior and closed source policy')
