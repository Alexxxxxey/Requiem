-- Real exact-ID profiles and the existing combat.lua Armor/AP/display readers.
-- Engine object/record APIs are modeled; native gameplay remains UNTESTED.
local report=print
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.creatures.animalBalance)
local daedra=balance.creatures.daedraBalance
local sections,registryReads={},0
package.loaded['openmw.storage']={globalSection=function(name)
    sections[name]=sections[name]or{}
    return{get=function(_,key)registryReads=registryReads+1;return sections[name][key]end,
        set=function(_,key,value)sections[name][key]=value end,
        getCopy=function()error('animal armor must not copy a registry')end}
end}
local Actor={EQUIPMENT_SLOT={CarriedLeft='left'},getEquipment=function(a)return a.equipment end,
    activeEffects=function()return nil end}
local Armor={TYPE={Shield=43},objectIsInstance=function(item)return item.armor==true end,
    record=function(item)return{type=item.shield and 43 or 1}end}
package.loaded['openmw.types']={Actor=Actor,Armor=Armor}
local rules=require('scripts.Requiem.creature_balance_rules')
local function actor(id,native)return{recordId=id,creature=true,equipment={},nativeArmor=native or 0}end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=read('scripts/Requiem/combat.lua')
local armorSource=assert(source:match('(local function getArmorRating.-)\nlocal function getAttackTypeName'))
local damageSource=assert(source:match('(local function adjustDamageForArmor.-)\nlocal function applyArmor'))
local nativeReads,currentPen=0,0
local self=actor('unmanaged-actor',19)
local drPerAR=balance.combat.armorRating.damageReductionPerAR
local maxDR=balance.characterSheet.caps.physicalDamageReductionPercent/100
local maxAP=balance.characterSheet.caps.armorPenetrationPercent/100
near(maxDR,.8);near(maxAP,.8)
local env=setmetatable({self=self,Actor=Actor,Armor=Armor,
    Creature={objectIsInstance=function(a)return a.creature==true end},
    NPC={objectIsInstance=function(a)return a.npc==true end},
    baseCombat={getArmorRating=function(a)nativeReads=nativeReads+1;return a.nativeArmor or 0 end},
    core={magic={EFFECT_TYPE={Shield='Shield'}}},I={Combat={}},
    DAMAGE_REDUCTION_PER_AR=drPerAR,MAX_DAMAGE_REDUCTION=maxDR,MAX_ARMOR_PENETRATION=maxAP,
    DEBUG_LOGGING=false,currentAttack={},
    buildPenetrationInfo=function()return{finalPen=currentPen}end,
    mageArmorRuntime={specialPhysicalReduction=function()return 0,0,0 end},
    logArmorHit=function()end,clamp=function(v,a,b)return math.max(a,math.min(b,v))end,
},{__index=_G})
local chunk=assert(loadstring(armorSource..'\n'..damageSource..'\nreturn getArmorRating,getRequiemDefenseDisplayStats,adjustDamageForArmor'))
setfenv(chunk,env)
local armor,display,damage=chunk();env.I.Combat.getArmorRating=armor
local families,covered,sourceCount,blightedCount=0,{},0,0
for _ in pairs(cfg.families)do families=families+1 end
assert(families==47,'approved animal family count changed: '..families)
assert(cfg.blighted.levelBonus==4 and cfg.blighted.healthMultiplier==1.4
    and cfg.blighted.damageMultiplier==1.45,'approved Blight adjustments changed')
