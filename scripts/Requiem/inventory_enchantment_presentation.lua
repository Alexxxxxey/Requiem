-- Equipment-only presentation through Inventory Extender's public API.
-- The caller may supply an authenticated logical payload for an inert selector,
-- or skip its effect list when a complete authored paragraph is already shown.
local core = require('openmw.core')
local I = require('openmw.interfaces')
local ui = require('openmw.ui')
local util = require('openmw.util')
local types = require('openmw.types')
local displayEffects = require('scripts.Requiem.equipment_display_effects')
local L = core.l10n('Requiem')
local M = {}
local ownedGroups = setmetatable({}, { __mode = 'k' })
local presentation

local function presentationMetadata()
    if presentation then return presentation end
    presentation={known={},pure={}}
    local balance=require('scripts.Requiem.balance_config')
    presentation.skooma=balance.alchemyMvp.skooma
    for key,def in pairs(balance.pureBonuses.effects)do
        presentation.known[def.id]=true
        presentation.pure[def.id]={key=key,unit=def.unit}
    end
    for _,entry in pairs(require('scripts.Requiem.enchantment_catalog').entries)do
        for _,id in ipairs(entry.aliases or{})do presentation.known[id]=true end
    end
    for _,id in pairs(core.magic.EFFECT_TYPE or{})do
        if type(id)=='string'then presentation.known[id:lower()]=true end
    end
    for _,profile in ipairs(balance.enchantingMvp.remainingMeleeOnStrike.profiles)do
        for _,effect in ipairs(profile.effects)do presentation.known[effect.id]=true end
    end
    presentation.auraRadius=balance.destructionCloaks.radiusFeet
    return presentation
end

-- A one-second damage/absorb row is the native contact transfer window, not a
-- temporary stat loan. Other effects retain their real duration, including 1s.
local contactTransfers={firedamage=true,frostdamage=true,shockdamage=true,
    damagehealth=true,damagemagicka=true,damagefatigue=true,
    absorbhealth=true,absorbmagicka=true,absorbfatigue=true}
local nativePercent={chameleon=true,blind=true,sanctuary=true,reflect=true,
    spellabsorption=true,resistfire=true,resistfrost=true,resistshock=true,
    resistmagicka=true,resistpoison=true,resistparalysis=true,resistnormalweapons=true,
    resistcommondisease=true,resistblightdisease=true,resistcorprusdisease=true,
    weaknesstofire=true,weaknesstofrost=true,weaknesstoshock=true,
    weaknesstomagicka=true,weaknesstopoison=true,weaknesstonormalweapons=true,
    weaknesstocommondisease=true,weaknesstoblightdisease=true,weaknesstocorprusdisease=true}
local magnitudeFree={soultrap=true,silence=true,waterbreathing=true,waterwalking=true,
    curecommondisease=true,cureblightdisease=true,curepoison=true,cureparalyzation=true,
    curecorprusdisease=true,removecurse=true,almsiviintervention=true,divineintervention=true,
    mark=true,recall=true}

local function trim(value)
    return type(value) == 'string' and value:match('^%s*(.-)%s*$') or ''
end

local function effectRecord(id)
    local record = core.magic.effects.records[id]
    if record then return record end
    local spells = I.MagicWindow and I.MagicWindow.Spells
    if spells and type(spells.getCustomEffect) == 'function' then
        local ok, custom = pcall(spells.getCustomEffect, id)
        if ok then return custom end
    end
end

local function number(value)
    value = tonumber(value)
    if not value then return '' end
    if value == math.floor(value) then return tostring(math.floor(value)) end
    return tostring(value)
end

