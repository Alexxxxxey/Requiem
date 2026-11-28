-- Inert native rows for owned equipment summaries. Real contact effects stay
-- on their private payload; these exact identities never authorize a payload.
local M={}
local prefix='requiem_item_hit_'
local descriptionPrefix='requiem_item_note_'
local sources
local function field(value,key)
    local ok,result=pcall(function()return value[key]end)
    return ok and result or nil
end
local function key(effect)
    local id=field(effect,'id')
    if type(id)~='string' or id=='' then return end
    return id:lower()..'\31'..tostring(field(effect,'affectedAttribute')or'')
        ..'\31'..tostring(field(effect,'affectedSkill')or'')
        ..'\31'..(field(effect,'range')==0 and 'self' or 'target')
end
local function markerId(sourceKey)
    return prefix..(sourceKey:gsub('.',function(c)return string.format('%02x',c:byte())end))
end
local function descriptionId(descriptionKey)
    return descriptionPrefix..(descriptionKey:gsub('.',function(c)return string.format('%02x',c:byte())end))
end
local function descriptions()
    return(require('scripts.Requiem.balance_config').itemWorldSummary or{}).descriptionKeys or{}
end
local function descriptionRange(descriptionKey)
    local cfg=require('scripts.Requiem.balance_config').itemWorldSummary or{}
    local recipient=(cfg.descriptionRecipients or{})[descriptionKey]
    assert(recipient==nil or recipient=='self' or recipient=='victim',
        'Unknown equipment description recipient: '..tostring(recipient))
    return recipient=='victim'and 1 or 0
end
local function contactRange(effect)
    return field(effect,'range')==0 and 0 or 1
end
local function knownSources()
    if sources then return sources end
    sources={}
    local function add(effect)
        local sourceKey=key(effect)
        if sourceKey then sources[markerId(sourceKey)]=contactRange(effect)end
    end
    local balance=require('scripts.Requiem.balance_config')
    local enchanting=balance.enchantingMvp
    for _,group in ipairs({enchanting.elementalMelee,enchanting.standardMelee,
        enchanting.remainingMeleeOnStrike,enchanting.reviewedUniqueMelee})do
        for _,profile in ipairs(group and group.profiles or{})do
            if profile.element then add({id=profile.element})end
            for _,effect in ipairs(profile.effects or{})do add(effect)end
        end
    end
    for _,profile in pairs(enchanting.weaponOnStrike or{})do
        add({id=profile.effectId or profile.effect})
    end
    -- These are the existing bound traits, not newly available enchantments.
    for _,id in ipairs({'soultrap','requiem_turn_undead_weapon','requiem_banish_daedra_weapon'})do add({id=id})end
    -- Lazy loading avoids a catalogue -> active items -> helper import cycle.
    for _,entry in pairs(require('scripts.Requiem.enchantment_catalog').entries)do
        if entry.applyTo and entry.applyTo.weapon then
            for _,id in ipairs(entry.aliases or{})do add({id=id})end
        end
    end
    for descriptionKey in pairs(descriptions())do
        sources[descriptionId(descriptionKey)]=descriptionRange(descriptionKey)
    end
    return sources
end
function M.markerId(effect)
    local sourceKey=key(effect)
    return sourceKey and markerId(sourceKey)
end
local function row(id,range)
    return{id=id,range=range,area=0,duration=0,magnitudeMin=0,magnitudeMax=0}
