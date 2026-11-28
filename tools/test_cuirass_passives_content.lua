-- Execute the approved ten cuirasses through existing LOAD, learning and
-- shared actor owners. Engine equipment aggregation and native gameplay are
-- mocked boundaries; this model does not establish native acceptance.
local report = print
local function read(path)
    local file = assert(io.open(path)); local text = file:read('*a'); file:close(); return text
end
local function copy(value)
    if type(value) ~= 'table' then return value end
    local result = {}; for key, item in pairs(value) do result[key] = copy(item) end; return result
end
local function equal(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= 'table' then return a == b end
    for key, value in pairs(a) do if not equal(value, b[key]) then return false end end
    for key in pairs(b) do if a[key] == nil then return false end end; return true
end
local function between(text, first, last)
    local start = assert(text:find(first, 1, true), first)
    return text:sub(start, assert(text:find(last, start + #first, true), last) - 1)
end
local function compile(body, env)
    local fn = assert(loadstring(body)); setfenv(fn, setmetatable(env, {__index = _G})); return fn()
end
local function near(actual, expected)
    assert(type(actual) == 'number' and math.abs(actual - expected) < 1e-7,
        debug.traceback(tostring(actual)..' ~= '..tostring(expected)))
end
local balance = require('scripts.Requiem.balance_config')
local allCfg = assert(balance.enchantingMvp.cuirassPassives)
local defs = balance.pureBonuses.effects
local expected = {
    {id='merisan_cuirass', original='rest of st. merris_en', target='merisan',
        effects={{key='fatigueRegeneration', magnitude=25}}, teaches='fatigue_regeneration'},
    {id='the_chiding_cuirass', original='weariness_en', target='chiding',
        effects={{key='maxFatigue', magnitude=25}}, teaches='fortify_stamina'},
    {id='heart wall', original='great resist magicka_en', target='heartwall',
        effects={{id='resistmagicka', magnitude=10}}, teaches='resistmagicka'},
    {id='chest of fire', original='fire shield_en', target='fire',
        effects={{id='resistfire', magnitude=15}}, teaches='resistfire'},
    {id='daedric_cuirass_htab', original='theranafeather_en_uniq', target='therana',
        effects={{key='carryWeight', magnitude=50}}, reason='special-unique'},
    {id='dreugh_cuirass_ttrm', original='daedric endurance_en', target='dreugh',
        effects={{key='maxFatigue', magnitude=50}}, reason='special-unique'},
    {id='erur_dan_cuirass_unique', original='renewal_en', target='erur_dan',
        effects={{key='healthRegeneration', magnitude=50}, {key='fatigueRegeneration', magnitude=25}},
        reason='unique-or-quest-id'},
    {id='mountain spirit', original='protector_en', target='mountain',
        effects={{id='shield', magnitude=10}}, reason='special-unique'},
    {id='ebony_cuirass_soscean', original='cuirass_soscean_en', target='soscean',
        effects={{key='maxHealth', magnitude=50}}, reason='quest-item', master='Tribunal.esm'},
    {id='indoril_almalexia_cuirass', original='her curiass_EN', target='hand',
        effects={{id='shield', magnitude=10}}, reason='script-sensitive',
        master='Tribunal.esm', script='OrdinatorUniform'},
}
-- This regression retains the first approved cohort. Later artifacts have an
-- independent LOAD/consumer suite and must not replace these ten expectations.
local wanted = {};for _, row in ipairs(expected) do wanted[row.id] = true end
local cfg = {profiles={}}
for _, profile in ipairs(allCfg.profiles) do
    if wanted[profile.recordId] then cfg.profiles[#cfg.profiles+1] = profile end
end
assert(#cfg.profiles == 10)
local profiles, pureKeys = {}, {}
for _, profile in ipairs(cfg.profiles) do
    assert(not profiles[profile.recordId]); profiles[profile.recordId] = profile
end
for _, row in ipairs(expected) do
    local p = assert(profiles[row.id], row.id)
    row.target = 'requiem_cuirass_'..row.target..'_en'
    assert(p.sourceFile == (row.master or 'Morrowind.esm') and p.sourceArmorType == 1
        and p.sourceClothingType == nil)
    assert(p.sourceEnchantmentId == row.original and p.enchantmentId == row.target and #row.target <= 31)
    assert(p.trigger == 'constant' and p.disenchantable == (row.teaches ~= nil) and p.teaches == row.teaches)
    assert(p.reason == (row.reason or 'reviewed-ordinary-passive'))
    assert(equal(p.effects, row.effects), row.id..' approved payload')
    for _, effect in ipairs(p.effects) do if effect.key then pureKeys[effect.key] = true end end
end
local source = read('scripts/Requiem/content.lua')
local pureBody = between(source, 'local function registerPureEffect', 'local function registerBlindPenaltyEffect')
local wornBody = between(source, 'local function registerWornItemPassives', 'local function registerTestSpell')
local localization = compile('return '..assert(source:match('local effectLocalization = (%b{})')), {})
local loadBody = assert(source:match('local function onContentFilesLoaded%b()(.*)'))
assert(assert(loadBody:find('registerPureEffect(key, def)', 1, true))
    < assert(loadBody:find('registerCuirassPassives()', 1, true)))
assert(assert(loadBody:find('registerHelmetPassives()', 1, true))
    < assert(loadBody:find('registerCuirassPassives()', 1, true)))
local function native(id, magnitude)
    return {id=id, range=0, area=0, duration=0, magnitudeMin=magnitude, magnitudeMax=magnitude}
end
local visible, magic
for _, language in ipairs({'ru', 'en'}) do
    local strings = {}
    for key, value in ('\n'..read('l10n/Requiem/'..language..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"') do
        assert(not strings[key]); strings[key] = value
    end
    local templates = {fortifymagicka={id='fortifymagicka'}, feather={id='feather'},
        resistfire={id='resistfire'}, resistmagicka={id='resistmagicka'}, shield={id='shield'}}
    for key in pairs(pureKeys) do
        local template = defs[key].template or 'fortifymagicka'
        templates[template] = templates[template] or {id=template}
    end
    local originals = {foreign_cuirass_en={id='foreign_cuirass_en', type=2, cost=8, charge=40,
        effects={native('damagehealth', 7)}}}
    for _, row in ipairs(expected) do
        originals[row.original] = {id=row.original, type=2, cost=12, charge=60, isAutocalc=true,
            effects={native('restorehealth', 7)}}
    end
    local before, enchants = copy(originals), {}
    for id, original in pairs(originals) do enchants[id] = original end
    local content = {magicEffects={records=templates}, enchantments={records=enchants, TYPE={ConstantEffect=3}},
        spells={records={}}, potions={records={}}, ingredients={records={}}, RANGE={Self=0}}
    local fixtureBalance=copy(balance)
    fixtureBalance.enchantingMvp.cuirassPassives=cfg
    local env = {balance=fixtureBalance, content=content, pureEffects=defs, effectLocalization=localization,
        L=function(key) return assert(strings[key], key) end,
        LPreferred=function(key) return assert(strings[key], key) end,
        requiemDebugEnabled=function() return false end}
    local registerPure = compile(pureBody..'\nreturn registerPureEffect', env)
    for key in pairs(pureKeys) do
        assert(registerPure(key, defs[key]))
        local effect, loc = assert(templates[defs[key].id]), assert(localization[key])
        assert(effect.name == strings[loc.name] and effect.description == strings[loc.description])
        assert(effect.hasMagnitude and effect.hasDuration and not effect.harmful
            and not effect.hasAttribute and not effect.hasSkill)
    end
    assert(compile(wornBody..'\nreturn registerCuirassPassives', env)() == 10)
    local installed = {}
    for _, row in ipairs(expected) do
        local actual = assert(enchants[row.target]); installed[row.target] = actual
        assert(actual.template == originals[row.original] and actual.type == 3
            and actual.cost == 0 and actual.charge == 0 and actual.isAutocalc == false)
        assert(#actual.effects == #row.effects)
        for i, effect in ipairs(actual.effects) do
            local wanted = row.effects[i]
            assert(effect.id == (wanted.id or defs[wanted.key].id) and effect.range == 0
                and effect.area == 0 and effect.duration == 0)
            assert(effect.magnitudeMin == wanted.magnitude and effect.magnitudeMax == wanted.magnitude)
            assert(not effect.affectedAttribute and not effect.affectedSkill)
            for _, forbidden in ipairs({'reflect', 'fortifyskill', 'fortifyattribute', 'restorehealth',
                'restorefatigue', 'fireshield', 'feather', 'damagehealth'}) do
                assert(effect.id ~= forbidden, 'Unreviewed native payload: '..row.id..'/'..forbidden)
            end
        end
    end
    for id, original in pairs(originals) do
        assert(enchants[id] == original and equal(original, before[id]), id)
    end
    package.loaded['openmw.content'] = content
    package.loaded['scripts.Requiem.debug_log'] = {print=function() end, enabled=function() return false end}
    dofile('scripts/Requiem/pure_bonus_migration.lua').engineHandlers.onContentFilesLoaded()
    for id, record in pairs(installed) do
        assert(enchants[id] == record, 'Later migration changed private cuirass: '..id)
    end
    assert(enchants.foreign_cuirass_en == originals.foreign_cuirass_en
        and equal(enchants.foreign_cuirass_en, before.foreign_cuirass_en))
    visible, magic = enchants, templates
end
report('PASS: ten approved cuirasses use actual RU/EN LOAD and ten private constant Self ENCHs; zero use/charge, original/foreign rows and later migration isolation')

local records, sections = {}, {}
package.loaded['openmw.storage'] = {globalSection=function(name)
    sections[name] = sections[name] or {}
    return {get=function(_, key) return sections[name][key] end,
        getCopy=function(_, key) return copy(sections[name][key]) end}
end}
local function typeApi(kind)
    return {objectIsInstance=function(item)
        return item and records[item.recordId] and records[item.recordId].kind == kind end,
        record=function(item) return records[item.recordId] end, TYPE={}}
end
local Player, NPC, Creature = {}, {}, {}
Player.objectIsInstance = function(actor) return actor.type == Player end
NPC.objectIsInstance = function(actor) return actor.type == NPC or actor.type == Player end
Creature.objectIsInstance = function(actor) return actor.type == Creature end
Creature.record = function(actor) return actor.record end
local Actor = {objectIsInstance=function(actor) return actor.actor == true end,
    activeEffects=function(actor) return {getEffect=function(_, id) return {magnitude=actor.effects[id] or 0} end} end,
    activeSpells=function() return {} end, getEquipment=function(actor) return actor.equipment end}
local types = {Actor=Actor, Player=Player, NPC=NPC, Creature=Creature, Weapon=typeApi('weapon'),
    Armor=typeApi('armor'), Clothing=typeApi('clothing'), Book=typeApi('book'), Miscellaneous=typeApi('misc'), Item={}}
types.Weapon.TYPE = {MarksmanBow=9, MarksmanThrown=11, Arrow=12, Bolt=13}
types.Armor.TYPE = {Helmet=0, Cuirass=1, LPauldron=2, RPauldron=3, Greaves=4, Boots=5,
    LGauntlet=6, RGauntlet=7, Shield=8, LBracer=9, RBracer=10}
types.Clothing.TYPE = {Shoes=1, Belt=3, Robe=4, Ring=8, Amulet=9, LGlove=6, RGlove=5}
package.loaded['openmw.types'] = types
package.loaded['openmw.interfaces'] = {}
package.loaded['openmw.core'] = {magic={enchantments={records=visible}, effects={records=magic},
    ENCHANTMENT_TYPE={ConstantEffect=3, CastOnUse=2}, RANGE={Self=0, Touch=1, Target=2}}}
local rules = require('scripts.Requiem.enchanting_rules')
local function plan(id, profile, mutate)
    local record = {id=id, kind='armor', type=1, enchant=profile.enchantmentId, mwscript='', enchantCapacity=20}
    if mutate then mutate(record) end; records[id] = record
    return assert(rules.disenchantPlan({recordId=id, count=1, isValid=function() return true end}))
end
for _, row in ipairs(expected) do
    local p = profiles[row.id]
    local result = plan(row.id, p, function(record) record.mwscript = row.script or '' end)
    assert(result.allowed == (row.teaches ~= nil), row.id..': '..tostring(result.reason))
    if row.teaches then
        assert(#result.teaches == 1 and result.teaches[1] == row.teaches)
        assert(rules.effectCompatible(row.teaches, 'armor', {id=row.id, type=1}))
        assert(not plan(row.id, p, function(record) record.type = 0 end).allowed)
        assert(not plan(row.id, p, function(record) record.kind='clothing'; record.type=0 end).allowed)
        local original = visible[p.enchantmentId]
        for _, mutate in ipairs({function(record) record.type=2 end,
            function(record) record.effects[1].range=1 end, function(record) record.effects[1].duration=1 end,
            function(record) record.effects[1].area=1 end, function(record) record.effects[1].magnitudeMax=999 end,
            function(record) record.effects[2]=native('restorehealth', 1) end}) do
            visible[p.enchantmentId] = copy(original); mutate(visible[p.enchantmentId])
            assert(not plan(row.id, p).allowed, 'Malformed source learned: '..row.id)
        end
        visible[p.enchantmentId] = original
    end
    local generated = 'Generated:cuirass:'..row.id
    local cache = sections.RequiemSmithingUpgradeCache
    cache.variants = cache.variants or {}
    cache.variants[generated:lower()] = {originalRecordId=row.id, multiplier=1.05}
    assert(plan(generated, p).allowed == (row.teaches ~= nil), 'Temper lost source policy')
    assert(not plan('foreign:'..row.id, p).allowed, 'Borrowed private enchantment learned')
    assert(not plan('Generated:unregistered:'..row.id, p).allowed, 'Unregistered copy learned')
end
report('PASS: actual learning authenticates four ordinary Cuirass1 sources and registered tempers; six protected quest/artifact/script sources and copied/wrong subtype/tampered sources denied')

local pure = require('scripts.Requiem.pure_bonuses')
local combat = read('scripts/Requiem/combat.lua')
local armorEnv = {Actor=Actor, NPC=NPC, Creature=Creature, Armor=types.Armor, pure=pure,
    core={magic={EFFECT_TYPE={Shield='shield'}}}, baseCombat={getArmorRating=function(actor) return actor.effects.shield or 0 end},
    ARMOR_RATING_SLOTS={}, I={Combat={}}, DEBUG_LOGGING=false, mageArmorRuntime={getRating=function() return 0 end},
    require=function(name)
        if name == 'scripts.Requiem.mage_armor_state' then return {armored=function() return false end} end
        return require(name)
    end, DAMAGE_REDUCTION_PER_AR=balance.combat.armorRating.damageReductionPerAR,
    MAX_DAMAGE_REDUCTION=balance.characterSheet.caps.physicalDamageReductionPercent/100,
    MAX_ARMOR_PENETRATION=balance.characterSheet.caps.armorPenetrationPercent/100}
local armor = compile(between(combat, 'local function getArmorRating(actor', 'local function getRequiemDefenseDisplayStats')
    ..'\nreturn getArmorRating', armorEnv)
armorEnv.getArmorRating = armor
local defense = compile(between(combat, 'local function getRequiemDefenseDisplayStats', 'local function getAttackTypeName')
    ..'\nreturn getRequiemDefenseDisplayStats', armorEnv)
for _, kind in ipairs({Player, NPC, Creature}) do
    local actor = {actor=true, type=kind, recordId='cuirass_model_biped', record={isBiped=true}, effects={}, equipment={}}
    near(armor(actor), 0)
    for _, id in ipairs({'mountain spirit', 'indoril_almalexia_cuirass'}) do
        local effect = visible[profiles[id].enchantmentId].effects[1]
        actor.effects[effect.id] = effect.magnitudeMin
        near(armor(actor), 10)
        near(defense(actor).damageReductionPercent, 10*balance.combat.armorRating.damageReductionPerAR*100)
        actor.effects[effect.id] = 1000; near(defense(actor).damageReductionPercent, 80)
        actor.effects[effect.id] = nil; near(armor(actor), 0)
    end
end
report('PASS: actual Mountain/Hand Shield10 payloads add ordinary physical AR for Player/NPC/biped, retain shared physical80% cap and immediate removal')

-- Reuse the full derived-owner fixture. Only native effect/stat services are
-- substituted; resource ledgers, save/load, carry correction and cleanup are
-- the complete production attribute_effects.lua implementation.
package.loaded['scripts.Requiem.pure_bonuses'] = nil
package.loaded['scripts.Requiem.ward_actor_rules'] = nil
local resourcePrefix = assert(read('tools/test_daedra_normal_weapons.lua'):match('^(.-)\n%-%- Ordinary, quest/unique'))
local runResources = assert(loadstring(resourcePrefix..'\n'..[=[
local authored = ...
-- Pool/ledger assertions use zero elapsed time so natural Fatigue recovery
-- cannot obscure a capacity delta. Timed regeneration is exercised below.
local regularInterval = balance.derivedAttributes.updateIntervalSeconds
balance.derivedAttributes.updateIntervalSeconds = 0
local function tick(runtime) runtime.engineHandlers.onUpdate(0) end
Creature.record = function(actor) return {isBiped=actor.biped==true} end
Actor.activeSpells = function() return {} end
package.loaded['scripts.Requiem.pure_bonuses'] = nil
package.loaded['scripts.Requiem.ward_actor_rules'] = nil
local pure = require('scripts.Requiem.pure_bonuses')
local profiles = {}
for _, profile in ipairs(balance.enchantingMvp.cuirassPassives.profiles) do profiles[profile.recordId] = profile end
local function wear(actor, id, sign)
    for _, effect in ipairs(authored[profiles[id].enchantmentId].effects) do
        actor.values[effect.id] = (actor.values[effect.id] or 0) + effect.magnitudeMin*sign
    end
end
for _, kind in ipairs({Player, NPC, Creature}) do
    for _, case in ipairs({{'the_chiding_cuirass', 'fatigue', 25},
        {'dreugh_cuirass_ttrm', 'fatigue', 50}, {'ebony_cuirass_soscean', 'health', 50}}) do
        local actor, owner = fixture({id='cuirass_resource_fixture', kind='npc'}, kind)
        actor.biped = kind == Creature
        for _, stat in pairs(actor.resources) do stat.base=200; stat.modifier=11; stat.current=60 end
        tick(owner)
        local id, resource, bonus = unpack(case)
        wear(actor, id, 1); tick(owner)
        local stat = actor.resources[resource]
        near(stat.modifier, 11+bonus); near(stat.current, 60+bonus)
        for _=1, 5 do tick(owner) end
        stat.current = stat.current-17
        owner = install(actor, snapshot(owner.engineHandlers.onSave())); tick(owner)
        near(stat.modifier, 11+bonus); near(stat.current, 43+bonus)
        -- Preserve both an independent native modifier and pure equipment.
        stat.modifier=stat.modifier+9; stat.current=stat.current+9
        local key = resource == 'health' and 'maxHealth' or 'maxFatigue'
        local effectId = balance.pureBonuses.effects[key].id
        actor.values[effectId] = (actor.values[effectId] or 0)+20; tick(owner)
        near(stat.modifier, 40+bonus)
        wear(actor, id, -1); tick(owner)
        near(stat.modifier, 40); near(stat.current, 72)
        owner = install(actor, snapshot(owner.engineHandlers.onSave())); tick(owner)
        near(stat.modifier, 40); near(stat.current, 72)
        near(pure.get(actor)[key], 20)
    end
    local actor, owner = fixture({id='cuirass_carry_fixture', kind='npc'}, kind)
    actor.biped = kind == Creature; actor.values.Feather=7; actor.values.Burden=3; tick(owner)
    local feather, burden = actor.values.Feather or 0, actor.values.Burden or 0
    wear(actor, 'daedric_cuirass_htab', 1); tick(owner)
    near((actor.values.Feather or 0)-(actor.values.Burden or 0), feather-burden+50)
    local changes = #actor.changes
    owner = install(actor, snapshot(owner.engineHandlers.onSave())); tick(owner)
    assert(#actor.changes == changes, 'Current load doubled carry correction')
    wear(actor, 'daedric_cuirass_htab', -1); tick(owner)
    near(actor.values.Feather or 0, feather); near(actor.values.Burden or 0, burden)
end
balance.derivedAttributes.updateIntervalSeconds = regularInterval
report('PASS: actual25/50Fatigue,50Health and Carry50 payloads use complete Player/NPC/biped resource/carry owners; current-save/spent pools/no drift/removal preserve independent native/pure sources')
]=]))
print = report
assert(xpcall(function() runResources(visible) end, debug.traceback))
print = report

-- Exercise percentage regeneration using the full Health and attribute owners,
-- including the native natural-Fatigue baseline correction and current saves.
package.loaded['scripts.Requiem.pure_bonuses'] = nil
package.loaded['scripts.Requiem.ward_actor_rules'] = nil
local regenPrefix = assert(read('tools/test_regeneration_penalties.lua'):match('^(.-)\n%-%- No resource threshold'))
local runRegen = assert(loadstring(regenPrefix..'\n'..[=[
local authored = ...
Creature.record = function(actor) return {isBiped=actor.biped==true} end
local profiles = {}
for _, profile in ipairs(balance.enchantingMvp.cuirassPassives.profiles) do profiles[profile.recordId] = profile end
local function wear(actor, id)
    actor.magnitudes = {}
    if id then for _, effect in ipairs(authored[profiles[id].enchantmentId].effects) do
        actor.magnitudes[effect.id] = effect.magnitudeMin
    end end
end
for _, kind in ipairs({Player, NPC, Creature}) do
    for _, id in ipairs({'merisan_cuirass', 'erur_dan_cuirass_unique'}) do
        local actor = fixture(kind); actor.biped=kind==Creature
        -- Creature anatomy must be known before its gated local owner is loaded.
        install(actor)
        wear(actor); local fatigueBase=fatigueDetail(actor).fatiguePercentPerSecond
        for _, rest in ipairs({1, 2}) do
            actor.restMultiplier=rest; actor.resources.health.current=50; actor.resources.fatigue.current=50
            wear(actor, id)
            local fatigue = fatigueDetail(actor)
            near(pure.get(actor).fatigueRegenerationPercent, 25)
            local multiplier = kind==Player and rest or 1
            near(fatigue.resourceMultiplier, multiplier)
            near(fatigue.fatiguePercentPerSecond-fatigueBase*multiplier,
                fatigue.fatigueBasePercentPerSecond*.25*multiplier)
            local health = actor.healthOwner.interface.getBreakdown()
            near(health.finalPercentPerSecond, id=='erur_dan_cuirass_unique' and .1 or 0)
            actor.healthOwner.engineHandlers.onUpdate(1)
            near(actor.resources.health.current, id=='erur_dan_cuirass_unique' and 50.2 or 50)
            tickFatigue(actor, 1, 7)
            local restored = kind==Creature and nativeRate(actor)*1.25 or fatigue.fatiguePointsPerSecond
            near(actor.resources.fatigue.current, 57+restored)
            local hp, fp = actor.resources.health.current, actor.resources.fatigue.current
            install(actor, copy(actor.attributesOwner.engineHandlers.onSave()))
            near(actor.resources.health.current, hp); near(actor.resources.fatigue.current, fp)
            wear(actor)
            actor.healthOwner.engineHandlers.onUpdate(1); near(actor.resources.health.current, hp)
            local normal = kind==Creature and nativeRate(actor) or fatigueDetail(actor).fatiguePointsPerSecond
            tickFatigue(actor, 1); near(actor.resources.fatigue.current, fp+normal)
        end
    end
end
report('PASS: actual Merisan/Erur25%Fatigue regen and Erur0.1%maxHealth/s use Player/NPC/biped owners; rest-independent Health, existing Fatigue/rest/flat-restore separation, removal/current-load preserved')
]=]))
assert(xpcall(function() runRegen(visible) end, debug.traceback))
print = report