local firstId,firstFamily
for id,descriptor in pairs(cfg.sourceProfiles)do
    sourceCount=sourceCount+1
    local family=assert(cfg.families[descriptor.family])
    local actual,resolved,sourceFamily=rules.animalProfile(id)
    assert(actual==descriptor and sourceFamily==family,id..' wrong exact family')
    covered[descriptor.family]=true
    firstId,firstFamily=firstId or id,firstFamily or family
    local original={level=family.level,health=family.health,fatigue=family.fatigue,
        naturalArmor=family.naturalArmor,damage=family.damage}
    if descriptor.variant=='blighted'then
        blightedCount=blightedCount+1
        assert(resolved~=family and resolved.level==family.level+4
            and resolved.health==math.floor(family.health*1.4+.5)
            and resolved.damage==math.floor(family.damage*1.45+.5),id..' wrong Blight resolution')
    else
        assert(descriptor.variant==nil and resolved==family,id..' base/common disease gained a multiplier')
        assert(resolved.level==family.level and resolved.health==family.health and resolved.damage==family.damage)
    end
    assert(resolved.fatigue==family.fatigue and resolved.naturalArmor==family.naturalArmor,
        id..' Blight changed Fatigue or natural armor')
    for key,value in pairs(original)do assert(family[key]==value,id..' mutated central family')end
    assert(rules.profile(id)==nil,id..' animal entered Daedra-only profile API')
    local a=actor(id,17)
    a.equipment.left={recordId='daedric_shield',armor=true,shield=true}
    local readsBefore=registryReads
    near(rules.naturalArmor(a),family.naturalArmor)
    assert(registryReads==readsBefore,id..' exact animal armor consulted generated registry')
    near(rules.shieldArmor(a),0) -- Worn creature shields remain Daedra-only.
    local before=nativeReads
    near(armor(a),family.naturalArmor+17)
    assert(nativeReads==before+1,id..' native Shield read more than once')
    near(display(a).armorRating,family.naturalArmor+17)
    local capped=math.min(maxDR,(family.naturalArmor+17)*drPerAR)
    currentPen=0;near(damage(100,a),100*(1-capped))
    currentPen=.5;near(damage(100,a),100*(1-capped*.5))
    currentPen=maxAP;near(damage(100,a),100*(1-capped*(1-maxAP)))
    near(damage(0,a),0)
    assert(rules.animalProfile(string.upper(id))==descriptor,id..' lost case-insensitive exact identity')
