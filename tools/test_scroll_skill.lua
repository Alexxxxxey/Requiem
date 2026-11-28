-- Shared numeric-input policy: no engine/gameplay APIs are needed here.
local balance = require('scripts.Requiem.balance_config')
local rules = require('scripts.Requiem.channel_scroll_rules')
local cfg = balance.channelScrolls
assert(cfg.effectiveSkill == 25)
local reads, actorSkill = 0, 0
local function readSkill() reads = reads + 1; return actorSkill end

for _, def in ipairs(rules.definitions()) do
    local source = {kind='scroll', recordId=def.recordId, token='1'}
    for _, skill in ipairs({0,25,100,175}) do
        actorSkill = skill
        local before = reads
        assert(rules.skillValue(def.spellId, source, readSkill) == 25)
        assert(reads == before, 'scroll skill must never evaluate the actor getter')
        assert(rules.skillValue(def.spellId, nil, readSkill) == skill)
        assert(reads == before + 1, 'ordinary spells must keep their actor skill')
    end
end

local before = reads
for _, source in ipairs({false, 'scroll', {}, {kind='spell',recordId=cfg.jump.recordId},
    {kind='scroll',recordId='unapproved_scroll'}, {kind='scroll',recordId=cfg.burden.recordId}}) do
    assert(not pcall(rules.skillValue, cfg.jump.spellId, source, readSkill))
end
assert(reads == before, 'invalid scroll contexts must fail without reading actor skill')

-- Future schools use the same catalog policy, not an Alteration-only branch.
cfg.futureRestoration = {recordId='requiem_scroll_test_restoration',
    spellId='requiem_test_restoration', castType='release'}
