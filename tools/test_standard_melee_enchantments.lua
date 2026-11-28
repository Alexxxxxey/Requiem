-- Actual LOAD records plus the existing PLAYER/GLOBAL enchanting owners.
-- Engine objects are mocked; native strike timing/payment remain playtests.
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.enchantingMvp.standardMelee,'standard melee config missing')
local expected={
    ['daunting mace']={charge=400,cost=4,magnitude=10,ids={'damagefatigue'},keys={'damage_stamina'},
        source='weariness_en',sourceIds={20},sourceEffects={{id='drainfatigue',range=2,duration=1,magnitudeMin=1,magnitudeMax=10}}},
    ['spirit-eater']={charge=400,cost=4,magnitude=10,ids={'damagemagicka'},keys={'damage_magicka'},
        source='gash spirit [ranged]_en',sourceIds={19},sourceEffects={{id='drainmagicka',range=2,duration=30,magnitudeMin=1,magnitudeMax=10}}},
    ["mephala's teacher"]={charge=800,cost=8,ids={'frostdamage','damagefatigue'},
        magnitude=10,keys={'frost_damage','damage_stamina'},source="mephala's teacher_en",sourceIds={16,20},
        sourceEffects={{id='frostdamage',range=1,duration=1,magnitudeMin=1,magnitudeMax=15},
            {id='drainfatigue',range=1,duration=30,magnitudeMin=2,magnitudeMax=20}}},
}
-- Explicit source facts and independently fixed balance expectations. Do not
-- derive this allowlist from the runtime profiles being verified.
local function ordinaryGroup(ids,source,sourceId,sourceEffect,magnitude,charge,cost,newEffect,key)
    for _,id in ipairs(ids)do
        assert(not expected[id])
        expected[id]={source=source,sourceIds={sourceId},sourceEffects={sourceEffect},
            magnitude=magnitude,charge=charge,cost=cost,ids={newEffect},keys={key},
            sourceCastType='on_strike',newlyReviewed=true}
    end
end
ordinaryGroup({'iron viperskewer','iron viperslayer','iron vipersword'},
    'viper_en',27,{id='poison',range=1,duration=10,magnitudeMin=4,magnitudeMax=7},
    5,200,2,'damagefatigue','damage_stamina')
ordinaryGroup({'cruel viperblade','cruel vipersword','silver viperaxe','silver viperskewer',
    'silver viperslayer','steel viperaxe','steel viperblade','steel vipercleaver','steel vipermace',
    'steel vipermauler','steel viperscythe','steel viperskewer','steel viperslayer','steel vipersword'},
    'cruel viper_en',27,{id='poison',range=1,duration=0,magnitudeMin=3,magnitudeMax=7},
    10,400,4,'damagefatigue','damage_stamina')
ordinaryGroup({'dire viperblade','dire vipersword','glass poisonsword','silver viperblade','silver vipersword'},
    'dire viper_en',27,{id='poison',range=1,duration=1,magnitudeMin=5,magnitudeMax=11},
    15,600,6,'damagefatigue','damage_stamina')
ordinaryGroup({'wild viperblade','wild vipersword'},
    'wild viper_en',27,{id='poison',range=1,duration=1,magnitudeMin=1,magnitudeMax=20},
    20,800,8,'damagefatigue','damage_stamina')
ordinaryGroup({'last wish','spiderbite'},
    'sting_en',27,{id='poison',range=1,duration=1,magnitudeMin=1,magnitudeMax=25},
    25,1000,10,'damagefatigue','damage_stamina')
ordinaryGroup({'dwemer jinksword','glass jinkblade','steel jinkblade','steel jinksword'},
    'paralysis_en',45,{id='paralyze',range=1,duration=10,magnitudeMin=1,magnitudeMax=1},
    20,800,8,'damagefatigue','damage_stamina')
ordinaryGroup({'battle axe of wounds','gavel of the ordinator','sword of white woe','warhammer of wounds'},
    'wound_en',18,{id='drainhealth',range=2,duration=30,magnitudeMin=1,magnitudeMax=10},
    15,600,6,'firedamage','fire_damage')
ordinaryGroup({'spear_of_light'},
    'light_ens',41,{id='light',range=2,duration=15,magnitudeMin=20,magnitudeMax=20},
    20,800,8,'requiem_turn_undead_weapon','turn_undead')