end
function M.contactEffects(payload)
    local result,seen={},{}
    for _,effect in ipairs(payload or{})do
        local id=M.markerId(effect)
        if id and not seen[id]then result[#result+1]=row(id,contactRange(effect));seen[id]=true end
    end
    return result
end
function M.descriptionEffect(descriptionKey)
    assert(descriptions()[descriptionKey],'Unknown equipment description: '..tostring(descriptionKey))
    return row(descriptionId(descriptionKey),descriptionRange(descriptionKey))
end
-- ActiveSpell and aggregate entries omit the ENCH range and magnitudes.
-- Only registered presentation markers can be ignored by identity here.
function M.isDisplayId(id)
    return type(id)=='string' and (id:sub(1,#prefix)==prefix or id:sub(1,#descriptionPrefix)==descriptionPrefix)
        and knownSources()[id]~=nil
end
function M.isDisplayEffect(effect)
    local id=field(effect,'id')
    local expectedRange=type(id)=='string'and knownSources()[id]
    return expectedRange~=nil and expectedRange~=false
        and field(effect,'range')==expectedRange
        and (tonumber(field(effect,'area'))or 0)==0
        and (tonumber(field(effect,'duration'))or 0)==0
        and (tonumber(field(effect,'magnitudeMin'))or 0)==0
        and (tonumber(field(effect,'magnitudeMax'))or 0)==0
        and field(effect,'affectedAttribute')==nil
        and field(effect,'affectedSkill')==nil or false
end
function M.strip(effects)
    local result={}
    for _,effect in ipairs(effects or{})do
        if not M.isDisplayEffect(effect)then result[#result+1]=effect end
    end
    return result
end
-- offset retains an independently authenticated activation marker on hybrids.
function M.matchesContact(actual,payload,extras,offset)
    offset=offset or 0
    local expected=M.contactEffects(payload)
    for _,extra in ipairs(extras or{})do
        expected[#expected+1]=M.descriptionEffect(type(extra)=='table'and extra.key or extra)
    end
    if not actual or #actual~=#expected+offset then return false end
    for index,effect in ipairs(expected)do
        local value=actual[index+offset]
        if not M.isDisplayEffect(value)or field(value,'id')~=effect.id then return false end
    end
    return true
end
local function definition(template,name,range)
    return{template=template,name=name,description='',
        baseCost=0,harmful=false,hasMagnitude=false,hasDuration=false,
        hasAttribute=false,hasSkill=false,isAppliedOnce=true,casterLinked=false,
        nonRecastable=false,onSelf=range==0,onTouch=range==1,onTarget=false,
        allowsSpellmaking=false,allowsEnchanting=false,continuousVfx=false,
        particle='',castStatic='',hitStatic='',areaStatic='',bolt='',
        castSound='',hitSound='',areaSound='',boltSound=''}
end
function M.register(content,L,payload)
    local count,seen=0,{}
    for _,effect in ipairs(payload or{})do
        local id=M.markerId(effect)
        if id and not seen[id]then
            local template=assert(content.magicEffects.records[effect.id],
                'Missing contact summary effect: '..tostring(effect.id))
            local name=template.name or tostring(effect.id)
            local attribute=effect.affectedAttribute or effect.affectedSkill
            if attribute then
                local ok,core=pcall(require,'openmw.core')
                local stat=ok and core.stats and core.stats[effect.affectedAttribute and 'Attribute' or 'Skill']
                local record=stat and stat.records[attribute]
                name=name..' ('..tostring(record and record.name or attribute)..')'
            end
            content.magicEffects.records[id]=definition(template,L(effect.range==0
                and 'ItemSummaryOnHitSelf' or 'ItemSummaryOnHit',{effect=name}),contactRange(effect))
            count=count+1;seen[id]=true
        end
    end
    return count
end
function M.registerDescriptions(content,L)
    local template=assert(content.magicEffects.records.restorehealth or content.magicEffects.records.dispel,
        'Missing inert equipment description template')
    local icons=require('scripts.Requiem.magic_icon_catalog').effects
    local count=0
    for descriptionKey,nameKey in pairs(descriptions())do
        local id=descriptionId(descriptionKey)
        local record=definition(template,L(nameKey),descriptionRange(descriptionKey))
        record.icon=icons[id]
        content.magicEffects.records[id]=record
        count=count+1
    end
    return count
end
return M
