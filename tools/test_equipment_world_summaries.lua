-- Actual contact, worn, selected-item and staff LOAD owners followed by the
-- final decorator. Native APIs are mocked; world rendering is a game check.
local registered=dofile('tools/test_owned_melee_payload_content.lua')
local content,balance=registered.content,registered.balance
local display=require('scripts.Requiem.equipment_display_effects')
local passive=require('scripts.Requiem.item_passive_summaries')
local active=require('scripts.Requiem.item_activation_summaries')
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function copy(value)
    if type(value)~='table'then return value end
    local out={};for key,v in pairs(value)do out[key]=copy(v)end;return out
end
local function equal(a,b)
    if type(a)~=type(b)then return false end
    if type(a)~='table'then return a==b end
    for key,value in pairs(a)do if not equal(value,b[key])then return false end end
    for key in pairs(b)do if a[key]==nil then return false end end
    return true
end
local locale='ru'
local translations={}
for _,lang in ipairs({'ru','en'})do
    translations[lang]={}
    for line in read('l10n/Requiem/'..lang..'.yaml'):gmatch('[^\n]+')do
        local key,value=line:match('^([%w_]+): [\'"](.*)[\'"]$')
        if key then translations[lang][key]=value end
    end
end
local function L(key,params)
    local text=assert(translations[locale][key],tostring(key))
    for name,value in pairs(params or{})do text=text:gsub('{'..name..'}',function()return tostring(value)end)end
    assert(not text:find('{',1,true),'Unresolved summary parameter: '..key)
    return text
end
local function effect(id)
    if not content.magicEffects.records[id]then
        content.magicEffects.records[id]={id=id,name=id,baseCost=7,hasMagnitude=true,hasDuration=true}
    end
end
local families={'sanguineArtifacts','glovePassives','shoePassives','beltPassives','robePassives',
    'amuletPassives','ringPassives','shieldPassives','bootPassives','greavesPassives',
    'gauntletPassives','helmetPassives','cuirassPassives'}
for _,def in pairs(balance.pureBonuses.effects)do effect(def.id)end
for _,entry in pairs(require('scripts.Requiem.enchantment_catalog').entries)do
    for _,id in ipairs(entry.aliases or{})do effect(id)end
end
local function enchant(id)
    content.enchantments.records[id]=content.enchantments.records[id]or
        {type=2,isAutocalc=false,cost=1,charge=100,effects={}}
end
local source=read('scripts/Requiem/content.lua')
local worn=assert(source:match('(local function registerWornItemPassives.-)\nlocal function registerSanguineArtifacts'))
local run=assert(loadstring(worn..'\nreturn registerWornItemPassives'))
setfenv(run,setmetatable({content=content,pureEffects=balance.pureBonuses.effects},{__index=_G}))
local registerWorn=run()
for _,family in ipairs(families)do
    local group=balance.enchantingMvp[family]
    for _,profile in ipairs(group.profiles)do
        enchant(profile.sourceEnchantmentId or profile.enchantmentId)
        for _,row in ipairs(profile.effects)do if row.id then effect(row.id)end end
    end
    registerWorn(group)
end
for _,profile in ipairs(balance.channelItems.profiles)do
    enchant(profile.sourceEnchantmentId);effect(profile.nativeEffectId)
end
local activeItems=require('scripts.Requiem.active_item_enchanting')
for key in pairs(activeItems.entries)do effect(activeItems.markerDefinition(key).nativeEffectId)end
local channel=assert(source:match('(local function registerChannelItems%b().-)\n%-%- Item variants'))
run=assert(loadstring(channel..'\nreturn registerChannelItems'))
setfenv(run,setmetatable({balance=balance,content=content,LPreferred=L},{__index=_G}));run()()
package.loaded['openmw.content']=content
package.loaded['openmw.core']={l10n=function()return L end}
local staffProfiles=require('scripts.Requiem.staff_profiles')
for _,profile in ipairs(staffProfiles.all())do
    effect(profile.markerTemplate or 'firedamage')
    if profile.boundMarkerSpellId then
        effect(assert(require('scripts.Requiem.spell_catalog').get(profile.spellId)).markerEffectId)
    end
end
dofile('scripts/Requiem/staff_test_content.lua').engineHandlers.onContentFilesLoaded()
local originalPayloads,originalWorn={},{}
for id,value in pairs(content.enchantments.records)do
    if id:sub(-8)=='_payload'then originalPayloads[id]=copy(value)end
end
for _,family in ipairs(families)do
    for _,profile in ipairs(balance.enchantingMvp[family].profiles)do
        originalWorn[profile.enchantmentId]=copy(content.enchantments.records[profile.enchantmentId])
    end
