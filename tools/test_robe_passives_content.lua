-- Approved robe LOAD, existing consumers and authentic learning policy.
-- Modeled OpenMW APIs only: native equipping/gameplay/save remains UNTESTED.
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
local balance=require('scripts.Requiem.balance_config')
local permitted=dofile('tools/fixtures/enchantment_transfer_exclusions.lua').permitted
local learningSources=dofile('tools/fixtures/apparel_learning_sources_20261025.lua')
local defs=balance.pureBonuses.effects
local cfg=assert(balance.enchantingMvp.robePassives)
-- Independent approved values and source links.
local expected={
    {'flameguard robe','flameguard_en','requiem_robe_flameguard_en',{{'resistfire',30}}},
    {'frostguard robe','frostguard_en','requiem_robe_frostguard_en',{{'resistfrost',30}}},
    {'shockguard robe','shockguard_en','requiem_robe_shockguard_en',{{'resistshock',30}}},
    {'poisonguard robe','poisonguard_en','requiem_robe_poisonguard_en',{{'resistpoison',30}}},
    {'magickguard robe','magickguard_en','requiem_robe_magickguard_en',{{'resistmagicka',15}}},
    {'flameeater robe','flameeater robe_en','requiem_robe_flameeater_en',{{'resistfire',20},{'spellAbsorption',10}}},
    {'frosteater robe','frosteater robe_en','requiem_robe_frosteater_en',{{'resistfrost',20},{'spellAbsorption',10}}},
    {'shockeater robe','shockeater robe_en','requiem_robe_shockeater_en',{{'resistshock',20},{'spellAbsorption',10}}},
    {'poisoneater robe','poisoneater robe_en','requiem_robe_poisoneater_en',{{'resistpoison',20},{'spellAbsorption',10}}},
    {'hortatorrobe','hortatorrobe_uniq','requiem_robe_hortator_en',{{'maxMagicka',50},{'magickaRegeneration',25}}},
    {"veloth's robe","veloth's benison_en",'requiem_robe_veloth_en',{{'spellCostReductionRestoration',10},{'magickaRegeneration',25}}},
    {'robe of st roris','stroris_en','requiem_robe_st_roris_en',{{'spellCostReductionRestoration',20},{'magickaRegeneration',50}}},
    {'extravagant_robe_01_red','redasrobe_en','requiem_robe_redas_en',{{'spellCostReductionAlteration',10},{'spellCostReductionMysticism',10}}},
    {'robe of burdens','burden_en','requiem_robe_burdens_en',{{'spellCostReductionAlteration',15}}},
    {'robe of trials','helljoint_en','requiem_robe_trials_en',{{'maxMagicka',25},{'magickaRegeneration',25}}},
    {'weeping robe','weeping wound_en','requiem_robe_weeping_en',{{'spellCostReductionDestruction',15},{'magickaRegeneration',25}}},
    {"adusamsi's_robe","medusa's gaze_en",'requiem_robe_adusamsi_en',{{'spellCostReductionIllusion',20},{'maxMagicka',25}}},
    {'robe_of_erur_dan','wit-weaver_en','requiem_robe_erur_dan_en',{{'maxMagicka',50},{'spellCostReduction',5}}},
    {'extravagant_robe_02_elanande','robe_elanande_en','requiem_robe_elanande_en',{{'spellCostReductionIllusion',15},{'magickaRegeneration',25}},'Tribunal.esm'},
    {'hort_ledd_robe_unique','hort_ledd_shield','requiem_robe_hort_ledd_en',{{'spellCostReductionConjuration',15},{'resistmagicka',10}}},
    {'flamemirror robe','flamemirror robe_en','requiem_robe_flamemirror_en',{{'resistfire',20},{'maxMagicka',25}}},
    {'frostmirror robe','frostmirror robe_en','requiem_robe_frostmirror_en',{{'resistfrost',20},{'maxMagicka',25}}},
    {'shockmirror robe','shockmirror robe_en','requiem_robe_shockmirror_en',{{'resistshock',20},{'maxMagicka',25}}},
    {'poisonmirror robe','poisonmirror robe_en','requiem_robe_poisonmirror_en',{{'resistpoison',20},{'maxMagicka',25}}},
    {"exquisite_robe_drake's pride",'drakespride_en_uniq','requiem_robe_drake_en',{{'maxMagicka',50},{'resistfire',25},{'spellCostReductionMysticism',15}}},
    {'mantle of woe','mantle_woe_en','requiem_robe_woe_en',{{'maxMagicka',150},{'spellCostReductionConjuration',20},{'summonDuration',25},{'sundamage',1}},'Bloodmoon.esm'},
    {'bm_nordic01_robe_whitewalk','whitewalker_en','requiem_robe_whitewalker_en',{{'spellCostReductionIllusion',20},{'resistfrost',40},{'weaknesstofire',25}},'Bloodmoon.esm'},
    {'robe_lich_unique','robe_lich_en','requiem_robe_lich_en',{{'maxMagicka',200},{'magickaRegeneration',50},{'weaknesstomagicka',25}},'Tribunal.esm'},
    {'robe_lich_unique_x','robe_lich_en','requiem_robe_lich_en',{{'maxMagicka',200},{'magickaRegeneration',50},{'weaknesstomagicka',25}},'Tribunal.esm'},
}
-- Independent source payloads read from the official master ENCH rows. In
-- particular native101 is Turn Undead, native18 Drain Health (not Damage
-- Health), native29 Weakness to Frost (not Frost Shield), native36 Weakness
-- to Normal Weapons (not Frenzy Humanoid), native135 Sun Damage. These IDs
-- were checked against native_effects_json and the official ESM ENAM bytes.
-- Source Reflect is historical input only: no private applied record uses it.
local function nativeEffect(id,range,duration,minimum,maximum,attribute,skill)
    return {id=id,range=range,area=0,duration=duration,magnitudeMin=minimum,magnitudeMax=maximum,affectedAttribute=attribute,affectedSkill=skill}
