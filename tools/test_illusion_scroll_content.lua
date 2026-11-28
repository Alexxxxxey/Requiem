-- Approved Illusion scroll metadata/skill/description contracts; no native game execution.
local balance = require('scripts.Requiem.balance_config')
local rules = require('scripts.Requiem.channel_scroll_rules')
local catalog = require('scripts.Requiem.spell_catalog')
local cfg = balance.channelScrolls
-- Canonical Illusion fixture; full native aliases are covered separately.
cfg.originalReplacements.enabled = false
local approved = {
    illusionCourage={kind='courage',target='touch',spell='requiem_illusion_courage_touch'},
    illusionCharm={kind='charm',target='touch',spell='requiem_illusion_charm_touch'},
    illusionCalm={kind='calm',target='target',spell='requiem_illusion_calm_target'},
    illusionFear={kind='fear',target='target',spell='requiem_illusion_fear_target'},
    illusionFrenzy={kind='frenzy',target='target',spell='requiem_illusion_frenzy_target'},
    illusionSound={kind='sound',target='target',spell='requiem_illusion_sound_target'},
    illusionBlind={kind='blind',target='target',spell='requiem_illusion_blind_target'},
    illusionInvisibility={kind='invisibility',target='self',spell='requiem_illusion_invisibility'},
    illusionSleep={kind='sleep',target='target',spell='requiem_illusion_sleep_target'},
    illusionSilence={kind='silence',target='target',spell='requiem_illusion_silence_target'},
}
local function read(path)
    local file=assert(io.open(path));local text=file:read('*a');file:close();return text
end
local function source(def)return {kind='scroll',recordId=def.recordId,token='owned-receipt'}end
local seen, count = {}, 0
for _,def in ipairs(rules.definitions()) do
    assert(not seen[def.recordId]);seen[def.recordId]=true
    if def.school=='illusion' then count=count+1 end
