-- Actual LOAD and cumulative starter against frozen base-game scroll evidence.
-- Engine template inheritance/records/inventory are mocked; no native gameplay.
local report = print
local balance = require('scripts.Requiem.balance_config')
local rules = require('scripts.Requiem.channel_scroll_rules')
local spellCatalog = require('scripts.Requiem.spell_catalog')
local jumpRules = require('scripts.Requiem.jump_charge_rules')
local replacements = require('scripts.Requiem.scroll_replacements')
local fixture = dofile('tools/fixtures/morrowind_scroll_native.lua')
local cfg = balance.channelScrolls
local originals = cfg.originalReplacements
local canonical, all = rules.definitions(), rules.recordDefinitions()
assert(#fixture == 129 and #canonical == 90 and #all == 217)
assert(cfg.knockAdept == nil and rules.byRecord('requiem_scroll_knock_adept') == nil)

local function immutable(values)
    local proxy = newproxy(true)
    getmetatable(proxy).__index = values
    getmetatable(proxy).__newindex = function() error('immutable native record') end
    return proxy
end
local function read(path)
    local file = assert(io.open(path)); local text = file:read('*a'); file:close(); return text
end
local function sortedText(values)
    local keys, parts = {}, {}
    for key in pairs(values or {}) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do parts[#parts + 1] = key..'='..tostring(values[key]) end
    return table.concat(parts, ';')
end
local function expectedParams(def)
    local values = {skill=25}
    if def.conjurationKind=='commandDaedra' then
        values.baseDuration=balance.perks.conjuration.daedraControl.commandDurationSeconds
        values.power=balance.perks.conjuration.daedraControl.commandPower
    elseif def.school == 'conjuration' then
        values.baseDuration = balance.magic.conjuration.spells[def.spellId].duration
    elseif def.school == 'destruction' and def.destructionKind == 'cloak' then
        values.baseDuration = balance.destructionCloaks.duration
    elseif def.school == 'mysticism' then
        local provider = balance.detection.spells[def.detectionKind]
            or (def.detectionKind == 'life' and balance.detectLife)
            or balance.detectObjects[def.detectionKind]
        values.rangeFeet = assert(provider.rangeFeet)
    elseif def.school == 'restoration' and def.restorationKind == 'healSelf2' then
        values.restoreHealth = balance.restorationHealing.healSelf2.restoreHealth
    elseif def.school == 'restoration' and def.restorationKind == 'healingAura1' then
        values.baseDuration = balance.restorationHealing.healingAura1.durationSeconds
        values.healthPerSecond = balance.restorationHealing.healingAura1.healthPerSecond
    elseif def.school == 'illusion' then
        local spell = def.illusionKind == 'invisibility' and balance.illusion.spells[def.spellId]
            or balance.illusion.controls[def.spellId]
        values.baseDuration = def.durationSeconds or spell.durationSeconds
        values.basePower = def.illusionKind == 'invisibility' and spell.normalMagnitude or spell.basePower
    end
    if def.armorSpellId then
        values.armorRating, values.armorDuration = def.armorRating, def.armorDuration
    end
    return values
end
local function description(def)
    return 'L:'..def.descriptionKey..'@'..sortedText(expectedParams(def))
end

local nativeById, actionCounts, nativeEffects = {}, {}, 0
for _, row in ipairs(fixture) do
    assert(row.id:match('^sc_') and not nativeById[row.id], 'duplicate/non-base fixture ID')
    nativeById[row.id] = row
    actionCounts[row.action] = (actionCounts[row.action] or 0) + 1
    nativeEffects = nativeEffects + #row.effects
    local def = rules.byRecord(row.id)
    if row.action == 'keep' then
        assert(def == nil and row.key == nil)
    else
        assert(def and def.spellId == cfg[row.key].spellId and def.nameKey == cfg[row.key].nameKey)
        if row.action == 'proposed_replacement' then
            assert(def.originalRecordId == row.id and def.replacementKey == row.key)
            assert(def.originalNameKey == replacements.nameOverrides[row.id],
                row.id..' does not expose the declared name exception')
        else
            assert(row.action == 'already_replaced' and row.id == 'sc_icarianflight' and not def.originalRecordId)
            assert(def.originalNameKey == nil)
        end
    end
end
assert(nativeEffects == 183 and actionCounts.proposed_replacement == 124
    and actionCounts.keep == 4 and actionCounts.already_replaced == 1)
local dlcFixture=dofile('tools/fixtures/dlc_scroll_native.lua')
for _,row in ipairs(dlcFixture)do
    assert(not nativeById[row.id]);nativeById[row.id]=row;fixture[#fixture+1]=row
end
local economy=assert(cfg.economy)
assert(economy.weight==.2)
-- The oracle reads owned spell rank, never the source BOOK's former value.
-- Fixed scroll capabilities have explicit exceptions because they do not
-- all follow the ordinary executor spell's rank.
local priceByRank={novice=50,apprentice=100,adept=150,expert=250,master=500}
local priceOverrides={
    knockApprentice=100,knockExpert=250,knockMaster=500,
    mageArmor1=50,mageArmor2=100,mageArmor3=150,mageArmor4=200,
    mageArmor5=250,mageArmor6=350,mageArmor7=500,
    icarianFlight=200,panaceaTouch=150,commandDaedra=150,
}
local expectedPrices, canonicalKeys, valueCount, rankedCount, expandedDetectionCount = {}, {}, 0, 0, 0
for _,key in ipairs(cfg.catalog)do
    local def=assert(cfg[key])
    local spell=spellCatalog.get(def.spellId)
    if key=='panaceaTouch' then
        assert(not spell,'Panacea must remain item-only');spell={implemented=true,rank='adept'}
    end
    assert(spell and spell.implemented and priceByRank[spell.rank],key..' has no implemented rank')
    rankedCount=rankedCount+1
    if def.school=='mysticism' and balance.detection.spells[def.detectionKind] then
        assert(spell.rank==balance.detection.spells[def.detectionKind].rank)
        expandedDetectionCount=expandedDetectionCount+1
    end
    local value=priceOverrides[key] or priceByRank[spell.rank]
    assert(economy.values[key]==value,key..' does not have its approved rank/profile price')
    assert(not canonicalKeys[def.recordId]);canonicalKeys[def.recordId]=key
    expectedPrices[def.recordId]=value
end
assert(rankedCount==90 and expandedDetectionCount==7)
for key in pairs(economy.values)do
    assert(cfg[key] and canonicalKeys[cfg[key].recordId]==key, 'price outside canonical catalog')
    valueCount=valueCount+1
end
assert(valueCount==90)
for _,entry in ipairs({{'knockApprentice',2,100},{'knockExpert',4,250},{'knockMaster',5,500}})do
    assert(cfg[entry[1]].knockMaxTier==entry[2] and economy.values[entry[1]]==entry[3],
        'Knock price must follow the scroll lock ceiling')
end
local previousArmorPrice=0
for index,price in ipairs({50,100,150,200,250,350,500})do
    local key='mageArmor'..index
    local def=assert(cfg[key])
    assert(def.armorRating==20*index and def.armorDuration==300
        and economy.values[key]==price and price>previousArmorPrice,
        key..' must retain its fixed Armor Rating/lifetime and increasing profile price')
    previousArmorPrice=price
end
assert(cfg.icarianFlight.spellId==cfg.jump.spellId and cfg.jump.jumpHeightMultiplier==nil
    and cfg.icarianFlight.jumpHeightMultiplier==1000 and economy.values.icarianFlight==200)
local jumpSkill=rules.skillValue(cfg.jump.spellId,{kind='scroll',recordId=cfg.jump.recordId})
assert(jumpSkill==25 and jumpRules.multiplier(jumpSkill,false)==1.5
    and economy.values.jump==100,'standard Jump must retain height1.5 and its Apprentice price')
for _,pair in ipairs({{'curePoison','curePoisonTouch','curePoison',100,150},
    {'healingAura1','healingAura1Touch','healingAura1',50,100}})do
    local selfDef,touchDef=assert(cfg[pair[1]]),assert(cfg[pair[2]])
    assert(selfDef.restorationKind==pair[3] and touchDef.restorationKind==pair[3]
        and selfDef.restorationTarget=='self' and touchDef.restorationTarget=='touch'
        and economy.values[pair[1]]==pair[4] and economy.values[pair[2]]==pair[5],
        'Self/Touch prices must follow each delivery variant\'s spell rank')
    assert(rules.restorationDefinition(selfDef.spellId,{kind='scroll',recordId=selfDef.recordId},'self')==selfDef
        and rules.restorationDefinition(touchDef.spellId,{kind='scroll',recordId=touchDef.recordId},'touch')==touchDef,
        'paired Restoration prices must refer to the same actual effect family')
end
local nativeValueCount=0
for id,value in pairs(economy.nativeValues)do
    assert(nativeById[id] and nativeById[id].action=='keep' and value==200)
    nativeValueCount=nativeValueCount+1
end
assert(nativeValueCount==4)
for _, id in ipairs({'sc_mark','sc_leaguestep','sc_divineintervention','sc_almsiviintervention'}) do
    assert(nativeById[id].action == 'keep')
end
for _, id in ipairs({'sc_fiercelyroastthyenemy_unique','sc_messengerscroll','sc_summondaedroth_hto'}) do
    assert(nativeById[id].action == 'proposed_replacement' and rules.byRecord(id).recordId == id)
end
for _, def in ipairs(all) do
    if def.originalRecordId then assert(nativeById[def.recordId], 'expansion/out-of-scope alias') end
    assert(def.nativeEffectId ~= 'reflect', 'native Reflect must not supply a selector')
end
for id, key in pairs(replacements.nameOverrides) do
    assert(nativeById[id] and nativeById[id].action == 'proposed_replacement'
        and type(key) == 'string' and key ~= '', 'name exception outside the approved base aliases')
end
for _, locale in ipairs({'ru','en'}) do
    local text = read('l10n/Requiem/'..locale..'.yaml')
    for _, def in ipairs(all) do
        local keys = {def.nameKey, def.effectNameKey, def.descriptionKey}
        if def.originalNameKey then keys[#keys + 1] = def.originalNameKey end
        for _, key in ipairs(keys) do
            assert(text:find('\n'..key..': ', 1, true), locale..' missing '..key)
        end
        local raw = assert(text:match('\n'..def.descriptionKey..': ([^\n]+)'))
        for key in raw:gmatch('{([%w]+)}') do
            assert(expectedParams(def)[key] ~= nil, 'unresolved '..locale..' '..def.descriptionKey..' '..key)
        end
    end
end

local function environment(nativeNameTag)
    local writes, backing = {}, {books={}, magicEffects={}, enchantments={}, spells={}}
    local store = {RANGE={Self=0,Target=2}}
    for _, kind in ipairs({'books','magicEffects','enchantments','spells'}) do
        local records = setmetatable({}, {
            __index=backing[kind],
            __newindex=function(_, id, value)
                writes[#writes + 1] = {kind=kind,id=id}
                backing[kind][id] = value
            end,
        })
        store[kind] = {records=records}
    end
    store.enchantments.TYPE, store.spells.TYPE = {CastOnce=0}, {Spell=0}
    local nativeBooks, nativeEnchants, nativeMagic = {}, {}, {}
    for _, row in ipairs(fixture) do
        local effects = {}
        for index, effect in ipairs(row.effects) do effects[index] = immutable(effect) end
        local enchant = immutable({id=row.enchant,type=0,effects=effects,cost=17,charge=17})
        -- Native NAME belongs to the incoming content/locale. Do not teach the
        -- replacement loader a hardcoded translation of the audited fixture.
        local name = nativeNameTag and (nativeNameTag..'/'..row.id) or row.name
        local book = immutable({id=row.id,name=name,enchant=row.enchant,isScroll=true,
            mwscript=row.action=='keep' and ('native_script:'..row.id) or '',
            model='meshes/native/'..row.id..'.nif',icon='icons/native/'..row.id..'.dds',
            value=row.value,weight=row.weight,text='original text:'..row.id})
        -- Hidden Killer and its undistributed test copy intentionally share one ENCH.
        backing.books[row.id], backing.enchantments[row.enchant] = book, enchant
        nativeBooks[row.id], nativeEnchants[row.enchant] = book, enchant
        for _, effect in ipairs(row.effects) do
            nativeMagic[effect.id] = nativeMagic[effect.id] or immutable({id=effect.id,hasDuration=true,hasMagnitude=true})
        end
    end
    for _, def in ipairs(all) do
        assert(nativeBooks[def.templateBookId], 'owned appearance must come from audited base fixture')
        nativeMagic[def.nativeEffectId] = nativeMagic[def.nativeEffectId]
            or immutable({id=def.nativeEffectId,hasDuration=true,hasMagnitude=true})
    end
    nativeMagic[balance.pureBonuses.effects.mageArmorScroll.id] = immutable({
        id=balance.pureBonuses.effects.mageArmorScroll.id,hasDuration=true,hasMagnitude=true})
    nativeMagic[cfg.illusionInvisibility.lifetimeEffectId] = immutable({
        id=cfg.illusionInvisibility.lifetimeEffectId,hasDuration=true,hasMagnitude=true})
    for id, effect in pairs(nativeMagic) do backing.magicEffects[id] = effect end
    local calls = {}
    local descriptionKeys = {}
    for _, def in ipairs(all) do descriptionKeys[def.descriptionKey] = def end
    package.loaded['openmw.content'] = store
    package.loaded['openmw.core'] = {l10n=function(namespace)
        assert(namespace == 'Requiem')
        return function(key, params)
            calls[#calls + 1] = {key=key,params=params and sortedText(params)}
            if descriptionKeys[key] then
                assert(sortedText(params) == sortedText(expectedParams(descriptionKeys[key])),
                    'localized description differs from complete target profile: '..key)
                return 'L:'..key..'@'..sortedText(params)
            end
            assert(params == nil)
            return 'L:'..key
        end
    end}
    local loader = dofile('scripts/Requiem/channel_scroll_content.lua')
    return {store=store,backing=backing,writes=writes,calls=calls,load=loader.engineHandlers.onContentFilesLoaded,
        nativeBooks=nativeBooks,nativeEnchants=nativeEnchants,nativeMagic=nativeMagic}
end

local function effective(record, field)
    if record[field] ~= nil then return record[field] end
    return record.template and effective(record.template, field)
end
local iconArt=require('scripts.Requiem.magic_icon_catalog')
local checkedIcons={}
local function coloredIcon(path)
    assert(type(path)=='string' and path~='' and not path:find('/neutral/',1,true),tostring(path))
    if checkedIcons[path] then return end
    local resource=assert(io.open(path:gsub('^icons/requiem/','icons/Requiem/'),'rb'),path)
    resource:close();checkedIcons[path]=true
end
local function unchangedNative(env,nativeEconomyWritten,missingBookId)
    for _, row in ipairs(fixture) do
        local enchant = assert(env.backing.enchantments[row.enchant])
        assert(enchant == env.nativeEnchants[row.enchant] and #enchant.effects == #row.effects)
        for index, effect in ipairs(row.effects) do
            for field, value in pairs(effect) do assert(enchant.effects[index][field] == value) end
        end
        if row.action=='keep' then
            local book,source=env.backing.books[row.id],env.nativeBooks[row.id]
            if nativeEconomyWritten then
                assert(book and book~=source and book.template==source
                    and book.value==200 and book.weight==.2)
                assert(book.icon==iconArt.scrolls[row.id],row.id..' has the wrong movement artwork')
                coloredIcon(book.icon)
                for key in pairs(book)do
                    assert(key=='template' or key=='value' or key=='weight' or key=='icon', 'native BOOK changed '..key)
                end
                for _,field in ipairs({'id','name','text','mwscript','isScroll','enchant','model'})do
                    assert(effective(book,field)==source[field],row.id..' lost native '..field)
                end
            elseif row.id==missingBookId then assert(book==nil)
            else assert(book==source)end
        end
    end
    for id, effect in pairs(env.nativeMagic) do assert(env.backing.magicEffects[id] == effect) end
end
local function expectedName(def, source)
    if def.originalRecordId then
        return def.originalNameKey and ('L:'..def.originalNameKey) or source.name
    end
    return 'L:'..def.nameKey
end
local function verifyRegistered(env, expected)
    unchangedNative(env,true)
    local registered={}
    for _,def in ipairs(expected)do registered[def.recordId]=true end
    if registered.sc_ekashslocksplitter then
        local ekash=assert(rules.byRecord('sc_ekashslocksplitter'))
        assert(ekash.replacementKey=='knockMaster' and ekash.knockMaxTier==5
            and env.backing.books.sc_ekashslocksplitter.value==500,
            'actual LOAD Ekash must take its Master lock-ceiling price')
    end
    local bookWrites=0
    for _,write in ipairs(env.writes)do if write.kind=='books'then bookWrites=bookWrites+1 end end
    assert(bookWrites==#expected+4, 'LOAD must write the selected catalog plus four native economy BOOKs')
    assert(env.backing.books.requiem_scroll_knock_adept == nil
        and env.backing.enchantments.requiem_scroll_knock_adept_channel == nil
        and env.backing.magicEffects.requiem_scroll_knock_adept_marker == nil,
        'removed Adept scroll still registered')
    local names, descriptions = {}, {}
    for _, call in ipairs(env.calls) do
        names[call.key] = (names[call.key] or 0) + 1
        if call.params then descriptions[call.key] = (descriptions[call.key] or 0) + 1 end
    end
    for _, def in ipairs(expected) do
        local book = assert(env.backing.books[def.recordId])
        local enchant = assert(env.backing.enchantments[def.enchantmentId])
        local marker = assert(env.backing.magicEffects[def.markerEffectId])
        local source = assert(env.nativeBooks[def.templateBookId])
        -- Preflight snapshots retain native appearance, even if aliases
        -- are emitted before canonical records which use those same templates.
        assert(book.template==source)
        if registered[def.templateBookId] then
            assert(book.template~=env.backing.books[def.templateBookId])
        end
        assert(book.name == expectedName(def,source), def.recordId..' lost its selected BOOK name')
        assert(book.text == description(def))
        assert(book.enchant == def.enchantmentId and book.isScroll and book.mwscript == '')
        assert(effective(book,'model') == source.model, def.recordId..' lost native model')
        coloredIcon(book.icon)
        if def.armorSpellId then
            assert(book.icon=='icons/requiem/scrolls/alteration/sketch_mage_armor.png',
                'fixed armor must not inherit the executor spell rank')
        else
            assert(book.icon==iconArt.scrolls[def.recordId],def.recordId..' lost its spell artwork')
        end
        local canonicalId=def.replacementRecordId or def.recordId
        assert(book.value==expectedPrices[canonicalId] and book.weight==.2,
            def.recordId..' does not share its complete profile economy')
        if def.originalRecordId then
            local target=assert(env.backing.books[canonicalId])
            assert(book.value==target.value and book.weight==target.weight,
                def.recordId..' differs from the canonical price/weight')
            assert(book.icon==target.icon,def.recordId..' differs from the canonical artwork')
        end
        assert(enchant.type == 0 and enchant.cost == 0 and enchant.charge == 0
            and enchant.isAutocalc == false and #enchant.effects == 1)
        local entry = enchant.effects[1]
        assert(entry.id == def.markerEffectId and entry.id ~= 'reflect'
            and entry.range == (def.markerOnTarget and 2 or 0) and entry.duration == 0)
        assert(marker.template == env.nativeMagic[def.nativeEffectId] and marker.name == 'L:'..def.effectNameKey
            and marker.description == description(def) and marker.school == (def.school or 'alteration'))
        assert(marker.harmful == false and marker.hasDuration == false and marker.hasMagnitude == false
            and marker.hasSkill == false and marker.hasAttribute == false and marker.isAppliedOnce == true
            and marker.allowsSpellmaking == false and marker.allowsEnchanting == false)
        assert(marker.onSelf == not (def.markerOnTarget == true) and marker.onTouch == false
            and marker.onTarget == (def.markerOnTarget == true))
        local localizedNameKey = def.originalRecordId and def.originalNameKey or def.nameKey
        if not def.originalRecordId or def.originalNameKey then assert(names[localizedNameKey]) end
        assert(descriptions[def.descriptionKey])
        if def.armorSpellId or def.lifetimeSpellId then
            local id = def.armorSpellId or def.lifetimeSpellId
            local payload = assert(env.backing.spells[id])
            assert(payload.name == book.name and payload.type == 0 and payload.cost == 0
                and payload.starterSpellFlag == false and payload.isAutocalc == false
                and payload.alwaysSucceedFlag == true and #payload.effects == 1)
            local effect = payload.effects[1]
            assert(effect.range == 0 and effect.area == 0 and effect.id ~= 'reflect')
            if def.armorSpellId then
                assert(effect.id == balance.pureBonuses.effects.mageArmorScroll.id
                    and effect.duration == def.armorDuration and effect.magnitudeMin == def.armorRating
                    and effect.magnitudeMax == def.armorRating)
            else
                assert(effect.id == def.lifetimeEffectId and effect.duration == def.durationSeconds
                    and effect.magnitudeMin == 1 and effect.magnitudeMax == 1)
            end
        end
    end
end

-- Missing/invalid economy entries cannot leave selectors or native price-only
-- overrides partially registered. Exercise the real LOAD against fresh stores.
local function rejectedEconomy(mutator,restore,label)
    local env=environment()
    mutator()
    local ok,err=pcall(env.load)
    restore()
    assert(not ok and #env.writes==0, label..' did not fail atomically: '..tostring(err))
    unchangedNative(env)
end
local lateKey=cfg.catalog[#cfg.catalog]
local lateArtId=cfg[lateKey].recordId
local lateArt=iconArt.scrolls[lateArtId]
rejectedEconomy(function()iconArt.scrolls[lateArtId]=nil end,
    function()iconArt.scrolls[lateArtId]=lateArt end,'missing scroll artwork')
rejectedEconomy(function()iconArt.scrolls[lateArtId]='icons/requiem/magic/neutral/wrong.png' end,
    function()iconArt.scrolls[lateArtId]=lateArt end,'neutral instead of colored scroll artwork')
local lateNative='sc_leaguestep'
local invalidValues={
    {label='missing'}, {label='zero',value=0}, {label='negative',value=-1}, {label='fractional',value=100.5},
    {label='string',value='1000'}, {label='boolean',value=false},
    {label='NaN',value=0/0}, {label='infinity',value=math.huge}, {label='negative infinity',value=-math.huge},
}
for _,case in ipairs(invalidValues)do
    local price=economy.values[lateKey]
    rejectedEconomy(function()economy.values[lateKey]=case.value end,
        function()economy.values[lateKey]=price end,'canonical price '..case.label)
    price=economy.nativeValues[lateNative]
    rejectedEconomy(function()economy.nativeValues[lateNative]=case.value end,
        function()economy.nativeValues[lateNative]=price end,'native price '..case.label)
end
for _,case in ipairs({{label='missing'},{label='zero',value=0},{label='negative',value=-.2},{label='string',value='.2'},
    {label='NaN',value=0/0},{label='infinity',value=math.huge},{label='negative infinity',value=-math.huge}})do
    local weight=economy.weight
    rejectedEconomy(function()economy.weight=case.value end,
        function()economy.weight=weight end,'weight '..case.label)
end
rejectedEconomy(function()cfg.economy=nil end,function()cfg.economy=economy end,'missing economy table')
local env=environment();env.backing.books[lateNative]=nil
local ok,err=pcall(env.load)
assert(not ok and #env.writes==0 and tostring(err):find(lateNative,1,true))
unchangedNative(env,false,lateNative)

-- Missing late selector input must leave all 221 destinations untouched.
env = environment()
local late = assert(all[#all])
assert(late.originalRecordId and nativeById[late.recordId])
env.backing.books[late.templateBookId] = nil
ok, err = pcall(env.load)
assert(not ok and tostring(err):find(late.templateBookId,1,true) and #env.writes == 0)
for _, def in ipairs(all) do
    assert(env.backing.enchantments[def.enchantmentId] == nil
        and env.backing.magicEffects[def.markerEffectId] == nil)
end
unchangedNative(env)

env = environment(); cfg.enabled=false; env.load()
assert(#env.writes == 0); unchangedNative(env); cfg.enabled=true
env = environment(); env.load(); verifyRegistered(env,all)
local fullEnv = env

-- Deliberately emit aliases first: capture before mutation is essential, rather
-- than relying on canonical-first order to avoid copying an already replaced BOOK.
local ordinaryList = rules.recordDefinitions
rules.recordDefinitions = function()
    local result = {}
    for _, def in ipairs(all) do if def.originalRecordId then result[#result+1] = def end end
    for _, def in ipairs(all) do if not def.originalRecordId then result[#result+1] = def end end
    return result
end
-- An arbitrary second native locale proves default alias names come from the
-- preflight BOOK snapshot, including when that template is overridden first.
env = environment('second native locale'); env.load(); verifyRegistered(env,all)
rules.recordDefinitions = ordinaryList

originals.enabled=false
env=environment(); env.load()
local limited=rules.recordDefinitions(); assert(#limited==90)
-- Owned templates stay native except the already approved Icarian override.
for _,def in ipairs(limited) do
    assert(env.backing.books[def.recordId].template==env.nativeBooks[def.templateBookId])
end
for _,row in ipairs(fixture) do
    if row.action=='proposed_replacement' then assert(env.backing.books[row.id]==env.nativeBooks[row.id]) end
end
verifyRegistered(env,limited);originals.enabled=true

balance.illusion.enabled=false
env=environment(); env.load()
local gated=rules.recordDefinitions()
assert(#rules.definitions()==80 and #gated<217)
for _,def in ipairs(all) do
    if def.school=='illusion' then
        assert(env.backing.enchantments[def.enchantmentId]==nil and env.backing.magicEffects[def.markerEffectId]==nil)
        if def.originalRecordId then assert(env.backing.books[def.recordId]==env.nativeBooks[def.recordId]) end
    else assert(env.backing.books[def.recordId].enchant==def.enchantmentId) end
end
verifyRegistered(env,gated);balance.illusion.enabled=true

-- Exercise the real starter, including partial failure and current-save no refill.
local counts, creations, creationCalls, failCreateId, failMoveId = {}, 0, {}, nil, nil
local inventory = {countOf=function(_,id)return counts[id] or 0 end}
local player = {isValid=function()return true end}
package.loaded['openmw.types'] = {Actor={inventory=function(p)assert(p==player);return inventory end}}
package.loaded['openmw.world'] = {createObject=function(id,count)
    assert(fullEnv.backing.books[id], 'starter requests an unregistered original/canonical ID')
    if id==failCreateId then failCreateId=nil;error('late scroll creation failure') end
    assert(count>0 and count==math.floor(count))
    creations=creations+count
    creationCalls[id]=(creationCalls[id] or 0)+1
    return {moveInto=function(_,dest)
        assert(dest==inventory)
        if id==failMoveId then failMoveId=nil;error('late scroll move failure') end
        counts[id]=(counts[id] or 0)+count
    end}
end}
local setup=dofile('scripts/Requiem/channel_scroll_test_setup.lua')
local function total()
    local value=0;for _,count in pairs(counts)do value=value+count end;return value
end
local function reset()
    counts,creations,creationCalls,failCreateId,failMoveId={},0,{},nil,nil;setup.newGame()
end
local function expectedGrants()
    local list, expected = {}, {}
    local function append(id, count)
        assert(expected[id]==nil, 'duplicate expected starter identity '..id)
        list[#list+1]=id;expected[id]=count
    end
    for _,def in ipairs(rules.definitions())do append(def.recordId,cfg.testBootstrap.count)end
    if originals.enabled==true and originals.testBootstrap.enabled==true then
        for _,def in ipairs(rules.recordDefinitions())do
            if def.originalRecordId then append(def.recordId,originals.testBootstrap.count)end
        end
        for _,id in ipairs(originals.testBootstrap.nativeRecordIds)do
            assert(nativeById[id].action=='keep' and not rules.byRecord(id))
            append(id,originals.testBootstrap.count)
        end
    end
    return list,expected
end
local function verifyGrants(expected)
    local copies, identities = 0, 0
    for id,count in pairs(expected)do
        assert(counts[id]==count, id..' has the wrong starter quantity')
        copies=copies+count;identities=identities+1
    end
    for id,count in pairs(counts)do assert(expected[id] and count>0, 'unexpected starter identity '..id)end
    assert(total()==copies and counts.requiem_scroll_knock_adept==nil)
    return copies,identities
end
assert(cfg.testBootstrap.count==3 and originals.testBootstrap.count==3
    and originals.testBootstrap.catalog==nil and #originals.testBootstrap.nativeRecordIds==4)
local fullList, fullExpected = expectedGrants()
assert(#fullList==221)
setup.setup(player)
local copies,identities=verifyGrants(fullExpected)
assert(copies==663 and identities==221 and creations==663)
for _,row in ipairs(fixture)do assert(counts[row.id]==3, 'missing original scroll '..row.id)end
local custom=0
for id in pairs(fullExpected)do if not nativeById[id]then custom=custom+1 end end
assert(custom==87 and counts.sc_icarianflight==3 and creationCalls.sc_icarianflight==1)

-- Saved full grants never refill spent canonical, alias, retained-native or
-- original-ID Icarian copies, regardless of their live inventory deficit.
local saved=setup.save()
counts.sc_uthshandofheaven=0;counts[cfg.levitation.recordId]=1
counts.sc_mark=0;counts.sc_icarianflight=0
setup.load(saved);setup.setup(player)
assert(creations==663 and total()==652 and counts.sc_uthshandofheaven==0
    and counts[cfg.levitation.recordId]==1 and counts.sc_mark==0 and counts.sc_icarianflight==0)

-- Before a record's first grant, existing copies reduce only its deficit;
-- excess Icarian copies are retained and never duplicated by the original kit.
reset()
local preowned={[cfg.levitation.recordId]=2,sc_uthshandofheaven=2,sc_mark=1,sc_icarianflight=5}
for id,count in pairs(preowned)do counts[id]=count end
setup.setup(player)
local withPreowned={}
for id,count in pairs(fullExpected)do withPreowned[id]=math.max(count,preowned[id] or 0)end
copies,identities=verifyGrants(withPreowned)
assert(copies==665 and identities==221 and creations==655 and creationCalls.sc_icarianflight==nil)
setup.setup(player);assert(total()==665 and creations==655)

-- Retry both late alias and retained-native failures through current save/load.
-- A failed move creates an undelivered mock object; retry must still deliver
-- only the missing inventory lot and never duplicate successful prior grants.
local lateAlias=assert(all[#all]);assert(lateAlias.originalRecordId)
local lateNative=originals.testBootstrap.nativeRecordIds[4]
for _,failedId in ipairs({lateAlias.recordId,lateNative})do
    local position
    for index,id in ipairs(fullList)do if id==failedId then position=index;break end end
    assert(position)
    for _,failure in ipairs({'create','move'})do
        reset()
        if failure=='create'then failCreateId=failedId else failMoveId=failedId end
        assert(not pcall(setup.setup,player))
        local delivered=(position-1)*3
        assert(total()==delivered and counts[failedId]==nil
            and creations==delivered+(failure=='move'and 3 or 0))
        setup.load(setup.save());setup.setup(player)
        copies,identities=verifyGrants(fullExpected)
        assert(copies==663 and identities==221 and creations==663+(failure=='move'and 3 or 0))
        local completedCreations=creations
        setup.setup(player);assert(total()==663 and creations==completedCreations)
    end
end

reset();originals.enabled=false;setup.setup(player)
local _,limitedExpected=expectedGrants()
copies,identities=verifyGrants(limitedExpected)
assert(copies==270 and identities==90 and creations==270)
for _,row in ipairs(fixture)do if row.id~='sc_icarianflight' and row.id~='sc_chridittepanacea' and row.id~='sc_savagetyranny' then assert(counts[row.id]==nil)end end
originals.enabled=true
reset();originals.testBootstrap.enabled=false;setup.setup(player)
copies,identities=verifyGrants(limitedExpected)
assert(copies==270 and identities==90 and creations==270);originals.testBootstrap.enabled=true

reset();balance.illusion.enabled=false;setup.setup(player)
local gatedList,gatedExpected=expectedGrants()
copies,identities=verifyGrants(gatedExpected)
assert(copies==#gatedList*3 and identities==#gatedList and creations==copies and copies<663)
for _,def in ipairs(all)do if def.school=='illusion'then assert(counts[def.recordId]==nil)end end
for _,id in ipairs(originals.testBootstrap.nativeRecordIds)do assert(counts[id]==3)end
-- Disabled-school identities remain unprovisioned, while spent enabled records
-- keep their saved grant. Enabling the school grants only the deferred IDs.
saved=setup.save();counts[cfg.levitation.recordId]=0
balance.illusion.enabled=true;setup.load(saved);setup.setup(player)
local afterDeferred={}
for id,count in pairs(fullExpected)do afterDeferred[id]=id==cfg.levitation.recordId and 0 or count end
assert(total()==660 and creations==663 and counts[cfg.levitation.recordId]==0)
for id,count in pairs(afterDeferred)do assert(counts[id]==count)end
setup.setup(player);assert(total()==660 and creations==663)

reset();cfg.testBootstrap.enabled=false;setup.setup(player)
assert(total()==0 and creations==0);cfg.testBootstrap.enabled=true
reset();cfg.enabled=false;setup.setup(player);assert(total()==0 and creations==0);cfg.enabled=true

-- Reqtificator restores native winners; the real LOAD owner must retain their
-- presentation/scripts while retaining its authored name/selector/economy.
local metadata=require('scripts.Requiem.reqtificator_generated')
local customId='sc_galmsesseal'
metadata.consumables={[customId]={kind='scroll',preserve={model=true,icon=true,mwscript=true,text=true}}}
local customEnv=environment()
local custom=customEnv.backing.books[customId]
customEnv.backing.books[customId]=immutable(setmetatable({name='Mod name',model='mod.nif',icon='mod.dds',
    mwscript='QuestScroll',text='Mod text'},{__index=function(_,key)return custom[key]end}))
customEnv.load()
local actual=customEnv.backing.books[customId]
assert(actual.name=='L:'..rules.byRecord(customId).originalNameKey and actual.model=='mod.nif' and actual.icon=='mod.dds'
    and actual.mwscript=='QuestScroll' and actual.text=='Mod text')
assert(actual.enchant==rules.byRecord(customId).enchantmentId
    and actual.value==cfg.economy.values[rules.byRecord(customId).replacementKey])
metadata.consumables={[customId]={kind='scroll',preserve={},skip=true}}
local deletedEnv=environment();deletedEnv.backing.books[customId]=nil;deletedEnv.load()
assert(deletedEnv.backing.books[customId]==nil,'deleted scroll was recreated by LOAD')
metadata.consumables=nil

report('PASS: actual LOAD221 colored BOOK icons and prices/weight0.2;217 selectors/90 canonical/127 alias profiles with shared spell art and rankless fixed-armor shields; rank prices and Knock/armor/Icarian exceptions retained; native names/text/scripts/models and base-game/DLC native ENCH inputs preserved; missing/neutral art and economy/native-input atomicity; feature gates, RU/EN alias-first snapshots, all221 starter IDs/663 copies/current-save/retry')
