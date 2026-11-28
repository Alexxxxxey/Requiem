-- Actual glove LOAD/policy consumers; engine record APIs are modeled.
-- Native effects, quests, inventory appearance and save gameplay are UNTESTED.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function copy(v)if type(v)~='table'then return v end;local out={};for k,x in pairs(v)do out[k]=copy(x)end;return out end
local function equal(a,b)
    if type(a)~=type(b)then return false end;if type(a)~='table'then return a==b end
    for k,v in pairs(a)do if not equal(v,b[k])then return false end end
    for k in pairs(b)do if a[k]==nil then return false end end;return true
end
local function compile(body,env)local fn=assert(loadstring(body));setfenv(fn,setmetatable(env,{__index=_G}));return fn()end
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.enchantingMvp.glovePassives)
local pure=balance.pureBonuses.effects
-- Independent source identities and user-approved balance, including all three
-- existing Sanguine gloves. Duplicate native aliases remain separate items.
local expected={
 {'aryongloveleft','aryongloveleft_en_unique',{{'spellCostReductionConjuration',10}}},
 {'aryongloveright','aryongloveright_en_unique',{{'summonDuration',15}}},
 {'bitter_hand','dire weakness to poison_en',{{'resistmagicka',10}}},
 {'black_blindfold_glove','black blindfold_en',{{'spellCostReductionIllusion',10}}},
 {'bm_black_glove_l_s','deceit_en',{{'pickpocketExpertise',10}}},
 {'bm_black_glove_r_s','treachery_en',{{'lockpickingPrecision',25}}},
 {'ember hand','dire weakness to fire_en',{{'fireSpellDamage',10}}},
 {'ember_hand','dire weakness to fire_en',{{'fireSpellDamage',10}}},
 {'extravagant_rt_art_wild','wildjack',{{'maxMagicka',50},{'handToHandDamage',5},{'movementSpeedPenalty',10},{'weaknesstofire',15}}},
 {'left_hand_of_zenithar','left hand of zenithar_en',{{'barter',10}}},
 {'left_hand_of_zenithar_en','left hand of zenithar_en',{{'barter',10}}},
 {'right_hand_of_zenithar','right hand of zenithar_en',{{'speechChecks',5}}},
 {"zenithar's_warning",'fear_en',{{'barter',15}}},
 {"zenithar's_wiles",'love_en',{{'speechChecks',10}}},
 {'sanguinelglovesafekeeping','sanguine safekeeping_en',{{'lockpickingPrecision',30}}},
 {'sanguinerglovehornyfist','sanguine horny fist_en',{{'handToHandDamage',8}}},
 {'sanguinergloveswiftblade','sanguine swiftblade_en',{{'shortBladeAttackSpeed',10}}},
}
assert(#cfg.profiles==14 and cfg.testGrantCount==1)
local byRecord={}
local leftGloves={aryongloveleft=true,bitter_hand=true,black_blindfold_glove=true,bm_black_glove_l_s=true,
    left_hand_of_zenithar=true,left_hand_of_zenithar_en=true,["zenithar's_warning"]=true}
for _,p in ipairs(cfg.profiles)do
    assert(not byRecord[p.recordId]);byRecord[p.recordId]=p
    assert(p.sourceClothingType==(leftGloves[p.recordId] and 6 or 5),'wrong native glove subtype: '..p.recordId)
end
for _,p in ipairs(balance.enchantingMvp.sanguineArtifacts.profiles)do
    if p.recordId=='sanguinelglovesafekeeping' or p.recordId=='sanguinerglovehornyfist' or p.recordId=='sanguinergloveswiftblade'then
        assert(not byRecord[p.recordId]);byRecord[p.recordId]=p
    end
end
for _,row in ipairs(expected)do
    local p=assert(byRecord[row[1]],row[1])
    assert((p.sourceEnchantmentId or p.enchantmentId)==row[2],row[1]..' lost source identity')
    assert(p.disenchantable==false and #p.effects==#row[3])
    if row[1]=="zenithar's_wiles"then assert(p.enchantmentId=='requiem_glove_zenithars_wiles_en','Variner ring shares the native ENCH')
    else assert(p.enchantmentId==row[2],'unnecessary source ENCH change: '..row[1])end
    for i,e in ipairs(p.effects)do assert((e.key or e.id)==row[3][i][1] and e.magnitude==row[3][i][2],row[1])end
end
local source=read('scripts/Requiem/content.lua')
local loc=compile('return '..assert(source:match('local effectLocalization = (%b{})')), {})
local pureBody=assert(source:match('(local function registerPureEffect%b().-)\nlocal function registerWornItemPassives'))
local wornBody=assert(source:match('(local function registerWornItemPassives%b().-)\nlocal function registerSanguineArtifacts'))
local wrappers=assert(source:match('(local function registerSanguineArtifacts%b().-)\nlocal function registerTestSpell'))
local loadBody=assert(source:match('local function onContentFilesLoaded%b()(.*)'))
assert(assert(loadBody:find('registerPureEffect(key, def)',1,true))<assert(loadBody:find('registerGlovePassives()',1,true)))
local function strings(lang)
    local out={};for key,value in ('\n'..read('l10n/Requiem/'..lang..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not out[key],lang..' duplicate '..key);out[key]=value
    end;return out
end
local english=strings('en')
local visible,magic
for _,lang in ipairs({'ru','en'})do
    local text=strings(lang)
    local records={resistmagicka={id='resistmagicka'},weaknesstofire={id='weaknesstofire'},reflect={id='reflect'}}
    for _,def in pairs(pure)do
        local template=def.template or 'fortifymagicka'
        records[template]=records[template] or {id=template,name='Native '..template,icon='native-icon-'..template}
    end
    local originals,enchants={},{}
    for _,row in ipairs(expected)do
        if not originals[row[2]]then
            local old={id=row[2],type=2,cost=17,charge=85,isAutocalc=true,
                effects={{id='fortifyskill',affectedSkill='sneak',range=2,area=0,duration=30,magnitudeMin=5,magnitudeMax=20}}}
            originals[row[2]]=old;enchants[row[2]]=old
        end
    end
    -- Other Sanguine profiles are needed by their unchanged LOAD wrapper.
    for _,p in ipairs(balance.enchantingMvp.sanguineArtifacts.profiles)do
        if not enchants[p.enchantmentId]then enchants[p.enchantmentId]={id=p.enchantmentId,effects={{id='fortifyskill',magnitudeMin=5,magnitudeMax=5}}}end
    end
    local love={id='love_en',type=2,cost=32,charge=160,isAutocalc=true,
        effects={{id='charm',range=1,area=0,duration=5,magnitudeMin=1,magnitudeMax=50}}}
    originals.love_en=love;enchants.love_en=love
    local ring={id="variner's ring",enchant='love_en',value=55}
    local untouched={id='foreign_enchantment',effects={{id='resistmagicka',magnitudeMin=7,magnitudeMax=7}}}
    enchants.foreign_enchantment=untouched
    local before=copy(originals)
    local nativeBefore=copy(records)
    local content={magicEffects={records=records},enchantments={records=enchants,TYPE={ConstantEffect=3}},
        spells={records={}},potions={records={}},ingredients={records={}},RANGE={Self=0}}
    local env={balance=balance,pureEffects=pure,content=content,effectLocalization=loc,
        LPreferred=function(key)return assert(text[key],lang..' missing '..key)end,
        L=function(key)return assert(english[key],'missing English '..key)end,requiemDebugEnabled=function()return false end}
    local registerPure=compile(pureBody..'\nreturn registerPureEffect',env)
    for key,def in pairs(pure)do registerPure(key,def)end
    for _,key in ipairs({'summonDuration','fireSpellDamage','movementSpeedPenalty'})do
        local def=assert(pure[key]);local record=assert(records[def.id]);local mapping=assert(loc[key])
        assert(def.preferredLocale and not def.allowsEnchanting and not def.allowsSpellmaking)
        assert(record.name==text[mapping.name] and record.description==text[mapping.description])
        assert(not record.hasSkill and not record.hasAttribute and record.hasMagnitude and record.hasDuration)
        assert(not record.allowsEnchanting and not record.allowsSpellmaking)
    end
    assert(not pure.movementSpeedPenalty.harmful and pure.movementSpeedPenalty.id~=pure.movementSlow.id,
        'worn fixed penalty must not become resisted hostile spell Slow')
    local register=compile(wornBody..'\n'..wrappers..'\nreturn {sanguine=registerSanguineArtifacts,gloves=registerGlovePassives}',env)
    assert(register.sanguine()==27)
    local sanguineBefore={};for i=15,17 do local p=byRecord[expected[i][1]];sanguineBefore[p.enchantmentId]=enchants[p.enchantmentId]end
    assert(register.gloves()==12,'shared alias enchantments must be registered once')
    for id,record in pairs(sanguineBefore)do assert(enchants[id]==record,'glove pass replaced the Sanguine owner')end
    for _,row in ipairs(expected)do
        local p=byRecord[row[1]];local record=assert(enchants[p.enchantmentId])
        assert(record.type==3 and record.cost==0 and record.charge==0 and record.isAutocalc==false)
        assert(#record.effects==#row[3])
        for i,effect in ipairs(record.effects)do
            local key,value=row[3][i][1],row[3][i][2]
            assert(effect.id==(pure[key] and pure[key].id or key) and effect.magnitudeMin==value and effect.magnitudeMax==value)
            assert(effect.range==0 and effect.area==0 and effect.duration==0 and not effect.affectedSkill and not effect.affectedAttribute)
            assert(effect.id~='reflect' and effect.id~='fortifyskill')
        end
    end
    for id,record in pairs(originals)do assert(equal(record,before[id]),'original source object mutated: '..id)end
    assert(enchants.love_en==love and ring.enchant=='love_en' and enchants[ring.enchant]==love)
    assert(enchants.foreign_enchantment==untouched)
    for id,record in pairs(nativeBefore)do assert(equal(records[id],record),'native template mutated: '..id)end
    local registered={};for _,row in ipairs(expected)do local id=byRecord[row[1]].enchantmentId;registered[id]=enchants[id]end
    package.loaded['openmw.content']=content
    package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
    dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
    for id,record in pairs(registered)do assert(enchants[id]==record,'later migration changed glove: '..id)end
    assert(enchants.love_en==love and enchants.foreign_enchantment==untouched)
    visible,magic=enchants,records
end
report('PASS: all17 approved glove CE payloads, shared aliases/private Wiles isolation, native original/template/ring preservation,3 preferred RU/EN definitions, pure registration order and later migration')

local nativeRecords,sections={},{}
package.loaded['openmw.storage']={globalSection=function(name)
    sections[name]=sections[name] or {};return {get=function(_,key)return sections[name][key]end,getCopy=function(_,key)return copy(sections[name][key])end}
end}
local function typeApi(kind)return {objectIsInstance=function(item)return nativeRecords[item.recordId] and nativeRecords[item.recordId].kind==kind end,
    record=function(item)return nativeRecords[item.recordId]end,TYPE={}}end
package.loaded['openmw.types']={Weapon=typeApi('weapon'),Armor=typeApi('armor'),Clothing=typeApi('clothing'),Book=typeApi('book'),
    Miscellaneous=typeApi('misc'),Creature={},Item={}}
package.loaded['openmw.types'].Weapon.TYPE={MarksmanBow=9,MarksmanThrown=11,Arrow=12,Bolt=13}
package.loaded['openmw.core']={magic={enchantments={records=visible},effects={records=magic},ENCHANTMENT_TYPE={ConstantEffect=3},RANGE={Self=0,Touch=1,Target=2}}}
local catalog=require('scripts.Requiem.enchantment_catalog')
local before=table.concat(catalog.learnableKeys(),'|')
local rules=require('scripts.Requiem.enchanting_rules')
local function denied(id,record)
    nativeRecords[id]=record
    local object={recordId=id,isValid=function()return true end}
    local plan=assert(rules.disenchantPlan(object));assert(not plan.allowed,id..' became learnable')
    return plan.reason
end
for _,row in ipairs(expected)do
    local p=byRecord[row[1]]
    local record={id=row[1],kind='clothing',enchant=p.enchantmentId,mwscript='',enchantCapacity=60}
    local reason=denied(row[1],record)
    assert(reason==p.reason)
    local derived='Generated:glove:'..row[1]
    local inherited=copy(record);inherited.id=derived
    sections.RequiemSmithingUpgradeCache.variants=sections.RequiemSmithingUpgradeCache.variants or {}
    sections.RequiemSmithingUpgradeCache.variants[derived:lower()]={originalRecordId=row[1],multiplier=1.05}
    assert(denied(derived,inherited)==reason)
    local clone='foreign:'..row[1];local copied=copy(record);copied.id=clone
    assert(denied(clone,copied)=='item-blocked')
end
assert(table.concat(catalog.learnableKeys(),'|')==before)
report('PASS: actual learning policy blocks all17 gloves, registered origins and unrelated same-ENCH copies; no new transferable archetypes')
