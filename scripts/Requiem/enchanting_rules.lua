-- Morrowind Requiem v0.96z81m
-- Shared enchanting eligibility / soul / power rules used by PLAYER preview and
-- GLOBAL authoritative transactions. All tuning lives in balance_config.lua.

local core = require('openmw.core')
local types = require('openmw.types')

local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.enchantment_catalog')
local staffs = require('scripts.Requiem.staff_enchanting')
local activeItems = require('scripts.Requiem.active_item_enchanting')
local profiles = require('scripts.Requiem.staff_profiles')
local itemOverrides = require('scripts.Requiem.enchanting_item_overrides')
local itemCapacity = require('scripts.Requiem.equipment_enchantment_capacity')
local clothingCategories = require('scripts.Requiem.clothing_categories')

local M = {}
local Weapon, Armor, Clothing = types.Weapon, types.Armor, types.Clothing
local Miscellaneous, Creature, Item = types.Miscellaneous, types.Creature, types.Item
local cfg = ((balance.enchantingMvp or {}).creation or {})
local apparelPolicy = assert(balance.enchantingMvp.apparelSlots)

local function lower(v) return string.lower(tostring(v or '')) end

function M.recordAndKind(item)
    if not item or not item:isValid() then return nil, nil end
    local defs = {
        { t=Weapon, kind='weapon' },
        { t=Armor, kind='armor' },
        { t=Clothing, kind='clothing' },
        { t=types.Book, kind='book' },
    }
    for _, def in ipairs(defs) do
        local okInstance, yes = pcall(def.t.objectIsInstance, item)
        if okInstance and yes then
            local ok, rec = pcall(def.t.record, item)
            if ok and rec then return rec, def.kind=='weapon' and staffs.isStaff(rec,item) and 'staff' or def.kind end
        end
    end
    return nil, nil
end

local function allowedWeaponType(t)
    return t ~= Weapon.TYPE.Arrow
        and t ~= Weapon.TYPE.Bolt
        and t ~= Weapon.TYPE.MarksmanThrown
end

-- Public OpenMW subtype names, never numeric values or item names. Robes are
-- one recipient with the union of the body and legs permissions, not two items.
local apparelRecipients = {
    {kind='armor',typeName='Helmet',slots={'head'}},
    {kind='armor',typeName='Cuirass',slots={'body'}},
    {kind='armor',typeName='Greaves',slots={'legs'}},
    {kind='armor',typeName='Boots',slots={'feet'}},
    {kind='armor',typeName='LGauntlet',slots={'hands'}},
    {kind='armor',typeName='RGauntlet',slots={'hands'}},
    {kind='armor',typeName='LBracer',slots={'hands'}},
    {kind='armor',typeName='RBracer',slots={'hands'}},
    {kind='armor',typeName='Shield',slots={'shield'}},
    {kind='clothing',typeName='Belt',slots={'belt'}},
    {kind='clothing',typeName='Robe',slots={'body','legs'}},
    {kind='clothing',typeName='Shoes',slots={'feet'}},
    {kind='clothing',typeName='LGlove',slots={'hands'}},
    {kind='clothing',typeName='RGlove',slots={'hands'}},
    {kind='clothing',typeName='Ring',slots={'ring'}},
    {kind='clothing',typeName='Amulet',slots={'amulet'}},
}

local function subtypeMatches(recipient,kind,rec)
    local api=kind=='armor' and Armor or Clothing
    local subtype=(api.TYPE or {})[recipient.typeName]
    return recipient.kind==kind and subtype~=nil and rec.type~=nil and rec.type==subtype
end

local function allowsRecipient(effectKey,recipient)
    if apparelPolicy.clothingOnly[effectKey] and recipient.kind~='clothing' then return false end
    for _,slot in ipairs(apparelPolicy.byEffect[effectKey] or {}) do
        for _,covered in ipairs(recipient.slots) do if covered==slot then return true end end
    end
    return false
end

local function allowedClothingType(t)
    if t==nil then return false end
    for _,recipient in ipairs(apparelRecipients) do
        if recipient.kind=='clothing' and subtypeMatches(recipient,'clothing',{type=t}) then return true end
    end
    return false
end