-- Unknown third-party effects retain IE's public formatter and description;
-- preserve their values even if the helper cannot recognize the record.
local function fallbackSummary(effect, constant, record)
    local parts = { trim(record and record.name) }
    if parts[1] == '' then parts[1] = tostring(effect.id or '?') end
    local field = effect.affectedAttribute and 'Attribute' or effect.affectedSkill and 'Skill'
    local target = effect.affectedAttribute or effect.affectedSkill
    local stat = field and core.stats and core.stats[field]
        and core.stats[field].records[target]
    if target then parts[#parts + 1] = stat and stat.name or tostring(target) end
    if (not record or record.hasMagnitude ~= false)
        and (effect.magnitudeMin ~= nil or effect.magnitudeMax ~= nil) then
        local low = effect.magnitudeMin or effect.magnitudeMax
        local high = effect.magnitudeMax or low
        local amount = number(low)
        if high ~= low then amount = amount .. '–' .. number(high) end
        parts[#parts + 1] = L('ChargenEffectMagnitude') .. ': ' .. amount
    end
    if not constant and (tonumber(effect.duration) or 0) > 0
        and (not record or record.hasDuration ~= false) then
        parts[#parts + 1] = L('ChargenEffectDuration') .. ': '
            .. number(effect.duration) .. ' ' .. L('ChargenEffectSeconds')
    end
    if (tonumber(effect.area) or 0) > 0 then
        parts[#parts + 1] = L('ChargenEffectArea') .. ': ' .. number(effect.area)
    end
    local ranges = core.magic.RANGE or {}
    if not constant and effect.range ~= nil then
        local range = effect.range == ranges.Self and 'Self'
            or effect.range == ranges.Touch and 'Touch'
            or effect.range == ranges.Target and 'Target'
        if range then parts[#parts + 1] = L('ChargenEffectRange' .. range) end
    end
    return table.concat(parts, '; ')
end

local function conciseSummary(effect,constant,record,context)
    local meta=presentationMetadata()
    local id=tostring(effect.id):lower()
    -- The inert carrier's magnitude is not the bottle's gameplay payload.
    -- Describe the same configured bonuses and withdrawal as its existing owner.
    if id==meta.skooma.effectId then
        local params=require('scripts.Requiem.skooma_rules').descriptionParams()
        params.lethargyPenalty=meta.skooma.lethargyPenaltyPercent
        params.khajiitPenalty=meta.skooma.khajiitPenaltyPercent
        return L('SkoomaInventoryDescription',params)
    end
    if not meta.known[id]and id:sub(1,8)~='requiem_'then return nil end
    local pure=meta.pure[id]
    local name=trim(record and record.name)
    if name==''then name=tostring(effect.id)end
    local target=effect.affectedAttribute or effect.affectedSkill
    if target then
        local field=effect.affectedAttribute and 'Attribute' or 'Skill'
        local stat=core.stats and core.stats[field]and core.stats[field].records[target]
        name=name..' ('..tostring(stat and stat.name or target)..')'
    end
    local low=effect.magnitudeMin or effect.magnitudeMax
    local high=effect.magnitudeMax or low
    local amount=number(low)
    if high~=low then amount=amount..'–'..number(high)end
    if constant and pure then
        local special={lightArmorPerPiece='EquipmentEnchantLightArmorPiece',
            mediumArmorPerPiece='EquipmentEnchantMediumArmorPiece',
            heavyArmorPerPiece='EquipmentEnchantHeavyArmorPiece',
            unarmoredArmor='EquipmentEnchantUnarmored',
            guardHealthAbsorb='EquipmentEnchantGuardHealthAbsorb'}
        if special[pure.key]then return L(special[pure.key],{value=amount})end
        if pure.key=='vampiricAura'or pure.key=='poisonAura'then
            return L(pure.key=='vampiricAura'and 'EquipmentEnchantVampiricAura'or 'EquipmentEnchantPoisonAura',
                {value=amount,radius=meta.auraRadius})
        end
    end
    local magnitude=low~=nil and not magnitudeFree[id]and (not record or record.hasMagnitude~=false)
    if magnitude then
        if pure and pure.unit=='percent'or nativePercent[id]then amount=amount..'%'end
        if pure and (pure.key=='guardHealing'or pure.key=='guardFatigueRestore')then
            amount=L('EquipmentEnchantRate',{value=amount})
        end
        name=L('EquipmentEnchantMagnitude',{effect=name,value=amount})
    end
    local duration=tonumber(effect.duration)or 0
    local transfer=contactTransfers[id]and context and context.onHit
    local showDuration=not constant and duration>0 and (not record or record.hasDuration~=false)
        and not (transfer and duration<=1)
    if showDuration then
        if transfer and magnitude then name=L('EquipmentEnchantRate',{value=name})end
        name=L('EquipmentEnchantDuration',{effect=name,duration=number(duration)})
    end
    if (tonumber(effect.area)or 0)>0 then
        name=L('EquipmentEnchantArea',{effect=name,area=number(effect.area)})
    end
    if context and context.onHit and effect.range==(core.magic.RANGE or{}).Self then
        name=L('EquipmentEnchantOnSelf',{effect=name})
    end
    return name
end

local function effectText(effect, constant, suppliedSummary,context)
    if not effect or effect.id == nil then return nil end
    if displayEffects.isDisplayEffect(effect) then return nil end
    local record = effectRecord(effect.id)
    local concise=conciseSummary(effect,constant,record,context)
    if concise then return concise end
    local summary = trim(suppliedSummary)
    local helpers = I.InventoryExtender and I.InventoryExtender.Helpers
    if summary == '' and helpers and type(helpers.createSpellEffectString) == 'function' then
        local ok, text = pcall(helpers.createSpellEffectString, effect, constant == true)
        if ok then summary = trim(text) end
    end
    if summary == '' then summary = fallbackSummary(effect, constant, record) end
    local description = trim(record and record.description)
    if description ~= '' and not summary:find(description, 1, true) then
        return summary .. '\n' .. description
    end
    return summary
end

function M.effectText(effect, constant,context)
    return effectText(effect, constant,nil,context)
end

local function effectRow(name, effect, constant, summary,context)
    local base = I.InventoryExtender and I.InventoryExtender.Templates
        and I.InventoryExtender.Templates.BASE
    if not base or not base.textParagraph then return nil end
    local text = effectText(effect, constant, summary,context)
    if not text or text == '' then return nil end
    return {
        name = name,
        template = base.textParagraph,
        props = { text = text, size = util.vector2(320, 0), autoSize = true },
    }
end

function M.effectRow(name, effect, constant,context)
    return effectRow(name, effect, constant,nil,context)
end

local function equipment(item)
    if not item then return false end
    for _, kind in ipairs({ types.Weapon, types.Armor, types.Clothing }) do
        if kind and kind.objectIsInstance(item) then return true end
    end
    return false
end

local function innerContent(layout)
    local ok, inner = pcall(function()
        return layout.content.padding.content.tooltip.content
    end)
    if ok then return inner end
end

local function asLayout(row)
    return row and (row.layout or row)
end

-- Full authored equipment paragraphs replace the native selector list in both
-- menu adapters. This deliberately leaves charge, cost and other rows intact.
function M.stripNativeEffects(layout)
    local inner = innerContent(layout)
    if not inner then return layout end
    local kept, changed = {}, false
    for _, child in ipairs(inner) do
        local row = asLayout(child)
        if row and row.name == 'effects' then changed = true
        else kept[#kept + 1] = child end
    end
    if changed then layout.content.padding.content.tooltip.content = ui.content(kept) end
    return layout
end

local function zeroChargeProjectile(item)
    local weapon = types.Weapon
    if not weapon.TYPE or type(weapon.record) ~= 'function' then return false end
    local ok, record = pcall(weapon.record, item)
    if not ok or not record or record.type == nil then return false end
    if record.type ~= weapon.TYPE.Arrow and record.type ~= weapon.TYPE.Bolt
        and record.type ~= weapon.TYPE.MarksmanThrown then return false end
    if not record.enchant or record.enchant == '' then return false end
    local enchantments = core.magic.enchantments
    local enchantment = enchantments and enchantments.records[record.enchant]
    -- An autocalculated external pool can be positive despite a stored zero.
    return not not (enchantment and not enchantment.isAutocalc
        and not enchantment.autocalcFlag and tonumber(enchantment.charge) == 0)
end

local authoredDescriptions = {
    requiemStaffDescription = true,
    requiemMeleeDescription = true,
    requiemBowDescription = true,
    requiemChannelScroll = true,
}

local function hasAuthoredDescription(inner)
    for _, child in ipairs(inner) do
        local row = asLayout(child)
        if row and authoredDescriptions[row.name] and row.props
            and trim(row.props.text) ~= '' then return true end
    end
    return false
end

local function constantEnchantment(item)
    local itemType = item.type
    if not itemType then
        for _, kind in ipairs({ types.Weapon, types.Armor, types.Clothing }) do
            if kind and kind.objectIsInstance(item) then itemType = kind; break end
        end
    end
    if not itemType or type(itemType.record) ~= 'function' then return false end
    local ok, record = pcall(itemType.record, item)
    local enchantments = core.magic.enchantments
    local enchantment = ok and record and record.enchant and record.enchant ~= ''
        and enchantments and enchantments.records[record.enchant]
    return not not (enchantment and core.magic.ENCHANTMENT_TYPE
        and enchantment.type == core.magic.ENCHANTMENT_TYPE.ConstantEffect)
end

local function nativeContact(item)
    if not types.Weapon.objectIsInstance(item)or type(types.Weapon.record)~='function'then return false end
    local ok,record=pcall(types.Weapon.record,item)
    local enchant=ok and record and record.enchant and core.magic.enchantments
        and core.magic.enchantments.records[record.enchant]
    local strike=core.magic.ENCHANTMENT_TYPE and core.magic.ENCHANTMENT_TYPE.CastOnStrike
    return enchant and strike~=nil and enchant.type==strike or false
end

local hiddenSummaryRows = {
    castType = true, castCost = true, cost = true,
    enchantCapacity = true, requiemStaffCapacity = true,
    requiemMeleeCastType = true, requiemStaffCharge = true,
    requiemStaffBaseCharge = true, requiemBowChargeCost = true,
    requiemMeleeChargeCost = true, requiemHybridChargeCost = true,
}

local function verticalSpacer(row)
    local size = row and row.props and row.props.size
    return row and not row.name and not row.content and not row.template
        and size and size.x == 0 and size.y > 0
end

local function compactFooter(layout)
    local inner = innerContent(layout)
    if not inner then return layout end
    local kept, footer = {}, {}
    for _, child in ipairs(inner) do
        local row = asLayout(child)
        local name = row and row.name
        if name == 'weightValue' or name == 'weight' or name == 'value' then
            footer[#footer + 1] = child
        elseif not hiddenSummaryRows[name] then
            if not verticalSpacer(row) or (#kept > 0 and not verticalSpacer(asLayout(kept[#kept]))) then
                kept[#kept + 1] = child
            end
        end
    end
    while #kept > 0 and verticalSpacer(asLayout(kept[#kept])) do kept[#kept] = nil end
    for _, child in ipairs(footer) do kept[#kept + 1] = child end
    -- Avoid replacing otherwise untouched content (optional integrations can
    -- depend on the identity of their rows and a no-op tooltip).
    local changed = #kept ~= #inner
    for index, child in ipairs(kept) do
        if inner[index] ~= child then changed = true; break end
    end
    if changed then layout.content.padding.content.tooltip.content = ui.content(kept) end
    return layout
end

-- options.effects: exact real payload supplied by its existing source owner.
-- options.constant: suppress timed wording for a supplied constant payload.
-- options.skipEffects: caller has already added a complete authored description.
-- Without explicit options, existing complete Requiem paragraphs take priority.
local function modifyEffects(item, layout, options)
    local inner = innerContent(layout)
    if not inner then return layout end
    if not equipment(item) then return layout end
    -- Hide weapon/armor durability; consumed zero-charge projectiles also have
    -- no pool to show. Filter before optional effect descriptions/IE helpers.
    local isWeapon = types.Weapon.objectIsInstance(item)
    if isWeapon or types.Armor.objectIsInstance(item) then
        local hideCharge = isWeapon and zeroChargeProjectile(item)
        local kept, changed = {}, false
        for _, child in ipairs(inner) do
            local row = asLayout(child)
            if row and (row.name == 'condition' or (hideCharge and row.name == 'charge')) then changed = true
            else kept[#kept + 1] = child end
        end
        if changed then
            inner = ui.content(kept)
            layout.content.padding.content.tooltip.content = inner
        end
    end
    options = options or {}
    local skipEffects = options.skipEffects
    if skipEffects == nil and options.effects == nil then
        skipEffects = hasAuthoredDescription(inner)
    end
    local constant = options.constant
    if constant == nil then constant = constantEnchantment(item) end
    local context={onHit=options.onHit==true or nativeContact(item)}
    local rows, strippedSummary = {}, false
    if not skipEffects then
        if options.effects ~= nil then
            for index, effect in ipairs(options.effects) do
                if displayEffects.isDisplayEffect(effect) then strippedSummary = true
                else
                    local row = effectRow('requiemEnchantmentEffect' .. index, effect, constant,nil,context)
                    if not row then return layout end
                    rows[#rows + 1] = row
                end
            end
        else
            local helpers = I.InventoryExtender and I.InventoryExtender.Helpers
            if not helpers or type(helpers.getTooltipMagicEffectEntries) ~= 'function' then return layout end
            local ok, entries = pcall(helpers.getTooltipMagicEffectEntries, item)
            if not ok or not entries then return layout end
            for index, entry in ipairs(entries) do
                if entry.visible ~= false then
                    if displayEffects.isDisplayEffect(entry.effect) then strippedSummary = true
                    else
                        local row = effectRow('requiemEnchantmentEffect' .. index, entry.effect,
                            constant, entry.text,context)
                        if not row then return layout end
                        rows[#rows + 1] = row
                    end
                end
            end
        end
    end
    local replacement
    if #rows > 0 then
        replacement = {
            name = 'effects',
            type = ui.TYPE.Flex,
            props = { arrange = ui.ALIGNMENT.Start },
            content = ui.content(rows),
        }
        ownedGroups[replacement] = true
    end
    local rebuilt, inserted, changed = {}, false, false
    for _, child in ipairs(inner) do
        local row = asLayout(child)
        if row and row.name == 'effects'
            and (replacement or skipEffects or strippedSummary or ownedGroups[row]) then
            changed = true
            if replacement and not inserted then
                rebuilt[#rebuilt + 1] = replacement
                inserted = true
            end
        else
            rebuilt[#rebuilt + 1] = child
        end
    end
    if replacement and not inserted then
        rebuilt[#rebuilt + 1] = replacement
        changed = true
    end
    if changed then layout.content.padding.content.tooltip.content = ui.content(rebuilt) end
    return layout
end

function M.modify(item, layout, options)
    local result = modifyEffects(item, layout, options)
    result = require('scripts.Requiem.inventory_compact_stats').modify(item, result)
    result = require('scripts.Requiem.inventory_charge_preview').modify(item, result,
        options and options.chargeQuote)
    return compactFooter(result)
end

return M
