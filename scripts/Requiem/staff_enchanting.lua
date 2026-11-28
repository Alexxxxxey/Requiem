-- Staff-specific forms within the existing enchanting catalogue and transactions.
-- Pure data/profile construction: safe in LOAD; no second casting/charge system.
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.staff_profiles')
local spells=require('scripts.Requiem.spell_catalog')
local recipes=require('scripts.Requiem.crafting_recipe_catalog')
local foundSources=require('scripts.Requiem.enchanting_found_sources')
local cfg=balance.enchantingMvp.staffs
local M={entries={},bases={}}

for _,recipe in ipairs(recipes.smithing) do
    local base=cfg.bases[recipe.resultId]
    if base and base.material==recipe.material then M.bases[recipe.resultId]=base end
end
for id,base in pairs(cfg.bases) do
    -- Enchanting eligibility is distinct from the ability to smith the blank.
    if base.requiresSmithingRecipe==false then M.bases[id]=base end
    assert(M.bases[id],'Staff base needs its current smithing recipe: '..id)
end

-- Ordinary forms, never the artifact's extra payload, amplified power or duration.
local templates={'fireball','firesparks','healing','wooden_war','wooden_chastening',
    'wooden_peace','wooden_shaming','steel_chastening','steel_peace','steel_shaming',
    'steel_divine','silver_war','silver_chastening','silver_peace','silver_shaming',
    'silver_divine','boethiah','llotis','felen','wizard','marion','light','hunger',
    'reckoning','llevule','ancestors','wisdom','hellfire'}
local bySpell={}
for _,key in ipairs(templates) do
    local profile=assert(profiles.byKey(key))
    local spell=spells.get(profile.spellId)
    local rank=spell and spell.rank or (key=='hunger' and 'apprentice')
    local gate=assert(cfg.ranks[rank],profile.spellId)
    local requirement=cfg.effectRequirements[profile.spellId] or {}
    local effectKey='staff_'..profile.spellId
    assert(not bySpell[profile.spellId],'Duplicate staff form')
    -- Light keeps its found/crafted casting profile but shares the ordinary
    -- Light effect's explicit exclusion from player enchanting.
    M.entries[effectKey]={key=effectKey,nameKey=profile.effectNameKey,
        policy=key~='light' and foundSources[effectKey] and 'learnable' or 'nontransferable',
        aliases={profile.markerEffectId},applyTo={staff=true},templateKey=key,
        spellId=profile.spellId,rank=rank,minimumCapacity=requirement.minimumCapacity or gate.minimumCapacity,
        minimumSoulPower=requirement.minimumSoulPower or gate.minimumSoulPower}
    bySpell[profile.spellId]=effectKey
end

-- Explicit source review. Every other named/quest/artifact/unreviewed staff is
-- protected, even when its underlying ordinary spell is available to an enchanter.
local sources={}
for _,key in ipairs({'wooden_war','wooden_chastening','wooden_peace','wooden_shaming',
    'wooden_divine','steel_war','steel_chastening','steel_peace','steel_shaming',
    'steel_divine','silver_war','silver_chastening','silver_peace','silver_shaming',
    'silver_divine','light','hunger','reckoning','ancestors'}) do sources[key]=true end
local prototypes={fireball=true,firesparks=true,healing=true}

function M.get(key) return M.entries[key] end
function M.isStaff(record,item)
    local types=require('openmw.types')
    if not record or not types.Weapon.TYPE or types.Weapon.TYPE.BluntTwoWide==nil
        or record.type~=types.Weapon.TYPE.BluntTwoWide then return false end
    -- Native type5 also contains physical on-hit weapons. Only an existing
    -- authenticated contact source takes the ordinary weapon-enchanting path;
    -- record-only queries, blanks and casting staffs retain their prior route.
    if item and require('scripts.Requiem.bow_enchantments').meleeSource(item) then return false end
    return true
end
function M.capacity(item,record)
    local base=M.bases[tostring(item and item.recordId or record and record.id or '')]
    return base and base.capacity or 0
end
function M.learnableSource(item,record)
    if tostring(record.mwscript or '')~='' then return nil,'script-sensitive' end
    local profile=profiles.forItem(item)
    if not profile then return nil,'item-blocked' end
    local key=profile.craftedEffectKey or bySpell[profile.spellId]
    if not key or not M.entries[key] then return nil,'unique-effect' end
    if M.entries[key].policy=='nontransferable' then return nil,'nontransferable-effect' end
    if not profile.craftedEffectKey and not sources[profile.key] and not prototypes[profile.key] then
        return nil,'item-blocked'
    end
    return key,'ok'
end
function M.profile(entry)
    local def=entry and M.get(entry.effectKey)
    if not def or not M.bases[entry.baseId] then return nil end
    local source=profiles.byKey(def.templateKey)
    local out={}
    for key,value in pairs(source) do out[key]=value end
    out.key='crafted:'..entry.recordId
    out.recordId=entry.recordId
    out.enchantmentId=entry.enchantmentId
    out.maxCharge=entry.charge
    out.craftedEffectKey=entry.effectKey
    out.baseId=entry.baseId
    return out
end
return M