cfg.catalog[#cfg.catalog+1] = 'futureRestoration'
local future = {kind='scroll',recordId=cfg.futureRestoration.recordId}
assert(rules.skillValue(cfg.futureRestoration.spellId, future, readSkill) == 25)
assert(reads == before)
cfg.enabled = false
assert(rules.skillValue(cfg.futureRestoration.spellId, future, readSkill) == 25)
assert(#rules.definitions() == 0) -- numeric inputs do not authorize a cast
cfg.enabled = true
table.remove(cfg.catalog); cfg.futureRestoration = nil

-- Runtime and localized description parameters share the central setting.
local source = {kind='scroll',recordId=cfg.jump.recordId}
local params = rules.descriptionParams(); assert(params.skill == 25)
params.skill = 100; assert(rules.descriptionParams().skill == 25)
cfg.effectiveSkill = 32
assert(rules.skillValue(cfg.jump.spellId, source, readSkill) == 32)
assert(rules.descriptionParams().skill == 32)
for _, invalid in ipairs({-1,math.huge,0/0,'25'}) do
    cfg.effectiveSkill = invalid
    assert(not pcall(rules.skillValue, cfg.jump.spellId, source, readSkill))
    assert(not pcall(rules.descriptionParams))
    actorSkill = 100; assert(rules.skillValue(cfg.jump.spellId,nil,readSkill) == 100)
end
cfg.effectiveSkill = 25
-- Selected enchanted items use their authenticated catalog skill metadata,
-- while the scroll setting and ordinary skill getter remain independent.
local itemProfiles=require('scripts.Requiem.channel_item_profiles')
local itemReads=reads
local boundItemCount=0
for _,item in ipairs(itemProfiles.all())do
    local source={kind='enchantedItem',recordId=item.recordId}
    assert(rules.skillValue(item.spellId,source,readSkill)==item.effectiveSkill)
    assert(not pcall(rules.skillValue,'foreign-spell',source,readSkill))
    if item.boundArmorBonus then boundItemCount=boundItemCount+1 end
end
assert(boundItemCount==7 and reads==itemReads)
local item=assert(itemProfiles.byRecord('devil helm'))
local itemSource={kind='enchantedItem',recordId=item.recordId}
local itemSkill=item.effectiveSkill
item.effectiveSkill=32;cfg.effectiveSkill=41
assert(rules.skillValue(item.spellId,itemSource,readSkill)==32)
assert(rules.skillValue(cfg.jump.spellId,source,readSkill)==41)
balance.channelItems.enabled=false
assert(rules.skillValue(item.spellId,itemSource,readSkill)==32 and not itemProfiles.byRecord(item.recordId))
balance.channelItems.enabled=true
for _,invalid in ipairs({-1,math.huge,0/0,'25'})do
    item.effectiveSkill=invalid
    assert(not pcall(rules.skillValue,item.spellId,itemSource,readSkill))
end
item.effectiveSkill=itemSkill;cfg.effectiveSkill=25
for _,invalid in ipairs({{kind='enchantedItem',recordId='unapproved'},
    {kind='enchantedItem',recordId='DEVIL HELM'},{kind='spell',recordId=item.recordId}})do
    assert(not pcall(rules.skillValue,item.spellId,invalid,readSkill))
end
assert(reads==itemReads)
-- UI values follow each exact fixed payload definition, including live tuning.
for i=1,7 do
    local def=cfg['mageArmor'..i]
    local p=rules.descriptionParams(def)
    assert(p.skill==25 and p.armorRating==i*20 and p.armorDuration==300)
    p.armorRating=999
    assert(rules.descriptionParams(def).armorRating==i*20)
end
assert(rules.descriptionParams(cfg.jump).armorRating==nil)
local def=cfg.mageArmor7
local rating,duration=def.armorRating,def.armorDuration
def.armorRating=155;def.armorDuration=45
assert(rules.descriptionParams(def).armorRating==155 and rules.descriptionParams(def).armorDuration==45)
for _,invalid in ipairs({-1,math.huge,0/0,'20'})do
    def.armorRating=invalid;assert(not pcall(rules.descriptionParams,def))
end
def.armorRating=rating
for _,invalid in ipairs({0,-1,math.huge,0/0,'60'})do
    def.armorDuration=invalid;assert(not pcall(rules.descriptionParams,def))
end
def.armorDuration=duration
assert(not pcall(rules.descriptionParams,{armorRating=20}))
assert(not pcall(rules.descriptionParams,{armorDuration=60}))
-- Conjuration descriptions follow central base durations, not actor stats.
local conj=balance.magic.conjuration.spells
for _,def in ipairs(rules.definitions())do
    if def.school=='conjuration' and def.conjurationKind~='commandDaedra' then
        local p=rules.descriptionParams(def)
        assert(p.baseDuration==conj[def.spellId].duration and p.skill==25)
    end
end
local conjDef=assert(cfg.boundArmor)
local ordinary=conj[conjDef.spellId].duration
conj[conjDef.spellId].duration=150
assert(rules.descriptionParams(conjDef).baseDuration==150)
for _,invalid in ipairs({0,-1,math.huge,0/0,'120'})do
    conj[conjDef.spellId].duration=invalid
    assert(not pcall(rules.descriptionParams,conjDef))
end
conj[conjDef.spellId].duration=ordinary
-- All seven projectiles and three cloaks use the same virtual input policy.
local destructionCount,projectiles,cloaks=0,0,0
for _,def in ipairs(rules.definitions())do
    if def.school=='destruction' then
        destructionCount=destructionCount+1
        local source={kind='scroll',recordId=def.recordId}
        assert(rules.skillValue(def.spellId,source,function()error('Destruction stat read')end)==25)
        local p=rules.descriptionParams(def)
        assert(p.skill==25)
        if def.destructionKind=='cloak' then
            cloaks=cloaks+1; assert(p.baseDuration==balance.destructionCloaks.duration)
        else
            projectiles=projectiles+1;assert(def.destructionKind=='projectile' and p.baseDuration==nil)
        end
    end
end
assert(destructionCount==10 and projectiles==7 and cloaks==3)
local cloak=cfg.fireCloak
local cloakDuration=balance.destructionCloaks.duration
balance.destructionCloaks.duration=75
assert(rules.descriptionParams(cloak).baseDuration==75)
for _,invalid in ipairs({0,-1,math.huge,0/0,'60'})do
    balance.destructionCloaks.duration=invalid
    assert(not pcall(rules.descriptionParams,cloak))
end
balance.destructionCloaks.duration=cloakDuration
-- All eleven held Detection counterparts share fixed skill and their exact
-- provider's central radius; no copied magnitude or real-school getter.
local detectionCount = 0
local function detector(def)
    return balance.detection.spells[def.detectionKind]
        or (def.detectionKind == 'life' and balance.detectLife)
        or balance.detectObjects[def.detectionKind]
end
for _, def in ipairs(rules.definitions()) do
    if def.school == 'mysticism' then
        detectionCount = detectionCount + 1
        assert(def.castType == 'channel' and def.detectionKind)
        assert(rules.skillValue(def.spellId,{kind='scroll',recordId=def.recordId},
            function() error('Mysticism stat read') end) == 25)
        local provider = assert(detector(def))
        assert(rules.descriptionParams(def).rangeFeet == provider.rangeFeet
            and provider.rangeFeet == 150 and provider.spellId == def.spellId)
        local range = provider.rangeFeet
        provider.rangeFeet = 175
        assert(rules.descriptionParams(def).rangeFeet == 175)
        for _, invalid in ipairs({0,-1,math.huge,0/0,'150'}) do
            provider.rangeFeet = invalid
            assert(not pcall(rules.descriptionParams,def))
        end
        provider.rangeFeet = range
    end
end
assert(detectionCount == 11)
assert(not pcall(rules.descriptionParams,{school='mysticism',
    detectionKind='missing',spellId='requiem_detect_missing_spell'}))
assert(not pcall(rules.descriptionParams,{school='mysticism',
    detectionKind='life',spellId=cfg.detectKey.spellId}))
-- The shared Restoration mapper is configuration metadata, never receipt
-- authority. It accepts only these exact9 current Self/Touch pairs.
local restorationCount = 0
for _, def in ipairs(rules.definitions()) do
    if def.school == 'restoration' then
        restorationCount = restorationCount + 1
        local source={kind='scroll',recordId=def.recordId}
        local target=def.restorationTarget
        assert(rules.restorationDefinition(def.spellId,source,target)==def)
        assert(rules.skillValue(def.spellId,source,function()error('Restoration stat read')end)==25)
        assert(rules.restorationDefinition(def.spellId,source,target=='self' and 'touch' or 'self')==nil)
        assert(rules.restorationDefinition(def.spellId,source,nil)==nil)
        assert(rules.restorationDefinition(def.spellId,{kind='spell',recordId=def.recordId},target)==nil)
        assert(rules.restorationDefinition(def.spellId,{kind='scroll',recordId=def.recordId:upper()},target)==nil)
        assert(rules.restorationDefinition(cfg.jump.spellId,source,target)==nil)
        assert(rules.restorationDefinition(def.spellId,{kind='scroll',recordId=cfg.jump.recordId},target)==nil)
        local kind,school,castType=def.restorationKind,def.school,def.castType
        def.restorationKind='missing';assert(rules.restorationDefinition(def.spellId,source,target)==nil)
        assert(not pcall(rules.descriptionParams,def));def.restorationKind=kind
        def.school='alteration';assert(rules.restorationDefinition(def.spellId,source,target)==nil);def.school=school
        def.castType='channel';assert(rules.restorationDefinition(def.spellId,source,target)==nil);def.castType=castType
        local p=rules.descriptionParams(def)
        if kind=='healSelf2' then assert(p.restoreHealth==40 and not p.baseDuration)
        elseif kind=='healingAura1' then assert(p.healthPerSecond==.2 and p.baseDuration==1200)
        else assert(not p.restoreHealth and not p.baseDuration and not p.healthPerSecond) end
    end
end
assert(restorationCount==10)
for _, kind in ipairs({'common','blight'}) do
    local cure=balance.restorationDiseaseCure[kind]
    for _, suffix in ipairs({'selfId','touchId'}) do
        local id=cure[suffix];local def=assert(rules.bySpell(id));cure[suffix]='invalid_central_mapping'
        assert(rules.restorationDefinition(id,{kind='scroll',recordId=def.recordId},def.restorationTarget)==nil)
        assert(not pcall(rules.descriptionParams,def));cure[suffix]=id
    end
end
for _,cfg in ipairs({balance.restorationPoisonCure,balance.restorationHealing.healSelf2,
    balance.restorationHealing.healingAura1}) do
    for _,key in ipairs({'selfId','touchId','spellId','touchSpellId'}) do
        if cfg[key] then
            local id=cfg[key];local def=assert(rules.bySpell(id));cfg[key]='invalid_central_mapping'
            assert(rules.restorationDefinition(id,{kind='scroll',recordId=def.recordId},def.restorationTarget)==nil)
            assert(not pcall(rules.descriptionParams,def));cfg[key]=id
        end
    end
end
local heal=balance.restorationHealing.healSelf2
local amount=heal.restoreHealth;heal.restoreHealth=55
assert(rules.descriptionParams(cfg.healSelf2).restoreHealth==55)
for _,invalid in ipairs({0,-1,math.huge,0/0,'40'}) do
    heal.restoreHealth=invalid;assert(not pcall(rules.descriptionParams,cfg.healSelf2))
end
heal.restoreHealth=amount
local aura=balance.restorationHealing.healingAura1
for key,param in pairs({healthPerSecond='healthPerSecond',durationSeconds='baseDuration'}) do
    local value=aura[key];aura[key]=key=='healthPerSecond' and .35 or 900
    for _,def in ipairs({cfg.healingAura1,cfg.healingAura1Touch}) do
        assert(rules.descriptionParams(def)[param]==aura[key])
    end
    for _,invalid in ipairs({0,-1,math.huge,0/0,'1200'}) do
        aura[key]=invalid;assert(not pcall(rules.descriptionParams,cfg.healingAura1))
        assert(not pcall(rules.descriptionParams,cfg.healingAura1Touch))
    end
    aura[key]=value
end
assert(not rules.restorationDefinition(cfg.healSelf2.spellId,false,'self'))
assert(#rules.definitions() == 90)
print('PASS: all90 scrolls use skill25 without actor reads; ordinary skills stay dynamic, invalid/cross-mapped sources fail closed, future schools share the rule, descriptions use central parameters and disabled cleanup keeps fixed inputs')