end
for key in pairs(cfg.families)do assert(covered[key],key..' has no exact source')end
assert(sourceCount==115 and blightedCount==28,'approved animal source/Blight scope changed')
-- These formerly deferred quest actors and companions are now explicitly
-- approved. Pin their AR independently of the family lookup used above so a
-- wrong family/default value cannot pass just by agreeing with the config.
local specials={
    {'bm_bear_be_unique','goodBeast',20},
    {'bm_bear_black_claw_uniq','bear',20},
    {'bm_bear_spr_unique','spiritBear',40},
    {'bm_horker_swim_unique','swimmer',0},
    {'bm_wolf_caenlorn1','caenlornWolf',0},
    {'bm_wolf_caenlorn2','caenlornWolf',0},
    {'bm_wolf_caenlorn3','caenlornWolf',0},
    {'bm_wolf_hroldar','hroldarWolf',0},
    {'dreugh_koal','chiefDreugh',120},
    {'durzog_wild_weaker','weakDurzog',10},
    {'guar_llovyn_unique','corkyGuar',10},
    {'guar_pack_tarvyn_unique','traderGuar',10},
    {'guar_rollie_unique','traderGuar',10},
    {'guar_white_unique','whiteGuar',10},
    {'kagouti_hrk','kagoutiLeader',20},
    {'kagouti_mating','kagouti',20},
    {'mudcrab_unique','mudcrab',80},
    {'netch_betty_ilgn','netchBetty',40},
    {'netch_bull_ilgn','netchBull',40},
    {'netch_giant_unique','giantNetch',60},
    {'rat_pack_rerlas','rerlasRat',0},
    {'rat_rerlas','rerlasRat',0},
    {'rat_telvanni_unique','telvanniRat',0},
    {'rat_telvanni_unique_2','telvanniRat',0},
    {'scrib_rerlas','rerlasScrib',10},
    {'scrib_vaba-amus','scrib',10},
    {'shalk_diseased_hram','weakShalk',30},
    {'slaughterfish_hr_sfavd','oldBluefin',0},
}
assert(#specials==28)
for _,row in ipairs(specials)do
    local id,family,expectedAR=row[1],row[2],row[3]
    local descriptor,resolved=rules.animalProfile(id)
    assert(descriptor and descriptor.family==family and descriptor.variant==nil,
        id..' wrong approved special identity')
    assert(not cfg.excludedRecords[id],id..' retained deferred-source exclusion')
    near(resolved.naturalArmor,expectedAR)
    local a=actor(id,17)
    near(armor(a),expectedAR+17)
    near(display(a).armorRating,expectedAR+17)
    currentPen=.5
    near(damage(100,a),100*(1-math.min(maxDR,(expectedAR+17)*drPerAR)*.5))
end
-- Native Shield is added once, ordinary DR caps before AP, and the same total
-- reaches the defense display. No separate animal reduction multiplier exists.
local overcap=actor(firstId,500)
currentPen=0;near(damage(100,overcap),20)
currentPen=.5;near(damage(100,overcap),60)
currentPen=maxAP;near(damage(100,overcap),84)
local stats=display(overcap)
near(stats.damageReductionPercent,80);near(stats.armorPenetrationCapPercent,80)
near(stats.damageReductionOvercapPercent,(firstFamily.naturalArmor+500)*drPerAR*100-80)
-- Armor must use static family AR, not build full resolved Blight stats per hit.
local originalResolver=rules.animalProfile
rules.animalProfile=function()error('combat should not allocate resolved animal stats')end
near(armor(actor(firstId,9)),firstFamily.naturalArmor+9)
rules.animalProfile=originalResolver
local excludedCount=0
for id,reason in pairs(cfg.excludedRecords)do
    excludedCount=excludedCount+1
    assert(reason=='corpse-record' and not cfg.sourceProfiles[id],id..' wrong remaining exclusion')
    assert(rules.animalProfile(id)==nil,id..' authored corpse was admitted')
    near(armor(actor(id,13)),13)
end
assert(excludedCount==10,'authored-corpse preservation scope changed')
for _,id in ipairs({'unreviewed-wolf','centurion_spider','centurion_sphere','steam centurion',
    'Generated:wolf','generated:animal_wolf','generated:wolf_summon',
    'generated:dreugh_koal','generated:netch_giant_unique','generated:bm_bear_spr_unique'})do
    local a=actor(id,11);a.name=firstId;a.tags={animal=true,beast=true};a.family=firstId
    assert(rules.animalProfile(a)==nil,id..' inferred animal identity from name/tags')
    near(armor(a),11)
end
assert(rules.animalProfile(nil)==nil and rules.naturalArmor(nil)==0)
near(armor({recordId='player',nativeArmor=21}),21)
near(armor({recordId='npc',npc=true,nativeArmor=23}),23)
near(armor(),19)
-- The existing generated Daedra authority and actual shield logic retain their
-- ownership. Native animal summon templates are covered by exact config only.
local daedraDescriptor,daedraTier,daedraFamily=rules.profile('scamp')
assert(daedraDescriptor and daedraTier and daedraFamily)
local daedraAR=daedraTier.naturalArmor or daedraFamily.naturalArmor
rules.publishGenerated({['generated:animal_test_daedra']={family=daedraDescriptor.family,tier=daedraDescriptor.tier}})
near(rules.naturalArmor('generated:animal_test_daedra'),daedraAR)
assert(rules.animalProfile('generated:animal_test_daedra')==nil)
cfg.enabled=false
assert(rules.animalProfile(firstId)==nil);near(armor(actor(firstId,13)),13)
near(armor(actor('scamp',7)),daedraAR+7)
near(rules.naturalArmor('generated:animal_test_daedra'),daedraAR)
cfg.enabled=true;daedra.enabled=false
assert(rules.profile('scamp')==nil);near(armor(actor('scamp',7)),7)
near(armor(actor(firstId,13)),firstFamily.naturalArmor+13)
daedra.enabled=true
local d=actor('dremora',17);d.equipment.left={recordId='daedric_shield',armor=true,shield=true}
near(armor(d),60+20+17)
rules.publishGenerated({})
report(string.format('PASS: %d animal families/%d exact sources/%d Blight profiles, %d approved special AR endpoints/%d excluded corpses; real combat Armor/AP/display, native Shield once,80%% DR/AP caps, unmanaged/generated/construct identities, no per-hit full-profile allocation, independent toggles and unchanged Daedra registry/shield ownership',families,sourceCount,blightedCount,#specials,excludedCount))
