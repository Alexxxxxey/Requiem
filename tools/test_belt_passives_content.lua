-- Actual worn-item LOAD and existing AR/resource/carry owners with modeled engine APIs.
-- Native equipping, dialogue, save gameplay and inventory presentation are UNTESTED.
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
local cfg=assert(balance.enchantingMvp.beltPassives)
local defs=balance.pureBonuses.effects
-- Independent approval/source mapping, rather than values read back from config.
local expected={
    {'first barrier belt','first barrier_en','requiem_belt_first_barrier_en','shield',5},
    {'second barrier belt','second barrier_en','requiem_belt_second_barrier_en','shield',10},
    {'third barrier belt','third barrier_en','requiem_belt_third_barrier_en','shield',15},
    {'brawlers_belt','shield_en','requiem_belt_brawlers_en','shield',5},
    {"hunter's belt",'second barrier_en','requiem_belt_hunters_en','shield',10},
    {'champion belt','third barrier_en','requiem_belt_champion_en','shield',15},
    {'feather belt','feather_en','requiem_belt_feather_en','carryWeight',20},
    {'blood belt','blood gift_en','requiem_belt_blood_en','maxHealth',25},
    {'belt of vigor','vigor_en','requiem_belt_vigor_en','maxFatigue',25},
    {"belt of orc's strength","orc's strength_en",'requiem_belt_orc_strength_en','allMeleeDamage',10},
    {'belt of charisma','charisma_en','requiem_belt_charisma_en','speechChecks',5},
    {'belt of feet of notorgo','feet of notorgo_en','requiem_belt_notorgo_en','movementSpeed',5},
    {'belt of fortitude','fortitude_en','requiem_belt_fortitude_en','impactResistance',20},
    {'belt of iron will','iron will_peakstar_en','requiem_belt_iron_will_en','resistmagicka',10},
    {'belt of nimbleness','nimbleness_en','requiem_belt_nimbleness_en','staminaCostReduction',10},
    {'belt of wisdom','wisdom_en','requiem_belt_wisdom_en','maxMagicka',25},
    {"bugharz's belt","orc's strength_en",'requiem_belt_bugharz_en','allMeleeDamage',10},
    {"herder's belt",'first barrier_en','requiem_belt_herders_en','shield',5},
    {'khan belt','fourth barrier_en','requiem_belt_khan_en','shield',20},
    {'hortatorbelt','hortatorbelt_uniq','requiem_belt_hortator_en','maxMagicka',50},
    {'artifact_belt_of_heartfire','ward of uthol','requiem_belt_heartfire_art_en','maxHealth',25,
        {{'maxFatigue',25},{'resistfire',20},{'resistpoison',20}}},
    {'belt of heartfire','ward of uthol','requiem_belt_heartfire_en','maxHealth',25,
        {{'maxFatigue',25},{'resistfire',20},{'resistpoison',20}}},
    {'extravagant_belt_hf','ward of uthol','requiem_belt_heartfire_ext_en','maxHealth',25,
        {{'maxFatigue',25},{'resistfire',20},{'resistpoison',20}}},
    {"belt of balyna's soothing balm","balyna's soothing balm_en",'requiem_belt_balyna_en','healthRegeneration',25},
    {'life belt',"veloth's benison_en",'requiem_belt_life_en','healthRegeneration',50},
    {'hearth belt','hearth heal_en','requiem_belt_hearth_en','healthRegeneration',75},
    {'belt_goval','belt_goval_en','requiem_belt_ralen_en','speechChecks',10},
    {'peakstar_belt_unique','iron will_peakstar_en','requiem_belt_peakstar_en','resistmagicka',15,{{'impactResistance',10}}},
    {"watcher's belt",'sanctuary_en','requiem_belt_watchers_en','shield',5},
    {"father's belt","father's hand_en",'requiem_belt_fathers_en','shield',10},
    {'belt of the armor of god','armor of god_en','requiem_belt_armor_god_en','shield',20,{{'resistmagicka',10}}},
    {"malipu_ataman's_belt",'malipu-ataman_en','requiem_belt_malipu_en','healthRegeneration',50,{{'staminaCostReduction',10}}},
    {'belt of free action','free action_en','requiem_belt_free_action_en','impactResistance',30},
    {'belt of jack of trades','jack of trades_en','requiem_belt_jack_trades_en','lockpickingPrecision',10,
        {{'speechChecks',5},{'barter',5}}},
    {'belt of northern knuck knuck','knuckle luck_en','requiem_belt_knuck_knuck_en','handToHandDamage',5},
    {'bone guard belt','bone guard_en','requiem_belt_bone_guard_en','undeadSummonDuration',25},
    {"founder's belt","founder's belt_en",'requiem_belt_founders_en','maxHealth',25,
        {{'maxFatigue',25},{'resistpoison',20}}},
    {'linus_iulus_stendarran_belt','stendarran blessing_en','requiem_belt_linus_en','bluntDamage',10,
        {{'unarmoredArmor',10}}},
    {'scamp slinker belt','summon scamp_en','requiem_belt_scamp_slinker_en','daedraSummonDuration',25},
    {'seizing','seizing_en','requiem_belt_seizing_en','carryWeight',50},
    {'stendarran belt','stendarran blessing_en','requiem_belt_stendarran_en','bluntDamage',10,
        {{'unarmoredArmor',10}}},
}
local teaches={
    ['first barrier belt']='shield',['second barrier belt']='shield',['third barrier belt']='shield',
    brawlers_belt='shield',["hunter's belt"]='shield',['champion belt']='shield',
    ['blood belt']='fortify_health',['belt of vigor']='fortify_stamina',
    ["herder's belt"]='shield',['khan belt']='shield',
}
local uniqueSources={hortatorbelt='fortify_magicka',['belt of the armor of god']='shield'}
local function payload(row)
    local effects={{row[4],row[5]}}
    for _,effect in ipairs(row[6] or {})do effects[#effects+1]=effect end
    return effects
end
assert(#cfg.profiles==41)
local byRecord={}
for _,p in ipairs(cfg.profiles)do assert(not byRecord[p.recordId]);byRecord[p.recordId]=p end
for _,row in ipairs(expected)do
    local p=assert(byRecord[row[1]])
    assert(p.sourceClothingType==3 and p.sourceEnchantmentId==row[2] and p.enchantmentId==row[3])
    assert(p.sourceFile==(row[1]=='belt_goval' and 'Tribunal.esm' or nil))
    local effects=payload(row)
    assert(#p.effects==#effects,row[1]..' payload length')
    for index,effect in ipairs(effects)do
        local configured=p.effects[index]
        assert((configured.key or configured.id)==effect[1] and configured.magnitude==effect[2],row[1])
        if effect[1]=='shield'then assert(configured.id=='shield' and not configured.key,
            'ordinary AR uses native Shield, never the projectile Ward controller')end
    end
    local teach=learningSources[row[1]]
    assert(p.disenchantable==(teach~=nil))
    if teach then
        local configured=type(p.teaches)=='table'and p.teaches or{p.teaches}
        assert(p.reason==(teaches[row[1]]and'reviewed-belt-passive'or'reviewed-ordinary-passive')
            and p.trigger=='constant' and equal(configured,teach))
    else assert(p.reason==(uniqueSources[row[1]]and'special-unique'or'belt-passive') and p.teaches==nil)end
end
local source=read('scripts/Requiem/content.lua')
local pureBody=assert(source:match('(local function registerPureEffect%b().-)\nlocal function registerWornItemPassives'))
local wornBody=assert(source:match('(local function registerWornItemPassives%b().-)\nlocal function registerSanguineArtifacts'))
local wrappers=assert(source:match('(local function registerSanguineArtifacts%b().-)\nlocal function registerTestSpell'))
local loadBody=assert(source:match('local function onContentFilesLoaded%b()(.*)'))
assert(assert(loadBody:find('registerPureEffect(key, def)',1,true))<assert(loadBody:find('registerBeltPassives()',1,true)))
local localization=compile('return '..assert(source:match('local effectLocalization = (%b{})')), {})
local function strings(lang)
    local out={};for key,value in ('\n'..read('l10n/Requiem/'..lang..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not out[key],lang..' duplicate '..key);out[key]=value
    end;return out
end
local originalEffects={['ward of uthol']='fortifyhealth',["balyna's soothing balm_en"]='restorehealth',
    ["veloth's benison_en"]='restorehealth',['hearth heal_en']='restorehealth',
    belt_goval_en='fortifyattribute',sanctuary_en='sanctuary',["father's hand_en"]='sanctuary',
    ['armor of god_en']='shield',['malipu-ataman_en']='restorehealth',feather_en='feather',['blood gift_en']='fortifyhealth',vigor_en='fortifyfatigue',
    ["orc's strength_en"]='fortifyattribute',charisma_en='fortifyattribute',
    ['feet of notorgo_en']='fortifyattribute',fortitude_en='fortifyattribute',
    ['iron will_peakstar_en']='fortifyattribute',nimbleness_en='fortifyattribute',
    wisdom_en='fortifyattribute',hortatorbelt_uniq='fortifymagicka'}
local english=strings('en')
local visible,magic
for _,lang in ipairs({'ru','en'})do
    local text=strings(lang)
    local templates={shield={id='shield',name='Native shield',description='Ordinary AR',icon='native-shield'},
        resistmagicka={id='resistmagicka',name='Native Magic Resistance',icon='native-magic-resistance'}}
    for _,def in pairs(defs)do
        local id=def.template or 'fortifymagicka'
        templates[id]=templates[id] or {id=id,name='Native '..id,icon='native-'..id}
    end
    local originals,enchants={},{}
    for _,row in ipairs(expected)do
        if not originals[row[2]]then
            local original={id=row[2],type=2,cost=17,charge=85,isAutocalc=true,
                effects={{id=originalEffects[row[2]] or 'shield',range=0,area=0,duration=30,magnitudeMin=5,magnitudeMax=20}}}
            originals[row[2]]=original;enchants[row[2]]=original
        end
    end
    local foreign={id='foreign_no_belt',effects={{id='resistfire',magnitudeMin=7,magnitudeMax=7}}}
    enchants.foreign_no_belt=foreign
    local before=copy(originals)
    local shieldBefore=copy(templates.shield)
    local content={magicEffects={records=templates},enchantments={records=enchants,TYPE={ConstantEffect=3}},
        spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
    local env={content=content,balance=balance,pureEffects=defs,effectLocalization=localization,
        L=function(key)return assert(english[key])end,LPreferred=function(key)return assert(text[key])end,
        requiemDebugEnabled=function()return false end}
    local registerPure=compile(pureBody..'\nreturn registerPureEffect',env)
    for key,def in pairs(defs)do registerPure(key,def)end
    local all=assert(defs.allMeleeDamage)
    assert(all.id=='requiem_fortify_all_melee_damage' and not all.allowsEnchanting and not all.allowsSpellmaking)
    local mapping=assert(localization.allMeleeDamage)
    assert(templates[all.id].name==text[mapping.name] and templates[all.id].description==text[mapping.description])
    for _,key in ipairs({'undeadSummonDuration','daedraSummonDuration'})do
        local definition=assert(defs[key],key)
        local effect=assert(templates[definition.id]);local translated=assert(localization[key],key)
        assert(definition.preferredLocale and not definition.allowsEnchanting and not definition.allowsSpellmaking)
        assert(effect.name==text[translated.name] and effect.description==text[translated.description])
        assert(effect.hasMagnitude and effect.hasDuration and not effect.hasSkill and not effect.hasAttribute)
        assert(not effect.allowsEnchanting and not effect.allowsSpellmaking)
    end
    local register=compile(wornBody..'\n'..wrappers..'\nreturn registerBeltPassives',env)
    assert(register()==41)
    local installed={}
    for _,row in ipairs(expected)do
        local record=assert(enchants[row[3]])
        installed[row[3]]=record
        assert(record.template==originals[row[2]])
        assert(record.type==3 and record.cost==0 and record.charge==0 and not record.isAutocalc)
        local effects=payload(row)
        assert(#record.effects==#effects)
        for index,expectedEffect in ipairs(effects)do
            local e=record.effects[index]
            local key,magnitude=expectedEffect[1],expectedEffect[2]
            assert(e.id==(defs[key] and defs[key].id or key) and e.magnitudeMin==magnitude and e.magnitudeMax==magnitude)
            assert(e.range==0 and e.area==0 and e.duration==0 and not e.affectedSkill and not e.affectedAttribute)
            assert(e.id~='fortifyattribute' and e.id~='fortifyskill' and e.id~='reflect' and e.id~='sanctuary')
        end
        assert(enchants[row[2]]==originals[row[2]] and equal(originals[row[2]],before[row[2]]),
            'belt LOAD must preserve the shared native source '..row[2])
    end
    assert(enchants.foreign_no_belt==foreign and equal(templates.shield,shieldBefore))
    package.loaded['openmw.content']=content
    package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
    dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
    for id,record in pairs(installed)do assert(enchants[id]==record,'later pure migration replaced belt '..id)end
    -- The old common migration still handles unrelated native Fortify/Feather
    -- sources. Its existing policy does not make a private belt modify them.
    for id,original in pairs(originals)do
        assert(equal(original,before[id]),'source object mutated by later migration '..id)
        if id=='feather_en' or id=='blood gift_en' or id=='vigor_en' or id=='hortatorbelt_uniq'then
            assert(enchants[id].template==original)
        elseif id=='ward of uthol'then assert(enchants[id].template==original)
        else assert(enchants[id]==original)end
    end
    visible,magic=enchants,templates
end
report('PASS: forty-one exact belt mappings; private CE zero-cost/charge Self payloads, RU/EN all-melee effect, native Shield and shared sources preserved, pure registration order and later migration')

local actor={effects={},equipment={},type={}}
local Actor={EQUIPMENT_SLOT={},objectIsInstance=function(a)return a==actor end,
    activeEffects=function(a)return {getEffect=function(_,id)return {magnitude=a.effects[id] or 0}end}end,
    activeSpells=function()return {}end,getEquipment=function(a)return a.equipment end}
local NPC={objectIsInstance=function(a)return a==actor end}
local Creature={objectIsInstance=function()return false end}
local Armor={objectIsInstance=function(item)return item and item.armor==true end}
local Player=actor.type
package.loaded['openmw.types']={Actor=Actor,NPC=NPC,Creature=Creature,Armor=Armor,Player=Player}
local pure=require('scripts.Requiem.pure_bonuses')
local derived=require('scripts.Requiem.derived_attributes')
for _,row in ipairs({{'carryWeight',20},{'carryWeight',50},{'maxHealth',25},{'maxFatigue',25},{'maxMagicka',25},{'maxMagicka',50}})do
    actor.effects={};actor.effects[defs[row[1]].id]=row[2]
    local equipped=pure.get(actor)
    near(equipped[row[1]],row[2])
    for _,key in ipairs({'carryWeight','maxHealth','maxFatigue','maxMagicka'})do
        if key~=row[1]then near(equipped[key],0)end
    end
    actor.effects[defs[row[1]].id]=nil;near(pure.get(actor)[row[1]],0)
end

local numeric=function(v,f)return tonumber(v)or f or 0 end
local resources={health={base=100,modifier=7,current=60},magicka={base=100,modifier=0,current=40},
    fatigue={base=100,modifier=9,current=60}}
Actor.stats={dynamic={}}
for key,stat in pairs(resources)do Actor.stats.dynamic[key]=function()return stat end end
local attrEnv={Actor=Actor,self=actor,Player=Player,ownedResourceModifier={},EPSILON=1e-7,
    nativeKnockout={isActive=function()return false end,snapshot=function()return {offset=0}end},
    number=numeric,derived=derived,core={getGMST=function()return 5 end},
    EFFECT={Feather='feather',Burden='burden'},corrections={},
    require=function(name)assert(name=='scripts.Requiem.armor_weight');return {getInventoryTotals=function()return {totalCorrection=0}end}end}
attrEnv.modifyEffectTo=function(_,id,magnitude)attrEnv.corrections[id]=magnitude end
local attrSource=read('scripts/Requiem/attribute_effects.lua')
local maxOwner=compile(between(attrSource,'local function applyMaximumResourceBonus','local function applyCarryReplacement')
    ..'\nreturn applyPureMaximumResources',attrEnv)
actor.effects={[defs.maxHealth.id]=25,[defs.maxFatigue.id]=25}
local maxima=maxOwner(pure.get(actor))
near(maxima.health,132);near(maxima.fatigue,134);near(resources.health.current,85);near(resources.fatigue.current,85)
maxOwner(pure.get(actor));near(resources.health.current,85);near(resources.fatigue.current,85)
actor.effects={};maxOwner(pure.get(actor));near(resources.health.modifier,7);near(resources.fatigue.modifier,9)
near(resources.health.current,60);near(resources.fatigue.current,60)
local carryOwner=compile(between(attrSource,'local function applyCarryReplacement','local function ')
    ..'\nreturn applyCarryReplacement',attrEnv)
local without=carryOwner(30,pure.get(actor))
for _,value in ipairs({20,50,0})do
    actor.effects={[defs.carryWeight.id]=value};near(carryOwner(30,pure.get(actor)),without+value)
end
actor.effects={};near(carryOwner(30,pure.get(actor)),without)

local armorEnv={Actor=Actor,NPC=NPC,Creature=Creature,Armor=Armor,self=actor,pure=pure,
    core={magic={EFFECT_TYPE={Shield='shield'}}},baseCombat={getArmorRating=function()return 0 end},
    ARMOR_RATING_SLOTS={},I={Combat={}},DEBUG_LOGGING=false,
    mageArmorRuntime={getRating=function()return 0 end},
    require=function(name)assert(name=='scripts.Requiem.mage_armor_state');return {armored=function()return false end}end,
    DAMAGE_REDUCTION_PER_AR=balance.combat.armorRating.damageReductionPerAR,
    MAX_DAMAGE_REDUCTION=balance.characterSheet.caps.physicalDamageReductionPercent/100,
    MAX_ARMOR_PENETRATION=balance.characterSheet.caps.armorPenetrationPercent/100}
local combat=read('scripts/Requiem/combat.lua')
local armor=compile(between(combat,'local function getArmorRating(actor','local function getRequiemDefenseDisplayStats')
    ..'\nreturn getArmorRating',armorEnv)
armorEnv.getArmorRating=armor
local defense=compile(between(combat,'local function getRequiemDefenseDisplayStats','local function getAttackTypeName')
    ..'\nreturn getRequiemDefenseDisplayStats',armorEnv)
for _,value in ipairs({5,10,15,20,0})do
    actor.effects={shield=value}
    near(armor(actor),value)
    near(defense(actor).damageReductionPercent,value*balance.combat.armorRating.damageReductionPerAR*100)
end
actor.effects.shield=1000;near(defense(actor).damageReductionPercent,80)
report('PASS: existing live pure/resource/carry owners apply and remove20 carry/25HP/25Fatigue without touching other resources or external modifiers; native Shield adds ordinary AR5/10/15/20 under common80% cap')

-- The second batch reuses the live max-resource owner: both different
-- Magicka magnitudes replace one owned modifier without duplicate payment.
for _,value in ipairs({25,50,0})do
    actor.effects={[defs.maxMagicka.id]=value}
    local beforeHealth,beforeFatigue=resources.health.current,resources.fatigue.current
    local result=maxOwner(pure.get(actor))
    near(result.magicka,100+value);near(resources.magicka.current,40+value)
    near(resources.health.current,beforeHealth);near(resources.fatigue.current,beforeFatigue)
    maxOwner(pure.get(actor));near(resources.magicka.current,40+value)
end
local clamp=function(v,a,b)return math.max(a,math.min(b,v))end
local knockout={isActive=function()return false end}
local movementSource=read('scripts/Requiem/movement.lua')
local movementEnv={Actor=Actor,self=actor,types={Creature=Creature},pure=pure,derived=derived,
    cfg=balance.movement,speedCfg=balance.derivedAttributes.speed,number=numeric,clamp=clamp,EPSILON=1e-7,
    core={getGMST=function(id)return id:find('Min',1,true)and 100 or 200 end},
    armorSpeedMultiplier=function()return 1 end,evasionMovementSpeedBonusPercent=function()return 0 end,
    intoxicationMovementMultipliers=function()return 1,1 end}
local movement=compile(between(movementSource,'local function calculateMovementTarget',
    'local function npcExternalSpeedComponents')..'\nreturn calculateMovementTarget',movementEnv)
for _,sprinting in ipairs({false,true})do
    actor.effects={};local _,_,_,_,baseline=movement(30,0,sprinting,false)
    actor.effects={[defs.movementSpeed.id]=5}
    local _,_,_,_,boosted=movement(30,0,sprinting,false)
    near(boosted,baseline*1.05);near(pure.get(actor,'movementSpeedPercent').movementSpeedPercent,5)
    actor.effects={};local _,_,_,_,removed=movement(30,0,sprinting,false);near(removed,baseline)
end

-- Weapon/block costs use their existing readers. The same effect does not
-- lower unarmed costs or sustained sprint drain.
local staminaEnv={self=actor,pure=pure,I={},number=numeric,EPSILON=1e-7,
    nativeKnockout=knockout,getFatigue=function()return resources.fatigue end}
local spend=compile(between(read('scripts/Requiem/combat_stamina.lua'),
    'local function racialStaminaCostMultiplier','local function refundFatigue')..'\nreturn spendFatigue',staminaEnv)
local block=compile(between(read('scripts/Requiem/guard.lua'),
    'local function perkGuardFatigueMultiplier','local function ')..'\nreturn perkGuardFatigueMultiplier',
    {self=actor,Player=Player,I={}})
local guardBody=between(read('scripts/Requiem/guard.lua'),'local function racialGuardFatigueMultiplier',
    'local function holdFatiguePerSecond')
local guard=compile(guardBody..'\nreturn contactFatigueCost',
    {self=actor,pure=pure,I={},cfg=balance.combat.guard,perkGuardFatigueMultiplier=block})
Actor.canMove=function()return true end;Actor.isSwimming=function()return false end
actor.controls={run=true}
local drain=compile(between(movementSource,'local function drainMovementFatigue','local function logNpcState')
    ..'\nreturn drainMovementFatigue',{
    Actor=Actor,self=actor,types={Creature=Creature},pure=pure,cfg=balance.movement,number=numeric,
    nativeKnockout=knockout,isMoving=function()return true end,
    athleticsFatigueMultiplier=function()return 1 end,armorFatigueMultiplier=function()return 1 end})
actor.effects={};resources.fatigue.current=500
local ordinaryBlock=guard({kind='shield'},50,0)
local ordinarySprint=drain(1,0,0,true,false)
actor.effects={[defs.staminaCostReduction.id]=10};resources.fatigue.current=500
near(spend(100,{weapon=true}),90);near(resources.fatigue.current,410)
near(spend(100,{weapon=false}),100);near(resources.fatigue.current,310)
near(guard({kind='shield'},50,0),ordinaryBlock*.9)
near(drain(1,0,0,true,false),ordinarySprint)
actor.effects={};near(spend(100,{weapon=true}),100);near(guard({kind='shield'},50,0),ordinaryBlock)

-- Native MR keeps the actual weakness/common-cap accounting, rather than
-- adding a separate resistance layer for this belt.
local resistance=compile(between(attrSource,'local function rawPositiveEffectMagnitude',
    'local function getOrdinaryElementalResistance')..'\nreturn resistanceSnapshot',{
    number=numeric,applied={},EFFECT={ResistFire='resistfire',ResistFrost='resistfrost',ResistShock='resistshock'},
    effectMagnitude=function(id)return actor.effects[id]or 0 end,
    positiveEffectMagnitude=function(id)return math.max(0,actor.effects[id]or 0)end})
for _,case in ipairs({{10,0,10},{80,0,80},{100,0,90},{10,20,-10},{0,0,0}})do
    actor.effects={resistmagicka=case[1],weaknesstomagicka=case[2]}
    local result=resistance('resistmagicka','weaknesstomagicka','capMagic','postMagic',
        balance.characterSheet.caps.magicResistancePercent)
    near(result.effective,case[3]);near(result.raw,case[1])
end

-- Real deterministic Impact Resistance uses this same pure-effect ID and its
-- existing75% ceiling for both stagger and knockdown force reduction.
for index,key in ipairs({'Helmet','Cuirass','Greaves','Boots','LeftPauldron','RightPauldron','LeftGauntlet','RightGauntlet'})do
    Actor.EQUIPMENT_SLOT[key]=index
end
Player.objectIsInstance=function(a)return a==actor end
local impactSource=read('scripts/Requiem/impact_model.lua')
local impact=compile('local M={}\n'..between(impactSource,'local IMPACT_BODY_SLOTS',
    'local function targetSizeMultiplier')..'\nreturn M.calculateImpactResistance',{
    Actor=Actor,Armor=Armor,Player=Player,NPC=NPC,I={},cfg=balance.combat.impact,number=numeric,clamp=clamp,
    armorWeightModel={getItemBreakdown=function()error('fixture has no equipped armor')end}})
actor.equipment={}
for _,case in ipairs({{0,0},{20,.2},{30,.3},{100,.75},{0,0}})do
    actor.effects={[defs.impactResistance.id]=case[1]}
    local result=impact(actor)
    near(result.externalResistance,case[1]/100);near(result.resistance,case[2]);near(result.forceMultiplier,1-case[2])
end

-- Peakstar's two installed native effects remain independent: MR15 uses the
-- ordinary weakness/cap owner and Impact10 uses the shared force owner once.
for _,role in ipairs({Player,NPC})do
    actor.type=role;actor.equipment={};actor.effects={}
    for _,effect in ipairs(visible.requiem_belt_peakstar_en.effects)do
        actor.effects[effect.id]=(actor.effects[effect.id]or 0)+effect.magnitudeMin
    end
    near(actor.effects.resistmagicka,15)
    local magicRes=resistance('resistmagicka','weaknesstomagicka','capMagic','postMagic',
        balance.characterSheet.caps.magicResistancePercent)
    near(magicRes.effective,15)
    actor.effects.weaknesstomagicka=20
    near(resistance('resistmagicka','weaknesstomagicka','capMagic','postMagic',
        balance.characterSheet.caps.magicResistancePercent).effective,-5)
    local result=impact(actor);near(result.externalResistance,.1);near(result.forceMultiplier,.9)
    actor.effects[defs.impactResistance.id]=80;near(impact(actor).resistance,.75)
    actor.effects={};near(impact(actor).resistance,0)
    near(resistance('resistmagicka','weaknesstomagicka','capMagic','postMagic',
        balance.characterSheet.caps.magicResistancePercent).effective,0)
end
actor.type=Player
report('PASS: installed Peakstar MR15/Impact10 for Player/NPC uses existing independent weakness/cap75/removal owners')

-- Actual dialogue checks receive the fixed5 points while retaining the raw
-- skill and the Silver Tongue scaling requirement.
local speechSource=read('scripts/Requiem/speechcraft.lua')
local silver=false
local dialogue=compile(between(speechSource,'local function effectiveDialogueSpeech',
    'local function playerCombatThreat')..'\nreturn effectiveDialogueSpeech',{
    self=actor,balance=balance,cfg=balance.speechcraft,pureBonuses=pure,number=numeric,clamp=clamp,
    playerSkill=function(id)assert(id=='speechcraft');return 30 end,
    speechcraftPerks=function()return {silverTongue=silver}end})
for _,value in ipairs({5,10,0})do
    actor.effects={[defs.speechChecks.id]=value}
    for _,owned in ipairs({false,true})do
        silver=owned
        local total,raw,skill,perk,magicBonus=dialogue()
        near(raw,30);near(skill,owned and 30 or 0);near(magicBonus,value)
        near(total,skill+perk+value);near(pure.get(actor,'barterPercent').barterPercent,0)
    end
end
report('PASS: second-batch live owners apply/remove Magicka25/50, movement5%, weapon/block costs-10% with unarmed/sprint isolation, native MR10/common90% cap/weaknesses, Impact Resistance20/common75% cap, dialogue5 with raw skill/perk gate intact')

-- The final composite Jack of Trades uses three independent existing owners.
-- Precision changes strain only; barter changes prices, never raw Speechcraft.
local lockSource=read('scripts/Requiem/security_lockpicking_global.lua')
local precision=compile(between(lockSource,'local function lockpickingPrecision',
    'local function applyStrain')..'\nreturn strainDamageRate',{
    pure=pure,number=numeric,mini=balance.security.overhaul.minigame,
    valid=function(a)return a==actor end})
local economySource=read('scripts/Requiem/economy_barter_probe.lua')
local economy=compile(between(economySource,'local function dispositionTo','local function baseValue')
    ..'\n'..between(economySource,'local function priceFor','local function quoteSpellPurchase')
    ..'\nreturn {factor=tradeFactor,price=priceFor}',{
    self=actor,NPC=NPC,Creature=Creature,pureBonuses=pure,balance=balance,tradeCfg=balance.economy.trade,
    clamp=clamp,number=numeric,haggleMath=require('scripts.Requiem.economy_haggling'),
    playerSpeechcraft=function()return 30 end,speechcraftPerks=function()return {}end,
    oppositeSexMerchant=function()return false end})
NPC.getDisposition=function()return 50 end
local session={player=actor,tier=2,record={quality=1}}
actor.effects={};local baseStrain=precision(session)
local baseFactor,baseSpeech,baseHaggle,_,basePerks,baseOpposite,baseBarter=economy.factor(actor)
local baseBuy=economy.price(1000,baseFactor,true,basePerks,baseOpposite,baseBarter)
local baseSell=economy.price(1000,baseFactor,false,basePerks,baseOpposite,baseBarter)
actor.effects={[defs.lockpickingPrecision.id]=10,[defs.speechChecks.id]=5,[defs.barter.id]=5}
near(precision(session),baseStrain*.9)
local factor,raw,haggle,_,perks,opposite,barter=economy.factor(actor)
near(raw,baseSpeech);assert(haggle==baseHaggle);near(factor,baseFactor);near(barter,5)
assert(economy.price(1000,factor,true,perks,opposite,barter)<baseBuy)
assert(economy.price(1000,factor,false,perks,opposite,barter)>baseSell)
for _,owned in ipairs({false,true})do
    silver=owned
    local total,rawSpeech,skill,perk,magicBonus=dialogue()
    near(rawSpeech,30);near(skill,owned and 30 or 0);near(magicBonus,5);near(total,skill+perk+5)
end
-- Removing only Precision keeps social values; removing Barter keeps dialogue.
actor.effects[defs.lockpickingPrecision.id]=nil;near(precision(session),baseStrain)
near(select(7,economy.factor(actor)),5);near(select(5,dialogue()),5)
actor.effects[defs.barter.id]=nil
near(select(7,economy.factor(actor)),0);near(select(5,dialogue()),5)
actor.effects={};near(precision(session),baseStrain);near(select(5,dialogue()),0)

-- The Founder's Belt uses the same positive live maximum-resource owner as
-- Heartfire; its native Poison Resistance retains ordinary cap/weakness rules.
resources.health.current=60;resources.fatigue.current=60
actor.effects={[defs.maxHealth.id]=25,[defs.maxFatigue.id]=25,resistpoison=20}
maxOwner(pure.get(actor));near(resources.health.current,85);near(resources.fatigue.current,85)
for _,case in ipairs({{20,0,20},{20,30,-10},{150,0,100},{0,0,0}})do
    actor.effects.resistpoison=case[1];actor.effects.weaknesstopoison=case[2]
    local snapshot=resistance('resistpoison','weaknesstopoison','capPoison','postPoison',
        balance.characterSheet.caps.poisonResistancePercent)
    near(snapshot.effective,case[3])
end
actor.effects={};maxOwner(pure.get(actor));near(resources.health.current,60);near(resources.fatigue.current,60)

-- Both Stendarran IDs share a family bonus, but keep independent private ENCHs.
-- Execute actual Combat attribute and unarmored-qualification owners.
local W={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,BluntOneHand=3,
    BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
    MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13}
local Weapon={TYPE=W}
local meleeProfiles={};for kind=0,8 do meleeProfiles[kind]={}end
local attributeOwners=compile(between(combat,'local function getMeleeAttributeDamageData',
    'local function resolveArmorRecord')..'\nreturn {melee=getMeleeAttributeDamageData,unarmed=getHandToHandFlatBonus}',{
    pure=pure,derived=derived,Weapon=Weapon,MELEE_DAMAGE_PROFILES=meleeProfiles,
    getStrength=function()return 30 end,getAgility=function()return 30 end})
for _,value in ipairs({10,0})do
    actor.effects={[defs.bluntDamage.id]=value}
    for kind=0,8 do near(attributeOwners.melee(actor,kind),(kind>=3 and kind<=5)and 1+value/100 or 1)end
    near(attributeOwners.unarmed(actor),0)
end
Actor.EQUIPMENT_SLOT.CarriedLeft=9;Actor.EQUIPMENT_SLOT.CarriedRight=10
local armorState=dofile('scripts/Requiem/mage_armor_state.lua')
armorEnv.ARMOR_RATING_SLOTS=armorState.slots
armorEnv.require=function(name)assert(name=='scripts.Requiem.mage_armor_state');return armorState end
armorEnv.I.Combat.getEffectiveArmorRating=function(item)return item.rating or 0 end
actor.effects={[defs.unarmoredArmor.id]=10};actor.equipment={};near(armor(actor),10)
actor.equipment[Actor.EQUIPMENT_SLOT.Cuirass]={clothing=true};near(armor(actor),10)
for _,entry in ipairs(armorState.slots)do
    actor.equipment={[entry.slot]={armor=true,rating=0}};near(armor(actor),0)
    actor.equipment={};near(armor(actor),10)
end
actor.equipment={[Actor.EQUIPMENT_SLOT.Helmet]={armor=true,rating=0},
    [Actor.EQUIPMENT_SLOT.Boots]={armor=true,rating=0},
    [Actor.EQUIPMENT_SLOT.CarriedLeft]={armor=true,rating=0}};near(armor(actor),0)
actor.equipment={};actor.effects={};near(armor(actor),0)

-- Northern Knuck-Knuck supplies flat5 through the real successful human H2H
-- Health normalization, regardless of the native Health/Fatigue input branch.
local unarmedEnv={pure=pure,derived=derived,number=numeric,clamp=clamp,
    getHandToHandFlatBonus=attributeOwners.unarmed,getWeaponSkillValue=function()return 10 end,
    isHumanUnarmedAttack=function(a)return a.attacker==actor and not a.weapon end,
    rescuedAttacks={},glancingAttacks={},DEBUG_LOGGING=false,
    classifyMeleeAttack=function()return 'NORMAL',1,.5 end,
    core={getGMST=function(id)return id=='fMinHandToHandMult'and .1 or .5 end},
    require=function(name)assert(name=='scripts.Requiem.explicit_skill_effects');return {attackDamageMultiplier=function()return 1 end}end}
unarmedEnv.UNARMED_REFERENCE_SKILL_EQUIVALENT=assert(tonumber(balance.combat.handToHand.referenceSkillEquivalent))
unarmedEnv.UNARMED_HEALTH_DAMAGE_SCALE=assert(tonumber(balance.combat.handToHand.healthDamageScale))
unarmedEnv.UNARMED_FATIGUE_DAMAGE_SCALE=assert(tonumber(combat:match('local UNARMED_FATIGUE_DAMAGE_SCALE = ([%d%.]+)')))
local normalizeUnarmed=compile(between(combat,'local function getHandToHandDamageForCharge',
    'local function convertFailedUnarmedAttack')..'\nreturn normalizeHumanUnarmedDamage',unarmedEnv)
actor.effects={}
local healthInput={attacker=actor,successful=true,strength=.2,damage={health=10}}
normalizeUnarmed(healthInput)
for _,resource in ipairs({'health','fatigue'})do
    actor.effects={};local attack={attacker=actor,successful=true,strength=.2,damage={[resource]=10}}
    normalizeUnarmed(attack);local baseline=attack.damage.health;near(attack.damage.fatigue,0)
    near(baseline,healthInput.damage.health)
    actor.effects={[defs.handToHandDamage.id]=5}
    attack={attacker=actor,successful=true,strength=.2,damage={[resource]=10}}
    normalizeUnarmed(attack);near(attack.damage.health,baseline+5);near(attack.damage.fatigue,0)
    actor.effects={};attack={attacker=actor,successful=true,strength=.2,damage={[resource]=10}}
    normalizeUnarmed(attack);near(attack.damage.health,baseline);near(attack.damage.fatigue,0)
end
report('PASS: final belt live owners preserve Jack Precision/social boundaries and raw skill gates, Founder resources/Poison Resistance, all3 blunt families only, strict no-armor/no-shield Stendarran AR, flat5 Health-only H2H from either native resource input, Impact30/common75% cap and carry50 removal')

-- Third-batch regeneration uses the complete production owner. The combat
-- resource multiplier must never affect health regeneration.
local regenResources={base=100,modifier=0,current=50}
local regenActor={type=Player,effects={},combat=false,inRange=true}
local regenActorApi={stats={dynamic={health=function(a)assert(a==regenActor);return regenResources end}},
    activeEffects=function(a)return {getEffect=function(_,id)return {magnitude=a.effects[id]or 0}end}end,
    isInActorsProcessingRange=function(a)return a.inRange end,
    isInCombat=function(a)return a.combat end}
local regenInterfaces={RequiemResourceRegen={getMultiplier=function()error('health must ignore combat resource regeneration')end}}
local regen=dofile -- Retain native require boundaries while executing the whole existing owner.
local savedTypes,savedSelf,savedInterfaces=package.loaded['openmw.types'],package.loaded['openmw.self'],package.loaded['openmw.interfaces']
package.loaded['openmw.types']={Actor=regenActorApi,Player=Player}
package.loaded['openmw.self']=regenActor
package.loaded['openmw.interfaces']=regenInterfaces
regen=dofile('scripts/Requiem/health_regen.lua')
for _,case in ipairs({{25,.05},{50,.10},{75,.15},{0,0}})do
    for _,inCombat in ipairs({false,true})do
        regenActor.combat=inCombat
        regenActor.effects={[defs.healthRegeneration.id]=case[1]}
        regenResources.base=100;regenResources.modifier=0;regenResources.current=50
        local detail=regen.interface.getBreakdown()
        near(detail.externalBonusPercent,case[1]);near(detail.finalPercentPerSecond,case[2])
        near(detail.finalPointsPerSecond,case[2])
        regen.engineHandlers.onUpdate(1)
        near(regenResources.current,50+case[2])
        -- Uses live maximum (including native modifiers), independent of combat.
        regenResources.base=150;regenResources.modifier=50;regenResources.current=50
        near(regen.interface.getBreakdown().finalPointsPerSecond,case[2]*2)
        regen.engineHandlers.onUpdate(1);near(regenResources.current,50+case[2]*2)
    end
end
regenActor.effects={[defs.healthRegeneration.id]=75}
regenResources.base=100;regenResources.modifier=0;regenResources.current=99.99
regen.engineHandlers.onUpdate(1);near(regenResources.current,100)
regenResources.current=0;regen.engineHandlers.onUpdate(1);near(regenResources.current,0)
regenResources.current=50;regenActor.effects={}
regen.engineHandlers.onUpdate(1);near(regenResources.current,50)
regenActor.type={};regenActor.inRange=false;regenActor.effects={[defs.healthRegeneration.id]=75}
regen.engineHandlers.onUpdate(1);near(regenResources.current,50)
regenActor.inRange=true;regen.engineHandlers.onUpdate(1);near(regenResources.current,50.15)
package.loaded['openmw.types'],package.loaded['openmw.self'],package.loaded['openmw.interfaces']=savedTypes,savedSelf,savedInterfaces
report('PASS: actual health regeneration owner maps25/50/75 to0.05/0.10/0.15% maximum health per second equally in combat/rest; live maximum, removal, cap, death and NPC processing gates retained')

local nativeRecords,sections={},{}
package.loaded['openmw.storage']={globalSection=function(name)
    sections[name]=sections[name] or {};return {get=function(_,key)return sections[name][key]end,
        getCopy=function(_,key)return copy(sections[name][key])end}
end}
local function typeApi(kind)return {objectIsInstance=function(item)return nativeRecords[item.recordId] and nativeRecords[item.recordId].kind==kind end,
    record=function(item)return nativeRecords[item.recordId]end,TYPE={}}end
local types=package.loaded['openmw.types']
types.Weapon=typeApi('weapon');types.Armor=typeApi('armor');types.Clothing=typeApi('clothing')
types.Book=typeApi('book');types.Miscellaneous=typeApi('misc');types.Item={}
types.Weapon.TYPE={MarksmanBow=9,MarksmanThrown=11,Arrow=12,Bolt=13}
types.Clothing.TYPE={Ring=8,Amulet=9,Robe=4,LGlove=6,RGlove=5,Belt=3}
package.loaded['openmw.core']={magic={enchantments={records=visible},effects={records=magic},
    ENCHANTMENT_TYPE={ConstantEffect=3},RANGE={Self=0,Touch=1,Target=2}}}
local catalog=require('scripts.Requiem.enchantment_catalog')
local catalogueBefore=table.concat(catalog.learnableKeys(),'|')
package.loaded['openmw.interfaces']=package.loaded['openmw.interfaces']or{}
local rules=require('scripts.Requiem.enchanting_rules')
local function plan(id,record,known)
    nativeRecords[id]=record
    return assert(rules.disenchantPlan({recordId=id,isValid=function()return true end},known))
end
-- Exact official source payloads document the old generic allowance without
-- treating that historical behavior as permission for the current rewards.
local function sourceEffect(id,magnitude,attribute)
    return{id=id,range=0,area=0,duration=30,magnitudeMin=magnitude,magnitudeMax=magnitude,affectedAttribute=attribute}
end
local sourceMagicka=sourceEffect('fortifymagicka',20);sourceMagicka.duration=1
local baseline={
    hortatorbelt_uniq={id='hortatorbelt_uniq',type=3,cost=0,charge=0,isAutocalc=false,effects={sourceMagicka}},
    ['armor of god_en']={id='armor of god_en',type=2,cost=75,charge=375,isAutocalc=true,
        effects={sourceEffect('fortifyattribute',10,'willpower'),sourceEffect('sanctuary',20),sourceEffect('shield',10)}},
}
local coreRecords=package.loaded['openmw.core'].magic.enchantments.records
local overrides=require('scripts.Requiem.enchanting_item_overrides').overrides
package.loaded['openmw.core'].magic.enchantments.records=baseline
local function historicalAudit()
    for id,teaching in pairs(uniqueSources)do
        local profile=overrides[id];overrides[id]=nil
        local original={id=id,kind='clothing',type=3,enchant=profile.sourceEnchantmentId,mwscript='',enchantCapacity=60}
        local actual=plan(id,original);overrides[id]=profile
        assert(actual.allowed and actual.reason=='ok' and #actual.teaches==1 and actual.teaches[1]==teaching,id..' historical source')
    end
end
historicalAudit()
package.loaded['openmw.content']={enchantments={records=baseline},magicEffects={records={}},
    spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
historicalAudit()
package.loaded['openmw.core'].magic.enchantments.records=coreRecords
local allowedCount=0
for _,row in ipairs(expected)do
    local record={id=row[1],kind='clothing',type=3,enchant=row[3],mwscript='',enchantCapacity=60}
    local teach=permitted(learningSources[row[1]])
    local actual=plan(row[1],record)
    if learningSources[row[1]] and #teach==0 then
        assert(not actual.allowed and actual.reason=='nontransferable-effect')
    elseif #teach>0 then
        assert(actual.allowed and actual.reason=='ok' and equal(actual.teaches,teach),row[1])
        allowedCount=allowedCount+1
        local knownKeys={};for _,key in ipairs(teach)do knownKeys[key]=true end
        local known=plan(row[1],record,knownKeys)
        assert(not known.allowed and known.reason=='already-known')
        -- A review authenticates both the private native link and exact CE
        -- payload, rather than granting learning for any copied source effect.
        local installed=visible[row[3]]
        for index in ipairs(installed.effects)do
            for _,change in ipairs({'effect','range','magnitude','maximum','duration','trigger','drop','extra'})do
                local altered=copy(installed)
                if change=='effect'then altered.effects[index].id='fixture-invalid-effect'
                elseif change=='range'then altered.effects[index].range=1
                elseif change=='magnitude'then altered.effects[index].magnitudeMin=altered.effects[index].magnitudeMin+1
                elseif change=='maximum'then altered.effects[index].magnitudeMax=altered.effects[index].magnitudeMax+1
                elseif change=='duration'then altered.effects[index].duration=1
                elseif change=='drop'then table.remove(altered.effects,index)
                elseif change=='extra'then altered.effects[#altered.effects+1]=copy(altered.effects[index])
                else altered.type=2 end
                visible[row[3]]=altered
                local rejected=plan(row[1],record)
                local expectedReason=row[1]=='belt of jack of trades'and index==1
                    and(change=='effect'or change=='drop')and'nontransferable-effect'or'unsupported-effect'
                assert(not rejected.allowed and rejected.reason==expectedReason,row[1]..' '..change..' '..index)
            end
        end
        visible[row[3]]=installed
        local wrong=copy(record);wrong.enchant=row[2]
        local rejected=plan(row[1],wrong)
        assert(not rejected.allowed and rejected.reason=='item-blocked')
    elseif uniqueSources[row[1]]then
        assert(not actual.allowed and actual.reason=='special-unique',row[1])
        local known=plan(row[1],record,{[uniqueSources[row[1]]]=true})
        assert(not known.allowed and known.reason=='special-unique','known effects must not reopen a unique belt')
        local installed=visible[row[3]]
        for _,change in ipairs({'effect','range','magnitude','maximum','duration','trigger','drop','extra'})do
            local altered=copy(installed)
            if change=='effect'then altered.effects[1].id='firedamage'
            elseif change=='range'then altered.effects[1].range=1
            elseif change=='magnitude'then altered.effects[1].magnitudeMin=99
            elseif change=='maximum'then altered.effects[1].magnitudeMax=99
            elseif change=='duration'then altered.effects[1].duration=1
            elseif change=='trigger'then altered.type=2
            elseif change=='drop'then altered.effects={}
            else altered.effects[#altered.effects+1]=copy(altered.effects[1])end
            visible[row[3]]=altered
            local denied=plan(row[1],record)
            assert(not denied.allowed and denied.reason=='special-unique',row[1]..' accepted '..change)
        end
        visible[row[3]]=installed
        local wrong=copy(record);wrong.enchant=row[2]
        local denied=plan(row[1],wrong)
        assert(not denied.allowed and denied.reason=='special-unique','old source link must not reopen a unique belt')
    else
        local protected=row[1]=='artifact_belt_of_heartfire' or row[1]=='peakstar_belt_unique'
        assert(not actual.allowed and (actual.reason=='belt-passive'
            or protected and actual.reason=='unique-or-quest-id'),row[1]..': '..tostring(actual.reason))
    end
    local derived='Generated:belt:'..row[1];local inherited=copy(record);inherited.id=derived
    sections.RequiemSmithingUpgradeCache.variants=sections.RequiemSmithingUpgradeCache.variants or {}
    sections.RequiemSmithingUpgradeCache.variants[derived:lower()]={originalRecordId=row[1],multiplier=1.05}
    local derivedPlan=plan(derived,inherited)
    assert(derivedPlan.allowed==actual.allowed and derivedPlan.reason==actual.reason)
    local clone='foreign:'..row[1];local copied=copy(record);copied.id=clone
    local clonedPlan=plan(clone,copied)
    assert(not clonedPlan.allowed and clonedPlan.reason=='item-blocked')
end
assert(allowedCount==23 and table.concat(catalog.learnableKeys(),'|')==catalogueBefore)
nativeRecords.blank_belt={id='blank_belt',kind='clothing',type=types.Clothing.TYPE.Belt,
    enchant='',mwscript='',enchantCapacity=60}
local permitted,reason=rules.canEnchantItem({recordId='blank_belt',isValid=function()return true end})
assert(permitted and reason=='ok','approved ordinary belt crafting remained excluded')
for _,key in ipairs({'shield','fortify_health','fortify_stamina','carry_weight','movement_speed',
    'block'})do
    assert(rules.effectCompatible(key,'clothing',nativeRecords.blank_belt),
        'approved ordinary belt effect rejected: '..key)
end
for _,key in ipairs({'fortify_magicka','magicka_regeneration','resistmagicka','unarmored_armor','muffle','attack_speed','impact_resistance'})do
    assert(not rules.effectCompatible(key,'clothing',nativeRecords.blank_belt),
        'ordinary belt crafting escaped the approved effect matrix: '..key)
end
report('PASS:23 current belt sources teach exact reviewed ordinary components; Hortator/ArmorGod unique rewards deny with known effects, payload/source changes and registered derivatives; remaining protected passives/foreign copies blocked; raw/migrated source evidence and catalogue preserved; ordinary belts accept only their approved crafting effects')