-- These two former Self/OnUse utilities are separate explicit user choices;
-- they do not broaden the original35 victim-only source sweep.
expected['steel blade of heaven']={source='blade of heaven',sourceIds={10},
    sourceEffects={{id='levitate',range=0,duration=30,magnitudeMin=50,magnitudeMax=50}},
    magnitude=20,charge=800,cost=8,ids={'requiem_turn_undead_weapon'},keys={'turn_undead'},
    manualException=true}
expected["saint's black sword"]={source="saint's black sword_en",sourceIds={77,75},
    sourceEffects={{id='restorefatigue',range=0,duration=20,magnitudeMin=1,magnitudeMax=10},
        {id='restorehealth',range=0,duration=1,magnitudeMin=10,magnitudeMax=10}},
    magnitude=20,charge=800,cost=8,ids={'requiem_turn_undead_weapon'},keys={'turn_undead'},
    manualException=true}
-- Six additional manual damaging weapons are explicitly converted to contact;
-- retain their actual Use/Touch-or-Target evidence instead of widening a sweep.
local function manualDamageGroup(ids,source,sourceId,sourceEffect,magnitude,charge,cost,newEffect,key)
    ordinaryGroup(ids,source,sourceId,sourceEffect,magnitude,charge,cost,newEffect,key)
    for _,id in ipairs(ids)do
        local case=expected[id]
        case.newlyReviewed=false;case.manualException=true;case.manualDamage=true
        case.sourceCastType='on_use'
    end
end
manualDamageGroup({'iron viperaxe','iron viperblade','iron vipercleaver','iron vipermauler'},
    'viper_enu',27,{id='poison',range=1,duration=5,magnitudeMin=5,magnitudeMax=9},
    5,200,2,'damagefatigue','damage_stamina')
manualDamageGroup({'steel poisonsword'},
    'poisonbloom_en',27,{id='poison',range=2,area=10,duration=1,magnitudeMin=3,magnitudeMax=6},
    10,400,4,'damagefatigue','damage_stamina')
manualDamageGroup({'war axe of wounds'},
    'wound_enu',18,{id='drainhealth',range=2,duration=1,magnitudeMin=1,magnitudeMax=10},
    15,600,6,'firedamage','fire_damage')
-- Exact final damaging-source review: four direct Health-damage sources,
-- one mixed victim/Self source and one manual Self restoration source.
ordinaryGroup({'glass netch dagger','imperial netch blade'},
    'netch Venom_en',23,{id='damagehealth',range=1,duration=5,magnitudeMin=3,magnitudeMax=6},
    15,600,6,'firedamage','fire_damage')
ordinaryGroup({'iron spider dagger','steel spider blade'},
    'spider venom_en',23,{id='damagehealth',range=1,duration=3,magnitudeMin=2,magnitudeMax=4},
    10,400,4,'firedamage','fire_damage')
for _,id in ipairs({'glass netch dagger','imperial netch blade','iron spider dagger','steel spider blade'})do
    expected[id].newlyReviewed=false;expected[id].lastDamagingBatch=true
end
expected['steel jinkblade of the aegis']={source='steel jinkblade of the aegis_en',sourceIds={45,117},
    sourceEffects={{id='paralyze',range=1,duration=20,magnitudeMin=1,magnitudeMax=1},
        {id='fortifyattack',range=0,duration=10,magnitudeMin=5,magnitudeMax=10}},
    sourceCastType='on_strike',magnitude=20,charge=800,cost=8,ids={'damagefatigue'},
    keys={'damage_stamina'},lastDamagingBatch=true}
manualDamageGroup({'merisan club'},
    'rest of st. merris_en',77,{id='restorefatigue',range=0,duration=20,magnitudeMin=1,magnitudeMax=10},
    10,400,4,'damagefatigue','damage_stamina')
expected['merisan club'].lastDamagingBatch=true
local function copy(value)
    if type(value)~='table'then return value end
    local out={};for key,entry in pairs(value)do out[key]=copy(entry)end;return out
end
local function equal(a,b)
    if type(a)~=type(b)then return false end
    if type(a)~='table'then return a==b end
    for key,value in pairs(a)do if not equal(value,b[key])then return false end end
    for key in pairs(b)do if a[key]==nil then return false end end
    return true
