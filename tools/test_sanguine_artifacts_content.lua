-- Actual Sanguine LOAD/creation-policy consumers; mocked engine record APIs.
-- This does not establish native gameplay, native quest or tooltip status.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function copy(value)
    if type(value)~='table' then return value end
    local out={};for k,v in pairs(value)do out[k]=copy(v)end;return out
end
local function equal(a,b)
    if type(a)~=type(b)then return false end
    if type(a)~='table'then return a==b end
    for k,v in pairs(a)do if not equal(v,b[k])then return false end end
    for k in pairs(b)do if a[k]==nil then return false end end;return true
end
local function compiled(source,env)
    local fn=assert(loadstring(source));setfenv(fn,setmetatable(env,{__index=_G}));return fn()
end
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.enchantingMvp.sanguineArtifacts)
local defs=balance.pureBonuses.effects
-- Independent approved balance and original native identity facts. In
-- particular, the original Transfiguring ENCH really ends in "wisdom_e".
local expected={
 {'sanguineamuletenterprise','sanguine enterprise_en','mercantile','barter',20},
 {'sanguineamuletglibspeech','sanguine glib speech_en','speechcraft','speechChecks',20},
 {'sanguineamuletnimblearmor','sanguine nimble armor_en','lightarmor','lightArmorPerPiece',2},
 {'sanguinebeltbalancedarmor','sanguine balanced armor_en','mediumarmor','mediumArmorPerPiece',2,'impactResistance',10},
 {'sanguinebeltdeepbiting','sanguine deep biting_en','axe','axeDamage',15},
 {'sanguinebeltdenial','sanguine denial_en','block','block',10},
 {'sanguinebeltfleetness','sanguine fleetness_en','athletics','movementSpeed',10},
 {'sanguinebelthewing','sanguine hewing_en','longblade','longBladeDamage',15},
 {'sanguinebeltimpaling','sanguine impaling thrust_en','spear','spearDamage',15},
 {'sanguinebeltmartialcraft','sanguine martial craft_en','armorer','smithingImprovement',5},
 {'sanguinebeltsmiting','sanguine smiting_en','bluntweapon','bluntDamage',15},
 {'sanguinebeltstolidarmor','sanguine stolid armor_en','heavyarmor','heavyArmorPerPiece',2,'impactResistance',10},
 {'sanguinebeltsureflight','sanguine sureflight_en','marksman','rangedDamage',15},
 {'sanguinelglovesafekeeping','sanguine safekeeping_en','security','lockpickingPrecision',30},
 {'sanguinerglovehornyfist','sanguine horny fist_en','handtohand','handToHandDamage',8},
 {'sanguinergloveswiftblade','sanguine swiftblade_en','shortblade','shortBladeAttackSpeed',10},
 {'sanguineringfluidevasion','sanguine fluid evasion_en','unarmored','unarmoredArmor',15},
 {'sanguineringgoldenw','sanguine golden wisdom_en','alteration','spellCostReductionAlteration',20},
 {'sanguineringgreenw','sanguine green wisdom_en','restoration','spellCostReductionRestoration',20},
 {'sanguineringredw','sanguine red wisdom_en','destruction','spellCostReductionDestruction',20},
 {'sanguineringsilverw','sanguine silver wisdom_en','illusion','spellCostReductionIllusion',20},
 {'sanguineringsublimew','sanguine sublime wisdom_en','alchemy','resistpoison',50},
 {'sanguineringtranscendw','sanguine transcendant wisdom_en','conjuration','spellCostReductionConjuration',20},
 {'sanguineringtransfigurw','sanguine transfiguring wisdom_e','enchant','weaponChargeCostReduction',20},
 {'sanguineringunseenw','sanguine unseen wisdom_en','mysticism','spellCostReductionMysticism',20},
 {'sanguineshoesleaping','sanguine leaping_en','acrobatics','jumpHeight',50,'fallDamageReduction',25},
 {'sanguineshoesstalking','sanguine stalking_en','sneak','muffle',50},
}
assert(#cfg.profiles==27 and cfg.sourceMagnitude==5)
local byRecord,byEnchantment={},{}
for _,profile in ipairs(cfg.profiles)do
    assert(not byRecord[profile.recordId] and not byEnchantment[profile.enchantmentId])
    byRecord[profile.recordId],byEnchantment[profile.enchantmentId]=profile,profile
end
for _,row in ipairs(expected)do
    local p=assert(byRecord[row[1]],row[1])
    assert(p.enchantmentId==row[2] and p.sourceSkill==row[3] and p.disenchantable==false)
    assert(p.reason=='sanguine-artifact' and #p.effects==(row[6] and 2 or 1))
    for index=1,#p.effects do
        local key,mag=row[index==1 and 4 or 6],row[index==1 and 5 or 7]
        local effect=p.effects[index]
        assert((effect.key or effect.id)==key and effect.magnitude==mag,row[1]..' effect '..index)
    end
end
local source=read('scripts/Requiem/content.lua')
local localization=compiled('return '..assert(source:match('local effectLocalization = (%b{})')), {})
local pureBody=assert(source:match('(local function registerPureEffect%b().-)\nlocal function registerWornItemPassives'))
local wornBody=assert(source:match('(local function registerWornItemPassives%b().-)\nlocal function registerSanguineArtifacts'))
local sanguineBody=assert(source:match('(local function registerSanguineArtifacts%b().-)\nlocal function registerTestSpell'))
local loadBody=assert(source:match('local function onContentFilesLoaded%b()(.*)'))
assert(assert(loadBody:find('registerPureEffect(key, def)',1,true))<assert(loadBody:find('registerSanguineArtifacts()',1,true)),
    'native ENCH assignment must follow custom effect registration')
local registration=read('Requiem.omwscripts')
assert(assert(registration:find('LOAD: scripts/Requiem/content.lua',1,true))<
    assert(registration:find('LOAD: scripts/Requiem/pure_bonus_migration.lua',1,true)))
local newKeys={axeDamage='ItemAxeDamage',longBladeDamage='ItemLongBladeDamage',spearDamage='ItemSpearDamage',
    bluntDamage='ItemBluntDamage',shortBladeAttackSpeed='ItemShortBladeAttackSpeed',
    lightArmorPerPiece='ItemLightArmorPerPiece',mediumArmorPerPiece='ItemMediumArmorPerPiece',
    heavyArmorPerPiece='ItemHeavyArmorPerPiece',unarmoredArmor='ItemUnarmoredArmor',
    smithingImprovement='ItemSmithingImprovement',weaponChargeCostReduction='ItemWeaponChargeCostReduction',
    jumpHeight='ItemJumpHeight',spellCostReductionAlteration='ItemSpellCostReductionAlteration',
    spellCostReductionRestoration='ItemSpellCostReductionRestoration',spellCostReductionDestruction='ItemSpellCostReductionDestruction',
    spellCostReductionIllusion='ItemSpellCostReductionIllusion',spellCostReductionConjuration='ItemSpellCostReductionConjuration',
    spellCostReductionMysticism='ItemSpellCostReductionMysticism'}
local function stringsFor(lang)
    local strings={}
    for key,value in ('\n'..read('l10n/Requiem/'..lang..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not strings[key],lang..' duplicate '..key);strings[key]=value:gsub('\\n','\n'):gsub('\\"','"')
    end
    return strings
end
local english=stringsFor('en')
local visible,magicRecords
for _,lang in ipairs({'ru','en'})do
    local strings=stringsFor(lang)
    local nativeEffects={reflect={id='reflect',name='Native Reflect'},resistpoison={id='resistpoison'}}
    for _,def in pairs(defs)do
        local id=def.template or 'fortifymagicka'
        nativeEffects[id]=nativeEffects[id] or {id=id,name='Native '..id,icon='native-icon-'..id,hasSkill=id=='fortifyskill'}
    end
    local originals,enchants={},{}
    for _,row in ipairs(expected)do
        local original={id=row[2],type=3,cost=0,charge=0,isAutocalc=false,sourceOnly=true,
            effects={{id='fortifyskill',affectedSkill=row[3],range=0,duration=1,area=0,magnitudeMin=5,magnitudeMax=5}}}
        originals[row[2]]=original;enchants[row[2]]=original
    end
    local foreign={id='foreign-enchantment',type=3,effects={{id='resistpoison',magnitudeMin=3,magnitudeMax=3}}}
    enchants[foreign.id]=foreign
    local snapshots=copy(originals)
    local nativeSnapshots=copy(nativeEffects)
    local content={magicEffects={records=nativeEffects},enchantments={records=enchants,TYPE={ConstantEffect=3}},
        spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
    local env={balance=balance,pureEffects=defs,content=content,effectLocalization=localization,
        LPreferred=function(key)return assert(strings[key],lang..' missing '..key)end,
        L=function(key)return assert(english[key],'missing English '..key)end,
        requiemDebugEnabled=function()return false end}
    local registerPure=compiled(pureBody..'\nreturn registerPureEffect',env)
    for key,def in pairs(defs)do registerPure(key,def)end
    local count=0
    for key,prefix in pairs(newKeys)do
        count=count+1
        local def=assert(defs[key]);local loc=assert(localization[key]);local effect=assert(nativeEffects[def.id])
        assert(loc.name==prefix..'EffectName' and loc.description==prefix..'EffectDescription')
        assert(def.preferredLocale==true and def.allowsEnchanting==false and def.allowsSpellmaking==false)
        assert(effect.name==strings[loc.name] and effect.description==strings[loc.description])
        assert(effect.template==nativeEffects[def.template] and not effect.hasAttribute and not effect.hasSkill)
        assert(effect.hasDuration and effect.hasMagnitude and not effect.isAppliedOnce and not effect.harmful)
        assert(not effect.allowsEnchanting and not effect.allowsSpellmaking)
    end
    assert(count==18)
    local register=compiled(wornBody..'\n'..sanguineBody..'\nreturn registerSanguineArtifacts',env)
    assert(register()==27)
    for _,row in ipairs(expected)do
        local original=originals[row[2]]
        local record=assert(enchants[row[2]])
        assert(record~=original and record.template==original and equal(original,snapshots[row[2]]))
        assert(record.type==3 and not record.isAutocalc and record.cost==0 and record.charge==0)
        assert(#record.effects==(row[6] and 2 or 1))
        for index,effect in ipairs(record.effects)do
            local key,mag=row[index==1 and 4 or 6],row[index==1 and 5 or 7]
            local id=defs[key] and defs[key].id or key
            assert(effect.id==id and effect.range==0 and effect.area==0 and effect.duration==0)
            assert(effect.magnitudeMin==mag and effect.magnitudeMax==mag)
            assert(effect.id~='reflect' and effect.id~='fortifyskill' and effect.affectedSkill==nil and effect.affectedAttribute==nil)
        end
    end
    assert(enchants[foreign.id]==foreign)
    for id,snapshot in pairs(nativeSnapshots)do assert(equal(nativeEffects[id],snapshot),'native effect changed: '..id)end
    -- The later existing pure migration must retain every custom payload,
    -- including the barter/speech records that used to be native FortifySkill.
    local before={};for _,row in ipairs(expected)do before[row[2]]=enchants[row[2]]end
    enchants.migration_probe={id='migration_probe',effects={{id='fortifyhealth',range=0,magnitudeMin=3,magnitudeMax=3}}}
    package.loaded['openmw.content']=content
    package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
    dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
    assert(enchants.migration_probe.effects[1].id==defs.maxHealth.id,'migration positive control did not execute')
    for _,row in ipairs(expected)do assert(enchants[row[2]]==before[row[2]],'later LOAD replaced Sanguine payload: '..row[1])end
    assert(enchants[foreign.id]==foreign)
    visible,magicRecords=enchants,nativeEffects
end
report('PASS: all27 exact original ENCH links and approved fixed CE effects, zero cost/charge, native templates/foreign records preserved;18 pure definitions and36 RU/EN preferred-locale strings; registration order and later pure migration')

-- Actual source policy, origin projection, preview analysis and authoritative
-- destruction handler: no new transferable archetypes or artifact loss.
local nativeRecords,sections={},{}
package.loaded['openmw.storage']={globalSection=function(name)
    sections[name]=sections[name] or {}
    return {get=function(_,key)return sections[name][key]end,getCopy=function(_,key)return copy(sections[name][key])end}
end}
local function typeApi(kind)
    return {objectIsInstance=function(item)return nativeRecords[item.recordId] and nativeRecords[item.recordId].kind==kind end,
        record=function(item)return nativeRecords[item.recordId]end,TYPE={}}
end
local actor={id='player'}
local inventory={}
local Actor={inventory=function(target)assert(target==actor);return inventory end}
local types={Actor=Actor,Weapon=typeApi('weapon'),Armor=typeApi('armor'),Clothing=typeApi('clothing'),Book=typeApi('book'),
    Miscellaneous=typeApi('misc'),Creature={},Item={}}
types.Weapon.TYPE={MarksmanBow=9,MarksmanThrown=11,Arrow=12,Bolt=13}
package.loaded['openmw.types']=types
package.loaded['openmw.core']={magic={enchantments={records=visible},effects={records=magicRecords},
    ENCHANTMENT_TYPE={ConstantEffect=3},RANGE={Self=0,Touch=1,Target=2}}}
local catalog=require('scripts.Requiem.enchantment_catalog')
local learnedBefore=table.concat(catalog.learnableKeys(),'|')
local policy=require('scripts.Requiem.enchanting_item_overrides')
local rules=require('scripts.Requiem.enchanting_rules')
local globalSource=read('scripts/Requiem/enchanting_global.lua')
local transaction=assert(globalSource:match('(local function onDisenchant%b().-)\nlocal function createEnchantedItemRecord'))
local guards=assert(globalSource:match('(local function owns%b().-)\nlocal function addGold'))
local result
function actor:sendEvent(event,data)assert(event=='RequiemEnchantingDisenchantResult');result=data end
local destroy=compiled(guards..'\n'..transaction..'\nreturn onDisenchant',
    {Actor=Actor,rules=rules,requiemDebugEnabled=function()return false end})
local function item(id)
    return {id=id,recordId=id,count=1,parentContainer=actor,isValid=function(self)return self.count>0 end,
        remove=function()error('protected artifact must never be removed')end}
end
local function denied(object,reason)
    local record=nativeRecords[object.recordId]
    local plan=assert(rules.disenchantPlan(object))
    assert(not plan.allowed and plan.reason==reason,object.recordId..': '..tostring(plan.reason))
    result=nil
    destroy({actor=actor,item=object,hasFundamentals=true,recordId=object.recordId,
        enchantId=record.enchant,teaches={'movement_speed','fire_damage'},token=27})
    assert(result and not result.ok and result.reason==reason and object.count==1)
end
for _,row in ipairs(expected)do
    local id=row[1]
    local record={id=id,kind='clothing',enchant=row[2],mwscript='',enchantCapacity=60}
    nativeRecords[id]=record
    assert(policy.get(id:upper()).disenchantable==false)
    denied(item(id),'sanguine-artifact')
    local derived='Generated:sanguine:'..id
    nativeRecords[derived]=copy(record);nativeRecords[derived].id=derived
    sections.RequiemSmithingUpgradeCache.variants=sections.RequiemSmithingUpgradeCache.variants or {}
    sections.RequiemSmithingUpgradeCache.variants[derived:lower()]={originalRecordId=id,multiplier=1.05}
    denied(item(derived),'sanguine-artifact')
    local clone='foreign:'..id
    nativeRecords[clone]=copy(record);nativeRecords[clone].id=clone
    denied(item(clone),'item-blocked')
end
assert(table.concat(catalog.learnableKeys(),'|')==learnedBefore)
report('PASS: actual27 artifact learning denials,27 registered derived origins and27 unauthenticated same-ENCH clones; real preview/GLOBAL reject forged learning without removing items or adding archetypes')