end
local nativeSources={
    hortatorrobe_uniq={nativeEffect('fortifymagicka',0,30,20,20)},
    ["veloth's benison_en"]={nativeEffect('restorehealth',0,1,10,10)},
    stroris_en={nativeEffect('restorefatigue',0,1,15,15),nativeEffect('restorehealth',0,1,15,15)},
    redasrobe_en={nativeEffect('feather',0,1,50,50),nativeEffect('detectanimal',0,1,25,25)},
    burden_en={nativeEffect('burden',2,10,20,20)},
    helljoint_en={nativeEffect('drainattribute',1,30,10,10,'agility'),nativeEffect('drainattribute',1,30,10,10,'speed')},
    ['weeping wound_en']={nativeEffect('drainhealth',2,3,1,10)},
    ["medusa's gaze_en"]={nativeEffect('paralyze',2,5,1,1)},
    ['wit-weaver_en']={nativeEffect('fortifyattribute',0,20,3,30,'intelligence')},
    robe_elanande_en={nativeEffect('chameleon',0,10,70,100)},
    hort_ledd_shield={nativeEffect('turnundead',2,30,6,60),nativeEffect('shield',0,30,5,5)},
    ['flamemirror robe_en']={nativeEffect('resistfire',0,60,20,40),nativeEffect('reflect',0,60,20,30)},
    ['frostmirror robe_en']={nativeEffect('resistfrost',0,10,20,40),nativeEffect('reflect',0,10,20,30)},
    ['shockmirror robe_en']={nativeEffect('resistshock',0,10,20,40),nativeEffect('reflect',0,10,20,30)},
    ['poisonmirror robe_en']={nativeEffect('resistpoison',0,10,20,40),nativeEffect('reflect',0,10,20,30)},
    drakespride_en_uniq={nativeEffect('fortifyattribute',0,1,10,10,'intelligence'),nativeEffect('resistfire',0,1,25,25),nativeEffect('reflect',0,1,25,25)},
    mantle_woe_en={nativeEffect('drainattribute',0,1,100,100,'personality'),nativeEffect('weaknesstonormalweapons',0,1,20,20),
        nativeEffect('fortifymaxmagicka',0,1,50,50),nativeEffect('sundamage',0,1,20,20),nativeEffect('fortifyskill',0,1,50,50,nil,'conjuration')},
    whitewalker_en={nativeEffect('chameleon',0,1,50,50),nativeEffect('frostdamage',0,1,5,10),
        nativeEffect('weaknesstofrost',0,1,5,10),nativeEffect('drainhealth',0,1,5,10)},
    robe_lich_en={nativeEffect('drainhealth',0,1,600,600),nativeEffect('fortifymagicka',0,1,300,300)},
}

