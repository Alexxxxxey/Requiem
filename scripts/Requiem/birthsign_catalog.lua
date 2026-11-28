-- Shared LOAD/native-record/UI catalogue. Balance remains in balance_config.
local balance = require('scripts.Requiem.balance_config')
local M = {}
local identities = {
    {'warrior','warwyrd','warrior'}, {'lady',"lady's favor",'lady'},
    {'lord','trollkin','lord'}, {'steed','charioteer','steed'},
    {'mage','fay','mage'}, {'apprentice','elfborn','apprent'},
    {'atronach','wombburned','atron'}, {'thief','hara','thief'},
    {'lover','mooncalf','lover'}, {'tower',"beggar's nose",'tower'},
    {'shadow','moonshadow sign','shadow'}, {'ritual','blessed touch sign','ritual'},
    {'serpent','star-cursed','serpent'},
}
local function pure(key, value)
    return {id=assert(balance.pureBonuses.effects[key]).id, magnitude=value}
end
local function native(key, value) return {native=key, magnitude=value} end
local function effects(key, c)
    if key=='warrior' then return {pure('meleeDamage',c.damage),pure('shortBladeDamage',c.damage),pure('rangedDamage',c.damage),
        pure('oneHandedArmorPenetration',c.armorPenetration),pure('twoHandedArmorPenetration',c.armorPenetration),pure('rangedArmorPenetration',c.armorPenetration)} end
    if key=='lord' then return {native('Shield',c.armor),native('ResistMagicka',c.magicResistance)} end
    if key=='apprentice' then return {pure('magickaRegeneration',c.magickaRegeneration),native('WeaknessToMagicka',c.weakness),
        native('WeaknessToFire',c.weakness),native('WeaknessToFrost',c.weakness),native('WeaknessToShock',c.weakness)} end
    if key=='atronach' then return {pure('maxMagicka',c.maxMagicka),pure('spellAbsorption',c.spellAbsorption),native('StuntedMagicka',c.stuntedMagicka)} end
    if key=='thief' then return {pure('pickpocketPerkBonus',c.pickpocketPerkBonus),pure('pickpocketExpertise',c.pickpocketExpertise),
        pure('lockpickingSweetSpot',c.lockpickingSweetSpot),pure('lockpickingPrecision',c.lockpickingPrecision),
        pure('oneHandedArmorPenetration',c.armorPenetration),pure('rangedArmorPenetration',c.armorPenetration)} end
    local rows={}
    -- Sorted effects make records/tooltips reproducible across Lua contexts.
    local keys={}; for effect in pairs(c) do keys[#keys+1]=effect end; table.sort(keys)
    for _,effect in ipairs(keys) do rows[#rows+1]=pure(effect,c[effect]) end
    return rows
end
function M.all()
    local rows={}
    for _,row in ipairs(identities) do
        local key,id,texture=row[1],row[2],row[3]
        local params={}; for k,v in pairs(balance.birthsigns[key]) do params[k]=v end
        if key=='lover' then params.oppositeTotal=params.speechChecks+params.oppositeSexSpeech end
        if key=='thief' then params.sweetMultiplier=1+params.lockpickingSweetSpot/100 end
        rows[#rows+1]={key=key,id=id,spellId='req_sign_'..key,
            texture='Birthsigns\\Tx_birth_'..texture..'.tga',nameKey='Birthsign_'..key..'_Name',
            descriptionKey='Birthsign_'..key..'_Description',params=params,effects=effects(key,balance.birthsigns[key])}
    end
    return rows
end
function M.get(id)
    id=string.lower(tostring(id or ''))
    for _,row in ipairs(M.all()) do if row.id==id then return row end end
end
-- Shared read-only presentation for the sign picker and Character sheet.
-- Native records own names/artwork; our catalogue owns known effect prose.
function M.presentation(record, L)
    record=record or {}
    local profile=M.get(record.id)
    return {id=record.id or '',name=record.name or (profile and L(profile.nameKey)) or '',
        description=profile and L(profile.descriptionKey,profile.params) or record.description or '',
        texture=record.texture or ''}
end
function M.artworkPath(texture, fileExists)
    local path=tostring(texture or ''):gsub('\\','/')
    if path=='' then return nil end
    if path:lower():sub(1,9)~='textures/' and path:lower():sub(1,8)~='bookart/' then
        path='textures/'..path
    end
    -- Native TNAM commonly names TGA while the actual VFS resource is DDS.
    local dds=path:gsub('%.[^./]+$','.dds')
    if fileExists(dds) then return dds end
    return fileExists(path) and path or nil
end
function M.register(content, core, L)
    for _,row in ipairs(M.all()) do
        local payload={}
        for _,effect in ipairs(row.effects) do
            -- LOAD exposes native effect records through content, not core.magic.
            local id=effect.id or assert(content.magicEffects.records[effect.native:lower()]).id
            payload[#payload+1]={id=id,range=content.RANGE.Self,duration=0,
                magnitudeMin=effect.magnitude,magnitudeMax=effect.magnitude}
        end
        content.spells.records[row.spellId]={name=L(row.nameKey),type=content.spells.TYPE.Ability,
            cost=0,isAutocalc=false,starterSpellFlag=false,alwaysSucceedFlag=true,effects=payload}
    end
    return #identities
end
return M
