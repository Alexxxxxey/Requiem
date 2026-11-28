-- Actual LOAD registration of the four source-trait lifetime marker families.
-- Native equip/rendering and timing still require an OpenMW play test.
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local duration=require('scripts.Requiem.conjuration_duration')
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local text=read('scripts/Requiem/content.lua')
local first=assert(text:find('local function registerBoundArmorItemMarkers()',1,true))
local last=assert(text:find('local function onContentFilesLoaded()',first,true))
local body=text:sub(first,last-1)..'\nreturn registerBoundArmorItemMarkers'
local cfg=balance.channelItems.boundArmor
local base=catalog.get(cfg.spellId)
assert(base and base.tags.boundArmor)
assert(cfg.baseDuration==balance.magic.conjuration.spells[cfg.spellId].duration)
local familyExpected={plain='requiem_item_ba_plain',magic='requiem_item_ba_magic',
    absorption='requiem_item_ba_absorb',shock='requiem_item_ba_shock'}
local count=0
for _,lang in ipairs({'ru','en'})do
    local strings={}
    for key,value in ('\n'..read('l10n/Requiem/'..lang..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not strings[key],key);strings[key]=value
    end
    local original={id=cfg.spellId,original=true}
    local foreign={foreign=true}
    local native={spells={records={[cfg.spellId]=original,foreign=foreign},TYPE={Spell=0}},
        magicEffects={records={[base.markerEffectId]={id=base.markerEffectId}}},RANGE={Self=0}}
    local env={balance=balance,spellCatalog=catalog,conjurationDuration=duration,content=native,
        LPreferred=function(key,params)
            local s=assert(strings[key],lang..'/'..key)
            return(s:gsub('{([%w_]+)}',function(k)return tostring(assert(params and params[k],k))end))
        end}
    local fn=assert(loadstring(body));setfenv(fn,setmetatable(env,{__index=_G}));local register=fn()
    register()
    local expectedCount=2
    for key,marker in pairs(familyExpected)do
        assert(cfg.bonuses[key].markerSpellId==marker)
        local function check(id,seconds)
            local spell=assert(native.spells.records[id],id)
            assert(spell.name==strings[base.nameKey]and spell.type==0 and spell.cost==0)
            assert(spell.starterSpellFlag==false and spell.isAutocalc==false and spell.alwaysSucceedFlag)
            assert(#spell.effects==1)
            local e=spell.effects[1]
            assert(e.id==base.markerEffectId and e.range==0 and e.area==0)
            assert(math.abs(e.duration-seconds)<0.000001 and e.magnitudeMin==1 and e.magnitudeMax==1)
            expectedCount=expectedCount+1
        end
        check(marker,120)
        for skill=0,100 do
            check(marker..'_mystic_maelstrom_'..skill,math.floor(120*(1+skill*0.02)+0.5))
        end
        assert(native.spells.records[marker..'_mystic_maelstrom_25'].effects[1].duration==180)
    end
    for _ in pairs(native.spells.records)do count=count+1 end
    assert(count==expectedCount and count==410)
    assert(native.spells.records[cfg.spellId]==original and native.spells.records.foreign==foreign)
    -- Fail explicitly if a later edit would desynchronize the item timer from
    -- the ordinary spell. No independent duration formula is acceptable.
    local previous=cfg.baseDuration;cfg.baseDuration=previous+1
    assert(not pcall(register));cfg.baseDuration=previous
    count=0
    for _,profile in ipairs(balance.channelItems.profiles)do
        if profile.boundArmorBonus then
            local p={baseDuration=cfg.baseDuration}
            for k,v in pairs(cfg.bonuses[profile.boundArmorBonus])do p[k]=v end
            local description=env.LPreferred(profile.descriptionKey,p)
            assert(not description:find('{',1,true)and description:find('120',1,true))
            count=count+1
        end
    end
    assert(count==7);count=0
end
local grants={}
for _,row in ipairs(balance.magic.alteration.testBootstrap.additionalTestItems)do
    grants[row.id]=(grants[row.id]or 0)+row.count
end
for _,profile in ipairs(balance.channelItems.profiles)do
    if profile.boundArmorBonus then assert(grants[profile.recordId]==1,profile.recordId)end
end
print('PASS: actual LOAD four Bound Armor item families/408 exact timers, RU/EN dynamic source-trait descriptions, unchanged ordinary/foreign records and seven startup grants')
