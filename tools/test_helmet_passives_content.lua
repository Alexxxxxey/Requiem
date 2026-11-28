-- Reviewed passive helmets, including Bloodworm and Oreyn museum aliases.
-- Runs actual LOAD, source-learning and existing shared bonus consumers.
-- Engine aggregation/equip/quest gameplay remains independently UNTESTED.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function copy(value)
    if type(value)~='table'then return value end
    local out={};for key,item in pairs(value)do out[key]=copy(item)end;return out
end
local function equal(a,b)
    if type(a)~=type(b)then return false end
    if type(a)~='table'then return a==b end
    for key,value in pairs(a)do if not equal(value,b[key])then return false end end
    for key in pairs(b)do if a[key]==nil then return false end end;return true
end
local function between(text,first,last)
    local start=assert(text:find(first,1,true),first)
    return text:sub(start,assert(text:find(last,start+#first,true),last)-1)
end
local function compile(body,env)
    local fn=assert(loadstring(body));setfenv(fn,setmetatable(env,{__index=_G}));return fn()
end
local function near(a,b)assert(type(a)=='number'and math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.enchantingMvp.helmetPassives)
local defs=balance.pureBonuses.effects
local expected={
    {id='helm of holy fire',original='fire shield_en',target='holy_fire_en',
        effects={{key='fireSpellDamage',magnitude=10}},teaches='fire_spell_damage'},
    {id='helm of wounding',original='wound_enu',target='marksman_en',
        effects={{key='rangedDamage',magnitude=5}},teaches='ranged_damage'},
    {id='storm helm',original='lightning shield_en',target='storm_en',
        effects={{key='spellCostReductionDestruction',magnitude=5}},teaches='spell_cost_reduction_destruction'},
    {id='merisan helm',original='rest of st. merris_en',target='merisan_en',
        effects={{key='spellCostReductionRestoration',magnitude=5}},teaches='spell_cost_reduction_restoration'},
    {id='velothian_helm',original="veloth's benison_en",target='velothian_en',
        effects={{key='magickaRegeneration',magnitude=25}},teaches='magicka_regeneration'},
    {id='icecap_unique',original='icecap_en',target='icecap_en',reason='quest-item',
        effects={{id='resistfrost',magnitude=30}}},
    {id='imperial_helm_frald_uniq',original='fralds_helm_uniq',target='frald_en',reason='quest-item',
        effects={{id='resistmagicka',magnitude=15}}},
    {id='cephalopod_helm_htnk',original='cephalopod_htnk_en',target='gotren_en',reason='quest-item',
        effects={{key='spellCostReductionConjuration',magnitude=10},{key='daedraSummonDuration',magnitude=25}}},
    {id='daedric_helm_clavicusvile',original='masque of clavicus',target='clavicus_en',reason='unique-or-quest-id',
        effects={{key='speechChecks',magnitude=30},{key='barter',magnitude=20}}},
    {id='bloodworm_helm_unique',original='grip of death',target='bloodworm_en',reason='unique-or-quest-id',
        effects={{key='spellCostReductionConjuration',magnitude=15},{key='undeadSummonDuration',magnitude=50}}},
    {id='bloodworm_helm_unique_x',original='grip of death',target='bloodworm_en',reason='script-sensitive',
        master='Tribunal.esm',script='MuseumHelmBloodworm',
        effects={{key='spellCostReductionConjuration',magnitude=15},{key='undeadSummonDuration',magnitude=50}}},
    {id='helm_bearclaw_unique',original="oreyn's courage",target='bearclaw_en',reason='unique-or-quest-id',
        effects={{key='maxHealth',magnitude=75},{key='maxFatigue',magnitude=75}}},
    {id='helm_bearclaw_unique_x',original="oreyn's courage",target='bearclaw_en',reason='script-sensitive',
        master='Tribunal.esm',script='MuseumHelmBearclaw',
        effects={{key='maxHealth',magnitude=75},{key='maxFatigue',magnitude=75}}},
    {id='silver_helm_uvenim',original='helm_uvenim_en',target='uvenim_en',reason='quest-item',master='Tribunal.esm',
        effects={{key='maxHealth',magnitude=25}}},
    {id='indoril_almalexia_helmet',original='her helm_en',target='hand_en',reason='script-sensitive',
        master='Tribunal.esm',script='OrdinatorUniform',
        effects={{key='spellCostReductionRestoration',magnitude=10}}},
    {id='bm bear helmet eddard',original='detect animal eddard',target='eddard_en',reason='special-unique',master='Bloodmoon.esm',
        effects={{id=balance.detectLife.effectId,magnitude=50}}},
    {id='bm bear helmet_ber',original='bearkind',target='bearkind_en',reason='special-unique',master='Bloodmoon.esm',
        effects={{key='handToHandDamage',magnitude=5},{key='allMeleeDamage',magnitude=10}}},
    {id='bm wolf helmet_heartfang',original='bm_wolfspirit',target='heartfang_en',reason='quest-item',master='Bloodmoon.esm',
        effects={{key='rangedDamage',magnitude=10},{key='visualDetectionReduction',magnitude=15}}},
}
assert(#cfg.profiles==18)
local profiles,pureKeys={},{ }
for _,profile in ipairs(cfg.profiles)do
    assert(not profiles[profile.recordId]);profiles[profile.recordId]=profile
end
for _,row in ipairs(expected)do
    local p=assert(profiles[row.id],row.id)
    row.target=row.target and'requiem_helm_'..row.target or p.enchantmentId
    assert(row.target:find('requiem_helm_',1,true)==1 and row.target~=row.original)
    assert(p.sourceFile==(row.master or'Morrowind.esm')and p.sourceArmorType==0 and p.sourceClothingType==nil)
    assert(p.sourceEnchantmentId:lower()==row.original and p.enchantmentId==row.target and#row.target<=31)
    assert(p.trigger=='constant'and p.disenchantable==(row.teaches~=nil)and p.teaches==row.teaches)
    assert(p.reason==(row.reason or'reviewed-ordinary-passive'))
    assert(equal(p.effects,row.effects),row.id..' approved payload')
    for _,effect in ipairs(p.effects)do if effect.key then pureKeys[effect.key]=true end end
end
local source=read('scripts/Requiem/content.lua')
local pureBody=between(source,'local function registerPureEffect','local function registerBlindPenaltyEffect')
local wornBody=between(source,'local function registerWornItemPassives','local function registerTestSpell')
local localization=compile('return '..assert(source:match('local effectLocalization = (%b{})')), {})
local loadBody=assert(source:match('local function onContentFilesLoaded%b()(.*)'))
assert(assert(loadBody:find('registerPureEffect(key, def)',1,true))
    <assert(loadBody:find('registerHelmetPassives()',1,true)))
local function native(id,magnitude,range,duration,attribute,skill)
    return{id=id,range=range or 0,area=0,duration=duration or 0,
        magnitudeMin=magnitude,magnitudeMax=magnitude,affectedAttribute=attribute,affectedSkill=skill}
end
local originalRows={
    ['fire shield_en']={native('fireshield',3,0,5)},wound_enu={native('damagehealth',10,2,1)},
    ['lightning shield_en']={native('lightningshield',3,0,5)},
    ['rest of st. merris_en']={native('restorefatigue',10,0,20)},
    ["veloth's benison_en"]={native('restorehealth',10,0,1)},icecap_en={native('resistfrost',30)},
    fralds_helm_uniq={native('reflect',10,0,1)},
    cephalopod_htnk_en={native('fortifyattribute',20,0,30,'intelligence')},
    ['masque of clavicus']={native('fortifyattribute',30,0,1,'personality')},
    ['grip of death']={native('drainskill',30,2,30,nil,'conjuration'),native('summonskeleton',1,0,30)},
    ["oreyn's courage"]={native('fortifyattribute',40,0,1,'agility'),native('fortifyattribute',40,0,1,'endurance')},
    helm_uvenim_en={native('detectenchantment',20,0,30)},
    ['her helm_en']={native('reflect',5)},['her helm_EN']={native('reflect',5)},
    ['detect animal eddard']={native('detectanimal',150)},
    bearkind={native('fortifyskill',20,0,10,nil,'handtohand'),
        native('fortifyattribute',20,0,10,'agility'),native('fortifyattack',20,0,10)},
    bm_wolfspirit={native('fortifyattribute',5,0,1,'agility'),native('fortifyskill',5,0,1,nil,'sneak')},
    foreign_helm_en={native('resistfire',7)},unreviewed_helm_en={native('restorehealth',7)},
}
local visible,magic
for _,language in ipairs({'ru','en'})do
    local strings={}
    for key,value in ('\n'..read('l10n/Requiem/'..language..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not strings[key]);strings[key]=value
    end
    local templates={fortifymagicka={id='fortifymagicka'},resistfrost={id='resistfrost'},resistmagicka={id='resistmagicka'},
        [balance.detectLife.effectId]={id=balance.detectLife.effectId,name='own passive Detect Life'}}
    for key in pairs(pureKeys)do
        local template=defs[key].template or'fortifymagicka';templates[template]=templates[template]or{id=template}
    end
    local originals={}
    for id,effects in pairs(originalRows)do originals[id]={id=id,type=2,cost=12,charge=60,isAutocalc=true,effects=copy(effects)}end
    for _,row in ipairs(expected)do
        local p=profiles[row.id]
        if p.sourceEnchantmentId~=row.original then originals[p.sourceEnchantmentId]=originals[row.original]end
    end
    local enchants={};for id,original in pairs(originals)do enchants[id]=original end
    local before=copy(originals)
    local content={magicEffects={records=templates},enchantments={records=enchants,TYPE={ConstantEffect=3}},
        spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
    local env={balance=balance,content=content,pureEffects=defs,effectLocalization=localization,
        L=function(key)return assert(strings[key],key)end,LPreferred=function(key)return assert(strings[key],key)end,
        requiemDebugEnabled=function()return false end}
    local registerPure=compile(pureBody..'\nreturn registerPureEffect',env)
    for key in pairs(pureKeys)do
        assert(registerPure(key,defs[key]))
        local effect=assert(templates[defs[key].id]);local loc=assert(localization[key])
        assert(effect.name==strings[loc.name]and effect.description==strings[loc.description])
        assert(effect.hasMagnitude and effect.hasDuration and not effect.harmful
            and not effect.hasAttribute and not effect.hasSkill)
    end
    local register=compile(wornBody..'\nreturn registerHelmetPassives',env)
    assert(register()==16,'Both museum aliases must share their respective private payload')
    local installed={}
    for _,row in ipairs(expected)do
        local p=profiles[row.id];local actual=assert(enchants[row.target]);installed[row.target]=actual
        assert(actual.template==originals[p.sourceEnchantmentId]and actual.type==3
            and actual.cost==0 and actual.charge==0 and actual.isAutocalc==false)
        assert(#actual.effects==#row.effects)
        for i,effect in ipairs(actual.effects)do
            local wanted=row.effects[i];local id=wanted.id or defs[wanted.key].id
            assert(effect.id==id and effect.range==0 and effect.area==0 and effect.duration==0)
            assert(effect.magnitudeMin==wanted.magnitude and effect.magnitudeMax==wanted.magnitude)
            assert(not effect.affectedAttribute and not effect.affectedSkill)
            for _,forbidden in ipairs({'reflect','fortifyskill','fortifyattribute','restorehealth','restorefatigue',
                'drainskill','summonskeleton','fireshield','lightningshield','damagehealth',
                'demoralizehumanoid','demoralizecreature'})do
                assert(effect.id~=forbidden,'Old native payload survived: '..row.id..'/'..forbidden)
            end
        end
    end
    assert(enchants[profiles.bloodworm_helm_unique.enchantmentId]
        ==enchants[profiles.bloodworm_helm_unique_x.enchantmentId])
    assert(profiles.helm_bearclaw_unique.enchantmentId==profiles.helm_bearclaw_unique_x.enchantmentId)
    for id,original in pairs(originals)do assert(enchants[id]==original and equal(original,before[id]),id)end
    package.loaded['openmw.content']=content
    package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
    dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
    for id,record in pairs(installed)do assert(enchants[id]==record,'Later migration changed private helmet: '..id)end
    for id,original in pairs(originals)do assert(enchants[id]==original and equal(original,before[id]),id)end
    local conflicting=copy(balance);conflicting.enchantingMvp.helmetPassives.profiles[11].effects[2].magnitude=51
    local conflictEnv=setmetatable({balance=conflicting},{__index=env})
    assert(not pcall(compile(wornBody..'\nreturn registerHelmetPassives',conflictEnv)),
        'Different Bloodworm alias payloads silently share an enchantment')
    local conflictOreyn=copy(balance)
    for _,p in ipairs(conflictOreyn.enchantingMvp.helmetPassives.profiles)do
        if p.recordId=='helm_bearclaw_unique_x'then p.effects[1].magnitude=76 end
    end
    assert(not pcall(compile(wornBody..'\nreturn registerHelmetPassives',
        setmetatable({balance=conflictOreyn},{__index=env}))),
        'Different Oreyn alias payloads silently share an enchantment')
    visible,magic=enchants,templates
end
report('PASS:18 approved passive helmet identities/16 private constant Self ENCH; actual RU/EN LOAD, zero charges/use, all original/foreign rows preserved; both museum equality/conflict guards and later migration')

local records,sections={},{}
package.loaded['openmw.storage']={globalSection=function(name)
    sections[name]=sections[name]or{};return{get=function(_,key)return sections[name][key]end,
        getCopy=function(_,key)return copy(sections[name][key])end}
end}
local function typeApi(kind)return{objectIsInstance=function(item)
    return item and records[item.recordId]and records[item.recordId].kind==kind end,
    record=function(item)return records[item.recordId]end,TYPE={}}end
local Player,NPC,Creature={},{},{}
Creature.record=function(actor)return{isBiped=actor.biped==true}end
local Actor={objectIsInstance=function(actor)return actor and actor.actor==true end,
    activeEffects=function(actor)return{getEffect=function(_,id)return{magnitude=actor.effects[id]or 0}end}end,
    activeSpells=function()return{}end,
    EQUIPMENT_SLOT={Helmet=1,Cuirass=2,Greaves=3,Boots=4,LeftPauldron=5,
        RightPauldron=6,LeftGauntlet=7,RightGauntlet=8},getEquipment=function(actor)return actor.equipment end,
    stats={attributes={intelligence=function()return{modified=30}end,willpower=function()return{modified=50}end},dynamic={}}}
Actor.stats.dynamic.magicka=function(actor)return actor.magicka end
Actor.stats.dynamic.health=function(actor)return actor.health end
Actor.isInActorsProcessingRange=function()return true end
Player.objectIsInstance=function(actor)return actor.type==Player end
NPC.objectIsInstance=function(actor)return actor.type==NPC end
Creature.objectIsInstance=function(actor)return actor.type==Creature end
local types={Actor=Actor,Player=Player,NPC=NPC,Creature=Creature,Weapon=typeApi('weapon'),Armor=typeApi('armor'),
    Clothing=typeApi('clothing'),Book=typeApi('book'),Miscellaneous=typeApi('misc'),Item={}}
types.Weapon.TYPE={MarksmanBow=9,MarksmanThrown=11,Arrow=12,Bolt=13}
types.Armor.TYPE={Helmet=0,Cuirass=1,LPauldron=2,RPauldron=3,Greaves=4,Boots=5,
    LGauntlet=6,RGauntlet=7,Shield=8,LBracer=9,RBracer=10}
types.Clothing.TYPE={Shoes=1,Belt=3,Robe=4,Ring=8,Amulet=9,LGlove=6,RGlove=5}
NPC.stats={skills={destruction=function()return{base=0}end}}
package.loaded['openmw.types']=types;package.loaded['openmw.interfaces']={}
local spellRecords={}
local catalog=require('scripts.Requiem.spell_catalog')
for _,meta in ipairs(catalog.spells)do spellRecords[meta.id]={id=meta.id,cost=100,name=meta.id}end
package.loaded['openmw.core']={magic={enchantments={records=visible},effects={records=magic},spells={records=spellRecords},
    ENCHANTMENT_TYPE={ConstantEffect=3,CastOnUse=2},RANGE={Self=0,Touch=1,Target=2}}}
local rules=require('scripts.Requiem.enchanting_rules')
local excluded=dofile('tools/fixtures/enchantment_transfer_exclusions.lua').excluded
local function plan(id,profile,mutate)
    local rec={id=id,kind='armor',type=0,enchant=profile.enchantmentId,mwscript='',enchantCapacity=20}
    if mutate then mutate(rec)end;records[id]=rec
    return assert(rules.disenchantPlan({recordId=id,count=1,isValid=function()return true end}))
end
for _,row in ipairs(expected)do
    local p=profiles[row.id];local result=plan(row.id,p,function(rec)rec.mwscript=row.script or''end)
    local transferable=row.teaches~=nil and not excluded[row.teaches]
    assert(result.allowed==transferable,row.id..': '..tostring(result.reason))
    if transferable then
        assert(#result.teaches==1 and result.teaches[1]==row.teaches)
        assert(plan(row.id,p,nil).allowed and rules.effectCompatible(row.teaches,'armor',{id=row.id,type=0}))
        assert(not plan(row.id,p,function(rec)rec.type=1 end).allowed,'Wrong armored subtype learned')
        assert(not plan(row.id,p,function(rec)rec.kind='clothing';rec.type=0 end).allowed,'Wrong record kind learned')
        local old=visible[p.enchantmentId]
        for _,mutate in ipairs({function(rec)rec.type=2 end,
            function(rec)rec.effects[1].range=1 end,function(rec)rec.effects[1].duration=1 end,
            function(rec)rec.effects[1].area=1 end,function(rec)rec.effects[1].magnitudeMax=999 end,
            function(rec)rec.effects[2]=native('restorehealth',1)end})do
            visible[p.enchantmentId]=copy(old);mutate(visible[p.enchantmentId])
            assert(not plan(row.id,p).allowed,'Malformed reviewed helmet learned: '..row.id)
        end
        visible[p.enchantmentId]=old
    end
    local derived='Generated:helmet:'..row.id
    local cache=sections.RequiemSmithingUpgradeCache
    cache.variants=cache.variants or{};cache.variants[derived:lower()]={originalRecordId=row.id,multiplier=1.05}
    assert(plan(derived,p).allowed==transferable,'Temper lost original source protections')
    assert(not plan('foreign:'..row.id,p).allowed,'Borrowed owned ENCH learned')
    assert(not plan('Generated:unregistered:'..row.id,p).allowed,'Unregistered generated copy learned')
end
report('PASS: actual learning authenticates five ordinary Helmet0 sources and registered tempers;13 protected quest/artifact/museum/special sources, wrong kind/subtype, foreign/generated copies and malformed payloads')

local pure=require('scripts.Requiem.pure_bonuses')
local derived=require('scripts.Requiem.derived_attributes')
local durations=require('scripts.Requiem.conjuration_duration')
local status=require('scripts.Requiem.conjuration_status')
local function wear(actor,id)
    actor.effects={}
    if id then for _,effect in ipairs(visible[profiles[id].enchantmentId].effects)do
        actor.effects[effect.id]=(actor.effects[effect.id]or 0)+effect.magnitudeMin
    end end
end
local rangedBody=between(read('scripts/Requiem/combat.lua'),'local function getRangedAttributeDamageData',
    'local function getHandToHandFlatBonus')
package.loaded['scripts.Requiem.armor_weight']={}
for _,kind in ipairs({Player,NPC,Creature})do
    local actor={actor=true,type=kind,biped=true,effects={},equipment={},agility=30,
        health={base=200,modifier=0,current=50},magicka={base=200,modifier=0,current=50}}
    package.loaded['openmw.self']=actor
    package.loaded['openmw.interfaces']={RequiemActorPerks={isActive=function()return false end,
        hasMagicMastery=function()return false end},RequiemResourceRegen={getMultiplier=function()return 1 end}}
    package.loaded['scripts.Requiem.magic_cost_rules']=nil
    package.loaded['scripts.Requiem.elemental_caster_profile']=nil
    local costs=require('scripts.Requiem.magic_cost_rules')
    local fire=require('scripts.Requiem.elemental_caster_profile')
    local ranged=compile(rangedBody..'\nreturn getRangedAttributeDamageData',{
        pure=pure,derived=derived,getAgility=function(a)return a.agility end})
    wear(actor,'helm of holy fire')
    local fireBaseline=fire.payload('requiem_firebolt',40,20)
    near(fireBaseline,44);near(select(2,fire.payload('requiem_firebolt',40,20)),20)
    near(fire.payload('requiem_lightning_bolt',40,20),40)
    wear(actor);near(fire.payload('requiem_firebolt',40,20),40)
    wear(actor,'helm of wounding');near(ranged(actor),1.05)
    near(pure.get(actor).meleeDamagePercent,0)
    wear(actor);near(ranged(actor),1)
    for _,case in ipairs({{'storm helm','requiem_firebolt',5},
        {'merisan helm','requiem_rest_heal_self_1',5},
        {'indoril_almalexia_helmet','requiem_rest_heal_self_1',10},
        {'cephalopod_helm_htnk','requiem_conj_summon_scamp',10},
        {'bloodworm_helm_unique','requiem_conj_summon_scamp',15},
        {'bloodworm_helm_unique_x','requiem_conj_summon_scamp',15}})do
        wear(actor,case[1]);local actual=assert(costs.getCostBreakdown(case[2]))
        near(actual.spellCostReductionEffectPercent,case[3]);near(actual.finalCostRaw,100-case[3])
        near(costs.getChannelCost(case[2],.2),.2*(1-case[3]/100))
        near(costs.getCostBreakdown('requiem_alt_jump').spellCostReductionEffectPercent,0)
        wear(actor);near(costs.getCostBreakdown(case[2]).finalCostRaw,100)
    end
    local regen=dofile('scripts/Requiem/magicka_regen.lua')
    wear(actor);local baseline=regen.interface.getBreakdown()
    wear(actor,'velothian_helm');local boosted=regen.interface.getBreakdown()
    near(boosted.externalBonusPercent,25)
    near(boosted.finalPercentPerSecond-baseline.finalPercentPerSecond,
        balance.magickaRegen.basePercentMaxMagickaPerSecond*.25)
    regen.engineHandlers.onUpdate(1);near(actor.magicka.current,50+200*boosted.finalPercentPerSecond/100)
    wear(actor);near(regen.interface.getBreakdown().externalBonusPercent,0)
    for _,case in ipairs({{'cephalopod_helm_htnk',25,0},
        {'bloodworm_helm_unique',0,50},{'bloodworm_helm_unique_x',0,50}})do
        wear(actor,case[1])
        local magnitude=function(key)return pure.effectMagnitude(actor,key)end
        near(durations.summonBonusPercent(catalog.get('requiem_conj_summon_scamp'),magnitude),case[2])
        near(durations.summonBonusPercent(catalog.get('requiem_conj_summon_ancestral_ghost'),magnitude),case[3])
        near(durations.summonBonusPercent(catalog.get('requiem_conj_bound_dagger'),magnitude),0)
        wear(actor);near(durations.summonBonusPercent(catalog.get('requiem_conj_summon_scamp'),magnitude),0)
    end
    wear(actor,'daedric_helm_clavicusvile')
    near(pure.get(actor).speechCheckBonus,30);near(pure.get(actor).barterPercent,20)
    if kind==Player then
        -- The actual social consumers must read the authored package rather
        -- than only showing the updated magnitudes in the effect list. Keep
        -- raw Speechcraft and the perk gate independent of this worn source.
        local silver=false
        local socialEnv={balance=balance,cfg=balance.speechcraft,self=actor,pureBonuses=pure,
            tradeCfg=balance.economy.trade,
            playerSkill=function(id)assert(id=='speechcraft');return 30 end,
            speechcraftPerks=function()return{silverTongue=silver}end,
            number=function(value,fallback)return tonumber(value)or fallback or 0 end,
            clamp=function(value,low,high)return math.max(low,math.min(high,value))end}
        local dialogue=compile(between(read('scripts/Requiem/speechcraft.lua'),
            'local function effectiveDialogueSpeech','local function playerCombatThreat')
            ..'\nreturn effectiveDialogueSpeech',socialEnv)
        local barter=compile(between(read('scripts/Requiem/economy_barter_probe.lua'),
            'local function fortifyBarterPercent','local function tradeFactor')
            ..'\nreturn fortifyBarterPercent',socialEnv)
        for _,hasSilver in ipairs({false,true})do
            silver=hasSilver
            local total,raw,skill,perk,magic=dialogue()
            near(raw,30);near(skill,silver and 30 or 0);near(magic,30)
            near(perk,silver and balance.perks.speechcraft.silverTongue.dialogueCheckBonus or 0)
            near(total,skill+perk+30);near(barter(),20)
        end
        -- Other worn sources still add through the common reader and retain
        -- the existing trade cap; removal owns only the Masque contribution.
        actor.effects[defs.speechChecks.id]=actor.effects[defs.speechChecks.id]+10
        actor.effects[defs.barter.id]=actor.effects[defs.barter.id]+40
        local _,_,_,_,magic=dialogue();near(magic,40)
        near(barter(),balance.economy.trade.fortifyBarterMaxPercent)
        actor.effects[defs.speechChecks.id]=actor.effects[defs.speechChecks.id]-30
        actor.effects[defs.barter.id]=actor.effects[defs.barter.id]-20
        local _,_,_,_,remaining=dialogue();near(remaining,10);near(barter(),40)
    end
    wear(actor);near(pure.get(actor).speechCheckBonus,0);near(pure.get(actor).barterPercent,0)
    for _,id in ipairs({'helm_bearclaw_unique','helm_bearclaw_unique_x'})do
        wear(actor,id);near(pure.get(actor).maxHealth,75);near(pure.get(actor).maxFatigue,75)
        near(pure.get(actor).maxMagicka,0)
    end
    wear(actor,'silver_helm_uvenim');near(pure.get(actor).maxHealth,25);near(pure.get(actor).maxFatigue,0)
    wear(actor,'bm bear helmet_ber');near(pure.get(actor).handToHandDamage,5)
    near(pure.effectMagnitude(actor,'allMeleeDamage'),10);near(ranged(actor),1)
    wear(actor,'bm wolf helmet_heartfang');near(ranged(actor),1.10)
    near(pure.get(actor).visualDetectionReductionPercent,15)
    near(pure.get(actor).handToHandDamage,0);near(pure.effectMagnitude(actor,'allMeleeDamage'),0)
    wear(actor);near(pure.get(actor).maxHealth,0);near(pure.get(actor).maxFatigue,0)
    near(pure.get(actor).visualDetectionReductionPercent,0);near(ranged(actor),1)
    if kind==Player then
        local detectSource=between(read('scripts/Requiem/detect_life_player.lua'),
            'local function effectMagnitudeFeet','local function actorValid')
        local detect=compile(detectSource..'\nreturn {read=currentMagnitudeFeet,ranges=categoryRanges}',{
            Actor=Actor,self=actor,balance=balance,effectId=balance.detectLife.effectId,
            channelEffectId=balance.detectLife.channelEffectId,
            number=function(value,fallback)return tonumber(value)or fallback or 0 end,
            require=function(name)
                if name=='scripts.Requiem.detection_actor'then return{}end
                return require(name)
            end})
        wear(actor,'bm bear helmet eddard');near(detect.read(),50);near(detect.ranges.living,50)
        for _,category in ipairs({'undead','daedra','construct'})do near(detect.ranges[category],0)end
        actor.effects[balance.detectLife.channelEffectId]=150;near(detect.read(),150)
        actor.effects[balance.detectLife.channelEffectId]=nil;near(detect.read(),50)
        wear(actor);actor.effects.detectanimal=150;near(detect.read(),0)
        actor.effects={}
    end
end
report('PASS: actual shared Player/NPC/biped Fire-only Health payload, ranged damage, school/channel cost, percentage Magicka regeneration, typed summon duration and social readers; new max pools/H2H/melee/concealment aggregates; actual PLAYER passive living-detection range50 with channel priority and removal')

-- LOAD duration enumeration must include armor helmets as one distinct slot,
-- not collide with Clothing Shirt0 or count the museum alias as another head.
local originals={}
for _,family in ipairs({'glovePassives','beltPassives','robePassives','amuletPassives','ringPassives'})do
    originals[family]=balance.enchantingMvp[family].profiles
    balance.enchantingMvp[family].profiles={}
end
local scamp=assert(catalog.get('requiem_conj_summon_scamp'))
local ghost=assert(catalog.get('requiem_conj_summon_ancestral_ghost'))
assert(equal(durations.possibleSummonBonuses(scamp),{0,25}))
assert(equal(durations.possibleSummonBonuses(ghost),{0,50}))
balance.enchantingMvp.ringPassives.profiles={{sourceClothingType=8,effects={{key='summonDuration',magnitude=10}}}}
assert(equal(durations.possibleSummonBonuses(scamp),{0,10,20,25,35,45}))
assert(equal(durations.possibleSummonBonuses(ghost),{0,10,20,50,60,70}))
-- A synthetic Clothing0 bucket verifies the data-family namespace rather
-- than granting the globally forbidden Shirt subtype as an actual recipe.
balance.enchantingMvp.glovePassives.profiles={{sourceClothingType=0,
    effects={{key='summonDuration',magnitude=3}}}}
assert(equal(durations.possibleSummonBonuses(scamp),{0,3,10,13,20,23,25,28,35,38,45,48}),
    'Armor Helmet0 collided with a Clothing0 slot')
balance.enchantingMvp.glovePassives.profiles={}
local actualHead=cfg.profiles
cfg.profiles={profiles.cephalopod_helm_htnk,profiles.bloodworm_helm_unique,profiles.bloodworm_helm_unique_x,
    {sourceArmorType=0,effects={{key='summonDuration',magnitude=7}}}}
assert(equal(durations.possibleSummonBonuses(scamp),{0,7,10,17,20,25,27,35,45}),
    'Same-head alternatives were added together')
cfg.profiles=actualHead
for family,profilesBefore in pairs(originals)do balance.enchantingMvp[family].profiles=profilesBefore end
for _,meta in ipairs({scamp,ghost})do
    local available={};for _,seconds in ipairs(status.possibleDurations(meta))do available[seconds]=true end
    local base=balance.magic.conjuration.spells[meta.id].duration
    local bonus=meta==scamp and 25 or 50
    local seconds=status.durationSeconds(base*(1+bonus/100))
    assert(available[seconds],'No LOAD timer exists for helmet summon duration')
end
report('PASS: actual LOAD duration/status helpers include Helmet0 once, retain distinct two-ring slots, deduplicate museum aliases and keep mutually exclusive head alternatives separate')

-- Run the existing full Human H2H/weapon normalization fixture against the
-- actual installed helmet payloads, including the biped Creature adapter.
package.loaded['scripts.Requiem.pure_bonuses']=nil
package.loaded['scripts.Requiem.ward_actor_rules']=nil
local combatFixture=assert(loadstring(assert(read('tools/test_all_melee_damage.lua')
    :match('^(.-)\nlocal function weaponAttack'))..[[
return{actor=actor,other=other,pure=pure,env=env,attributes=attributes,normalize=normalize,h2h=h2h,
    Actor=Actor,Player=Player,NPC=NPC,Creature=Creature}
]]))()
combatFixture.Creature.objectIsInstance=function(actor)return actor.type==combatFixture.Creature end
combatFixture.Creature.record=function(actor)return actor.record end
combatFixture.Player.objectIsInstance=function(actor)return actor.type==combatFixture.Player end
local combatSource=read('scripts/Requiem/combat.lua')
local expectedUnarmedConstants={
    UNARMED_REFERENCE_SKILL_EQUIVALENT=assert(tonumber(balance.combat.handToHand.referenceSkillEquivalent)),
    UNARMED_HEALTH_DAMAGE_SCALE=assert(tonumber(balance.combat.handToHand.healthDamageScale)),
    UNARMED_FATIGUE_DAMAGE_SCALE=assert(tonumber(combatSource:match('local UNARMED_FATIGUE_DAMAGE_SCALE = ([%d%.]+)'))),
}
for constant,value in pairs(expectedUnarmedConstants)do near(combatFixture.env[constant],value)end
local bipedHit=compile(between(combatSource,'local function applyHumanoidCreatureUnarmedItemBonuses',
    'local function normalizeHumanUnarmedDamage')..'\nreturn applyHumanoidCreatureUnarmedItemBonuses',combatFixture.env)
local bipedActor={actor=true,type=combatFixture.Creature,record={isBiped=true},effects={},strength=30,agility=30}
local function fist(actor,charge)
    return{attacker=actor,sourceType='melee',successful=true,strength=charge,type=0,
        damage={health=30,fatigue=17,magicka=9}}
end
for _,actor in ipairs({combatFixture.actor,combatFixture.other,bipedActor})do
    for _,charge in ipairs({.2,.8})do
        wear(actor);local baseline=fist(actor,charge)
        if actor.type==combatFixture.Creature then bipedHit(baseline)else combatFixture.h2h.normalize(baseline)end
        wear(actor,'bm bear helmet_ber');local boosted=fist(actor,charge)
        if actor.type==combatFixture.Creature then bipedHit(boosted)else combatFixture.h2h.normalize(boosted)end
        local _,modeMultiplier=combatFixture.env.classifyMeleeAttack(charge)
        if actor.type==combatFixture.Creature then modeMultiplier=1 end
        near(boosted.damage.health,baseline.damage.health*1.1+5*modeMultiplier)
        if actor.type==combatFixture.Creature then near(boosted.damage.fatigue,baseline.damage.fatigue*1.1+5*modeMultiplier)
        else near(baseline.damage.fatigue,0);near(boosted.damage.fatigue,0)end
        near(boosted.damage.magicka,9)
        for subtype=0,8 do
            near(combatFixture.attributes.melee(actor,subtype),1.1)
            if actor.type~=combatFixture.Creature then
                local hit={attacker=actor,sourceType='melee',successful=true,strength=charge,type=0,
                    weapon={weapon=true,record={id='actual-helmet-melee-fixture',type=subtype}},damage={health=100}}
                combatFixture.normalize(hit);near(hit.damage.health,110*modeMultiplier)
            end
        end
        near(combatFixture.attributes.ranged(actor),1)
        wear(actor,'bm wolf helmet_heartfang');near(combatFixture.attributes.ranged(actor),1.1)
        for subtype=0,8 do near(combatFixture.attributes.melee(actor,subtype),1)end
        wear(actor);near(combatFixture.attributes.ranged(actor),1)
        near(combatFixture.pure.get(actor).handToHandDamage,0)
    end
end
report('PASS: actual Bearkind installed payload gives all9 melee types10%; Human H2H reference10% plus flat5 by existing NORMAL/POWER rules; biped native Health/Fatigue10% plus5; Heartfang ranged10% remains independent; live removal')

-- Run complete current resource ownership with the real native CE aggregates.
-- Equipment aggregation is the mocked boundary; ledgers/stat application/load
-- are production code, including external-source preservation and no drift.
local resourceFixture=assert(read('tools/test_daedra_normal_weapons.lua'):match('^(.-)\n%-%- Ordinary, quest/unique'))
print=report
local resourceRun=assert(loadstring(resourceFixture..'\n'..[=[
local authored=...
local types=require('openmw.types')
Creature.record=function(actor)return{isBiped=actor.biped==true}end
Actor.activeSpells=function()return{}end
package.loaded['scripts.Requiem.pure_bonuses']=nil
package.loaded['scripts.Requiem.ward_actor_rules']=nil
local pure=require('scripts.Requiem.pure_bonuses')
local defs=balance.pureBonuses.effects
local profiles={}
for _,p in ipairs(balance.enchantingMvp.helmetPassives.profiles)do profiles[p.recordId]=p end
for _,kind in ipairs({Player,NPC,Creature})do
 for _,id in ipairs({'helm_bearclaw_unique','helm_bearclaw_unique_x','silver_helm_uvenim'})do
  local actor,owner=fixture({id='helmet-resource-wearer',kind='npc'},kind)
  actor.biped=kind==Creature
  local expected=id=='silver_helm_uvenim'and{health=25,fatigue=0}or{health=75,fatigue=75}
  local current={health=60,fatigue=211}
  for resource in pairs(expected)do
   local stat=actor.resources[resource];stat.base=200;stat.modifier=11;stat.current=current[resource]
  end
  tick(owner)
  local function equip(sign)
   for _,effect in ipairs(authored[profiles[id].enchantmentId].effects)do
    actor.values[effect.id]=(actor.values[effect.id]or 0)+effect.magnitudeMin*sign
   end
  end
  equip(1);tick(owner)
  for resource,bonus in pairs(expected)do
   near(actor.resources[resource].modifier,11+bonus)
   near(actor.resources[resource].current,current[resource]+bonus)
  end
  for _=1,5 do tick(owner)end
  actor.resources.health.current=actor.resources.health.current-17
  local saved=snapshot(owner.engineHandlers.onSave());owner=install(actor,saved);tick(owner)
  near(actor.resources.health.current,60+expected.health-17)
  near(actor.resources.health.modifier,11+expected.health)
  -- An unrelated native modifier and pure source survive removing the helmet.
  actor.resources.health.modifier=actor.resources.health.modifier+9
  actor.resources.health.current=actor.resources.health.current+9
  actor.values[defs.maxHealth.id]=(actor.values[defs.maxHealth.id]or 0)+20
  tick(owner);near(actor.resources.health.modifier,40+expected.health)
  equip(-1);tick(owner)
  near(actor.resources.health.modifier,40);near(actor.resources.health.current,72)
  near(actor.resources.fatigue.modifier,11);near(actor.resources.fatigue.current,211)
  near(pure.get(actor).maxHealth,20);near(pure.get(actor).maxFatigue,0)
  saved=snapshot(owner.engineHandlers.onSave());owner=install(actor,saved);tick(owner)
  near(actor.resources.health.modifier,40);near(actor.resources.health.current,72)
  near(actor.resources.fatigue.modifier,11);near(actor.resources.fatigue.current,211)
 end
end
report('PASS: actual Oreyn75HP/75Fatigue and silver25HP payloads through complete Player/NPC/biped resource owner; no drift, spent pool/current-save, removal and independent native/pure sources preserved')
]=]))
assert(xpcall(function()resourceRun(visible)end,debug.traceback))
print=report

-- Visual concealment currently has a PLAYER observer-profile owner. Exercise
-- its full existing controller without claiming NPC AI/visual marker parity.
local stealthPrefix=assert(read('tools/test_stealth_native_gate.lua'):match('^(.-)local player=dofile'))
local stealth=assert(loadstring(stealthPrefix..[[
local effects={}
local types=package.loaded['openmw.types']
types.Actor.activeEffects=function()return{getEffect=function(_,id)return{magnitude=effects[id]or 0}end}end
local player=dofile('scripts/Requiem/stealth_player.lua');interfaces.RequiemStealth=player.interface
player.engineHandlers.onInit()
return{player=player,effects=effects,self=package.loaded['openmw.self'],
    setMastery=function(value)mastered=value end,setArmor=function(value)heavy=value end}
]]))()
local function stealthWear(id)
    for key in pairs(stealth.effects)do stealth.effects[key]=nil end
    if id then for _,effect in ipairs(visible[profiles[id].enchantmentId].effects)do
        stealth.effects[effect.id]=(stealth.effects[effect.id]or 0)+effect.magnitudeMin
    end end
end
for _,sneaking in ipairs({false,true})do
    for _,mastered in ipairs({false,true})do
        for _,heavy in ipairs({false,true})do
            stealth.self.controls.sneak=sneaking;stealth.setMastery(mastered);stealth.setArmor(heavy)
            stealthWear();stealth.player.engineHandlers.onUpdate(1)
            local ordinary=stealth.player.interface.getProfile()
            stealthWear('bm wolf helmet_heartfang');stealth.player.engineHandlers.onUpdate(1)
            local worn=stealth.player.interface.getProfile()
            near(worn.visualDetectionReductionPercent,15);near(worn.itemVisualDetectionMultiplier,.85)
            near(worn.visualDetectionMultiplier,ordinary.visualDetectionMultiplier*.85)
            for _,key in ipairs({'hearingDetectionMultiplier','emittedNoiseMultiplier','displayNoiseModifier',
                'skillDetectionMultiplier','stanceDetectionMultiplier','unperkedPenaltyMultiplier',
                'nativeChameleonMagnitude','muffleMagicPercent','baseSkill','effectiveSkill'})do
                near(worn[key],ordinary[key])
            end
            assert(worn.sneakMastery==ordinary.sneakMastery
                and worn.skillScalingBlockedByHeavyArmor==ordinary.skillScalingBlockedByHeavyArmor)
            assert(not worn.invisibilityActive and not worn.nativeMagicalHidden)
            local saved=stealth.player.engineHandlers.onSave();stealth.player.engineHandlers.onLoad(saved)
            near(stealth.player.interface.getProfile().visualDetectionMultiplier,worn.visualDetectionMultiplier)
            stealthWear();stealth.player.engineHandlers.onLoad(saved)
            near(stealth.player.interface.getProfile().visualDetectionMultiplier,ordinary.visualDetectionMultiplier)
        end
    end
end
print=report
report('PASS: actual PLAYER Heartfang visual concealment15 gives notice multiplier0.85 across stance/mastery/heavy armor; hearing/noise/skill/hidden gates, current save and source removal preserved')