-- Presentation reads the exact same matrix as preview and GLOBAL validation.
-- Authored-source exceptions are deliberately not consulted here or below.
function M.compatibleApparelSlots(effectKey)
    local allowed,out={},{}
    for _,slot in ipairs(apparelPolicy.byEffect[effectKey] or {}) do allowed[slot]=true end
    for _,slot in ipairs(apparelPolicy.slots) do if allowed[slot.key] then out[#out+1]=slot end end
    return out,apparelPolicy.clothingOnly[effectKey]==true
end

local function isPauldron(rec,kind)
    local slots=Armor.TYPE or {}
    return kind=='armor' and rec and
        ((slots.LPauldron~=nil and rec.type==slots.LPauldron)
        or (slots.RPauldron~=nil and rec.type==slots.RPauldron))
end

-- Translate only the native-format subtype distinctions needed by the pure
-- assignment owner. The runtime API may expose different enum values; actual
-- eligibility/slot matching above always uses the named public API enum.
local capacitySubtypeNames={
    weapon={{'ShortBladeOneHand',0},{'LongBladeOneHand',1},{'LongBladeTwoHand',2},
        {'BluntOneHand',3},{'BluntTwoClose',4},{'BluntTwoWide',5},{'SpearTwoWide',6},
        {'AxeOneHand',7},{'AxeTwoHand',8},{'MarksmanBow',9},{'MarksmanCrossbow',10},
        {'MarksmanThrown',11},{'Arrow',12},{'Bolt',13}},
    armor={{'Helmet',0},{'Cuirass',1},{'LPauldron',2},{'RPauldron',3},{'Greaves',4},
        {'Boots',5},{'LGauntlet',6},{'RGauntlet',7},{'Shield',8},{'LBracer',9},{'RBracer',10}},
    clothing={{'Pants',0},{'Shoes',1},{'Shirt',2},{'Belt',3},{'Robe',4},
        {'RGlove',5},{'LGlove',6},{'Skirt',7},{'Ring',8},{'Amulet',9}},
}
local function capacitySubtype(rec,kind)
    local api=kind=='weapon' and Weapon or kind=='armor' and Armor or Clothing
    for _,row in ipairs(capacitySubtypeNames[kind] or {}) do
        if (api.TYPE or {})[row[1]]~=nil and rec.type==(api.TYPE or {})[row[1]] then return row[2] end
    end
end

function M.capacity(item,rec,kind)
    if not rec then rec,kind=M.recordAndKind(item) end
    if not rec then return 0 end
    if kind=='clothing' and clothingCategories[rec.id] == 'Dress' then return 0 end
    local native=math.max(0,tonumber(rec.enchantCapacity) or 0)
    if kind~='staff' and kind~='weapon' and kind~='armor' and kind~='clothing' then return native end
    local source=itemOverrides.sourceRecordId(item,rec)
    -- A malformed registered chain must not fall back to a generated record's
    -- potentially unrelated capacity or acquire another original's assignment.
    if not source then return 0 end
    source=tostring(source)
    local current=lower(item and item.recordId or rec.id)
    local baseKind=kind=='staff' and 'weapon' or kind
    if lower(source)~=current then
        local api=baseKind=='weapon' and Weapon or baseKind=='armor' and Armor or Clothing
        local ok,original=pcall(api.record,source)
        if not ok or not original then return 0 end
    end
    -- Blank staff eligibility keeps its exact eight-base/recipe gate. A
    -- tempered opaque blank is not a new ninth base. Existing crafted staffs
    -- may display their registered base's value after receiving an enchantment.
    if kind=='staff' then
        if tostring(rec.enchant or '')=='' then return staffs.capacity(item,rec) end
        return staffs.capacity({recordId=lower(source)},rec)
    end
    -- Cursed Daedra equipment already owns exact ordinary-source identities.
    -- Reuse them only for capacity, retaining the curse and source permissions.
    source=require('scripts.Requiem.daedra_equipment_rules').originalId(source) or source
    local value,meta=itemCapacity.resolve(source,baseKind,{type=capacitySubtype(rec,baseKind)})
    if value then return value end
    -- Unmanaged mods/technical exclusions keep their winning native field.
    -- A managed identity with invalid/mismatched metadata fails closed.
    if itemCapacity.isManaged(source,baseKind) and not (meta and meta.excluded) then return 0 end
    return native
end

function M.canEnchantItem(item)
    local rec, kind = M.recordAndKind(item)
    if not rec then return false, 'unsupported-item', nil, nil end
    if kind ~= 'staff' and kind ~= 'weapon' and kind ~= 'armor' and kind ~= 'clothing' then
        return false, 'unsupported-item', rec, kind
    end
    -- Recipient policy applies to all sources, including mod and generated
    -- records, before capacity, existing payload or source provenance checks.
    if isPauldron(rec,kind) then
        return false, 'pauldron-enchanting-forbidden', rec, kind
    end
    if kind == 'weapon' and not allowedWeaponType(rec.type) then
        return false, 'unsupported-weapon-type', rec, kind
    end
    if kind == 'clothing' and (clothingCategories[rec.id] == 'Dress' or not allowedClothingType(rec.type)) then
        return false, 'unsupported-clothing-type', rec, kind
    end
    if tostring(rec.enchant or '') ~= '' then
        return false, 'already-enchanted', rec, kind
    end
    if M.capacity(item,rec,kind) <= 0 then
        return false, 'no-enchant-capacity', rec, kind
    end
    if tostring(rec.mwscript or '') ~= '' then
        return false, 'script-sensitive', rec, kind
    end
    local policy=itemOverrides.resolvePolicy(item,rec)
    if policy and policy.disenchantable==false then
        return false,policy.reason or 'unique-or-quest-id',rec,kind
    end
    return true, 'ok', rec, kind
end

function M.effectCompatible(effectKey, kind, rec)
    if isPauldron(rec,kind) then return false end
    if kind=='clothing' and rec and clothingCategories[rec.id] == 'Dress' then return false end
    local def = catalog.get(effectKey)
    if not def or def.policy ~= 'learnable' then return false end
    if not (def.applyTo and def.applyTo[tostring(kind or '')]==true) then return false end
    if kind=='armor' or kind=='clothing' then
        for _,recipient in ipairs(apparelRecipients) do
            if recipient.kind==kind and (not rec or subtypeMatches(recipient,kind,rec))
                and allowsRecipient(effectKey,recipient) then return true end
        end
        return false
    end
    return true
end

local function hasCommonApparelRecipient(keys,kind)
    for _,recipient in ipairs(apparelRecipients) do
        if recipient.kind==kind then
            local common=true
            for _,key in ipairs(keys) do
                if not allowsRecipient(key,recipient) then common=false;break end
            end
            if common then return true end
        end
    end
    return false
end

local function scaledMagnitude(scale,power)
    if not scale then return nil end
    local minimum=tonumber(scale.minimum)
    local perPower=tonumber(scale.perPower)
    if not minimum or not perPower or minimum<0 or perPower<=0 then return nil end
    local value=math.floor(math.max(0,tonumber(power) or 0)*perPower+0.5)
    return math.max(minimum,value)
end

function M.passiveMagnitude(effectKey,power)
    return scaledMagnitude((cfg.passiveMagnitudeScales or {})[effectKey],power)
end

function M.weaponMagnitude(effectKey,power)
    return scaledMagnitude((cfg.weaponMagnitudeScales or {})[effectKey],power)
end

-- A native ENCH has one trigger for its entire effect list. Ordinary weapons
-- default to strike; authored passive weapon archetypes explicitly opt in.
function M.effectTrigger(effectKey, kind)
    if kind=='staff' or activeItems.get(effectKey) then return 'use' end
    if kind~='weapon' then return 'constant' end
    local def=catalog.get(effectKey)
    return def and def.weaponTrigger or 'strike'
end

local function reviewedPayloadMatches(actual,expected,constant)
    if #actual~=#expected then return false end
    for index,effect in ipairs(expected)do
        local def=effect.key and ((balance.pureBonuses or {}).effects or {})[effect.key]
        local expectedId=effect.id or (def and def.id)
        if not expectedId or lower(actual[index].id)~=lower(expectedId)then return false end
        if constant and (actual[index].range~=core.magic.RANGE.Self
            or actual[index].duration~=0 or (tonumber(actual[index].area) or 0)~=0
            or actual[index].magnitudeMin~=effect.magnitude
            or actual[index].magnitudeMax~=effect.magnitude)then return false end
    end
    return true
end

-- Both contexts obtain this entry from the existing GLOBAL crafted-record
-- ledger. Its source identity and exact constant rows survive current saves;
-- generated display names and a client-provided list never authorize learning.
local function craftedApparelPolicy(item,rec,enchant,kind)
    local available,I=pcall(require,'openmw.interfaces')
    local api=available and I.RequiemEnchanting
    local entry=api and api.getCraftedApparelEntry and api.getCraftedApparelEntry(item.recordId)
    if type(entry)~='table'or entry.kind~='apparel'or entry.recordId~=item.recordId
        or entry.enchantmentId~=rec.enchant or entry.sourceKind~=kind or entry.sourceType~=rec.type
        or (kind~='armor'and kind~='clothing')
        or enchant.type~=core.magic.ENCHANTMENT_TYPE.ConstantEffect
        or type(entry.effectKeys)~='table'or type(entry.effects)~='table'
        or #entry.effectKeys<1 or #entry.effectKeys>2 or #entry.effectKeys~=#entry.effects
        or #entry.effects~=#(enchant.effects or {})then return nil end
    local sourceType=kind=='armor'and Armor or Clothing
    local ok,base=pcall(sourceType.record,entry.baseId)
    if not ok or not base or tostring(base.enchant or '')~=''
        or itemOverrides.defaultPolicy(entry.baseId,base).disenchantable==false then return nil end
    for index,expected in ipairs(entry.effects)do
        local actual=enchant.effects[index]
        local def,key=catalog.resolveEffect(actual)
        if not def or not def.ordinaryPassive or key~=entry.effectKeys[index]
            or actual.id~=expected.id or actual.range~=core.magic.RANGE.Self
            or (tonumber(actual.area)or 0)~=0 or actual.duration~=expected.duration
            or actual.magnitudeMin~=expected.magnitude or actual.magnitudeMax~=expected.magnitude then return nil end
    end
    return{disenchantable=true,reason='ok',teaches=entry.effectKeys,
        enchantmentId=entry.enchantmentId,trigger='constant',effects=entry.effects}
end

-- One source analysis for the PLAYER preview and GLOBAL destruction commit.
-- Knowledge remains with its existing owner; callers may pass it to hide a
-- redundant learning action without changing the underlying source policy.
function M.disenchantPlan(item,known)
    local rec,kind=M.recordAndKind(item)
    if not rec then return nil end
    local enchantId=tostring(rec.enchant or '')
    if enchantId=='' then return nil end
    local ok,enchant=pcall(function()return core.magic.enchantments.records[enchantId]end)
    local row={item=item,record=rec,kind=kind,recordId=tostring(item.recordId or rec.id or ''),
        enchantId=enchantId,enchant=ok and enchant or nil,allowed=false,reason='missing-enchantment',
        teaches={},recognized={},unique={},nontransferable={},removed=0,unsupported=0}
    if not ok or not enchant then return row end
    -- World-only descriptions are not gameplay payloads or learnable effects.
    -- Keep malformed/foreign rows so the existing complete-payload checks fail.
    enchant={id=enchant.id,type=enchant.type,isAutocalc=enchant.isAutocalc,
        cost=enchant.cost,charge=enchant.charge,
        effects=require('scripts.Requiem.equipment_display_effects').strip(enchant.effects)}
    row.enchant=enchant
    if kind=='staff' then
        local key,reason=staffs.learnableSource(item,rec)
        if key and known and known[key] then reason='already-known' end
        row.allowed=key~=nil and reason=='ok';row.reason=reason
        row.teaches=key and {key} or {};row.recognized=key and {key} or {}
        return row
    end
    local selected=require('scripts.Requiem.channel_item_profiles').forItem(item)
    if selected then
        local key,reason=activeItems.learnableSource(item,rec)
        local policy=itemOverrides.resolvePolicy(item,rec)
        if policy and policy.disenchantable==false then key,reason=nil,policy.reason or 'item-blocked'end
        if key and known and known[key] then reason='already-known'end
        row.allowed=key~=nil and reason=='ok';row.reason=reason
        row.teaches=key and {key}or{};row.recognized=key and {key}or{}
        return row
    end
    -- Held melee selectors intentionally expose no castable effects to native
    -- AI. Learning follows only an authenticated shared owner's real payload.
    local bows=require('scripts.Requiem.bow_enchantments')
    local _,logical=bows.meleeSource(item)
    local policy=itemOverrides.resolvePolicy(item,rec)
    if not policy or policy.disenchantable~=false then
        policy=craftedApparelPolicy(item,rec,enchant,kind)or policy
    end
    if not logical and bows.isOwnedMeleeSelector(item) then
        row.reason=policy and policy.disenchantable==false and policy.reason or 'unsupported-effect';return row
    end
    if logical then enchant=logical;row.enchant=logical end
    local seen={}
    for _,effect in ipairs(enchant.effects or {})do
        local def,key,status=catalog.resolveEffect(effect)
        if def and key then
            if not seen[key]then
                seen[key]=true
                if def.policy=='learnable' and not staffs.get(key)then row.recognized[#row.recognized+1]=key
                elseif def.policy=='unique'then row.unique[#row.unique+1]=key
                elseif def.policy=='nontransferable'then row.nontransferable[#row.nontransferable+1]=key end
            end
        elseif status=='removed'then row.removed=row.removed+1
        else row.unsupported=row.unsupported+1 end
    end
    local teachSeen={}
    local function teach(key)
        key=tostring(key or '')
        if seen[key] and catalog.isLearnable(key) and not staffs.get(key) and not teachSeen[key]then
            teachSeen[key]=true;row.teaches[#row.teaches+1]=key
        end
    end
    if policy and policy.teaches then
        if type(policy.teaches)=='table'then for _,key in ipairs(policy.teaches)do teach(key)end
        else teach(policy.teaches)end
    elseif #row.recognized==1 then teach(row.recognized[1])end
    local reason='ok'
    if policy and policy.disenchantable==false then reason=policy.reason or 'item-blocked'
    elseif policy and policy.sourceArmorType~=nil
        and (kind~='armor' or rec.type~=policy.sourceArmorType)then reason='item-blocked'
    elseif #row.unique>0 then reason='unique-effect'
    elseif #row.recognized==0 and #row.nontransferable>0 then reason='nontransferable-effect'
    elseif #row.recognized==0 then reason=row.removed>0 and 'removed-effect' or 'unsupported-effect'
    elseif policy and policy.element and (#(enchant.effects or {})~=1
        or lower(enchant.effects[1].id)~=lower(policy.element))then reason='unsupported-effect'
    elseif policy and policy.trigger=='constant'
        and enchant.type~=core.magic.ENCHANTMENT_TYPE.ConstantEffect then reason='unsupported-effect'
    elseif policy and policy.effects and not reviewedPayloadMatches(enchant.effects or {},policy.effects,policy.trigger=='constant')then
        reason='unsupported-effect'
    -- Ignoring an excluded component needs a reviewed source, its exact ENCH
    -- and complete authenticated constant payload, plus explicit teaches. The
    -- generic single-effect inference must never approve an unreviewed mix.
    elseif #row.nontransferable>0 and not (policy and policy.disenchantable==true
        and policy.enchantmentId and policy.trigger=='constant' and policy.effects
        and policy.teaches)then reason='nontransferable-effect'
    elseif #row.recognized>1 and not (policy and policy.teaches)then reason='ambiguous-multi-effect'
    elseif #row.teaches==0 then reason='no-teach-rule' end
    local allKnown=#row.teaches>0 and known~=nil
    for _,key in ipairs(row.teaches)do if not known or known[key]~=true then allKnown=false;break end end
    if reason=='ok' and allKnown then reason='already-known' end
    row.allowed=reason=='ok';row.reason=reason
    return row
end

function M.effectRecord(effectKey)
    local def = catalog.get(effectKey)
    if not def then return nil, nil end
    if activeItems.get(effectKey) then
        local id=activeItems.markerEffect(effectKey)
        local ok,rec=pcall(function()return core.magic.effects.records[id]end)
        if ok and rec then return rec,id end
        return nil,nil
    end
    for _, id in ipairs(def.aliases or {}) do
        id = tostring(id or '')
        if id ~= '' then
            local ok, rec = pcall(function() return core.magic.effects.records[id] end)
            if ok and rec then return rec, id end
        end
    end
    return nil, nil
end

function M.soulInfo(item)
    if not item or not item:isValid() then return nil end
    local okMisc, isMisc = pcall(Miscellaneous.objectIsInstance, item)
    if not okMisc or not isMisc then return nil end
    local okRec, rec = pcall(Miscellaneous.record, item)
    if not okRec or not rec then return nil end
    local okData, data = pcall(Item.itemData, item)
    if not okData or not data then return nil end
    local soulId = lower(data.soul)
    if soulId == '' then return nil end

    local soulName = soulId
    local soulPower = 0
    local okCreature, creatureRec = pcall(Creature.record, soulId)
    if okCreature and creatureRec then
        soulName = tostring(creatureRec.name or soulId)
        soulPower = math.max(0, tonumber(creatureRec.soulValue) or 0)
    end
    return {
        item=item, record=rec, recordId=tostring(item.recordId or rec.id or ''),
        soulId=soulId, soulName=soulName, power=soulPower,
    }
end

local function normalizeEffectKeys(effectKeys)
    local out, seen = {}, {}
    if type(effectKeys) == 'table' then
        for _, key in ipairs(effectKeys) do
            key = tostring(key or '')
            if key ~= '' and not seen[key] then
                seen[key] = true
                out[#out + 1] = key
            end
        end
    else
        local key = tostring(effectKeys or '')
        if key ~= '' then out[1] = key end
    end
    return out
end

-- Validate only the slots already chosen. An empty slot never depends on which
-- effects the player has learned; e.g. a sword is valid with staff-only knowledge.
-- The UI uses this for candidates, and creationPlan uses the same gates at commit.
function M.selectionStatus(item, soulGem, effectKeys, options)
    options = options or {}
    local keys = normalizeEffectKeys(effectKeys)
    local context = {keys=keys}
    if item then
        local ok, reason, rec, kind = M.canEnchantItem(item)
        context.record, context.kind = rec, kind
        if not ok then return false, reason, context end
        context.capacity = M.capacity(item,rec,kind)
    end
    local hasStaff = context.kind=='staff'
    local hasActive=false
    for _,key in ipairs(keys) do hasStaff=hasStaff or staffs.get(key)~=nil end
    for _,key in ipairs(keys)do hasActive=hasActive or activeItems.get(key)~=nil end
    if hasStaff and #keys>1 then return false,'staff-single-effect',context end
    if hasActive and #keys>1 then return false,'active-item-single-effect',context end
    if #keys>2 then return false,'too-many-effects',context end
    if #keys>1 and options.allowDual~=true then return false,'dual-effect-locked',context end

    if soulGem then
        local soul = M.soulInfo(soulGem)
        context.soul = soul
        if not soul then return false,'invalid-soul-gem',context end
        if soul.power<=0 then return false,'zero-soul-power',context end
        local cap = tonumber(options.maxSoulPower)
        if cap and cap>=0 and soul.power>cap+1e-6 then return false,'soul-too-strong',context end
    end
    local commonKinds={weapon=true,armor=true,clothing=true,staff=true}
    local weaponTrigger,mixedWeaponTriggers=nil,false
    for _,key in ipairs(keys) do
        context.effectKey=key
        local def=catalog.get(key)
        if not def or def.policy~='learnable' then return false,'incompatible-effect',context end
        if context.kind and not M.effectCompatible(key,context.kind,context.record) then return false,'incompatible-effect',context end
        for kind in pairs(commonKinds) do
            if not M.effectCompatible(key,kind) then commonKinds[kind]=nil end
        end
        if M.effectCompatible(key,'weapon') then
            local trigger=M.effectTrigger(key,'weapon')
            if weaponTrigger and weaponTrigger~=trigger then mixedWeaponTriggers=true end
            weaponTrigger=weaponTrigger or trigger
        end
        if staffs.get(key) then
            if context.capacity and context.capacity<def.minimumCapacity then
                return false,'staff-capacity-too-low',context
            end
            if context.soul and context.soul.power<def.minimumSoulPower then
                return false,'staff-soul-too-weak',context
            end
        end
        if activeItems.get(key) then
            if context.capacity and context.capacity<def.minimumCapacity then
                return false,'active-item-capacity-too-low',context
            end
            if context.soul and context.soul.power<def.minimumSoulPower then
                return false,'active-item-soul-too-weak',context
            end
        end
        if not M.effectRecord(key) then return false,'missing-effect-record',context end
        if def.ordinaryPassive and not M.passiveMagnitude(key,1) then return false,'missing-effect-scale',context end
        if context.kind=='weapon' and not M.weaponMagnitude(key,1) then return false,'missing-effect-scale',context end
    end
    if mixedWeaponTriggers then
        commonKinds.weapon=nil
        if context.kind=='weapon' then return false,'incompatible-effects',context end
    end
    if #keys>1 then
        for _,kind in ipairs({'armor','clothing'}) do
            if commonKinds[kind] and not hasCommonApparelRecipient(keys,kind) then commonKinds[kind]=nil end
        end
    end
    if #keys>1 and next(commonKinds)==nil then return false,'incompatible-effects',context end
    context.effectKey=nil
    return true,'ok',context
end

function M.creationPlan(item, soulGem, effectKeys, options)
    options = options or {}
    if not item then return nil,'unsupported-item' end
    if #normalizeEffectKeys(effectKeys)==0 then return nil,'no-effect-selected' end
    if not soulGem then return nil,'invalid-soul-gem' end
    local ok,reason,context=M.selectionStatus(item,soulGem,effectKeys,options)
    if not ok then return nil,reason,context end
    local keys,rec,kind,soul,capacity=context.keys,context.record,context.kind,context.soul,context.capacity
    if activeItems.get(keys[1]) then return activeItems.plan(context,item)end
    if kind=='staff' then
        local def=staffs.get(keys[1])
        local effectRec,effectId=M.effectRecord(keys[1])
        local profile=profiles.byKey(def.templateKey)
        local charge=math.floor(soul.power*balance.enchantingMvp.staffs.chargeFromSoulMultiplier+0.5)
        local power=def.minimumCapacity/cfg.budgetPerPowerPoint
        local effect={effectKey=keys[1],effectDef=def,effectRecord=effectRec,effectId=effectId,
            magnitude=0,duration=0,powerValue=power}
        return {item=item,record=rec,kind=kind,itemRecordId=item.recordId,soul=soul,
            effectKeys=keys,effects={effect},effectCount=1,dualEffect=false,dualMultiplier=1,
            capacity=capacity,soulPower=soul.power,budget=def.minimumCapacity,normalPowerValue=power,
            trigger='use',charge=charge,cost=profile.chargeCost,staffProfile=profile,
            effectKey=keys[1],effectDef=def,effectRecord=effectRec,effectId=effectId,
            magnitude=0,duration=0,powerValue=power},'ok'
    end
    local budget = math.min(capacity, soul.power)
    if budget <= 0 then return nil, 'zero-budget' end

    local divisor = math.max(0.01, tonumber(cfg.budgetPerPowerPoint) or 10.0)
    local normalPowerValue = math.floor(budget / divisor + 1e-6)
    normalPowerValue = math.max(1,normalPowerValue)

    local dualMultiplier = #keys > 1
        and math.max(0.01, math.min(1.0, tonumber(options.dualMultiplier) or tonumber(cfg.dualEffectPowerMultiplier) or 0.60))
        or 1.0
    local trigger = M.effectTrigger(keys[1],kind)
    local effectPlans = {}
    local totalScaledPower = 0.0

    for _, effectKey in ipairs(keys) do
        local def = catalog.get(effectKey)
        local effectRec, effectId = M.effectRecord(effectKey)

        local scaledPower = math.max(1, math.floor(normalPowerValue * dualMultiplier + 0.5))
        local duration, magnitude = 0, 0
        -- Apply the two-effect fraction to its real single-effect units.
        -- Strength grows linearly with the material/soul budget; the ordinary
        -- Golden Saint reference does not clamp this result or the raw power.
        local singlePower=kind=='weapon' and M.weaponMagnitude(effectKey,normalPowerValue)
            or M.passiveMagnitude(effectKey,normalPowerValue)
        local finalPower=math.max(1,math.floor(singlePower*dualMultiplier+0.5))
        if effectRec.hasMagnitude == true then
            magnitude = finalPower
            if effectRec.hasDuration == true and trigger~='constant' then
                duration = math.max(1, tonumber(cfg.weaponDurationSeconds) or 1)
            end
        elseif effectRec.hasDuration == true and trigger~='constant' then
            duration = finalPower
        end

        totalScaledPower = totalScaledPower + scaledPower
        effectPlans[#effectPlans + 1] = {
            effectKey = effectKey,
            effectDef = def,
            effectRecord = effectRec,
            effectId = effectId,
            powerValue = scaledPower,
            magnitude = magnitude,
            duration = duration,
        }
    end

    local charge, cost = 0, 0
    if trigger == 'strike' then
        charge = math.max(1, math.floor(soul.power * math.max(0.01, tonumber(cfg.weaponChargeFromSoulMultiplier) or 1.0) + 0.5))
        cost = math.max(1, math.floor(totalScaledPower * math.max(0.01, tonumber(cfg.weaponChargeCostPerPowerPoint) or 1.0) + 0.5))
        cost = math.min(cost, charge)
    end

    local first = effectPlans[1]
    return {
        item=item, record=rec, kind=kind,
        itemRecordId=tostring(item.recordId or rec.id or ''),
        soul=soul,
        effectKeys=keys,
        effects=effectPlans,
        effectCount=#effectPlans,
        dualEffect=#effectPlans > 1,
        dualMultiplier=dualMultiplier,
        capacity=capacity, soulPower=soul.power, budget=budget, normalPowerValue=normalPowerValue,
        trigger=trigger, charge=charge, cost=cost,

        -- Backward-compatible first-effect fields for older UI helpers.
        effectKey=first.effectKey, effectDef=first.effectDef, effectRecord=first.effectRecord,
        effectId=first.effectId, powerValue=first.powerValue,
        duration=first.duration, magnitude=first.magnitude,
    }, 'ok'
end

function M.rechargeInfo(item)
    if not item or not item:isValid() then return nil end
    local rec, kind = M.recordAndKind(item)
    if not rec then return nil end
    local enchantId = tostring(rec.enchant or '')
    if enchantId == '' then return nil end
    local okEnchant, ench = pcall(function() return core.magic.enchantments.records[enchantId] end)
    if not okEnchant or not ench then return nil end
    local maxCharge = math.max(0, tonumber(ench.charge) or 0)
    local bows=require('scripts.Requiem.bow_enchantments')
    local _,logical=bows.meleeSource(item)
    if not logical and bows.isOwnedMeleeSelector(item) then return nil end
    if logical then ench=logical end
    if bows.source(item) or logical then
        local _,capacity=bows.values(ench)
        maxCharge=math.max(0,tonumber(capacity) or 0)
    end
    if maxCharge <= 0 then return nil end
    local okData, data = pcall(Item.itemData, item)
    if not okData or not data then return nil end
    local current = tonumber(data.enchantmentCharge)
    if current == nil then current = maxCharge end
    current = math.max(0, math.min(maxCharge, current))
    local missing = math.max(0, maxCharge-current)
    return {
        item=item, record=rec, kind=kind, enchantId=enchantId, enchantment=ench,
        maxCharge=maxCharge, currentCharge=current, missingCharge=missing,
    }
end

function M.rechargePlan(item, soulGem)
    local info = M.rechargeInfo(item)
    if not info then return nil, 'invalid-recharge-item' end
    if info.missingCharge <= 0.001 then return nil, 'already-full' end
    local soul = M.soulInfo(soulGem)
    if not soul or soul.power <= 0 then return nil, 'invalid-soul-gem' end
    local profile=info.kind=='staff' and profiles.forItem(item)
    local multiplier=profile and profile.craftedEffectKey and balance.enchantingMvp.staffs.rechargeSoulPowerMultiplier
        or cfg.rechargeSoulPowerMultiplier
    local amount = math.min(info.missingCharge, soul.power * math.max(0.01, tonumber(multiplier) or 1.0))
    if amount <= 0 then return nil, 'zero-recharge' end
    info.soul = soul
    info.rechargeAmount = amount
    info.resultCharge = math.min(info.maxCharge, info.currentCharge + amount)
    return info, 'ok'
end

return M
