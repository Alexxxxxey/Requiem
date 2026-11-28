-- Presentation only: does not enroll legacy spells in mastery/cost gameplay.
local catalog = require('scripts.Requiem.spell_catalog')
local balance = require('scripts.Requiem.balance_config')
local M = {}
local legacy = {}
local function add(id, key, school, upkeep)
    legacy[id] = {id=id, descriptionKey=key, school=school, upkeep=upkeep,
        concentration=upkeep~=nil, legacy=true}
end
local life, objects = balance.detectLife, balance.detectObjects
add(life.spellId, 'SpellDetectLifeDescription', 'mysticism', life.magickaPerSecond)
for _,kind in ipairs({'key','enchantment','container'}) do
    local c=objects[kind]
    add(c.spellId, 'SpellDetect'..kind:sub(1,1):upper()..kind:sub(2)..'Description', 'mysticism', c.magickaPerSecond)
end
add(balance.telekinesis.spellId, 'SpellTelekinesisDescription', 'mysticism', balance.telekinesis.magickaPerSecond)
local reflect=balance.reflectChannel
add(reflect.selectorSpellId, 'SpellMirrorDescription', 'mysticism', reflect.magickaPerSecond)
add(reflect.wardSpell.selectorSpellId, 'SpellWardDescription', 'mysticism', reflect.wardSpell.magickaPerSecond)
add(balance.randomTeleport.spellId, 'SpellRandomTeleportDescription', 'mysticism')
add(balance.aimedTeleport.spellId, 'SpellAimedTeleportDescription', 'mysticism')
legacy[balance.randomTeleport.spellId].mechanicsKey='RandomTeleportEmpoweredMechanics'
legacy[balance.aimedTeleport.spellId].mechanicsKey='AimedTeleportEmpoweredMechanics'
add('requiem_test_invisibility', 'SpellInvisibilityDescription', 'illusion')
add('requiem_conj_banish_daedra', 'SpellBanishDaedraDescription', 'conjuration')
add('requiem_conj_command_daedra', 'SpellCommandDaedraDescription', 'conjuration')
-- Values come from the same developer config used by the providers.
legacy[life.spellId].mechanicsKey='SpellDetectionRange'
legacy[life.spellId].values={range=life.rangeFeet}
for _,kind in ipairs({'key','enchantment','container'}) do
    local c=objects[kind]
    legacy[c.spellId].mechanicsKey='SpellDetectionRange'
    legacy[c.spellId].values={range=c.rangeFeet}
end
legacy[reflect.selectorSpellId].mechanicsKey='SpellBarrierPool'
legacy[reflect.selectorSpellId].values={power=reflect.wardPower.maxPower}
legacy[reflect.wardSpell.selectorSpellId].mechanicsKey='SpellWardProtection'
legacy[reflect.wardSpell.selectorSpellId].values={power=reflect.wardSpell.maxPower, reduction=reflect.wardSpell.physicalDamageReductionPercent}
legacy.requiem_test_invisibility.mechanicsKey='SpellTimedDuration'
legacy.requiem_test_invisibility.values={duration=balance.stealthPrototype.stealthSkillTestBootstrap.invisibilityTestSpellDurationSeconds}
local daedra=balance.perks.conjuration.daedraControl
legacy.requiem_conj_banish_daedra.mechanicsKey='SpellBanishMechanics'
legacy.requiem_conj_banish_daedra.values={power=daedra.banishPower, damage=daedra.banishFallbackMagicDamage}
legacy.requiem_conj_command_daedra.mechanicsKey='SpellCommandMechanics'
legacy.requiem_conj_command_daedra.values={power=daedra.commandPower, duration=daedra.commandDurationSeconds}
for id,def in pairs(balance.mysticismTeleport.spells) do
    add(id,def.descriptionKey,'mysticism')
    legacy[id].mechanicsKey=def.mechanicsKey
end
for _,id in ipairs({balance.reflectChannel.wardSpell.selectorSpellId,balance.reflectChannel.wardSpell2.selectorSpellId,balance.reflectChannel.selectorSpellId})do
    local d=require('scripts.Requiem.ward_profiles').definition(id)
    local description=id==balance.reflectChannel.selectorSpellId and 'SpellMirrorDescription'
        or id==balance.reflectChannel.wardSpell2.selectorSpellId and 'SpellWardIIDescription' or 'SpellWardDescription'
    add(id,description,'mysticism',d.magickaPerSecond)
    legacy[id].ward=true
end
function M.get(id)
    local meta = catalog.get(id)
    local utility = legacy[string.lower(tostring(id or ''))]
    if meta and utility then
        -- Keep utility mechanics while taking rank/school from the gameplay catalog.
        local result = {}
        for k,v in pairs(utility) do result[k]=v end
        result.rank, result.school = meta.rank, meta.school
        return result
    end
    return meta or utility
end
-- Fixed readable line length, counted as UTF-8 characters, not bytes.
-- Preserve authored paragraph/line breaks and localization placeholders.
function M.wrap(text)
    local output={}
    for line in (tostring(text)..'\n'):gmatch('(.-)\n') do
        local current, length='',0
        for word in line:gmatch('%S+') do
            local _,size=word:gsub('[^\128-\191]','')
            if length>0 and length+1+size>58 then
                output[#output+1]=current;current='';length=0
            end
            current=current..(length>0 and ' ' or '')..word
            length=length+(length>0 and 1 or 0)+size
        end
        output[#output+1]=current
    end
    return table.concat(output,'\n')
end
return M
