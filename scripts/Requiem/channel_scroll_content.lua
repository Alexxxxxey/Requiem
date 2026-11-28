---@omw-context load
-- Requiem-owned CastOnce selectors. Existing channel/release executors apply
-- gameplay effects only after the controller commits one scroll.
local core = require('openmw.core')
local content = require('openmw.content')
local balance = require('scripts.Requiem.balance_config')
local rules = require('scripts.Requiem.channel_scroll_rules')
local iconArt = require('scripts.Requiem.magic_icon_catalog')
local compat = require('scripts.Requiem.consumable_compat')
local L = core.l10n('Requiem')

local function register()
    local cfg = balance.channelScrolls or {}
    if cfg.enabled ~= true then return end
    local economy = cfg.economy
    assert(type(economy) == 'table' and type(economy.values) == 'table'
        and type(economy.nativeValues) == 'table',
        '[Requiem:ChannelScroll] missing scroll economy')
    local weight = economy.weight
    assert(type(weight) == 'number' and weight > 0 and weight < math.huge,
        '[Requiem:ChannelScroll] invalid scroll weight')
    local canonicalKeys = {}
    for _, key in ipairs(cfg.catalog or {}) do canonicalKeys[cfg[key].recordId] = key end
    local function checkedValue(value, id)
        assert(type(value) == 'number' and value > 0 and value < math.huge and value % 1 == 0,
            '[Requiem:ChannelScroll] invalid scroll value '..id)
        return value
    end
    local templates = {}
    local fallbackBook
    for _,def in ipairs(rules.recordDefinitions())do
        if not compat.skip(def.templateBookId,'scroll')then
            fallbackBook=content.books.records[def.templateBookId]
            if fallbackBook then break end
        end
    end
    -- Preflight every source before overriding any BOOK. All templates remain
    -- immutable snapshots even when another definition replaces their old ID.
    for _, def in ipairs(rules.recordDefinitions()) do
        if not compat.skip(def.recordId,'scroll')then
        local book = content.books.records[def.templateBookId]
        if compat.skip(def.templateBookId,'scroll')then book=fallbackBook end
        local effect = content.magicEffects.records[def.nativeEffectId]
        assert(book, '[Requiem:ChannelScroll] missing Morrowind scroll template '..def.templateBookId)
        assert(effect, '[Requiem:ChannelScroll] missing native effect template '..def.nativeEffectId)
        local armorEffect
        if def.armorSpellId then
            local pure = ((balance.pureBonuses or {}).effects or {}).mageArmorScroll
            armorEffect = pure and content.magicEffects.records[pure.id]
            assert(armorEffect, '[Requiem:ChannelScroll] missing fixed Mage Armor effect')
            assert(content.spells.TYPE.Spell ~= nil,
                '[Requiem:ChannelScroll] missing native Spell type')
            assert(type(def.armorRating) == 'number' and def.armorRating > 0
                and def.armorRating < math.huge
                and type(def.armorDuration) == 'number' and def.armorDuration > 0
                and def.armorDuration < math.huge,
                '[Requiem:ChannelScroll] invalid fixed Mage Armor values '..def.recordId)
        end
        local lifetimeEffect
        if def.lifetimeSpellId then
            assert(rules.illusionDefinition(def.spellId, {kind='scroll',recordId=def.recordId}, 'self'),
                '[Requiem:ChannelScroll] invalid timed Illusion source')
            lifetimeEffect = content.magicEffects.records[def.lifetimeEffectId]
            assert(lifetimeEffect and lifetimeEffect.hasDuration == true
                and lifetimeEffect.hasMagnitude == true,
                '[Requiem:ChannelScroll] missing inert Illusion lifetime effect')
            assert(content.spells.TYPE.Spell ~= nil and def.durationSeconds % 1 == 0,
                '[Requiem:ChannelScroll] invalid timed Illusion lifetime')
        end
        local params = rules.descriptionParams(def)
        -- Freeze the original localized name before any BOOK is overridden.
        -- Only explicit semantic mismatches receive a Requiem-owned name.
        local name = def.originalRecordId
            and (def.originalNameKey and L(def.originalNameKey) or book.name)
            or L(def.nameKey)
        assert(type(name) == 'string' and name ~= '',
            '[Requiem:ChannelScroll] missing scroll name '..def.recordId)
        local priceKey = def.replacementKey or canonicalKeys[def.recordId]
        local value = checkedValue(economy.values[priceKey], def.recordId)
        -- Generated from the same central profile: ordinary parchment behind
        -- its colored spell glyph, including rankless fixed Mage Armor art.
        local icon = iconArt.scrolls[def.recordId]
        assert(type(icon) == 'string' and icon ~= '' and not icon:find('/neutral/', 1, true),
            '[Requiem:ChannelScroll] missing colored scroll artwork '..def.recordId)
        templates[#templates + 1] = {def = def, book = book, effect = effect, armorEffect = armorEffect,
            params = params, lifetimeEffect = lifetimeEffect, name = name, value = value, icon = icon}
        end
    end
    -- The four native movement scrolls keep their casting and document data;
    -- only inventory art and economy are overridden. Freeze before any writes.
    local nativeTemplates = {}
    for _, id in ipairs({'sc_divineintervention', 'sc_almsiviintervention', 'sc_mark', 'sc_leaguestep'}) do
        if not compat.skip(id,'scroll')then
        local book = content.books.records[id]
        assert(book, '[Requiem:ChannelScroll] missing native scroll template '..id)
        local icon = iconArt.scrolls[id]
        assert(type(icon) == 'string' and icon ~= '' and not icon:find('/neutral/', 1, true),
            '[Requiem:ChannelScroll] missing colored native scroll artwork '..id)
        nativeTemplates[#nativeTemplates + 1] = {
            id = id, book = book, value = checkedValue(economy.nativeValues[id], id), icon = icon,
        }
        end
    end
    for _, template in ipairs(templates) do
        local def = template.def
        local onTarget = def.markerOnTarget == true
        content.magicEffects.records[def.markerEffectId] = {
            template = template.effect,
            name = L(def.effectNameKey), description = L(def.descriptionKey, template.params),
            school = def.school or 'alteration', baseCost = 0, harmful = false,
            hasDuration = false, hasMagnitude = false, hasAttribute = false, hasSkill = false,
            isAppliedOnce = true, nonRecastable = false, casterLinked = false,
            onSelf = not onTarget, onTouch = false, onTarget = onTarget,
            allowsSpellmaking = false, allowsEnchanting = false,
        }
        content.enchantments.records[def.enchantmentId] = {
            type = content.enchantments.TYPE.CastOnce, cost = 0, charge = 0,
            isAutocalc = false,
            effects = {{id = def.markerEffectId,
                range = onTarget and content.RANGE.Target or content.RANGE.Self, duration = 0}},
        }
        if def.restorationKind=='panacea' then
            -- Private inert casting identity; the existing beneficial receiver
            -- applies the three authenticated ordinary cure spells to the target.
            content.spells.records[def.spellId]={name=template.name,type=content.spells.TYPE.Spell,
                cost=0,starterSpellFlag=false,isAutocalc=false,alwaysSucceedFlag=true,
                effects={{id=def.markerEffectId,range=content.RANGE.Target,duration=0}}}
        end
        if template.armorEffect then
            -- Runtime casts this private fixed payload after the exact-copy
            -- receipt. The BOOK enchantment remains an inert selector.
            content.spells.records[def.armorSpellId] = {
                name = template.name, type = content.spells.TYPE.Spell,
                cost = 0, starterSpellFlag = false, isAutocalc = false,
                alwaysSucceedFlag = true,
                effects = {{id = balance.pureBonuses.effects.mageArmorScroll.id,
                    range = content.RANGE.Self, area = 0, duration = def.armorDuration,
                    magnitudeMin = def.armorRating, magnitudeMax = def.armorRating}},
            }
        end
        if template.lifetimeEffect then
            -- Finite paid concealment uses the ordinary custom lifetime marker.
            -- The private record contains no built-in Invisibility/Chameleon.
            content.spells.records[def.lifetimeSpellId] = {
                name = template.name, type = content.spells.TYPE.Spell,
                cost = 0, starterSpellFlag = false, isAutocalc = false,
                alwaysSucceedFlag = true,
                effects = {{id = def.lifetimeEffectId, range = content.RANGE.Self,
                    area = 0, duration = def.durationSeconds, magnitudeMin = 1, magnitudeMax = 1}},
            }
        end
        -- A catalog entry may intentionally retain its original BOOK ID
        -- (Icarian Flight), so placed copies reuse the same owned selector.
        content.books.records[def.recordId] = compat.apply(def.recordId,'scroll',content.books.records[def.recordId],{
            template = template.book, name = template.name, text = L(def.descriptionKey, template.params),
            enchant = def.enchantmentId, isScroll = true, mwscript = '',
            value = template.value, weight = weight, icon = template.icon,
        })
    end
    for _, template in ipairs(nativeTemplates) do
        content.books.records[template.id] = compat.apply(template.id,'scroll',content.books.records[template.id],{
            template = template.book, value = template.value, weight = weight, icon = template.icon,
        })
    end
end

return {engineHandlers = {onContentFilesLoaded = register}}
