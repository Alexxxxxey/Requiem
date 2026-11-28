-- Exact native identities and the existing summon authority's generated records.
-- This module owns no actor state, damage formula or per-frame copy of a registry.
local balance=require('scripts.Requiem.balance_config')
local cfg=(balance.creatures or {}).daedraBalance
local animalCfg=(balance.creatures or {}).animalBalance
local M={}
local function lower(value)return string.lower(tostring(value or ''))end
local function recordId(value)
    if type(value)=='string' then return lower(value) end
    if value==nil then return '' end
    local ok,id=pcall(function()return value.recordId or value.id end)
    return ok and lower(id) or ''
end
function M.publishGenerated(profiles)
    require('openmw.storage').globalSection('RequiemCreatureBalanceRecords'):set('profiles',profiles)
end
function M.profile(value)
    if not cfg or cfg.enabled~=true then return nil end
    local id=recordId(value)
    if id=='' then return nil end
    local descriptor=cfg.sourceProfiles[id]
    if not descriptor and id:sub(1,10)=='generated:' then
        local ok,profiles=pcall(function()
            return require('openmw.storage').globalSection('RequiemCreatureBalanceRecords'):get('profiles')
        end)
        if ok and profiles then descriptor=profiles[id] end
    end
    if not descriptor then return nil end
    local family=cfg.families[descriptor.family]
    local tier=family and family[descriptor.tier]
    if not tier then return nil end
    return descriptor,tier,family
end
-- Animals use only the explicitly reviewed native/source identities. They do
-- not inherit the Daedra summon registry, tags, names or generated-ID patterns.
local function animalSource(value,config)
    local selected=config and config.creatures and config.creatures.animalBalance or animalCfg
    if not selected or selected.enabled~=true then return nil end
    local id=recordId(value)
    if id=='' or (selected.excludedRecords or {})[id] then return nil end
    local descriptor=selected.sourceProfiles[id]
    if not descriptor or (descriptor.variant~=nil and descriptor.variant~='blighted') then return nil end
    local family=selected.families[descriptor.family]
    if not family then return nil end
    return descriptor,family
end
function M.animalProfile(value,config)
    local descriptor,family=animalSource(value,config)
    if not descriptor then return nil end
    if descriptor.variant~='blighted' then return descriptor,family,family end
    local blighted=(config and config.creatures and config.creatures.animalBalance or animalCfg).blighted
    return descriptor,{
        level=family.level+blighted.levelBonus,
        health=math.floor(family.health*blighted.healthMultiplier+0.5),
        fatigue=family.fatigue,
        naturalArmor=family.naturalArmor,
        damage=math.floor(family.damage*blighted.damageMultiplier+0.5),
    },family
end
function M.naturalArmor(value)
    local _,tier,family=M.profile(value)
    if tier then return math.max(0,tonumber(tier.naturalArmor or family.naturalArmor) or 0) end
    -- Blight leaves natural AR unchanged. Read the static family directly so
    -- ordinary combat does not allocate a resolved animal-stat table per hit.
    local _,animalFamily=animalSource(value)
    return math.max(0,tonumber(animalFamily and animalFamily.naturalArmor) or 0)
end
function M.shieldArmor(actor)
    local descriptor=M.profile(actor)
    if not descriptor then return 0 end
    local types=require('openmw.types')
    local Actor,Armor=types.Actor,types.Armor
    local equipment=Actor.getEquipment(actor)
    local shield=equipment and equipment[Actor.EQUIPMENT_SLOT.CarriedLeft]
    if not shield or not Armor.objectIsInstance(shield) then return 0 end
    local record=Armor.record(shield)
    if not record or record.type~=Armor.TYPE.Shield then return 0 end
    local identity=require('scripts.Requiem.daedra_equipment_rules')
    local id=identity.originalId(shield) or recordId(shield)
    return math.max(0,tonumber(cfg.shieldArmor[id]) or 0)
end
return M