end
local function inherited(row,key)
    if row[key]~=nil then return row[key]end
    return row.template and inherited(row.template,key)
end
for _,lang in ipairs({'ru','en'})do
    locale=lang
    dofile('scripts/Requiem/item_world_summaries_content.lua').engineHandlers.onContentFilesLoaded()
    local decorated=0
    for _,group in ipairs({balance.enchantingMvp.elementalMelee,balance.enchantingMvp.standardMelee,
        balance.enchantingMvp.remainingMeleeOnStrike,balance.enchantingMvp.reviewedUniqueMelee})do
        for _,profile in ipairs(group.profiles)do
            if profile.trigger==nil or profile.trigger=='on_strike'then
                local held=assert(content.enchantments.records[profile.enchantmentId])
                local payload=assert(content.enchantments.records[profile.enchantmentId..'_payload'])
                if profile.hybridActivation then
                    assert(#display.strip(held.effects)==1,'hybrid activation selector lost')
                else assert(display.matchesContact(held.effects,payload.effects,passive.extras(profile.recordId)),profile.recordId)end
                decorated=decorated+1
            end
        end
    end
    assert(decorated>=230,'incomplete contact coverage')
    for id,value in pairs(originalPayloads)do assert(equal(content.enchantments.records[id],value),'real payload changed: '..id)end
    for id,value in pairs(originalWorn)do
        local current=assert(content.enchantments.records[id])
        assert(equal(display.strip(current.effects),value.effects),'real worn effect changed: '..id)
        assert(current.charge==value.charge and current.cost==value.cost and current.type==value.type)
    end
    for _,profile in ipairs(staffProfiles.all())do
        local marker=assert(content.magicEffects.records[profile.markerEffectId])
        assert(marker.name==active.name(profile,L))
        local held=assert(content.enchantments.records[profile.enchantmentId])
        for _,key in ipairs(active.keys(profile))do
            local expected=display.descriptionEffect(key).id;local found=false
            for _,row in ipairs(held.effects)do if row.id==expected then found=true end end
            assert(found,'missing active property: '..key)
        end
    end
    for _,id in ipairs(passive.recordIds())do
        local found=false
        for _,profile in ipairs(balance.itemWorldSummary.intrinsicItems)do
            if profile.recordId==id then found=true end
        end
        for _,enchantId in ipairs(passive.enchantmentIds())do
            local actual=content.enchantments.records[enchantId]
            if actual then
                for _,extra in ipairs(passive.extras(id))do
                    for _,row in ipairs(actual.effects)do
                        if row.id==display.descriptionEffect(extra.key).id then found=true end
                    end
                end
            end
        end
        assert(found,'missing property coverage: '..id)
    end
    local mirror=content.enchantments.records.requiem_shield_spellbreaker_en
    assert(#mirror.effects==3 and mirror.effects[3].id==display.descriptionEffect('blockMirror').id)
    local eleidon=content.enchantments.records.requiem_shield_eleidon_en
    assert(#eleidon.effects==3,'existing real guard healing was duplicated')
    for _,key in ipairs({'goldbrand','eltonbrand','razor'})do
        local profile=balance.enchantingMvp.weaponOnStrike[key]
        local held=content.enchantments.records[profile.enchantmentId]
        local row=assert(held.effects[1])
        local def=assert(content.magicEffects.records[row.id])
        assert(row.range==1 and inherited(def,'onTouch')and not inherited(def,'onSelf'),
            key..' world summary falsely advertises damage On Self')
    end
    for _,profile in ipairs(balance.itemWorldSummary.intrinsicItems)do
        local held=content.enchantments.records[profile.enchantmentId]
        assert(held.type==3 and held.cost==0 and held.charge==0 and #held.effects==2)
    end
    for _,value in pairs(content.enchantments.records)do
        for _,row in ipairs(value.effects or{})do
            if display.isDisplayEffect(row)then
                local def=assert(content.magicEffects.records[row.id])
                assert(inherited(def,'baseCost')==0 and not inherited(def,'hasMagnitude')
                    and not inherited(def,'hasDuration')and not inherited(def,'harmful'))
                assert(inherited(def,'name')~=''and not inherited(def,'name'):find('{',1,true))
                for _,field in ipairs({'particle','castStatic','hitStatic','areaStatic','bolt',
                    'castSound','hitSound','areaSound','boltSound'})do assert(inherited(def,field)=='')end
            end
        end
    end
end
print('PASS complete RU/EN final LOAD summaries: contact/active/passive/intrinsic coverage, original payload/CE/payment preservation, repeat registration and inert zero-AI/VFX rows')
return registered