end
assert(count==10 and #rules.definitions()==90)
for key,expected in pairs(approved) do
    local def=assert(cfg[key])
    assert(def.school=='illusion' and def.castType=='release'
        and def.illusionKind==expected.kind and def.illusionTarget==expected.target
        and def.spellId==expected.spell and def.recordId=='requiem_scroll_illusion_'..expected.kind)
    assert(def.recordId~=def.templateBookId and def.markerOnTarget==(expected.target~='self' and true or nil))
    assert(rules.illusionDefinition(def.spellId,source(def),expected.target)==def)
    assert(rules.illusionDefinition(def.spellId,source(def))==def)
    for _,badSource in ipairs({false,{}, {kind='native',recordId=def.recordId},
        {kind='scroll',recordId=def.recordId:upper()},
        {kind='scroll',recordId=cfg.jump.recordId},
        {kind='scroll',recordId=def.recordId..'_fake'}}) do
        assert(not rules.illusionDefinition(def.spellId,badSource))
    end
    assert(not rules.illusionDefinition(cfg.jump.spellId,source(def)))
    assert(not rules.illusionDefinition(def.spellId,source(def),expected.target=='self' and 'touch' or 'self'))
    local skillReads=0
    for _,actual in ipairs({0,25,100,175}) do
        assert(rules.skillValue(def.spellId,source(def),function()skillReads=skillReads+1;return actual end)==25)
    end
    assert(skillReads==0)
    assert(rules.skillValue(def.spellId,nil,function()skillReads=skillReads+1;return 175 end)==175 and skillReads==1)
    local params=rules.descriptionParams(def)
    local spell=expected.kind=='invisibility' and balance.illusion.spells[def.spellId]
        or balance.illusion.controls[def.spellId]
    assert(params.skill==25 and params.basePower==(expected.kind=='invisibility' and spell.normalMagnitude or spell.basePower)
        and params.baseDuration==(def.durationSeconds or spell.durationSeconds))
    for _,locale in ipairs({'ru','en'}) do
        local text=read('l10n/Requiem/'..locale..'.yaml')
        for _,field in ipairs({'nameKey','effectNameKey','descriptionKey'}) do
            assert(text:find('\n'..def[field]..': ',1,true), 'missing '..locale..' '..def[field])
        end
        local description=assert(text:match('\n'..def.descriptionKey..': ([^\n]+)'))
        assert(description:find('{skill}',1,true) and description:find('{baseDuration}',1,true))
        for placeholder in description:gmatch('{([%w]+)}') do
            assert(params[placeholder]~=nil,'unresolved localized parameter '..placeholder)
        end
        assert(description:find('\\n',1,true),'scroll description should preserve paragraph wrapping')
        if expected.kind=='invisibility' then
            assert(description:find(locale=='ru' and 'применение другого заклинания' or 'casting another spell',1,true))
            assert(not description:find(locale=='ru' and 'новый каст' or 'a new cast',1,true))
        end
    end
    -- Cleanup metadata stays available only for an already saved exact source.
    cfg.enabled=false
    assert(not rules.illusionDefinition(def.spellId,source(def)))
    assert(rules.illusionDefinition(def.spellId,source(def),expected.target,true)==def)
    cfg.enabled=true;balance.illusion.enabled=false
    assert(#rules.definitions()==80 and rules.byRecord(def.recordId)==nil)
    assert(not rules.illusionDefinition(def.spellId,source(def)))
    assert(rules.illusionDefinition(def.spellId,source(def),expected.target,true)==def)
    balance.illusion.enabled=true
end
local blind=cfg.illusionBlind
for _,field in ipairs({'illusionKind','illusionTarget','school','castType','spellId'}) do
    local saved=blind[field]
    blind[field]=field=='illusionKind' and 'nightmare' or field=='illusionTarget' and 'touch'
        or field=='school' and 'alteration' or field=='castType' and 'channel' or 'requiem_illusion_blind_mass'
    assert(not rules.illusionDefinition('requiem_illusion_blind_target',source(blind)))
    blind[field]=saved
end
local control=balance.illusion.controls[blind.spellId]
for _,field in ipairs({'impactArea','radiusFeet'}) do
    local saved=control[field];control[field]=field=='impactArea' and true or 20
    assert(not rules.illusionDefinition(blind.spellId,source(blind)))
    control[field]=saved
end
local invis=cfg.illusionInvisibility
assert(invis.durationSeconds==60 and invis.lifetimeSpellId=='requiem_scroll_illusion_invisibility_lifetime'
    and invis.lifetimeEffectId=='requiem_illusion_invisibility_selector')
for _,field in ipairs({'lifetimeEffectId','lifetimeSpellId','durationSeconds'}) do
    local saved=invis[field]
    for _,bad in ipairs(field=='durationSeconds' and {0,-1,math.huge,0/0,'60'} or {'','chameleon'}) do
        invis[field]=bad
        assert(not rules.illusionDefinition(invis.spellId,source(invis)))
    end
    invis[field]=saved
end
for _,id in ipairs({'requiem_illusion_calm_mass','requiem_illusion_fear_mass','requiem_illusion_frenzy_mass',
    'requiem_illusion_sleep_mass','requiem_illusion_nightmare','requiem_illusion_blur',
    'requiem_illusion_night_eye','requiem_illusion_muffle','requiem_illusion_calm_touch',
    'requiem_illusion_fear_touch','requiem_illusion_sleep_touch'}) do
    assert(not rules.bySpell(id), 'excluded variant added to scroll catalog')
end
assert(not catalog.get(balance.restorationPanacea.spellId),
    'Panacea must remain a private item source, never a public spell')
assert(cfg.testBootstrap.count==3 and balance.magic.alteration.testBootstrap.debugCarryWeightBonus==50000)
-- A disabled Illusion feature starts without its unregistered ordinary marker;
-- other schools still LOAD successfully and keep their complete catalog.
balance.illusion.enabled=false
local records={books={records={}},magicEffects={records={}},
    enchantments={records={},TYPE={CastOnce=0}},spells={records={},TYPE={Spell=0}},RANGE={Self=0,Target=2}}
for _,def in ipairs(rules.definitions()) do
    records.books.records[def.templateBookId]={id=def.templateBookId}
    records.magicEffects.records[def.nativeEffectId]={id=def.nativeEffectId}
end
local nativeMovement={}
for _,id in ipairs({'sc_divineintervention','sc_almsiviintervention','sc_mark','sc_leaguestep'}) do
    nativeMovement[id]={id=id,isScroll=true,enchant='native_'..id,name='Native '..id,mwscript='native_script'}
    records.books.records[id]=nativeMovement[id]
end
records.magicEffects.records[balance.pureBonuses.effects.mageArmorScroll.id]={hasDuration=true,hasMagnitude=true}
assert(records.magicEffects.records[invis.lifetimeEffectId]==nil)
package.loaded['openmw.content']=records
package.loaded['openmw.core']={l10n=function()return function(key)return key end end}
local load=dofile('scripts/Requiem/channel_scroll_content.lua')
load.engineHandlers.onContentFilesLoaded()
for _,def in ipairs(rules.definitions()) do
    assert(records.books.records[def.recordId] and records.enchantments.records[def.enchantmentId])
end
for id,native in pairs(nativeMovement) do
    local book=records.books.records[id]
    assert(book.template==native and book.value==200 and book.weight==.2)
    assert(book.enchant==nil and records.enchantments.records[native.enchant]==nil,
        'economy override must not create a native movement payload')
end
for key in pairs(approved) do
    local def=cfg[key]
    assert(not records.books.records[def.recordId] and not records.enchantments.records[def.enchantmentId]
        and not records.magicEffects.records[def.markerEffectId])
end
assert(records.spells.records[invis.lifetimeSpellId]==nil)
balance.illusion.enabled=true
print('PASS: approved10/excluded8, exact kind/delivery mapping, virtual25/no actor read, RU/EN parameters, disabled cleanup-only metadata/LOAD catalogs,private Panacea excluded from public spells and90/270 starter catalog')