local sourceConstant={redasrobe_en=true,drakespride_en_uniq=true,mantle_woe_en=true,whitewalker_en=true}
local sourceScripts={robe_lich_unique_x='MuseumRobeLich'}
assert(#cfg.profiles==29 and #expected==29)
local byRecord={}
for _,p in ipairs(cfg.profiles)do assert(not byRecord[p.recordId]);byRecord[p.recordId]=p end
for _,row in ipairs(expected)do
    local p=assert(byRecord[row[1]])
    assert(p.sourceClothingType==4 and p.sourceEnchantmentId==row[2] and p.enchantmentId==row[3] and p.sourceFile==row[5])
    assert(#p.effects==#row[4])
    for index,effect in ipairs(row[4])do
        local e=p.effects[index]
        assert((e.key or e.id)==effect[1] and e.magnitude==effect[2],row[1])
        assert((defs[effect[1]]~=nil)==(e.key~=nil),'native resistance and pure bonuses must use their existing owners')
    end
    if learningSources[row[1]]then
        local configured=type(p.teaches)=='table'and p.teaches or{p.teaches}
        assert(p.disenchantable==true and p.trigger=='constant'
            and p.reason=='reviewed-ordinary-passive'and equal(configured,learningSources[row[1]]))
    elseif row[1]=='hortatorrobe'then
        assert(p.disenchantable==false and p.trigger=='constant' and p.teaches==nil and p.reason=='special-unique')
    else assert(p.disenchantable==false and p.reason=='robe-passive' and not p.teaches)end
end
-- An item-authoring rule only: the existing spell/racial/perk Muffle routes
-- remain available. Sanguine Stalking is the one footwear profile whose older
-- metadata predates sourceClothingType.
local muffledItems=0
for _,family in pairs(balance.enchantingMvp)do
    for _,profile in ipairs(type(family)=='table' and family.profiles or {})do
        for _,effect in ipairs(profile.effects or {})do
            if effect.key=='muffle' or effect.id==defs.muffle.id then
                assert(profile.sourceClothingType==1 or profile.recordId=='sanguineshoesstalking',
                    'authored non-footwear Muffle: '..tostring(profile.recordId))
                muffledItems=muffledItems+1
            end
        end
    end
end
assert(muffledItems==1 and defs.muffle.id=='requiem_muffle')
assert(balance.stealthPrototype.muffle.effectId==defs.muffle.id)
local source=read('scripts/Requiem/content.lua')
local pureBody=assert(source:match('(local function registerPureEffect%b().-)\nlocal function registerWornItemPassives'))
local wornBody=assert(source:match('(local function registerWornItemPassives%b().-)\nlocal function registerSanguineArtifacts'))
local wrappers=assert(source:match('(local function registerSanguineArtifacts%b().-)\nlocal function registerTestSpell'))
local loadBody=assert(source:match('local function onContentFilesLoaded%b()(.*)'))
assert(assert(loadBody:find('registerPureEffect(key, def)',1,true))<assert(loadBody:find('registerRobePassives()',1,true)))
local localization=compile('return '..assert(source:match('local effectLocalization = (%b{})')), {})
local function strings(lang)
    local out={};for key,value in ('\n'..read('l10n/Requiem/'..lang..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not out[key],lang..' duplicate '..key);out[key]=value
    end;return out
end
local visible,magic
for _,lang in ipairs({'ru','en'})do
    local text,english=strings(lang),strings('en')
    local templates={}
    for _,id in ipairs({'resistfire','resistfrost','resistshock','resistpoison','resistmagicka','weaknesstofire','weaknesstomagicka','sundamage'})do
        templates[id]={id=id,name='Native '..id,icon='native-'..id}
    end
    for _,def in pairs(defs)do
        local id=def.template or 'fortifymagicka'
        templates[id]=templates[id] or {id=id,name='Native '..id,icon='native-'..id}
    end
    local nativeBefore=copy(templates)
    local originals,enchants={},{}
    for index,row in ipairs(expected)do
        local effects={{id=index==10 and 'fortifymagicka' or row[4][1][1],range=0,area=0,duration=10,magnitudeMin=20,magnitudeMax=40}}
        if index>=6 and index<=9 then effects[2]={id='spellabsorption',range=0,area=0,duration=10,magnitudeMin=20,magnitudeMax=30}end
        effects=copy(nativeSources[row[2]] or effects)
        local original=originals[row[2]] or {id=row[2],type=sourceConstant[row[2]] and 3 or 2,cost=17,charge=85,isAutocalc=true,effects=effects}
        originals[row[2]]=original;enchants[row[2]]=original
    end
    local foreign={id='foreign_no_robe',effects={{id='resistfire',magnitudeMin=7,magnitudeMax=7}}}
    enchants.foreign_no_robe=foreign
    local before=copy(originals)
    local content={magicEffects={records=templates},enchantments={records=enchants,TYPE={ConstantEffect=3}},
        spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
    local env={content=content,balance=balance,pureEffects=defs,effectLocalization=localization,
        L=function(key)return assert(english[key])end,LPreferred=function(key)return assert(text[key])end,
        requiemDebugEnabled=function()return false end}
    local registerPure=compile(pureBody..'\nreturn registerPureEffect',env)
    for key,def in pairs(defs)do registerPure(key,def)end
    for _,key in ipairs({'maxMagicka','magickaRegeneration','spellAbsorption','spellCostReduction',
        'spellCostReductionRestoration','spellCostReductionAlteration','spellCostReductionMysticism',
        'spellCostReductionDestruction','spellCostReductionIllusion','spellCostReductionConjuration','summonDuration'})do
        local mapping=assert(localization[key]);local effect=assert(templates[defs[key].id])
        local translated=defs[key].preferredLocale and text or english
        assert(effect.name==translated[mapping.name] and effect.description==translated[mapping.description])
    end
    local register=compile(wornBody..'\n'..wrappers..'\nreturn registerRobePassives',env)
    assert(register()==28,'Lich aliases must register exactly one shared private ENCH')
    local installed={}
    for _,row in ipairs(expected)do
        local record=assert(enchants[row[3]]);installed[row[3]]=record
        assert(record.template==originals[row[2]])
        assert(record.type==3 and record.cost==0 and record.charge==0 and not record.isAutocalc)
        assert(#record.effects==#row[4])
        for index,effect in ipairs(row[4])do
            local e=record.effects[index];local id=defs[effect[1]] and defs[effect[1]].id or effect[1]
            assert(e.id==id and e.magnitudeMin==effect[2] and e.magnitudeMax==effect[2])
            assert(e.range==0 and e.area==0 and e.duration==0 and not e.affectedSkill and not e.affectedAttribute)
            assert(e.id~='reflect' and e.id~='spellabsorption' and e.id~='fortifymagicka')
        end
        assert(enchants[row[2]]==originals[row[2]] and equal(originals[row[2]],before[row[2]]),row[2])
    end
    for _,id in ipairs({'resistfire','resistfrost','resistshock','resistpoison','resistmagicka','weaknesstofire','weaknesstomagicka','sundamage'})do assert(equal(templates[id],nativeBefore[id]))end
    assert(enchants.foreign_no_robe==foreign)
    -- Shared Lich aliases are legal only with the same source and exact
    -- replacement payload. Exercise the actual helper's rejection paths in a
    -- disposable registry, without altering installed/private/source records.
    for _,change in ipairs({'source','count','magnitude','reflect'})do
        local changed=copy(byRecord.robe_lich_unique_x)
        if change=='source'then changed.sourceEnchantmentId='stroris_en'
        elseif change=='count'then table.remove(changed.effects)
        elseif change=='magnitude'then changed.effects[1].magnitude=201
        else changed.effects[1]={id='reflect',magnitude=1}end
        local shadow={magicEffects={records=templates},enchantments={records=copy(originals),TYPE={ConstantEffect=3}},RANGE={Self=0}}
        local helper=compile(wornBody..'\nreturn registerWornItemPassives',{content=shadow,pureEffects=defs})
        local ok,err=pcall(helper,{profiles={copy(byRecord.robe_lich_unique),changed}})
        assert(not ok and tostring(err):find(change=='reflect' and 'assertion failed' or 'Conflicting worn',1,true),
            'Lich alias accepted '..change)
    end
    package.loaded['openmw.content']=content
    package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
    dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
    for id,record in pairs(installed)do assert(enchants[id]==record,'later migration replaced private robe '..id)end
    for _,row in ipairs(expected)do
        assert(equal(originals[row[2]],before[row[2]]),'later migration mutated source object')
        if row[1]=='hortatorrobe' or row[1]=='extravagant_robe_01_red' or row[2]=='robe_lich_en' or row[1]:find('eater',1,true)then assert(enchants[row[2]].template==originals[row[2]])
        else assert(enchants[row[2]]==originals[row[2]])end
    end
    visible,magic=enchants,templates
end
report('PASS: twenty-nine exact robe mappings/28 private enchantments; Lich source alias and Sun Damage/weakness payloads, historical Reflect isolation; authored item Muffle remains footwear-only, existing pure effects/localization, private CE zero-cost/charge Self payloads, source/native resistance preservation and later migration')

local actor={effects={},type={}}
local Player=actor.type
local Actor={objectIsInstance=function(a)return a==actor end,
    activeEffects=function(a)return {getEffect=function(_,id)return {magnitude=a.effects[id] or 0}end}end,
    activeSpells=function()return {}end}
package.loaded['openmw.types']={Actor=Actor,Player=Player}
local pure=require('scripts.Requiem.pure_bonuses')
actor.effects={[defs.spellAbsorption.id]=10,[defs.maxMagicka.id]=50,[defs.magickaRegeneration.id]=25}
local bonuses=pure.get(actor)
near(bonuses.spellAbsorptionPercent,10);near(bonuses.maxMagicka,50);near(bonuses.magickaRegenerationPercent,25)
local numeric=function(v,f)return tonumber(v)or f or 0 end
local attrSource=read('scripts/Requiem/attribute_effects.lua')
local resources={health={base=100,modifier=7,current=60},magicka={base=100,modifier=5,current=40},fatigue={base=100,modifier=9,current=60}}
Actor.stats={dynamic={}}
for key,stat in pairs(resources)do Actor.stats.dynamic[key]=function()return stat end end
local maxOwner=compile(between(attrSource,'local function applyMaximumResourceBonus','local function applyCarryReplacement')
    ..'\nreturn applyPureMaximumResources',{Actor=Actor,self=actor,ownedResourceModifier={},EPSILON=1e-7,
    number=numeric,nativeKnockout={isActive=function()return false end}})
for _,amount in ipairs({25,25,50,150,150,200,200,50,0})do
    actor.effects={[defs.maxMagicka.id]=amount}
    near(maxOwner(pure.get(actor)).magicka,105+amount);near(resources.magicka.current,40+amount)
    near(resources.health.current,60);near(resources.fatigue.current,60)
end
local resistance=compile(between(attrSource,'local function rawPositiveEffectMagnitude','local function getOrdinaryElementalResistance')
    ..'\nreturn resistanceSnapshot',{number=numeric,applied={},effectMagnitude=function(id)return actor.effects[id]or 0 end,
    positiveEffectMagnitude=function(id)return math.max(0,actor.effects[id]or 0)end})
for _,element in ipairs({'fire','frost','shock','poison','magicka'})do
    for _,case in ipairs({{30,0,30},{20,0,20},{15,0,15},{25,0,25},{40,0,40},{130,0,90},{30,40,-10},{0,25,-25},{10,25,-15},{90,25,65},{150,25,90},{0,0,0}})do
        actor.effects={['resist'..element]=case[1],['weaknessto'..element]=case[2]}
        local result=resistance('resist'..element,'weaknessto'..element,'cap','post',90)
        near(result.effective,case[3]);near(result.raw,case[1])
    end
end
local corrections={}
local absorb=compile(between(attrSource,'local function spellAbsorptionSnapshot','local function combineReductionPercent')
    ..'\nreturn applyPooledSpellAbsorption',{pure=pure,self=actor,number=numeric,capCfg=balance.characterSheet.caps,
    EFFECT={SpellAbsorption='spellabsorption'},modifyEffectTo=function(key,id,value)corrections[key]={id=id,value=value}end})
for _,amount in ipairs({10,35,100,0})do
    actor.effects={[defs.spellAbsorption.id]=amount}
    local result=absorb();near(result.raw,amount);near(result.effective,math.min(amount,80))
    assert(corrections.spellAbsorptionOwned.id=='spellabsorption');near(corrections.spellAbsorptionOwned.value,math.min(amount,80))
end
-- A resolved owned projectile absorption returns its base cost to this actor;
-- the robe contributes to the single common pool rather than rolling again.
local absorption=require('scripts.Requiem.spell_absorption')
resources.magicka.current=40
near(absorption.restore(actor,absorption.value('requiem_fireball',false)),60);near(resources.magicka.current,100)
near(absorption.restore(actor,100),5);near(resources.magicka.current,105)
report('PASS: actual maximum-Magicka owner adds/removes25/50/150/200 once, native resistances retain common weakness/cap accounting, pooled absorption adds10 under80% cap and returns capped spell cost')

Actor.stats.attributes={willpower=function()return {modified=0}end}
Actor.isInActorsProcessingRange=function(a)return a.inRange~=false end
local resourceMultiplier=1
package.loaded['openmw.self']=actor
package.loaded['openmw.interfaces']={RequiemResourceRegen={getMultiplier=function()return resourceMultiplier end}}
local regen=dofile('scripts/Requiem/magicka_regen.lua')
for _,case in ipairs({{0,1},{25,1},{50,1},{25,2},{50,2},{0,2}})do
    actor.effects={[defs.magickaRegeneration.id]=case[1]};resourceMultiplier=case[2]
    resources.magicka.base=100;resources.magicka.modifier=50;resources.magicka.current=40
    local detail=regen.interface.getBreakdown()
    local rate=balance.magickaRegen.basePercentMaxMagickaPerSecond*(1+case[1]/100)*case[2]
    near(detail.externalBonusPercent,case[1]);near(detail.finalPercentPerSecond,rate)
    regen.engineHandlers.onUpdate(1);near(resources.magicka.current,40+150*rate/100)
end
actor.effects={[defs.magickaRegeneration.id]=25};resources.magicka.current=149.99
regen.engineHandlers.onUpdate(1);near(resources.magicka.current,150)
resources.health.current=0;resources.magicka.current=40;regen.engineHandlers.onUpdate(1);near(resources.magicka.current,40)
resources.health.current=60;actor.type={};actor.inRange=false;regen.engineHandlers.onUpdate(1);near(resources.magicka.current,40)
actor.inRange=true;near(regen.interface.getBreakdown().resourceMultiplier,1)
report('PASS: existing Magicka regeneration reads25/50% additively with live maximum, player combat/rest multiplier, removal, maximum/death/NPC processing gates')

local nativeRecords,sections={},{}
package.loaded['openmw.storage']={globalSection=function(name)
    sections[name]=sections[name] or {};return {get=function(_,key)return sections[name][key]end,
        getCopy=function(_,key)return copy(sections[name][key])end}
end}
local function typeApi(kind)return {objectIsInstance=function(item)return nativeRecords[item.recordId] and nativeRecords[item.recordId].kind==kind end,
    record=function(item)return nativeRecords[item.recordId]end,TYPE={}}end
local types=package.loaded['openmw.types']
types.Weapon=typeApi('weapon');types.Armor=typeApi('armor');types.Clothing=typeApi('clothing')
types.Book=typeApi('book');types.Miscellaneous=typeApi('misc');types.Item={};types.Creature=typeApi('creature')
types.Weapon.TYPE={MarksmanBow=9,MarksmanThrown=11,Arrow=12,Bolt=13}
types.Clothing.TYPE={Ring=8,Amulet=9,Robe=4,LGlove=6,RGlove=5,Belt=3}
package.loaded['openmw.core']={magic={enchantments={records=visible},effects={records=magic},
    ENCHANTMENT_TYPE={ConstantEffect=3},RANGE={Self=0,Touch=1,Target=2}}}
local catalog=require('scripts.Requiem.enchantment_catalog')
local catalogueBefore=table.concat(catalog.learnableKeys(),'|')
local rules=require('scripts.Requiem.enchanting_rules')
local overrides=require('scripts.Requiem.enchanting_item_overrides').overrides
local function plan(id,record,known)
    nativeRecords[id]=record
    return assert(rules.disenchantPlan({recordId=id,isValid=function()return true end},known))
end
-- Authentic original payloads evaluated against the expanded ordinary-effect
-- catalogue. This deliberately removes the reviewed source override; actual
-- protected/current source checks below retain that independent identity gate.
local baseline={}
local originalCoreRecords=package.loaded['openmw.core'].magic.enchantments.records
for index=10,29 do
    local row=expected[index]
    baseline[row[2]]={id=row[2],type=sourceConstant[row[2]] and 3 or 2,effects=copy(nativeSources[row[2]])}
end
package.loaded['openmw.core'].magic.enchantments.records=baseline
local expectedOldReason={['robe of burdens']='removed-effect',['weeping robe']='unsupported-effect',
    ["adusamsi's_robe"]='removed-effect',robe_of_erur_dan='removed-effect',
    extravagant_robe_02_elanande='removed-effect',hort_ledd_robe_unique='unique-or-quest-id',
    ['flamemirror robe']='removed-effect',['frostmirror robe']='removed-effect',
    ['shockmirror robe']='removed-effect',['poisonmirror robe']='removed-effect',
    ["exquisite_robe_drake's pride"]='removed-effect',['mantle of woe']='removed-effect',
    robe_lich_unique='unique-or-quest-id',robe_lich_unique_x='script-sensitive'}
local originalResistanceTeaching={['flamemirror robe']='resistfire',['frostmirror robe']='resistfrost',
    ['shockmirror robe']='resistshock',['poisonmirror robe']='resistpoison',
    ["exquisite_robe_drake's pride"]='resistfire'}
local function baselineAudit(migrated)
    for index=10,29 do
        local row=expected[index];local profile=overrides[row[1]];overrides[row[1]]=nil
        local actual=plan(row[1],{id=row[1],kind='clothing',type=4,enchant=row[2],mwscript=sourceScripts[row[1]]or'',enchantCapacity=60})
        overrides[row[1]]=profile
        local ordinary=originalResistanceTeaching[row[1]]or(migrated and row[1]=='extravagant_robe_01_red'and'carry_weight')
        if ordinary then
            assert(actual.allowed and actual.reason=='ok'and equal(actual.teaches,{ordinary}),row[1])
        elseif row[1]=='hortatorrobe'then
            assert(actual.allowed and actual.reason=='ok' and #actual.teaches==1 and actual.teaches[1]=='fortify_magicka',
                'historical generic policy allowed this unique reward before the explicit source correction')
        elseif row[1]=='bm_nordic01_robe_whitewalk'then
            assert(actual.allowed and actual.reason=='ok' and #actual.teaches==1 and actual.teaches[1]=='frost_damage',
                'Whitewalker formerly taught Frost Damage; its new non-damage payload intentionally cannot retain that teaching')
        else assert(not actual.allowed and actual.reason==(expectedOldReason[row[1]] or 'unsupported-effect'),row[1]..': '..tostring(actual.reason))end
    end
end
baselineAudit(false)
package.loaded['openmw.content']={enchantments={records=baseline},magicEffects={records={}},
    spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
baselineAudit(true)
assert(baseline.redasrobe_en.effects[1].id==defs.carryWeight.id)
package.loaded['openmw.core'].magic.enchantments.records=originalCoreRecords
local allowedCount=0
for _,row in ipairs(expected)do
    local record={id=row[1],kind='clothing',type=4,enchant=row[3],mwscript=sourceScripts[row[1]]or'',enchantCapacity=60}
    local actual=plan(row[1],record)
    local wanted=permitted(learningSources[row[1]])
    if learningSources[row[1]] and #wanted==0 then
        assert(not actual.allowed and actual.reason=='nontransferable-effect')
    elseif #wanted>0 then
        allowedCount=allowedCount+1
        assert(actual.allowed and actual.reason=='ok'and equal(actual.teaches,wanted),row[1])
        local knownKeys={};for _,key in ipairs(wanted)do knownKeys[key]=true end
        assert(plan(row[1],record,knownKeys).reason=='already-known')
    elseif row[1]=='hortatorrobe'then
        assert(not actual.allowed and actual.reason=='special-unique')
        assert(#actual.recognized==2,'catalogue recognition does not make a unique source learnable')
        local known=plan(row[1],record,{fortify_magicka=true})
        assert(not known.allowed and known.reason=='special-unique')
        local installed=visible[row[3]]
        for index in ipairs(installed.effects)do
            for _,change in ipairs({'effect','range','magnitude','maximum','duration','trigger','drop','extra'})do
                local altered=copy(installed)
                if change=='effect'then altered.effects[index].id='firedamage'
                elseif change=='range'then altered.effects[index].range=1
                elseif change=='magnitude'then altered.effects[index].magnitudeMin=altered.effects[index].magnitudeMin+1
                elseif change=='maximum'then altered.effects[index].magnitudeMax=altered.effects[index].magnitudeMax+1
                elseif change=='duration'then altered.effects[index].duration=1
                elseif change=='drop'then table.remove(altered.effects,index)
                elseif change=='extra'then altered.effects[#altered.effects+1]=copy(altered.effects[index])
                else altered.type=2 end
                visible[row[3]]=altered;local rejected=plan(row[1],record)
                assert(not rejected.allowed and rejected.reason=='special-unique','Hortator '..change..' '..index)
            end
        end
        visible[row[3]]=installed
        local wrong=copy(record);wrong.enchant=row[2]
        local rejected=plan(row[1],wrong);assert(not rejected.allowed and rejected.reason=='special-unique')
    else
        local expectedReason=sourceScripts[row[1]] and 'script-sensitive' or 'robe-passive'
        assert(not actual.allowed and actual.reason==expectedReason,row[1]..': '..tostring(actual.reason))
    end
    local derived='Generated:robe:'..row[1];local inherited=copy(record);inherited.id=derived
    sections.RequiemSmithingUpgradeCache.variants=sections.RequiemSmithingUpgradeCache.variants or {}
    sections.RequiemSmithingUpgradeCache.variants[derived:lower()]={originalRecordId=row[1],multiplier=1.05}
    local derivedPlan=plan(derived,inherited);assert(derivedPlan.allowed==actual.allowed and derivedPlan.reason==actual.reason)
    local clone='foreign:'..row[1];local copied=copy(record);copied.id=clone
    local cloned=plan(clone,copied);assert(not cloned.allowed and cloned.reason=='item-blocked')
end
assert(allowedCount==16 and table.concat(catalog.learnableKeys(),'|')==catalogueBefore)
nativeRecords.blank_robe={id='blank_robe',kind='clothing',type=4,enchant='',mwscript='',enchantCapacity=60}
local allowed,reason=rules.canEnchantItem({recordId='blank_robe',isValid=function()return true end})
assert(allowed and reason=='ok','robe creation remains within the existing allowed clothing scope')
report('PASS: authentic raw/migrated source evidence uses the expanded catalogue;16 current ordinary robes teach exact reviewed components and13 protected robes deny, including unique Hortator before/after known effects, payload/source changes, registered derivatives and foreign copies; Whitewalker damage removal and blank-robe creation preserved')

-- Exercise the existing shared spell-cost consumer with the installed robe
-- payloads and the real pure-bonus reader, not a second robe cost formula.
local spellCatalog=require('scripts.Requiem.spell_catalog')
local spellRecords={}
for _,meta in ipairs(spellCatalog.spells)do spellRecords[meta.id]={id=meta.id,name=meta.id,cost=100}end
package.loaded['openmw.core'].magic.spells={records=spellRecords}
Actor.EQUIPMENT_SLOT={Helmet=1,Cuirass=2,Greaves=3,Boots=4,LeftPauldron=5,
    RightPauldron=6,LeftGauntlet=7,RightGauntlet=8}
Actor.getEquipment=function()return {}end
Actor.stats.attributes.intelligence=function(target)assert(target==actor);return {modified=30}end
types.Armor.objectIsInstance=function()return false end
package.loaded['scripts.Requiem.armor_weight']={}
package.loaded['openmw.interfaces'].RequiemActorPerks={hasMagicMastery=function()return false end,isActive=function()return false end}
local costs=require('scripts.Requiem.magic_cost_rules')
local api=dofile('scripts/Requiem/magic_cost_api.lua').interface
local schools={
    {'requiem_alt_jump','spellCostReductionAlteration'},
    {'requiem_rest_heal_self_1','spellCostReductionRestoration'},
    {'requiem_firebolt','spellCostReductionDestruction'},
    {'requiem_illusion_night_eye','spellCostReductionIllusion'},
    {'requiem_conj_summon_scamp','spellCostReductionConjuration'},
    {'requiem_absorb_magicka','spellCostReductionMysticism'},
}
for index=11,29 do
    local row=expected[index]
    for _,school in ipairs(schools)do
        for _,global in ipairs({0,20,100})do
            actor.effects={}
            for _,effect in ipairs(visible[row[3]].effects)do actor.effects[effect.id]=effect.magnitudeMin end
            actor.effects[defs.spellCostReduction.id]=(actor.effects[defs.spellCostReduction.id]or 0)+global
            local reduction=global
            for _,effect in ipairs(row[4])do
                if effect[1]=='spellCostReduction' or effect[1]==school[2]then reduction=reduction+effect[2]end
            end
            reduction=math.min(80,reduction)
            local detail=assert(costs.getCostBreakdown(school[1]))
            near(detail.spellCostReductionEffectPercent,reduction)
            near(detail.finalCostRaw,100-reduction)
            near(api.getFinalCost(school[1]),100-reduction)
            near(costs.getChannelCost(school[1],.2),.2*(1-reduction/100))
            near(api.getChannelCost(school[1],.2),.2*(1-reduction/100))
        end
    end
end
actor.effects={}
for _,school in ipairs(schools)do
    near(costs.getCostBreakdown(school[1]).spellCostReductionEffectPercent,0)
    near(api.getFinalCost(school[1]),100)
    near(api.getChannelCost(school[1],.2),.2)
end
report('PASS: nineteen installed magical robe payloads use the actual shared cost/pure-bonus owners; all six schools, dual-school Redas, generic Erur-Dan, Drake Mysticism/Woe Conjuration/Whitewalker Illusion isolation, additive global bonuses under80% cap, ordinary/channel/UI amounts and removal')
