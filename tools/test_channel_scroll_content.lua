-- Repository root, LuaJIT. Actual LOAD/starter helpers with mocked OpenMW APIs.
-- This proves record and provisioning contracts, not in-game casting/rendering.
local report = print
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.channelScrolls
-- This existing model checks canonical90 and immutable native input templates.
-- Original BOOK substitution has its own full127-alias/DLC content model.
cfg.originalReplacements.enabled = false
local rules = require('scripts.Requiem.channel_scroll_rules')
local defs = rules.definitions()
assert(#defs == 90 and #rules.declaredDefinitions() == 217)
assert(cfg.knockAdept == nil and rules.byRecord('requiem_scroll_knock_adept') == nil
    and rules.declaredByRecord('requiem_scroll_knock_adept') == nil,
    'removed Adept Knock must not retain configuration or casting authority')
local function read(path)
    local f = assert(io.open(path)); local value = f:read('*a'); f:close(); return value
end
local function immutable(values)
    local proxy = newproxy(true)
    getmetatable(proxy).__index = values
    getmetatable(proxy).__newindex = function() error('immutable engine record') end
    return proxy
end
local records = {
    books={records={}}, magicEffects={records={}},
    enchantments={TYPE={CastOnce=0}, records={vanilla_enchantment=immutable({id='vanilla_enchantment'})}},
    spells={TYPE={Spell=0}, records={}}, RANGE={Self=0, Target=2},
}
-- Teleport BOOK/ENCH IDs verified directly in Morrowind.esm. Their native
-- travel payload and all BOOK fields except price/weight remain unchanged.
local originalTeleports = {}
for id, source in pairs({
    sc_mark={enchant='sc_mark_en',effect='mark'},
    sc_leaguestep={enchant='sc_leaguestep_en',effect='recall'},
    sc_divineintervention={enchant='divine intervention enchantmen',effect='divineintervention'},
    sc_almsiviintervention={enchant='almsivi intervention enchantmen',effect='almsiviintervention'},
}) do
    local enchant = immutable({id=source.enchant,effects={{id=source.effect,range=0}}})
    local book = immutable({id=id,isScroll=true,enchant=source.enchant,
        name='Native name:'..id,text='Native text:'..id,mwscript='native_script:'..id,
        model='meshes/native/'..id..'.nif',icon='icons/native/'..id..'.dds',
        skill='',value=731,weight=.75})
    records.books.records[id],records.enchantments.records[source.enchant] = book,enchant
    originalTeleports[id] = {book=book,enchant=enchant,enchantmentId=source.enchant}
end
local function effective(record, field)
    if record[field]~=nil then return record[field]end
    return record.template and effective(record.template,field)
end
local originalIcarianEnchant = immutable({id='sc_icarianflight_en',
    effects={{id='fortifyskill', skill='acrobatics', duration=7, magnitudeMin=1000, magnitudeMax=1000}}})
records.enchantments.records.sc_icarianflight_en = originalIcarianEnchant
local originalOpenEnchant = immutable({id='native_open_enchantment',
    effects={{id='open', range=2, magnitudeMin=100, magnitudeMax=100}}})
records.enchantments.records.native_open_enchantment = originalOpenEnchant
local fixedArmorEffect = immutable({id=balance.pureBonuses.effects.mageArmorScroll.id,
    hasDuration=true, hasMagnitude=true, hasAttribute=false, hasSkill=false,
    allowsSpellmaking=false, allowsEnchanting=false})
records.magicEffects.records[fixedArmorEffect.id] = fixedArmorEffect
local originalBarriers, originalConjuration, originalDestruction, originalDetection, originalRestoration = {}, {}, {}, {}, {}
local invisDef = cfg.illusionInvisibility
local originalInvisMarker = immutable({id=invisDef.lifetimeEffectId,hasDuration=true,hasMagnitude=true})
records.magicEffects.records[invisDef.lifetimeEffectId] = originalInvisMarker
local nativeRestoration = {
    sc_chridittepanacea={value=150,effects={{id='curecommondisease',range=2}}},
    sc_daydenespanacea={value=40,effects={{id='curecommondisease',range=0,duration=1,magnitudeMin=1,magnitudeMax=1}}},
    sc_daerirsmiracle={value=80,effects={{id='cureblightdisease',range=0,duration=1,magnitudeMin=1,magnitudeMax=1}}},
    sc_salensvivication={value=101,effects={
        {id='cureparalyzation',range=0,duration=1,magnitudeMin=1,magnitudeMax=1},
        {id='curepoison',range=0,duration=1,magnitudeMin=1,magnitudeMax=1},
        {id='curecommondisease',range=0,duration=1,magnitudeMin=1,magnitudeMax=1}}},
    sc_healing={value=107,effects={{id='restorehealth',range=0,duration=5,magnitudeMin=10,magnitudeMax=10}}},
    sc_vitality={value=112,effects={{id='restorehealth',range=0,duration=60,magnitudeMin=2,magnitudeMax=2}}},
}
local books, nativeEffects = {}, {}
for _, def in ipairs(defs) do
    -- Several owned scrolls can share one immutable vanilla visual template.
    local barrierEnchant
    if def.armorSpellId then
        barrierEnchant='native_'..def.templateBookId..'_en'
        local effects={{id='shield', duration=30, magnitudeMin=10, magnitudeMax=10}}
        if def.templateBookId=='sc_ninthbarrier' then
            effects[#effects+1]={id='reflect', duration=30, magnitudeMin=20, magnitudeMax=20}
        end
        originalBarriers[barrierEnchant]=immutable({id=barrierEnchant,effects=effects})
        records.enchantments.records[barrierEnchant]=originalBarriers[barrierEnchant]
    end
    local conjurationEnchant
    if def.school=='conjuration' then
        conjurationEnchant='native_'..def.templateBookId..'_en'
        if not originalConjuration[conjurationEnchant] then
            local effects={{id=def.nativeEffectId, duration=60, range=0}}
            if def.templateBookId=='sc_lordmhasvengeance' then
                effects[#effects+1]={id='boundlongsword', duration=60, range=0}
                effects[#effects+1]={id='boundcuirass', duration=60, range=0}
            end
            originalConjuration[conjurationEnchant]=immutable({id=conjurationEnchant,effects=effects})
            records.enchantments.records[conjurationEnchant]=originalConjuration[conjurationEnchant]
        end
    end
    local destructionEnchant
    if def.school=='destruction' then
        destructionEnchant='native_'..def.templateBookId..'_en'
        if not originalDestruction[destructionEnchant] then
            originalDestruction[destructionEnchant]=immutable({id=destructionEnchant,
                effects={{id=def.nativeEffectId,duration=60,magnitudeMin=20,magnitudeMax=40}}})
            records.enchantments.records[destructionEnchant]=originalDestruction[destructionEnchant]
        end
    end
    local detectionEnchant
    if def.school=='mysticism' then
        detectionEnchant=def.templateBookId..'_en'
        if not originalDetection[detectionEnchant] then
            originalDetection[detectionEnchant]=immutable({id=detectionEnchant,
                effects={{id=def.nativeEffectId,range=0,area=0,
                    duration=def.nativeEffectId=='detectkey' and 30 or 10,
                    magnitudeMin=40,magnitudeMax=80}}})
            records.enchantments.records[detectionEnchant]=originalDetection[detectionEnchant]
        end
    end
    local restorationEnchant
    if def.school=='restoration' then
        restorationEnchant=def.templateBookId..'_en'
        if not originalRestoration[restorationEnchant] then
            local native=assert(nativeRestoration[def.templateBookId])
            originalRestoration[restorationEnchant]=immutable({id=restorationEnchant,effects=native.effects})
            records.enchantments.records[restorationEnchant]=originalRestoration[restorationEnchant]
        end
    end
    local book = records.books.records[def.templateBookId] or immutable({id=def.templateBookId, name='Vanilla scroll', isScroll=true,
        enchant=def.recordId=='sc_icarianflight' and 'sc_icarianflight_en'
            or barrierEnchant or conjurationEnchant or destructionEnchant or detectionEnchant or restorationEnchant
            or def.nativeEffectId=='open' and 'native_open_enchantment' or 'vanilla_enchantment',
        model='meshes/scroll.nif', icon='icons/scroll.dds',
        mwscript='', skill='', value=def.school=='mysticism' and 112
            or def.school=='restoration' and nativeRestoration[def.templateBookId].value or 321, weight=.2})
    local effect = records.magicEffects.records[def.nativeEffectId]
        or immutable({id=def.nativeEffectId, hasDuration=true, hasMagnitude=true})
    books[def.recordId], nativeEffects[def.recordId] = book, effect
    records.books.records[def.templateBookId] = book
    records.magicEffects.records[def.nativeEffectId] = effect
end
local descriptionKeys = {}
for _, def in ipairs(defs) do descriptionKeys[def.descriptionKey] = def end
local function baseDuration(def)
    if def.conjurationKind=='commandDaedra' then return balance.perks.conjuration.daedraControl.commandDurationSeconds end
    if def.school=='conjuration' then return balance.magic.conjuration.spells[def.spellId].duration end
    if def.school=='destruction' and def.destructionKind=='cloak' then return balance.destructionCloaks.duration end
    if def.school=='restoration' and def.restorationKind=='healingAura1' then return balance.restorationHealing.healingAura1.durationSeconds end
    if def.school=='illusion' then
        return def.durationSeconds or balance.illusion.controls[def.spellId].durationSeconds
    end
end
local function detectionRange(def)
    if def.school~='mysticism' then return end
    local provider=balance.detection.spells[def.detectionKind]
        or (def.detectionKind=='life' and balance.detectLife)
        or balance.detectObjects[def.detectionKind]
    return provider.rangeFeet
end
local function healingAmount(def)
    if def.school=='restoration' and def.restorationKind=='healSelf2' then
        return balance.restorationHealing.healSelf2.restoreHealth
    end
end
local function healingRate(def)
    if def.school=='restoration' and def.restorationKind=='healingAura1' then
        return balance.restorationHealing.healingAura1.healthPerSecond
    end
end
local function illusionPower(def)
    if def.school ~= 'illusion' then return end
    local spell = def.illusionKind == 'invisibility' and balance.illusion.spells[def.spellId]
        or balance.illusion.controls[def.spellId]
    return def.illusionKind == 'invisibility' and spell.normalMagnitude or spell.basePower
end
local function localized(key, params)
    if descriptionKeys[key] then
        assert(params and params.skill == cfg.effectiveSkill,
            'scroll description must receive the central effective skill')
        local def=descriptionKeys[key]
        assert(params.armorRating==def.armorRating and params.armorDuration==def.armorDuration,
            'fixed armor description must receive its exact central source values')
        assert(params.baseDuration==baseDuration(def),
            'timed description must receive its ordinary central duration')
        assert(params.rangeFeet==detectionRange(def),
            'Detection description must receive the exact provider radius')
        assert(params.restoreHealth==healingAmount(def) and params.healthPerSecond==healingRate(def),
            'Restoration descriptions must receive the exact central healing values')
        assert(params.basePower == illusionPower(def), 'Illusion descriptions must receive exact central power')
        return key..'@'..params.skill..(def.armorSpellId
            and '@'..params.armorRating..'/'..params.armorDuration or '')
            ..(params.baseDuration and '@'..params.baseDuration or '')
            ..(params.rangeFeet and '@'..params.rangeFeet or '')
            ..(params.restoreHealth and '@'..params.restoreHealth or '')
            ..(params.healthPerSecond and '@'..params.healthPerSecond or '')
            ..(params.basePower and '@'..params.basePower or '')
    end
    return key
end
local function description(def)
    return def.descriptionKey..'@'..cfg.effectiveSkill..(def.armorSpellId
        and '@'..def.armorRating..'/'..def.armorDuration or '')
        ..(baseDuration(def) and '@'..baseDuration(def) or '')
        ..(detectionRange(def) and '@'..detectionRange(def) or '')
        ..(healingAmount(def) and '@'..healingAmount(def) or '')
        ..(healingRate(def) and '@'..healingRate(def) or '')
        ..(illusionPower(def) and '@'..illusionPower(def) or '')
end
package.loaded['openmw.core']={l10n=function()return localized end}
package.loaded['openmw.content']=records
local content = dofile('scripts/Requiem/channel_scroll_content.lua')
local function noOwnedRecords(missingTemplateId)
    for _, def in ipairs(defs) do
        if def.recordId == def.templateBookId and def.templateBookId ~= missingTemplateId then
            assert(records.books.records[def.recordId] == books[def.recordId])
        else
            assert(records.books.records[def.recordId] == nil)
        end
        assert(records.enchantments.records[def.enchantmentId] == nil)
        assert(records.magicEffects.records[def.markerEffectId] == nil)
        if def.armorSpellId then assert(records.spells.records[def.armorSpellId] == nil) end
        if def.lifetimeSpellId then assert(records.spells.records[def.lifetimeSpellId] == nil) end
    end
    for id,original in pairs(originalTeleports)do
        if id==missingTemplateId then assert(records.books.records[id]==nil)
        else assert(records.books.records[id]==original.book)end
        assert(records.enchantments.records[original.enchantmentId]==original.enchant)
    end
end
cfg.enabled=false; content.engineHandlers.onContentFilesLoaded(); noOwnedRecords()
cfg.enabled=true
-- Native travel economy participates even with original aliases disabled, and
-- every late native input must be present before any canonical selector writes.
local missingNative='sc_leaguestep'
records.books.records[missingNative]=nil
assert(not pcall(content.engineHandlers.onContentFilesLoaded));noOwnedRecords(missingNative)
records.books.records[missingNative]=originalTeleports[missingNative].book
local nativePrice=cfg.economy.nativeValues[missingNative]
cfg.economy.nativeValues[missingNative]=nil
assert(not pcall(content.engineHandlers.onContentFilesLoaded));noOwnedRecords()
cfg.economy.nativeValues[missingNative]=nativePrice
-- Preflight the full catalog before writing any owned record: a missing later
-- template must not leave earlier scrolls partially registered.
local last = defs[#defs]
records.books.records[last.templateBookId]=nil
assert(not pcall(content.engineHandlers.onContentFilesLoaded)); noOwnedRecords(last.templateBookId)
records.books.records[last.templateBookId]=books[last.recordId]
records.magicEffects.records[last.nativeEffectId]=nil
assert(not pcall(content.engineHandlers.onContentFilesLoaded)); noOwnedRecords()
records.magicEffects.records[last.nativeEffectId]=nativeEffects[last.recordId]
-- A missing fixed effect or invalid late armor balance value also fails
-- before any selector/payload writes, not after a partial catalog.
records.magicEffects.records[fixedArmorEffect.id]=nil
assert(not pcall(content.engineHandlers.onContentFilesLoaded)); noOwnedRecords()
records.magicEffects.records[fixedArmorEffect.id]=fixedArmorEffect
local lastArmor=cfg.mageArmor7
local lastDuration=lastArmor.armorDuration
lastArmor.armorDuration=0
assert(not pcall(content.engineHandlers.onContentFilesLoaded)); noOwnedRecords()
lastArmor.armorDuration=lastDuration
local lastConjurationDuration=balance.magic.conjuration.spells[cfg.boundShield.spellId].duration
balance.magic.conjuration.spells[cfg.boundShield.spellId].duration=0
assert(not pcall(content.engineHandlers.onContentFilesLoaded)); noOwnedRecords()
balance.magic.conjuration.spells[cfg.boundShield.spellId].duration=lastConjurationDuration
local cloakDuration=balance.destructionCloaks.duration
balance.destructionCloaks.duration=0
assert(not pcall(content.engineHandlers.onContentFilesLoaded)); noOwnedRecords()
balance.destructionCloaks.duration=cloakDuration
-- Invalid legacy or expanded detector range fails the full catalog preflight
-- before even an unrelated earlier BOOK can be written.
for _, provider in ipairs({balance.detectLife,balance.detection.spells.presence}) do
    local range=provider.rangeFeet
    provider.rangeFeet=0
    assert(not pcall(content.engineHandlers.onContentFilesLoaded)); noOwnedRecords()
    provider.rangeFeet=range
end
local healAmount=balance.restorationHealing.healSelf2.restoreHealth
balance.restorationHealing.healSelf2.restoreHealth=0
assert(not pcall(content.engineHandlers.onContentFilesLoaded)); noOwnedRecords()
balance.restorationHealing.healSelf2.restoreHealth=healAmount
local auraDuration=balance.restorationHealing.healingAura1.durationSeconds
balance.restorationHealing.healingAura1.durationSeconds=0
assert(not pcall(content.engineHandlers.onContentFilesLoaded)); noOwnedRecords()
balance.restorationHealing.healingAura1.durationSeconds=auraDuration
-- The finite paid concealment preflight also protects all earlier catalog writes.
records.magicEffects.records[invisDef.lifetimeEffectId] = nil
assert(not pcall(content.engineHandlers.onContentFilesLoaded)); noOwnedRecords()
records.magicEffects.records[invisDef.lifetimeEffectId] = originalInvisMarker
local invisDuration = invisDef.durationSeconds
for _, invalid in ipairs({0,-1,math.huge,0/0,'60',60.5}) do
    invisDef.durationSeconds = invalid
    assert(not pcall(content.engineHandlers.onContentFilesLoaded)); noOwnedRecords()
end
invisDef.durationSeconds = invisDuration
content.engineHandlers.onContentFilesLoaded()
for _, def in ipairs(defs) do
    local scroll=assert(records.books.records[def.recordId])
    local enchantment=assert(records.enchantments.records[def.enchantmentId])
    local marker=assert(records.magicEffects.records[def.markerEffectId])
    assert(scroll.template==books[def.recordId] and scroll.name==def.nameKey and scroll.text==description(def))
    assert(scroll.isScroll and scroll.mwscript=='' and scroll.enchant==def.enchantmentId)
    local key
    for _,candidate in ipairs(cfg.catalog)do if cfg[candidate]==def then key=candidate;break end end
    assert(key and scroll.value==cfg.economy.values[key] and scroll.weight==.2)
    assert(enchantment.type==records.enchantments.TYPE.CastOnce and enchantment.cost==0
        and enchantment.charge==0 and enchantment.isAutocalc==false)
    assert(#enchantment.effects==1 and enchantment.effects[1].id==def.markerEffectId
        and enchantment.effects[1].range==(def.markerOnTarget and records.RANGE.Target or records.RANGE.Self)
        and enchantment.effects[1].duration==0)
    assert(marker.template==nativeEffects[def.recordId] and marker.name==def.effectNameKey
        and marker.id~=def.nativeEffectId and not marker.harmful)
    assert(marker.school==(def.school or 'alteration'))
    assert(marker.description==description(def))
    assert(not marker.hasDuration and not marker.hasMagnitude and not marker.hasAttribute and not marker.hasSkill)
    assert(marker.isAppliedOnce and marker.onSelf==not (def.markerOnTarget==true)
        and marker.onTarget==(def.markerOnTarget==true) and not marker.onTouch)
    assert(not marker.allowsSpellmaking and not marker.allowsEnchanting)
    if def.recordId == def.templateBookId then
        -- Icarian Flight deliberately replaces its native BOOK under the same
        -- ID: existing world/container/NPC references must keep reaching it.
        assert((def.recordId=='sc_icarianflight' or def==cfg.panaceaTouch or def==cfg.commandDaedra) and records.books.records[def.templateBookId]==scroll)
        if def.recordId=='sc_icarianflight' then assert(books[def.recordId].enchant=='sc_icarianflight_en') end
    else
        assert(records.books.records[def.templateBookId]==books[def.recordId])
        assert(books[def.recordId].enchant==
            (def.armorSpellId and 'native_'..def.templateBookId..'_en'
                or (def.school=='conjuration' or def.school=='destruction') and 'native_'..def.templateBookId..'_en'
                or (def.school=='mysticism' or def.school=='restoration' or def.templateBookId=='sc_reynosbeastfinder') and def.templateBookId..'_en'
                or def.nativeEffectId=='open' and 'native_open_enchantment' or 'vanilla_enchantment'))
    end
    assert(records.magicEffects.records[def.nativeEffectId]==nativeEffects[def.recordId]
        and nativeEffects[def.recordId].hasDuration)
end
assert(cfg.icarianFlight.recordId=='sc_icarianflight'
    and cfg.icarianFlight.templateBookId=='sc_icarianflight'
    and cfg.icarianFlight.spellId==cfg.jump.spellId)
assert(records.enchantments.records.sc_icarianflight_en==originalIcarianEnchant)
assert(records.enchantments.records.native_open_enchantment==originalOpenEnchant
    and originalOpenEnchant.effects[1].id=='open'
    and originalOpenEnchant.effects[1].magnitudeMin==100)
assert(#originalIcarianEnchant.effects==1 and originalIcarianEnchant.effects[1].id=='fortifyskill'
    and originalIcarianEnchant.effects[1].skill=='acrobatics'
    and originalIcarianEnchant.effects[1].duration==7
    and originalIcarianEnchant.effects[1].magnitudeMin==1000)
local firstIcarianBook=records.books.records.sc_icarianflight
cfg.effectiveSkill=32; content.engineHandlers.onContentFilesLoaded()
assert(records.books.records.sc_icarianflight.template==firstIcarianBook
    and firstIcarianBook.template==books.sc_icarianflight)
assert(records.enchantments.records.sc_icarianflight_en==originalIcarianEnchant)
assert(records.enchantments.records.native_open_enchantment==originalOpenEnchant)
for _, def in ipairs(defs) do
    assert(records.books.records[def.recordId].text==description(def))
    assert(records.magicEffects.records[def.markerEffectId].description==description(def))
end
cfg.effectiveSkill=25; content.engineHandlers.onContentFilesLoaded()
local payloadCount=0
for id in pairs(records.spells.records) do
    payloadCount=payloadCount+1
    assert(not require('scripts.Requiem.spell_catalog').get(id), 'private payload must not be a public spell')
end
assert(payloadCount==9) -- seven armor payloads, one finite concealment marker and the private Panacea identity
local panaceaIdentity=assert(records.spells.records[cfg.panaceaTouch.spellId])
assert(panaceaIdentity.cost==0 and not panaceaIdentity.starterSpellFlag
    and #panaceaIdentity.effects==1 and panaceaIdentity.effects[1].duration==0
    and panaceaIdentity.effects[1].id==cfg.panaceaTouch.markerEffectId)
assert(balance.magicCasting.spells[cfg.levitation.spellId].prepareTime==.5)
assert(balance.magicCasting.spells[cfg.waterBreathing.spellId].prepareTime==2)
for _, def in ipairs({cfg.waterWalking, cfg.waterBreathing}) do
    local profile=balance.magicCasting.spells[def.spellId]
    assert(profile.waitForPreparedAnimation and profile.requireSpellStance)
    assert(profile.quickCast.enabled==false and profile.empowered.enabled==false)
end
assert(balance.magicCasting.spells[cfg.waterWalking.spellId].prepareWithChannelWindup)
assert(balance.magicCasting.spells[cfg.waterWalking.spellId].channel.maxWaterDepth==256)
for _, def in ipairs({cfg.burden, cfg.jump, cfg.icarianFlight}) do
    local profile=balance.magicCasting.spells[def.spellId]
    assert(def.castType=='release' and profile.type=='release')
    assert(profile.prepareTime==.30 and profile.quickCast.enabled==true)
    assert(#records.enchantments.records[def.enchantmentId].effects==1)
    assert(records.enchantments.records[def.enchantmentId].effects[1].id==def.markerEffectId)
end
-- Tinur's vanilla scroll combines Jump and Slowfall. Only the visual BOOK is
-- templated; our owned enchantment contains exactly one inert Jump marker.
assert(cfg.jump.templateBookId=='sc_tinurshoptoad' and cfg.jump.nativeEffectId=='jump')
assert(cfg.burden.templateBookId=='sc_fadersleadenflesh' and cfg.burden.nativeEffectId=='burden')
assert(cfg.icarianFlight.nativeEffectId=='jump' and cfg.icarianFlight.jumpHeightMultiplier==1000)
local knockDefinitions = {
    {def=cfg.knockApprentice, tier=2, spell='requiem_alt_knock_1', prepare=.30},
    {def=cfg.knockExpert, tier=4, spell='requiem_alt_knock_2', prepare=.35},
    {def=cfg.knockMaster, tier=5, spell='requiem_alt_knock_3', prepare=.45},
}
local knockTemplate
for _, entry in ipairs(knockDefinitions) do
    local def = assert(entry.def)
    local profile = assert(balance.magicCasting.spells[def.spellId])
    assert(def.castType=='release' and def.spellId==entry.spell
        and def.knockMaxTier==entry.tier and def.nativeEffectId=='open'
        and def.markerOnTarget==true)
    assert(profile.type=='release' and profile.targetEffect=='knock'
        and profile.prepareTime==entry.prepare and profile.quickCast.enabled)
    assert(def.recordId~=def.templateBookId and rules.byRecord(def.recordId)==def)
    knockTemplate = knockTemplate or def.templateBookId
    assert(def.templateBookId=='sc_ondusisunhinging' and def.templateBookId==knockTemplate
        and records.books.records[knockTemplate]==books[def.recordId])
    local enchantment = records.enchantments.records[def.enchantmentId]
    assert(#enchantment.effects==1 and enchantment.effects[1].id~=def.nativeEffectId)
end
assert(#knockDefinitions==3)
local ondusi=assert(rules.declaredByRecord('sc_ondusisunhinging'))
assert(ondusi.replacementKey=='knockApprentice' and ondusi.spellId==cfg.knockApprentice.spellId
    and ondusi.knockMaxTier==2 and ondusi.replacementRecordId==cfg.knockApprentice.recordId)
assert(balance.magic.alteration.spells.requiem_alt_knock_1.maxTier==1
    and balance.magic.alteration.spells.requiem_alt_knock_2.maxTier==3
    and balance.magic.alteration.spells.requiem_alt_knock_3.maxTier==5)
local armorTemplates={'sc_firstbarrier','sc_secondbarrier','sc_thirdbarrier',
    'sc_fourthbarrier','sc_fifthbarrier','sc_sixthbarrier','sc_ninthbarrier'}
local armorDefinitions={}
for rank=1,7 do
    local def=assert(cfg['mageArmor'..rank])
    armorDefinitions[#armorDefinitions+1]=def
    local profile=assert(balance.magicCasting.spells[def.spellId])
    assert(def.castType=='release' and def.spellId=='requiem_alt_mage_armor_1'
        and def.recordId=='requiem_scroll_mage_armor_'..rank
        and def.armorSpellId==def.recordId..'_payload'
        and def.armorRating==20*rank and def.armorDuration==300
        and def.templateBookId==armorTemplates[rank] and def.nativeEffectId=='shield')
    assert(profile.prepareTime==.30 and profile.type=='release'
        and profile.releaseExecutor=='self-buff-direct' and profile.quickCast.enabled)
    assert(records.books.records[def.templateBookId]==books[def.recordId])
    assert(rules.byRecord(def.recordId)==def)
    local payload=assert(records.spells.records[def.armorSpellId])
    assert(payload.type==records.spells.TYPE.Spell and payload.name==def.nameKey
        and payload.cost==0 and not payload.starterSpellFlag and not payload.isAutocalc
        and payload.alwaysSucceedFlag and #payload.effects==1)
    local effect=payload.effects[1]
    assert(effect.id==fixedArmorEffect.id and effect.range==records.RANGE.Self and effect.area==0
        and effect.duration==def.armorDuration and effect.magnitudeMin==def.armorRating
        and effect.magnitudeMax==def.armorRating)
    assert(records.magicEffects.records[fixedArmorEffect.id]==fixedArmorEffect)
    local originalId='native_'..def.templateBookId..'_en'
    assert(records.enchantments.records[originalId]==originalBarriers[originalId])
end
assert(#originalBarriers.native_sc_ninthbarrier_en.effects==2
    and originalBarriers.native_sc_ninthbarrier_en.effects[2].id=='reflect')
local conjurationDefinitions={}
local summonCount,boundWeaponCount,boundArmorCount,boundShieldCount=0,0,0,0
local canonical=require('scripts.Requiem.spell_catalog')
local seenConjurationSpells={}
local approvedTemplates={sc_summonskeletalservant=true,sc_summonflameatronach=true,
    sc_summonfrostatronach=true,sc_summongoldensaint=true,sc_lordmhasvengeance=true}
for _,def in ipairs(defs) do
    if def.school=='conjuration' and def.conjurationKind~='commandDaedra' then
        conjurationDefinitions[#conjurationDefinitions+1]=def
        local meta=assert(canonical.get(def.spellId))
        local profile=assert(balance.magicCasting.spells[def.spellId])
        assert(meta.implemented and meta.school=='conjuration' and approvedTemplates[def.templateBookId])
        assert(not seenConjurationSpells[meta.id]); seenConjurationSpells[meta.id]=true
        assert(def.castType=='release' and def.nativeEffectId==meta.effectId
            and def.recordId~=def.templateBookId and rules.byRecord(def.recordId)==def)
        assert(not def.armorSpellId and not def.markerOnTarget and profile.type=='release')
        assert(#records.enchantments.records[def.enchantmentId].effects==1)
        if canonical.hasTag(meta,'summon') then
            summonCount=summonCount+1
            assert(profile.releaseExecutor=='conjuration-direct' and profile.quickCast.enabled)
        else
            if meta.kind=='boundWeapon' then
                boundWeaponCount=boundWeaponCount+1
                assert(profile.releaseExecutor=='bound-weapon-direct' and profile.quickCast.enabled==false
                    and require('scripts.Requiem.spell_cast_profiles').empoweredDefinition(profile)==nil)
                assert(def.templateBookId=='sc_lordmhasvengeance')
            elseif meta.kind=='boundArmor' then
                boundArmorCount=boundArmorCount+1
                assert(profile.releaseExecutor=='bound-armor-direct' and profile.quickCast.enabled)
            elseif meta.kind=='boundShield' then
                boundShieldCount=boundShieldCount+1
                assert(profile.releaseExecutor=='bound-shield-direct' and profile.quickCast.enabled)
            else error('unsupported Conjuration scroll family') end
        end
        local originalId='native_'..def.templateBookId..'_en'
        assert(records.enchantments.records[originalId]==originalConjuration[originalId])
    end
end
assert(#conjurationDefinitions==32 and summonCount==18 and boundWeaponCount==12
    and boundArmorCount==1 and boundShieldCount==1)
assert(not seenConjurationSpells.requiem_conj_summon_dremora_lord
    and not seenConjurationSpells.requiem_conj_banish_daedra
    and not seenConjurationSpells.requiem_conj_command_daedra)
-- Every implemented creature/bound entry appears exactly once; none silently
-- disappears when a spell shares another species' native marker artwork.
for _,meta in ipairs(canonical.spells) do
    if meta.implemented and meta.school=='conjuration'
        and (canonical.hasTag(meta,'summon') or meta.kind=='boundWeapon'
            or meta.kind=='boundArmor' or meta.kind=='boundShield') then
        assert(seenConjurationSpells[meta.id],meta.id)
    end
end
-- LOAD and both public tooltip consumers read the shared duration at display
-- time, with no copied 60/120 duration in the content or localization text.
local durationCfg=balance.magic.conjuration.spells[cfg.boundShield.spellId]
local savedDuration=durationCfg.duration
durationCfg.duration=135
content.engineHandlers.onContentFilesLoaded()
assert(records.books.records[cfg.boundShield.recordId].text==description(cfg.boundShield))
durationCfg.duration=savedDuration
content.engineHandlers.onContentFilesLoaded()
local destructionDefinitions,seenDestructionSpells={},{}
local projectileCount,cloakCount=0,0
local expectedDestruction={
    requiem_firebolt={kind='projectile',template='sc_taldamsscorcher',effect='firedamage'},
    requiem_icy_shard={kind='projectile',template='sc_drathiswinterguest',effect='frostdamage'},
    requiem_lightning_bolt={kind='projectile',template='sc_inaschastening',effect='shockdamage'},
    requiem_lightning_jolt={kind='projectile',template='sc_inaschastening',effect='shockdamage'},
    requiem_fireball={kind='projectile',template='sc_elementalburstfire',effect='firedamage'},
    requiem_icesphere={kind='projectile',template='sc_elementalburstfrost',effect='frostdamage'},
    requiem_chain_lightning={kind='projectile',template='sc_elementalburstshock',effect='shockdamage'},
    requiem_fire_cloak={kind='cloak',template='sc_selisfieryward',effect='fireshield'},
    requiem_frost_cloak={kind='cloak',template='sc_radiyasicymask',effect='frostshield'},
    requiem_lightning_cloak={kind='cloak',template='sc_stormward',effect='lightningshield'},
}
for _,def in ipairs(defs)do
    if def.school=='destruction' then
        local expected=assert(expectedDestruction[def.spellId],def.spellId)
        local meta=assert(canonical.get(def.spellId))
        local profile=assert(balance.magicCasting.spells[def.spellId])
        assert(meta.implemented and meta.school=='destruction'
            and (meta.rank=='apprentice' or meta.rank=='adept'))
        assert(not seenDestructionSpells[meta.id]); seenDestructionSpells[meta.id]=true
        destructionDefinitions[#destructionDefinitions+1]=def
        assert(def.recordId==meta.id:gsub('^requiem_','requiem_scroll_')
            and def.recordId~=def.templateBookId and rules.byRecord(def.recordId)==def)
        assert(def.castType=='release' and def.destructionKind==expected.kind
            and def.templateBookId==expected.template and def.nativeEffectId==expected.effect)
        assert(profile.type=='release' and profile.quickCast.enabled and not def.armorSpellId)
        if def.destructionKind=='projectile' then
            projectileCount=projectileCount+1
            assert(canonical.hasTag(meta,'elementalProjectile') and def.markerOnTarget==true)
            assert(profile.releaseExecutor=='targeted-direct' and profile.targetEffect=='owned-elemental')
        else
            cloakCount=cloakCount+1
            assert(canonical.hasTag(meta,'elementalCloak') and not def.markerOnTarget)
            assert(profile.releaseExecutor=='self-buff-direct' and profile.releaseInterface=='RequiemElementalCloak')
        end
        local nativeId='native_'..def.templateBookId..'_en'
        assert(records.enchantments.records[nativeId]==originalDestruction[nativeId])
    end
end
assert(#destructionDefinitions==10 and projectileCount==7 and cloakCount==3)
for _,meta in ipairs(canonical.spells)do
    if meta.implemented and meta.school=='destruction' and (meta.rank=='apprentice' or meta.rank=='adept') then
        assert(seenDestructionSpells[meta.id],meta.id)
    end
end
balance.destructionCloaks.duration=75
content.engineHandlers.onContentFilesLoaded()
assert(records.books.records[cfg.fireCloak.recordId].text==description(cfg.fireCloak))
balance.destructionCloaks.duration=cloakDuration
content.engineHandlers.onContentFilesLoaded()
local detectionDefinitions,seenDetection={},{}
local detectionCategories={life=true,key=true,enchantment=true,container=true,
    ingredient=true,ore=true,objects=true,undead=true,daedra=true,construct=true,presence=true}
local actorDetection={life=true,undead=true,daedra=true,construct=true,presence=true}
local channels,releases=0,0
for _,def in ipairs(defs) do
    if def.castType=='channel' then channels=channels+1 else releases=releases+1 end
    if def.school=='mysticism' then
        local category=assert(def.detectionKind)
        assert(detectionCategories[category] and not seenDetection[category])
        seenDetection[category]=true;detectionDefinitions[#detectionDefinitions+1]=def
        local provider=balance.detection.spells[category]
            or (category=='life' and balance.detectLife) or balance.detectObjects[category]
        local profile=assert(balance.magicCasting.spells[provider.spellId])
        assert(def.spellId==provider.spellId and def.spellId=='requiem_detect_'..category..'_spell'
            and def.recordId=='requiem_scroll_detect_'..category and def.recordId~=def.templateBookId)
        assert(def.castType=='channel' and profile.type=='channel' and profile.quickCast.enabled
            and not profile.empowered.enabled and not def.markerOnTarget and not def.armorSpellId)
        if balance.detection.spells[category] then
            assert(profile.channelInterface=='RequiemDetectChannel' and profile.channel.magnitude==150)
        else
            assert(profile.channelProvider=='detect-'..category)
        end
        local expected=actorDetection[category] and 'sc_reynosbeastfinder'
            or category=='enchantment' and 'sc_mageseye' or 'sc_tevralshawkshaw'
        local effect=actorDetection[category] and 'detectanimal'
            or category=='enchantment' and 'detectenchantment' or 'detectkey'
        assert(def.templateBookId==expected and def.nativeEffectId==effect)
        local originalId=def.templateBookId..'_en'
        assert(records.enchantments.records[originalId]==originalDetection[originalId])
        assert(books[def.recordId].value==112 and books[def.recordId].weight==.2)
        assert(rules.descriptionParams(def).rangeFeet==provider.rangeFeet and provider.rangeFeet==150)
    end
end
assert(#detectionDefinitions==11 and channels==14 and releases==76)
for category in pairs(detectionCategories) do assert(seenDetection[category]) end
for id,original in pairs(originalTeleports) do
    local book=assert(records.books.records[id])
    assert(book~=original.book and book.value==200 and book.weight==.2
        and records.enchantments.records[original.enchantmentId]==original.enchant)
    assert(book.icon and not book.icon:find('/neutral/',1,true))
    for _,field in ipairs({'id','name','text','mwscript','isScroll','enchant','model','skill'})do
        assert(effective(book,field)==original.book[field],id..' changed native '..field)
    end
    assert(rules.byRecord(id)==nil,'original teleport must not enter the owned scroll catalog')
end
-- Runtime and both tooltip routes receive the provider's current central
-- radius, including legacy providers; no localized copied150 constant.
for _,provider in ipairs({balance.detectObjects.key,balance.detection.spells.presence}) do
    local range=provider.rangeFeet;provider.rangeFeet=175
    content.engineHandlers.onContentFilesLoaded()
    for _,def in ipairs(detectionDefinitions) do
        assert(records.books.records[def.recordId].text==description(def))
    end
    provider.rangeFeet=range
end
content.engineHandlers.onContentFilesLoaded()
local restorationDefinitions,seenRestoration={},{}
local expectedRestoration={
    requiem_rest_cure_common={kind='cureCommon',target='self',template='sc_daydenespanacea',effect='curecommondisease'},
    requiem_rest_cure_common_touch={kind='cureCommon',target='touch',template='sc_daydenespanacea',effect='curecommondisease'},
    requiem_rest_cure_blight={kind='cureBlight',target='self',template='sc_daerirsmiracle',effect='cureblightdisease'},
    requiem_rest_cure_blight_touch={kind='cureBlight',target='touch',template='sc_daerirsmiracle',effect='cureblightdisease'},
    requiem_rest_cure_poison={kind='curePoison',target='self',template='sc_salensvivication',effect='curepoison'},
    requiem_rest_cure_poison_touch={kind='curePoison',target='touch',template='sc_salensvivication',effect='curepoison'},
    requiem_rest_heal_self_2={kind='healSelf2',target='self',template='sc_healing',effect='restorehealth'},
    requiem_rest_healing_aura_1={kind='healingAura1',target='self',template='sc_vitality',effect='restorehealth'},
    requiem_rest_healing_aura_1_touch={kind='healingAura1',target='touch',template='sc_vitality',effect='restorehealth'},
}
local selfRestoration,touchRestoration=0,0
for _,def in ipairs(defs) do
    if def.school=='restoration' and def.restorationKind~='panacea' then
        local expected=assert(expectedRestoration[def.spellId],def.spellId)
        assert(not seenRestoration[def.spellId]);seenRestoration[def.spellId]=true
        restorationDefinitions[#restorationDefinitions+1]=def
        local meta=assert(canonical.get(def.spellId))
        local profile=assert(balance.magicCasting.spells[def.spellId])
        assert(meta.implemented and meta.school=='restoration' and profile.type=='release'
            and profile.quickCast.enabled and not def.armorSpellId)
        assert(def.castType=='release' and def.restorationKind==expected.kind
            and def.restorationTarget==expected.target and def.templateBookId==expected.template
            and def.nativeEffectId==expected.effect)
        assert(def.recordId==meta.id:gsub('^requiem_rest_','requiem_scroll_')
            and def.recordId~=def.templateBookId)
        local source={kind='scroll',recordId=def.recordId}
        assert(rules.restorationDefinition(def.spellId,source,expected.target)==def)
        if expected.target=='touch' then
            touchRestoration=touchRestoration+1
            assert(def.markerOnTarget==true and profile.releaseExecutor=='targeted-direct'
                and profile.delivery=='touch' and meta.tags.target=='touch')
            assert(profile.targetEffect==(expected.kind=='healingAura1' and 'healing-aura' or 'native-cure'))
        else
            selfRestoration=selfRestoration+1
            assert(not def.markerOnTarget and profile.releaseExecutor=='self-buff-direct'
                and profile.releaseInterface=='RequiemRestorationHealing')
        end
        assert(books[def.recordId].value==nativeRestoration[def.templateBookId].value
            and books[def.recordId].weight==.2 and books[def.recordId].mwscript=='')
        local nativeId=def.templateBookId..'_en'
        assert(records.enchantments.records[nativeId]==originalRestoration[nativeId])
    end
end
assert(#restorationDefinitions==9 and selfRestoration==5 and touchRestoration==4)
for id in pairs(expectedRestoration) do assert(seenRestoration[id]) end
assert(#originalRestoration.sc_salensvivication_en.effects==3)
for _,id in ipairs({'requiem_rest_heal_self_1','requiem_rest_healing_touch_1',
    'requiem_rest_healing_aura_2','requiem_rest_healing_aura_2_touch',
    'requiem_rest_protection_poison_1','requiem_rest_sunfire','requiem_rest_sunburst'}) do
    assert(not rules.bySpell(id),'unrequested Restoration family added')
end
-- Shared descriptions track central amounts/duration while preserving native
-- original BOOK/ENCH payloads and the absence of any extra spell record.
local auraRate=balance.restorationHealing.healingAura1.healthPerSecond
balance.restorationHealing.healSelf2.restoreHealth=55
balance.restorationHealing.healingAura1.healthPerSecond=.35
balance.restorationHealing.healingAura1.durationSeconds=900
content.engineHandlers.onContentFilesLoaded()
for _,def in ipairs(restorationDefinitions) do
    assert(records.books.records[def.recordId].text==description(def))
end
balance.restorationHealing.healSelf2.restoreHealth=healAmount
balance.restorationHealing.healingAura1.healthPerSecond=auraRate
balance.restorationHealing.healingAura1.durationSeconds=auraDuration
content.engineHandlers.onContentFilesLoaded()
local illusionDefinitions = {}
for _, def in ipairs(defs) do
    if def.school == 'illusion' then
        illusionDefinitions[#illusionDefinitions+1] = def
        assert(def.recordId ~= def.templateBookId and def.castType == 'release')
        assert(rules.illusionDefinition(def.spellId,{kind='scroll',recordId=def.recordId},def.illusionTarget) == def)
        assert(records.books.records[def.templateBookId] == books[def.recordId])
    end
end
assert(#illusionDefinitions == 10)
local lifetime = assert(records.spells.records[invisDef.lifetimeSpellId])
assert(lifetime.type == records.spells.TYPE.Spell and lifetime.cost == 0
    and lifetime.alwaysSucceedFlag == true and lifetime.starterSpellFlag == false)
assert(#lifetime.effects == 1)
local effect = lifetime.effects[1]
assert(effect.id == invisDef.lifetimeEffectId and effect.range == records.RANGE.Self
    and effect.area == 0 and effect.duration == 60
    and effect.magnitudeMin == 1 and effect.magnitudeMax == 1)
assert(records.magicEffects.records[invisDef.lifetimeEffectId] == originalInvisMarker)
for _, id in ipairs({'requiem_illusion_calm_mass','requiem_illusion_fear_mass','requiem_illusion_frenzy_mass',
    'requiem_illusion_sleep_mass','requiem_illusion_nightmare','requiem_illusion_blur',
    'requiem_illusion_night_eye','requiem_illusion_muffle'}) do
    assert(not rules.bySpell(id), 'excluded Illusion spell received a scroll')
end
report('PASS: all10 approved Illusion scrolls are inert exact-source selectors; timed invisibility uses one private60s custom marker; excluded8 absent and all templates immutable')
assert(balance.magic.alteration.testBootstrap.debugCarryWeightBonus==50000)
assert(cfg.testBootstrap.count==3)
report('PASS: ninety canonical selectors/217 declared identities; explicit profile prices/weight0.2 plus four native price-only200 overrides with aliases disabled; Knock caps2/4/5, Ondusi maps only to Apprentice and removed Adept has no authority; immutable native input templates, private armor payloads and full-catalog/native-economy preflight gates')

local inventory={counts={}}
function inventory:countOf(id)return self.counts[id] or 0 end
local created, failedId, failureMode=0,nil,nil
local world={createObject=function(id,count)
    assert(rules.byRecord(id) and count>0)
    if id==failedId and failureMode=='create' then error('creation unavailable') end
    return {moveInto=function(_,inv)
        if id==failedId and failureMode=='move' then error('move unavailable') end
        created=created+count
        inv.counts[id]=(inv.counts[id] or 0)+count
    end}
end}
local player={isValid=function()return true end,sendEvent=function()end}
world.players={player}
local core=package.loaded['openmw.core']
core.isWorldPaused=function()return false end
local types={Actor={inventory=function()return inventory end},Player={isCharGenFinished=function()return true end}}
package.loaded['openmw.world']=world
package.loaded['openmw.types']=types
local setup=dofile('scripts/Requiem/channel_scroll_test_setup.lua')
package.loaded['scripts.Requiem.channel_scroll_test_setup']=setup
local function emptyInventory() inventory.counts={} end
local function grantsComplete(saved)
    for _, def in ipairs(defs) do assert(saved.provisioned[def.recordId]==true) end
end
inventory.counts[cfg.levitation.recordId]=1
inventory.counts[cfg.waterBreathing.recordId]=5
setup.setup(player)
assert(inventory:countOf(cfg.levitation.recordId)==3
    and inventory:countOf(cfg.waterWalking.recordId)==3
    and inventory:countOf(cfg.waterBreathing.recordId)==5
    and inventory:countOf(cfg.burden.recordId)==3 and inventory:countOf(cfg.jump.recordId)==3
    and inventory:countOf(cfg.icarianFlight.recordId)==3
    and created==266)
for _, entry in ipairs(knockDefinitions) do assert(inventory:countOf(entry.def.recordId)==3) end
for _, def in ipairs(armorDefinitions) do assert(inventory:countOf(def.recordId)==3) end
for _, def in ipairs(conjurationDefinitions) do assert(inventory:countOf(def.recordId)==3) end
setup.setup(player); assert(created==266)
local saved=setup.save(); grantsComplete(saved); emptyInventory()
setup.load(saved); setup.setup(player); assert(created==266 and next(inventory.counts)==nil)
-- Saved values are snapshots, not a writable alias to live grant state.
saved.provisioned[cfg.levitation.recordId]=false
assert(setup.save().provisioned[cfg.levitation.recordId]==true)
for _, mode in ipairs({'create','move'}) do
    setup.newGame(); emptyInventory()
    failedId, failureMode=cfg.waterWalking.recordId,mode
    assert(not pcall(setup.setup,player))
    local partial=setup.save()
    assert(partial.provisioned[cfg.levitation.recordId]
        and not partial.provisioned[cfg.waterWalking.recordId]
        and not partial.provisioned[cfg.waterBreathing.recordId]
        and not partial.provisioned[cfg.burden.recordId]
        and not partial.provisioned[cfg.jump.recordId]
        and not partial.provisioned[cfg.icarianFlight.recordId])
    for _, entry in ipairs(knockDefinitions) do assert(not partial.provisioned[entry.def.recordId]) end
    for _, def in ipairs(armorDefinitions) do assert(not partial.provisioned[def.recordId]) end
    for _, def in ipairs(conjurationDefinitions) do assert(not partial.provisioned[def.recordId]) end
    assert(inventory:countOf(cfg.levitation.recordId)==3)
    inventory.counts[cfg.levitation.recordId]=0 -- spent before retry
    setup.load(partial); failedId, failureMode=nil,nil
    setup.setup(player); grantsComplete(setup.save())
    assert(inventory:countOf(cfg.levitation.recordId)==0
        and inventory:countOf(cfg.waterWalking.recordId)==3
        and inventory:countOf(cfg.waterBreathing.recordId)==3
        and inventory:countOf(cfg.burden.recordId)==3 and inventory:countOf(cfg.jump.recordId)==3
    and inventory:countOf(cfg.icarianFlight.recordId)==3)
    for _, entry in ipairs(knockDefinitions) do assert(inventory:countOf(entry.def.recordId)==3) end
    for _, def in ipairs(armorDefinitions) do assert(inventory:countOf(def.recordId)==3) end
    for _, def in ipairs(conjurationDefinitions) do assert(inventory:countOf(def.recordId)==3) end
end
setup.newGame(); emptyInventory()
cfg.enabled=false; setup.setup(player); assert(next(setup.save().provisioned)==nil)
cfg.enabled=true; cfg.testBootstrap.enabled=false; setup.setup(player)
assert(next(setup.save().provisioned)==nil)
cfg.testBootstrap.enabled=true
setup.setup({isValid=function()return false end}); setup.setup(nil)
assert(next(setup.save().provisioned)==nil)
local catalog=cfg.catalog
cfg.catalog={'levitation'}; setup.setup(player)
assert(inventory:countOf(cfg.levitation.recordId)==3
    and inventory:countOf(cfg.waterWalking.recordId)==0)
inventory.counts[cfg.levitation.recordId]=0
cfg.catalog=catalog; setup.setup(player)
assert(inventory:countOf(cfg.levitation.recordId)==0
    and inventory:countOf(cfg.waterWalking.recordId)==3
    and inventory:countOf(cfg.waterBreathing.recordId)==3
        and inventory:countOf(cfg.burden.recordId)==3 and inventory:countOf(cfg.jump.recordId)==3
    and inventory:countOf(cfg.icarianFlight.recordId)==3)
for _, entry in ipairs(knockDefinitions) do assert(inventory:countOf(entry.def.recordId)==3) end
for _, def in ipairs(armorDefinitions) do assert(inventory:countOf(def.recordId)==3) end
for _, def in ipairs(conjurationDefinitions) do assert(inventory:countOf(def.recordId)==3) end
-- A late failure inside the Knock group cannot refill any earlier successful
-- grant, including an Apprentice copy spent before retry.
for _, mode in ipairs({'create','move'}) do
    setup.newGame(); emptyInventory()
    failedId, failureMode=cfg.knockExpert.recordId, mode
    assert(not pcall(setup.setup, player))
    local partial=setup.save()
    assert(partial.provisioned[cfg.knockApprentice.recordId]
        and not partial.provisioned[cfg.knockExpert.recordId]
        and not partial.provisioned[cfg.knockMaster.recordId])
    inventory.counts[cfg.knockApprentice.recordId]=0
    setup.load(partial); failedId, failureMode=nil,nil
    setup.setup(player); grantsComplete(setup.save())
    assert(inventory:countOf(cfg.knockApprentice.recordId)==0
        and inventory:countOf(cfg.knockExpert.recordId)==3
        and inventory:countOf(cfg.knockMaster.recordId)==3)
end
-- New seven-source armor grants also resume a late failure without refilling
-- either earlier armor copies or the existing successful grants.
for _, mode in ipairs({'create','move'}) do
    setup.newGame(); emptyInventory()
    failedId, failureMode=cfg.mageArmor6.recordId,mode
    assert(not pcall(setup.setup,player))
    local partial=setup.save()
    local afterFailure=false
    for _, def in ipairs(defs) do
        if def==cfg.mageArmor6 then afterFailure=true end
        assert((partial.provisioned[def.recordId]==true)==not afterFailure)
    end
    inventory.counts[cfg.knockApprentice.recordId]=0
    inventory.counts[cfg.mageArmor5.recordId]=0
    setup.load(partial); failedId, failureMode=nil,nil
    setup.setup(player); grantsComplete(setup.save())
    assert(inventory:countOf(cfg.knockApprentice.recordId)==0
        and inventory:countOf(cfg.mageArmor5.recordId)==0
        and inventory:countOf(cfg.mageArmor6.recordId)==3
        and inventory:countOf(cfg.mageArmor7.recordId)==3)
end
-- A late Bound family failure preserves all previous summon/gear grants,
-- including consumed copies, then resumes without refilling them on load.
for _,mode in ipairs({'create','move'}) do
    setup.newGame(); emptyInventory()
    failedId,failureMode=cfg.boundHeavyCrossbow.recordId,mode
    assert(not pcall(setup.setup,player))
    local partial=setup.save()
    local afterFailure=false
    for _,def in ipairs(defs) do
        if def==cfg.boundHeavyCrossbow then afterFailure=true end
        assert((partial.provisioned[def.recordId]==true)==not afterFailure)
    end
    inventory.counts[cfg.summonDarkSeducer.recordId]=0
    inventory.counts[cfg.boundDagger.recordId]=0
    setup.load(partial); failedId,failureMode=nil,nil
    setup.setup(player); grantsComplete(setup.save())
    assert(inventory:countOf(cfg.summonDarkSeducer.recordId)==0
        and inventory:countOf(cfg.boundDagger.recordId)==0
        and inventory:countOf(cfg.boundHeavyCrossbow.recordId)==3
        and inventory:countOf(cfg.boundArmor.recordId)==3
        and inventory:countOf(cfg.boundShield.recordId)==3)
end
local retryDefinitions={}
for _,group in ipairs({destructionDefinitions,detectionDefinitions,restorationDefinitions,illusionDefinitions}) do
    for _,def in ipairs(group) do retryDefinitions[#retryDefinitions+1]=def end
end
for _,failed in ipairs(retryDefinitions)do
    for _,mode in ipairs({'create','move'})do
        setup.newGame();emptyInventory()
        failedId,failureMode=failed.recordId,mode
        assert(not pcall(setup.setup,player))
        local partial=setup.save()
        local afterFailure=false
        for _,def in ipairs(defs)do
            if def==failed then afterFailure=true end
            assert((partial.provisioned[def.recordId]==true)==not afterFailure)
        end
        inventory.counts[cfg.boundShield.recordId]=0
        inventory.counts[cfg.levitation.recordId]=0
        setup.load(partial);failedId,failureMode=nil,nil
        setup.setup(player);grantsComplete(setup.save())
        assert(inventory:countOf(cfg.boundShield.recordId)==0 and inventory:countOf(cfg.levitation.recordId)==0)
        assert(inventory:countOf(failed.recordId)==3)
    end
end
report('PASS: three copies each by deficit; no duplicate/load refill; early/late Knock, armor, Conjuration and all10 Destruction/all11 Detection/all10 Restoration/all10 Illusion create/move retries preserve spent grants; snapshot/current-save/new-game and gates')

-- Run the real cumulative global starter to verify grants share its timing,
-- character-creation gate and save lifecycle rather than another script.
setup.newGame(); emptyInventory()
local poisonCalls={setup=0,load=0,newGame=0}
package.loaded['scripts.Requiem.weapon_poison_test_setup']={
    setup=function()poisonCalls.setup=poisonCalls.setup+1 end,
    update=function()end,ready=function()end,save=function()return {existing=true} end,
    load=function(data)assert(data and data.existing);poisonCalls.load=poisonCalls.load+1 end,
    newGame=function()poisonCalls.newGame=poisonCalls.newGame+1 end,
}
package.loaded['openmw.util']={}
assert(not balance.reflectChannel.enemyTest.enabled)
assert(not balance.destructionStreams.ownedDelivery.testHarness.autoSpawn)
assert(not balance.restorationPoisonCure.testFixture.autoSpawn)
-- This content/grant model isolates the separately tested hostile NPC helper.
package.loaded['scripts.Requiem.npc_magic_test_starter_global']={
    setup=function()end,update=function()end,ready=function()end,
    save=function()return{}end,load=function()end,newGame=function()end,
}
package.loaded['scripts.Requiem.potion_catalog_test_setup']={
    setup=function()end,save=function()return{}end,load=function()end,newGame=function()end,
}
dofile('tools/fixtures/cumulative_test_isolation.lua')(balance)
local starter=dofile('scripts/Requiem/alteration_test_starter_global.lua')
starter.eventHandlers.RequiemDeveloperTestGrant({actor=player})
starter.engineHandlers.onUpdate(.1)
assert(next(inventory.counts)==nil)
starter.engineHandlers.onUpdate(1)
for _, def in ipairs(defs) do assert(inventory:countOf(def.recordId)==3) end
local canonicalCopies=0
for _,count in pairs(inventory.counts) do canonicalCopies=canonicalCopies+count end
assert(canonicalCopies==270 and inventory:countOf('requiem_scroll_knock_adept')==0)
assert(poisonCalls.setup==1)
local state=starter.engineHandlers.onSave()
grantsComplete(state.channelScrollTest); assert(state.weaponPoisonTest.existing)
emptyInventory()
starter.engineHandlers.onLoad(state)
starter.eventHandlers.RequiemDeveloperTestGrant({actor=player}); starter.engineHandlers.onUpdate(1)
assert(next(inventory.counts)==nil and poisonCalls.load==1)
starter.engineHandlers.onNewGame()
starter.eventHandlers.RequiemDeveloperTestGrant({actor=player}); starter.engineHandlers.onUpdate(1)
for _, def in ipairs(defs) do assert(inventory:countOf(def.recordId)==3) end
assert(poisonCalls.newGame==1)
report('PASS: actual cumulative starter grants exactly270 canonical copies after readiness and no removed Adept; saves existing poison and catalog grant fixtures; no refill on load')

local function find(layout,name)
    if type(layout)~='table' then return end
    if layout.name==name then return layout end
    for _,child in ipairs(layout.content or {})do local result=find(child,name);if result then return result end end
end
-- Charged equipment is a separate consumer; this fixture admits scroll records only.
package.loaded['scripts.Requiem.channel_item_profiles']={forItem=function()return nil end}
package.loaded['scripts.Requiem.inventory_charge_preview']={formatCharge=function()error('Scrolls have no charged equipment caption')end}
local src=read('scripts/Requiem/magic_window_extender_integration.lua')
local chunk=assert(src:match('(local function makeChannelScrollTooltipModifier.-)\nlocal function install'))
local paragraphTemplate={type='TextEdit',props={readOnly=true,multiline=true,wordWrap=true,autoSize=true}}
local uiUtil={vector2=function(x,y)return {x=x,y=y}end}
local function boundedParagraph(row)
    assert(row.name=='requiemChannelScroll' and row.template==paragraphTemplate)
    assert(row.props.size.x==320 and row.props.size.y==0 and row.props.autoSize==true)
    assert(row.template.props.readOnly and row.template.props.multiline
        and row.template.props.wordWrap and row.template.props.autoSize)
end
local env=setmetatable({I={},channelScrollRules=rules,findNamedLayout=find,
    l10n=localized,util=uiUtil}, {__index=_G})
local summonPreview=assert(src:match('(local function summonDurationPreview.-)\nlocal function mageArmorDurationPreview'))
local loader=assert(loadstring(summonPreview..'\n'..chunk..'\nreturn makeChannelScrollTooltipModifier'))
setfenv(loader,env)
local make=loader()
local modifier=make({Constants={Colors={DEFAULT={}}},Templates={BASE={textParagraph=paragraphTemplate}}})
for _, def in ipairs(defs) do
    local tooltip={name='tooltip',content={}}
    function tooltip.content:add(row)table.insert(self,row)end
    local layout={content={tooltip}}
    assert(modifier({recordId='ordinary_scroll'},layout)==nil and #tooltip.content==0)
    assert(modifier({recordId=def.recordId:upper()},layout)==layout and #tooltip.content==1)
    assert(tooltip.content[1].props.text==description(def))
    boundedParagraph(tooltip.content[1])
    assert(modifier({recordId=def.recordId},layout)==layout and #tooltip.content==1)
    assert(modifier({recordId=def.recordId},{})==nil)
    cfg.enabled=false; assert(modifier({recordId=def.recordId},layout)==nil); cfg.enabled=true
end
cfg.catalog={'levitation'}
assert(modifier({recordId=cfg.waterWalking.recordId},{name='tooltip',content={}})==nil)
cfg.catalog=catalog
assert(src:find('MagicWindow.Constants.TooltipType.MAGIC_ITEM',1,true))
local ie=read('scripts/Requiem/inventory_extender_integration.lua')
assert(ie:find('channelScrollRules.byRecord(item.recordId)',1,true))
assert(ie:find('l10n(scroll.descriptionKey, channelScrollRules.descriptionParams(scroll))',1,true))
local tooltipCallback
local ieEnv=setmetatable({channelScrollRules=rules,l10n=localized,
    I={InventoryExtender={registerTooltipModifier=function(_,callback)tooltipCallback=callback end,
        Templates={BASE={textParagraph=paragraphTemplate}}}},
    util=uiUtil,findNamed=function(inner,name)for _,row in ipairs(inner)do if row.name==name then return row end end end,
    tooltipInner=function(layout)return layout.inner end,
    requiemDebugEnabled=function()return false end,
},{__index=_G})
for _, name in ipairs({'patchTemperedTooltipName','patchEquipmentTooltipWeight','patchEquipmentTooltipValue',
    'patchEquipmentTooltipMetadata','patchWeaponPoisonTooltip','patchBlockingReflectionTooltip',
    'patchEquipmentEnchantmentDescriptions','patchEquipmentSmithingDebug',
    'stripSunsDuskSectionFromNonFoodIngredient','patchFoodTooltip','patchIngredientTooltipKnowledge'}) do
    ieEnv[name]=function(_,layout)return layout end
end
local ieChunk=assert(ie:match('(local function ensureArmorTooltipIntegration.-)\nlocal function makeWeightRenderer'))
loader=assert(loadstring(ieChunk..'\nreturn ensureArmorTooltipIntegration'));setfenv(loader,ieEnv)
assert(loader()());assert(tooltipCallback)
for _, skill in ipairs({25,32}) do
    cfg.effectiveSkill=skill
    for _, def in ipairs(defs) do
        local layout={inner={}}
        assert(tooltipCallback({recordId=def.recordId},layout)==layout)
        assert(#layout.inner==1 and layout.inner[1].props.text==description(def))
        boundedParagraph(layout.inner[1])
        assert(tooltipCallback({recordId=def.recordId},layout)==layout and #layout.inner==1)
        local tooltip={name='tooltip',content={}}
        function tooltip.content:add(row)table.insert(self,row)end
        assert(modifier({recordId=def.recordId},{content={tooltip}}))
        assert(tooltip.content[1].props.text==description(def))
        boundedParagraph(tooltip.content[1])
    end
end
cfg.effectiveSkill=25
local ordinary={inner={}}
assert(tooltipCallback({recordId='ordinary_scroll'},ordinary)==ordinary and #ordinary.inner==0)
cfg.enabled=false
local disabled={inner={}}
assert(tooltipCallback({recordId=cfg.knockMaster.recordId},disabled)==disabled and #disabled.inner==0)
cfg.enabled=true; cfg.catalog={'levitation'}
local excluded={inner={}}
assert(tooltipCallback({recordId=cfg.knockExpert.recordId},excluded)==excluded and #excluded.inner==0)
cfg.catalog=catalog
-- The public UI feature gate hides only the ten Illusion descriptions.
balance.illusion.enabled=false
for _,def in ipairs(illusionDefinitions) do
    local tooltip={name='tooltip',content={}}
    function tooltip.content:add(row)table.insert(self,row)end
    assert(modifier({recordId=def.recordId},{content={tooltip}})==nil and #tooltip.content==0)
    local layout={inner={}}
    assert(tooltipCallback({recordId=def.recordId},layout)==layout and #layout.inner==0)
end
assert(#rules.definitions()==80 and rules.byRecord(cfg.levitation.recordId))
balance.illusion.enabled=true
report('PASS: actual LOAD and public MWE/IE descriptions receive central skill/armor/base-duration and Detection range/Restoration healing parameters for all90; bounded multiline width-320/auto-height layouts, deduplication and catalog/feature gates preserved')