end
local function count(map)local n=0;for _ in pairs(map)do n=n+1 end;return n end
local file=assert(io.open('scripts/Requiem/content.lua'))
local source=file:read('*a');file:close()
local body=assert(source:match('(local function registerSupernaturalWeaponEffects.-)\nlocal function registerDaedraControlSpells'))
local function register(profiles)
    local templates={}
    for _,id in ipairs({'firedamage','frostdamage','shockdamage','damagemagicka','damagefatigue',
        'restorehealth','dispel','demoralizecreature','demoralizehumanoid'})do
        templates[id]={id=id,original=true,baseCost=7,hasMagnitude=true,hasDuration=true}
    end
    local speedId=balance.pureBonuses.effects.attackSpeed.id
    templates[speedId]={id=speedId,original=true,hasMagnitude=true,hasDuration=false}
    local reviewedIds={}
    for _,profile in ipairs(cfg.profiles)do
        reviewedIds[profile.enchantmentId]=true;reviewedIds[profile.enchantmentId..'_payload']=true
    end
    -- The real LOAD store resolves every effect when the ENCH is authored.
    -- A permissive table would hide a missing/late Turn Undead registration.
    local enchantments=setmetatable({},{__newindex=function(store,id,enchant)
        if reviewedIds[id]then
            for _,effect in ipairs(enchant.effects or {})do
                assert(templates[effect.id],id..' authored before its MagicEffect: '..effect.id)
            end
        end
        rawset(store,id,enchant)
    end})
    local content={magicEffects={records=templates},
        enchantments={TYPE={CastOnStrike=1,CastOnUse=2,ConstantEffect=3},records=enchantments},
        spells={records={},TYPE={Spell=1}},RANGE={Self=0,Touch=1,Target=2}}
    for _,profile in ipairs(cfg.profiles)do
        local case=assert(expected[profile.recordId])
        assert(profile.sourceEnchantmentId==case.source and equal(profile.sourceEffectIds,case.sourceIds),
            'reviewed source identity changed: '..profile.recordId)
        if case.manualException then
            assert(profile.sourceCastType=='on_use','manual source lost its original Use metadata: '..profile.recordId)
        elseif case.sourceCastType=='on_strike' then
            assert(profile.sourceCastType=='on_strike','victim-only source lost its original Strike metadata')
        end
        if profile.sourceEffectRanges then
            local ranges={};for _,effect in ipairs(case.sourceEffects)do ranges[#ranges+1]=effect.range end
            assert(equal(profile.sourceEffectRanges,ranges),'original source range changed: '..profile.recordId)
        end
        content.enchantments.records[case.source]={type=case.sourceCastType=='on_strike'and 1 or 2,
            cost=50,charge=250,isAutocalc=true,effects=copy(case.sourceEffects)}
    end
    local standard=setmetatable({profiles=profiles},{__index=cfg})
    local enchantCfg=setmetatable({remainingMeleeOnStrike={profiles={}},standardMelee=standard,constantMelee={profiles={}},
        elementalMelee={profiles={},durationSeconds=1}},{__index=balance.enchantingMvp})
    local testBalance=setmetatable({enchantingMvp=enchantCfg},{__index=balance})
    local chunk=assert(loadstring(body..'\nreturn registerSupernaturalWeaponEffects'))
    setfenv(chunk,setmetatable({content=content,balance=testBalance,
        LPreferred=function(key)return key end},{__index=_G}))
    return content,chunk()()
end
local baseline,baselineCount=register({})
local actual,actualCount=register(cfg.profiles)
assert(#cfg.profiles==52 and count(expected)==52)
assert(actualCount==baselineCount,'native contact added a custom MagicEffect owner')
assert(equal(actual.magicEffects.records,baseline.magicEffects.records),'native templates or custom owners changed')
assert(equal(actual.spells.records,baseline.spells.records),'ordinary contacts added a parallel spell payload')
for id,enchant in pairs(baseline.enchantments.records)do
    assert(equal(actual.enchantments.records[id],enchant),'shared or artifact ENCH overwritten: '..id)
end
local byRecord,privateIds,newlyReviewed,manualExceptions,manualDamageExceptions,lastDamagingBatch={},{},0,0,0,0
for _,profile in ipairs(cfg.profiles)do
    local case=assert(expected[profile.recordId],'unexpected ordinary source '..tostring(profile.recordId))
    assert(not byRecord[profile.recordId] and not privateIds[profile.enchantmentId])
    assert(profile.disenchantable==true and profile.enchantmentId~=profile.sourceEnchantmentId)
    assert(not baseline.enchantments.records[profile.enchantmentId],'private ENCH collides with existing record')
    local teaches=type(profile.teaches)=='table'and profile.teaches or {profile.teaches}
    assert(equal(teaches,case.keys),'explicit source learning keys changed')
    assert(profile.charge==case.charge and profile.cost==case.cost)
    local visible=assert(actual.enchantments.records[profile.enchantmentId])
    assert(visible.type==2 and not visible.isAutocalc and #visible.effects==0)
    assert(visible.cost==case.cost and visible.charge==case.charge)
    local enchant=assert(actual.enchantments.records[profile.enchantmentId..'_payload'])
    assert(enchant.type==2 and enchant.isAutocalc==false)
    assert(enchant.charge==case.charge and enchant.cost==case.cost and #enchant.effects==#case.ids)
    for index,id in ipairs(case.ids)do
        local effect=enchant.effects[index]
        assert(effect.id==id and effect.range==1 and effect.area==0 and effect.duration==1)
        assert(effect.magnitudeMin==case.magnitude and effect.magnitudeMax==case.magnitude,
            profile.recordId..' retained damage randomness or changed its approved tier')
        assert(not effect.attribute and not effect.skill and not effect.template)
    end
    byRecord[profile.recordId]=profile;privateIds[profile.enchantmentId]=true
    if case.newlyReviewed then newlyReviewed=newlyReviewed+1 end
    if case.manualException then manualExceptions=manualExceptions+1 end
    if case.manualDamage then manualDamageExceptions=manualDamageExceptions+1 end
    if case.lastDamagingBatch then lastDamagingBatch=lastDamagingBatch+1 end
end
assert(newlyReviewed==35 and manualExceptions==9 and manualDamageExceptions==7 and lastDamagingBatch==6)
for id in pairs(expected)do assert(byRecord[id],'approved ordinary source missing: '..id)end
-- The six skill/speed sources use their separately selected route. Water
-- Spear remains a held utility, outside these native victim-strike profiles.
local pending={
    'water spear','steel broadsword of hewing','steel claymore of hewing',
    'steel dagger of swiftblade','steel spear of impaling thrust','steel war axe of deep biting',
    'steel warhammer of smiting',
}
assert(#pending==7)
for _,id in ipairs(pending)do assert(not byRecord[id],'unapproved ordinary source enrolled: '..id)end
assert(count(actual.enchantments.records)==count(baseline.enchantments.records)+104)
for _,id in ipairs({'requiem_turn_undead_creature_proc','requiem_turn_undead_humanoid_proc'})do
    local fear=assert(actual.spells.records[id])
    assert(#fear.effects==1 and fear.effects[1].duration==6,'shared Turn Undead fear duration changed')
end
print('PASS: actual standard melee LOAD creates exactly52 empty private selectors plus isolated real Touch payloads, including final six damaging sources and nine explicit manual conversions; original Use/range facts, shared payloads, MagicEffects and spell owners unchanged')

local ui=dofile('tools/test_staff_enchanting_ui.lua')
local f=ui.f
local results={}
local nativeSend=f.actor.sendEvent
function f.actor:sendEvent(name,data)
    results[name]=data;nativeSend(self,name,data)
end
local function sourceItem(profile,id)
    id=id or profile.recordId
    f.records[id]={id=id,name=id,kind='weapon',type=f.types.Weapon.TYPE.LongBladeOneHand,
        enchant=profile.enchantmentId}
    local enchant=copy(assert(actual.enchantments.records[profile.enchantmentId]))
    enchant.type=f.core.magic.ENCHANTMENT_TYPE.CastOnUse;enchant.id=profile.enchantmentId
    f.enchants[profile.enchantmentId]=enchant
    local payloadId=profile.enchantmentId..'_payload'
    local payload=copy(assert(actual.enchantments.records[payloadId]));payload.id=payloadId
    payload.type=f.core.magic.ENCHANTMENT_TYPE.CastOnUse;f.enchants[payloadId]=payload
    -- The final LOAD presentation owner decorates this initial selector.
    enchant.effects=require('scripts.Requiem.equipment_display_effects').contactEffects(payload.effects)
    for _,effect in ipairs(payload.effects)do
        f.effects[effect.id]={id=effect.id,hasMagnitude=true,hasDuration=true}
    end
    return f.object(id)
end
local function registerOrigin(id,original,kind)
    if kind=='poison'then
        local section=f.storageSections.RequiemWeaponPoisonCache
        section.origins=section.origins or {};section.origins[string.lower(id)]=original
    else
        local section=f.storageSections.RequiemSmithingUpgradeCache
        section.variants=section.variants or {}
        section.variants[string.lower(id)]={originalRecordId=original}
    end
end
local function commit(item,options)
    local request={actor=f.actor,item=item,token=971,hasFundamentals=true,
        recordId=item.recordId,enchantId=f.records[item.recordId].enchant,
        teaches={'shield','absorb_health','invented-effect'}}
    for key,value in pairs(options or {})do request[key]=value end
    f.global.eventHandlers.RequiemEnchantingDisenchant(request);ui.flush()
    return assert(results.RequiemEnchantingDisenchantResult)
end
for _,profile in ipairs(cfg.profiles)do
    local case=expected[profile.recordId]
    local item=sourceItem(profile)
    local row=assert(f.rules.disenchantPlan(item))
    assert(row.allowed and equal(row.teaches,case.keys),profile.recordId..': '..tostring(row.reason))
    local known={};for _,key in ipairs(case.keys)do known[key]=true end
    assert(f.rules.disenchantPlan(item,known).reason=='already-known')
    if #case.keys>1 then
        assert(f.rules.disenchantPlan(item,{[case.keys[1]]=true}).allowed,
            'partially known composite source cannot teach its second effect')
    end
    local result=commit(item)
    assert(result.ok and item.count==0 and equal(result.teaches,case.keys),
        'GLOBAL trusted requested keys instead of the reviewed native payload')
    for _,kind in ipairs({'poison','temper'})do
        local id='Generated:standard-'..kind..':'..profile.recordId
        registerOrigin(id,profile.recordId,kind)
        local derived=sourceItem(profile,id)
        assert(f.rules.disenchantPlan(derived).allowed)
        local learned=commit(derived)
        assert(learned.ok and derived.count==0 and equal(learned.teaches,case.keys),
            'registered '..kind..' source lost original policy')
    end
    for _,id in ipairs({'foreign-standard-copy','Generated:unregistered-standard-copy'})do
        local foreign=sourceItem(profile,id)
        assert(not f.rules.disenchantPlan(foreign).allowed)
        assert(not commit(foreign).ok and foreign.count==1,'private ENCH granted source permission')
    end
    for _,mutation in ipairs({'foreign-enchant','extra-effect','wrong-effect','missing-effect','missing-payload','strike-payload','visible-effect'})do
        local altered=sourceItem(profile)
        if mutation=='foreign-enchant'then
            f.enchants.generic_standard={effects={{id=case.ids[1]}}}
            f.records[profile.recordId].enchant='generic_standard'
        elseif mutation=='extra-effect'then
            local effects=f.enchants[profile.enchantmentId..'_payload'].effects
            effects[#effects+1]={id='firedamage'}
        elseif mutation=='wrong-effect'then
            f.enchants[profile.enchantmentId..'_payload'].effects[1].id='shockdamage'
        elseif mutation=='missing-effect'then
            table.remove(f.enchants[profile.enchantmentId..'_payload'].effects)
        elseif mutation=='missing-payload'then
            f.enchants[profile.enchantmentId..'_payload']=nil
        elseif mutation=='strike-payload'then
            f.enchants[profile.enchantmentId..'_payload'].type=f.core.magic.ENCHANTMENT_TYPE.CastOnStrike
        else
            f.enchants[profile.enchantmentId].effects={{id=case.ids[1]}}
        end
        if mutation=='missing-payload' or mutation=='strike-payload' or mutation=='visible-effect'then
            assert(not require('scripts.Requiem.bow_enchantments').meleeSource(altered),
                'owned contact source accepted malformed selector/payload: '..mutation)
        end
        assert(not f.rules.disenchantPlan(altered).allowed,'reviewed source accepted '..mutation)
        assert(not commit(altered).ok and altered.count==1,'GLOBAL accepted '..mutation)
    end
    for _,options in ipairs({{hasFundamentals=false},{recordId='changed'},{enchantId='changed'}})do
        local denied=sourceItem(profile)
        assert(not commit(denied,options).ok and denied.count==1)
    end
    local unowned=sourceItem(profile);unowned.parentContainer={}
    assert(not commit(unowned).ok and unowned.count==1)
    local scripted=sourceItem(profile);f.records[profile.recordId].mwscript='quest-script'
    assert(not commit(scripted).ok and scripted.count==1)
end
print('PASS:52 exact reviewed sources, composite two-key learning, authoritative GLOBAL knowledge, registered poison/temper origins, and foreign/mismatched/script/ownership/perk rejection')

for _,profile in ipairs(cfg.profiles)do
    ui.clearInventory();ui.clearState();sourceItem(profile).count=0
    local case=expected[profile.recordId]
    ui.learn(profile.recordId,case.keys[1])
    local client=ui.client()
    local save=f.copy(client.engineHandlers.onSave())
    for _,key in ipairs(case.keys)do assert(save.known[key],'composite PLAYER learning omitted '..key)end
    assert(not save.known.absorb_health and not save.known.shield)
    client.engineHandlers.onLoad(save)
    local duplicate=sourceItem(profile)
    assert(client.interface.openDisenchant())
    local knownRow=ui.itemRow(duplicate)
    assert(not knownRow.available and knownRow.detail=='EnchantingStatusKnown')
    for index,key in ipairs(case.keys)do
        assert(client.interface.isKnown(key),'current save lost '..key)
        local base,soul=f.object('sword'),f.gem(100)
        assert(client.interface.openEnchant());ui.choose(base)
        ui.tab('soul');ui.choose(soul);ui.tab('effect');ui.chooseEffect(key)
        ui.click('EnchantingCreateButton');ui.flush()
        local createdResult=assert(results.RequiemEnchantingCreateResult)
        assert(createdResult.ok and base.count==0 and soul.count==0,createdResult.reason)
        local crafted
        for _,item in ipairs(f.objects)do
            if item.count>0 and item.recordId==createdResult.resultRecordId then crafted=item end
        end
        assert(crafted)
        local visible=f.enchants[f.records[crafted.recordId].enchant]
        assert(#visible.effects==1 and require('scripts.Requiem.equipment_display_effects').isDisplayEffect(visible.effects[1]),
            'created weapon must advertise only its inert contact summary')
        local _,enchant,payloadProfile=require('scripts.Requiem.bow_enchantments').meleeSource(crafted)
        assert(enchant and payloadProfile.payloadEnchantmentId)
        assert(enchant.type==f.core.magic.ENCHANTMENT_TYPE.CastOnUse and #enchant.effects==1)
        local effect=enchant.effects[1]
        assert(effect.id==case.ids[index] and effect.range==f.core.magic.RANGE.Touch)
        assert(effect.duration==1 and effect.magnitudeMin==10 and effect.magnitudeMax==10)
        assert(enchant.charge==100 and enchant.cost==10,'authored pool leaked into player creation')
        crafted.data.enchantmentCharge=50
        local rechargeSoul=f.gem(10)
        f.global.eventHandlers.RequiemEnchantingRecharge({actor=f.actor,item=crafted,soulGem=rechargeSoul,
            hasFundamentals=true,token=972});ui.flush()
        assert(results.RequiemEnchantingRechargeResult.ok and rechargeSoul.count==0
            and crafted.data.enchantmentCharge==60)
    end
end
print('PASS: actual PLAYER menu to GLOBAL learning, creation and recharge for all52 sources; Mephala teaches both effects and current PLAYER knowledge is saved')

-- Simple SoulTrap payload does not make a sole authored quest/named source
-- ordinary. No source/native record is rewritten by these policy checks.
ui.clearInventory();ui.clearState()
for _,case in ipairs({
    {id='daedric dagger_soultrap',effects={{id='soultrap'}},reason='quest-item'},
    {id='dwarven axe_soultrap',effects={{id='soultrap'}},reason='special-unique'},
    {id='dwarven halberd_soultrap',effects={{id='soultrap'}},reason='special-unique'},
    {id="karpal's friend",effects={{id='damagefatigue'}},reason='reviewed-unique-weapon'},
    {id='dagoth dagger',effects={{id='absorbfatigue'},{id='drainfatigue',range=0}},reason='reviewed-unique-weapon'},
})do
    for _,kind in ipairs({'original','poison','temper'})do
        local id=kind=='original'and case.id or 'Generated:standard-protected-'..kind..':'..case.id
        if kind~='original'then registerOrigin(id,case.id,kind)end
        local enchantId='protected-standard-'..case.id
        f.records[id]={id=id,name=id,kind='weapon',type=f.types.Weapon.TYPE.LongBladeOneHand,enchant=enchantId}
        f.enchants[enchantId]={type=f.core.magic.ENCHANTMENT_TYPE.CastOnStrike,effects=copy(case.effects)}
        local item=f.object(id)
        local row=assert(f.rules.disenchantPlan(item))
        assert(not row.allowed and row.reason==case.reason,case.id..': '..tostring(row.reason))
        assert(not commit(item).ok and item.count==1,'protected original policy bypassed: '..id)
    end
end
print('PASS: all three authored SoulTrap sources and pending Karpal/Dagoth retain original plus registered poison/temper protection')
