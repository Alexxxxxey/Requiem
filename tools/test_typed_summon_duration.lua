-- Typed worn summon lifetime: pure LOAD combinations plus the actual actor
-- owner, scroll authority, native statuses, previews and current-save state.
local function read(path)
    local file = assert(io.open(path)); local text = file:read('*a'); file:close(); return text
end
local balance = require('scripts.Requiem.balance_config')
for key, id in pairs({undeadSummonDuration='requiem_undead_summon_duration',
    daedraSummonDuration='requiem_daedra_summon_duration'}) do
    local def = assert(balance.pureBonuses.effects[key], key)
    assert(def.id == id and def.unit == 'percent' and def.preferredLocale == true)
    assert(def.allowsSpellmaking == false and def.allowsEnchanting == false)
    local count = 0
    for _, profile in ipairs(balance.enchantingMvp.beltPassives.profiles) do
        for _, effect in ipairs(profile.effects or {}) do
            if effect.key == key then
                assert(effect.magnitude == 25 and profile.sourceClothingType == 3)
                count = count + 1
            end
        end
    end
    assert(count == 1, key .. ' requires exactly one approved belt source')
end
local woe
for _, profile in ipairs(balance.enchantingMvp.robePassives.profiles) do
    if profile.recordId == 'mantle of woe' then
        assert(profile.sourceClothingType == 4)
        for _, effect in ipairs(profile.effects or {}) do
            if effect.key == 'summonDuration' then
                assert(effect.magnitude == 25)
                woe = true
            end
        end
    end
end
assert(woe, 'Mantle of Woe supplies the approved generic25 robe-slot bonus')
local heartrime
for _, profile in ipairs(balance.enchantingMvp.amuletPassives.profiles) do
    if profile.recordId == 'artifact_amulet of heartrime' then
        assert(profile.sourceClothingType == 9)
        for _, effect in ipairs(profile.effects or {}) do
            if effect.key == 'summonDuration' then
                assert(effect.magnitude == 25)
                heartrime = true
            end
        end
    end
end
assert(heartrime, 'Heartrime supplies the approved generic25 amulet-slot bonus')
local typedAmulets={['amulet of igniis']='daedraSummonDuration',['bone charm']='undeadSummonDuration',
    ['graveward amulet']='undeadSummonDuration',['amulet of shades']='undeadSummonDuration'}
local foundAmulets={}
for _,profile in ipairs(balance.enchantingMvp.amuletPassives.profiles)do
    for _,effect in ipairs(profile.effects or {})do
        if effect.key=='undeadSummonDuration'or effect.key=='daedraSummonDuration'then
            assert(typedAmulets[profile.recordId]==effect.key and profile.sourceClothingType==9 and effect.magnitude==25)
            assert(not foundAmulets[profile.recordId]);foundAmulets[profile.recordId]=true
        end
    end
end
for recordId in pairs(typedAmulets)do assert(foundAmulets[recordId],recordId..' missing typed amulet source')end
-- Neither shared duration helper may load an actor/context API at LOAD time.
for _, name in ipairs({'types','self','interfaces','core'}) do
    package.preload['openmw.'..name] = function() error('engine API in pure duration helper') end
end
local duration = require('scripts.Requiem.conjuration_duration')
local status = require('scripts.Requiem.conjuration_status')
local catalog = require('scripts.Requiem.spell_catalog')
local ghost = assert(catalog.get('requiem_conj_summon_ancestral_ghost'))
local scamp = assert(catalog.get('requiem_conj_summon_scamp'))
-- Ritualism with the earlier three worn slots gives148.5 seconds. Different valid
-- multiplication orders must select the same native timer at this half-second.
local halfId = status.recordId(ghost.id,149)
assert(status.recordId(ghost.id,60*1.5*1.65) == halfId)
assert(status.recordId(ghost.id,60*(1.5*1.65)) == halfId)
assert(status.recordId(ghost.id,148.4999) == status.recordId(ghost.id,148))
assert(status.recordId(ghost.id,148.5001) == halfId)
local function same(actual, expected)
    assert(#actual == #expected, table.concat(actual, ',') .. ' != ' .. table.concat(expected, ','))
    for i, value in ipairs(expected) do assert(actual[i] == value) end
end
-- Keep the earlier one-item-per-clothing-type alternative checks independent
-- of rings, then restore the authored two-ring source before actual owners run.
local authoredRings=balance.enchantingMvp.ringPassives.profiles
-- Keep the historical clothing-only enumerator cases isolated; the helmet
-- integration model covers the additional single-head choices and live owners.
local authoredHelmets=balance.enchantingMvp.helmetPassives.profiles
balance.enchantingMvp.helmetPassives.profiles={}
balance.enchantingMvp.ringPassives.profiles={}
same(duration.possibleSummonBonuses(ghost), {0,15,25,40,50,65,75,90})
same(duration.possibleSummonBonuses(scamp), {0,15,25,40,50,65,75,90})
same(duration.possibleSummonBonuses(catalog.get('requiem_conj_bound_dagger')), {0})
same(duration.possibleSummonBonuses(catalog.get('requiem_conj_command_daedra')), {0})
local seen = {}
assert(duration.summonBonusPercent(ghost, function(key) seen[key]=true; return 25 end) == 50)
assert(seen.summonDuration and seen.undeadSummonDuration and not seen.daedraSummonDuration)
-- Future authored alternatives in the same slot still cannot be combined.
local originals = balance.enchantingMvp.beltPassives.profiles
balance.enchantingMvp.beltPassives.profiles = {
    {sourceClothingType=3,effects={{key='undeadSummonDuration',magnitude=25}}},
    {sourceClothingType=3,effects={{key='undeadSummonDuration',magnitude=50}}},
    {sourceClothingType=3,effects={{key='summonDuration',magnitude=7}}},
    {sourceClothingType=3,effects={{key='daedraSummonDuration',magnitude=300}}},
}
same(duration.possibleSummonBonuses(ghost), {0,7,15,22,25,32,40,47,50,57,65,72,75,90,100,115})
balance.enchantingMvp.beltPassives.profiles = originals
local originalRobes = balance.enchantingMvp.robePassives.profiles
balance.enchantingMvp.robePassives.profiles = {
    {sourceClothingType=4,effects={{key='summonDuration',magnitude=25}}},
    {sourceClothingType=4,effects={{key='summonDuration',magnitude=40}}},
}
same(duration.possibleSummonBonuses(ghost), {0,15,25,40,50,55,65,75,80,90,105})
balance.enchantingMvp.robePassives.profiles = originalRobes
local originalAmulets = balance.enchantingMvp.amuletPassives.profiles
balance.enchantingMvp.amuletPassives.profiles = {
    {sourceClothingType=9,effects={{key='summonDuration',magnitude=25}}},
    {sourceClothingType=9,effects={{key='summonDuration',magnitude=40}}},
}
same(duration.possibleSummonBonuses(ghost), {0,15,25,40,50,55,65,75,80,90,105})
balance.enchantingMvp.amuletPassives.profiles = originalAmulets
balance.enchantingMvp.ringPassives.profiles=authoredRings
same(duration.possibleSummonBonuses(ghost), {0,15,25,40,50,65,75,90,100,115,125,140})
same(duration.possibleSummonBonuses(scamp), {0,15,25,40,50,65,75,90})
for _, name in ipairs({'types','self','interfaces','core'}) do package.preload['openmw.'..name] = nil end
balance.enchantingMvp.helmetPassives.profiles=authoredHelmets

local prefix = assert(read('tools/test_conjuration_scroll_runtime.lua'):match('^(.-)\n%-%- Every summon,'))
local execute = assert(loadstring(prefix .. '\n' .. [=[
local function read(path)
    local file=assert(io.open(path));local text=file:read('*a');file:close();return text
end
local function equip(generic, undead, daedra)
    self.effects = {}
    for key, magnitude in pairs({summonDuration=generic or 0,
        undeadSummonDuration=undead or 0,daedraSummonDuration=daedra or 0}) do
        self.effects[balance.pureBonuses.effects[key].id] = magnitude
    end
end
local function itemMultiplier(meta, generic, undead, daedra)
    return 1 + (generic + (catalog.hasTag(meta,'undead') and undead or daedra)) / 100
end
limit = 100
-- Use actual authored profiles in each physical slot. The amulet is either
-- generic Heartrime or one typed source; two amulets can never combine. A typed
-- amulet plus a matching belt produces50 typed points. Both physical ring
-- slots can independently hold an Ancestor or Nervion ring, lifting undead totals to140.
local choices={}
local indices={summonDuration=1,undeadSummonDuration=2,daedraSummonDuration=3}
for _,family in ipairs({'glovePassives','robePassives','beltPassives','amuletPassives','ringPassives'})do
    for _,profile in ipairs(balance.enchantingMvp[family].profiles)do
        local eligible=false
        for _,effect in ipairs(profile.effects or {})do if indices[effect.key]then eligible=true end end
        if eligible then
            local slot=assert(profile.sourceClothingType)
            choices[slot]=choices[slot]or{false};table.insert(choices[slot],profile)
        end
    end
end
local cases={{0,0,0}}
for _,slot in ipairs({5,4,3,9,8,8})do
    local expanded={}
    for _,prior in ipairs(cases)do
        for _,profile in ipairs(assert(choices[slot]))do
            local worn={prior[1],prior[2],prior[3],amuletId=prior.amuletId,ringCount=prior.ringCount or 0}
            if profile then
                for _,effect in ipairs(profile.effects or {})do
                    local index=indices[effect.key]
                    if index then worn[index]=worn[index]+effect.magnitude end
                end
                if slot==9 then assert(not worn.amuletId);worn.amuletId=profile.recordId end
                if slot==8 then
                    assert(profile.recordId=="ancestor's ring"or profile.recordId=='expensive_ring_01_hrdt')
                    worn.ringCount=worn.ringCount+1
                end
            end
            expanded[#expanded+1]=worn
        end
    end
    cases=expanded
end
assert(#cases==648,'two glove x two robe x three belt x six amulet x three left-ring x three right-ring alternatives')
local amuletIds={'artifact_amulet of heartrime','amulet of igniis','bone charm','graveward amulet','amulet of shades'}
local function maxWorn(recordId,meta)
    local selected,best=nil,-1
    for _,worn in ipairs(cases)do
        if worn.amuletId==recordId then
            local multiplier=itemMultiplier(meta,unpack(worn))
            if multiplier>best then best=multiplier;selected=worn end
        end
    end
    return assert(selected,'missing actual amulet choice '..recordId),best
end
for _,recordId in ipairs(amuletIds)do
    for _,id in ipairs({'requiem_conj_summon_ancestral_ghost','requiem_conj_summon_scamp'})do
        local meta=assert(catalog.get(id));local worn,mult=maxWorn(recordId,meta)
        local matching=recordId=='artifact_amulet of heartrime'
            or(recordId=='amulet of igniis')==catalog.hasTag(meta,'daedra')
        near(mult,(matching and 1.9 or 1.65)+(catalog.hasTag(meta,'undead')and .5 or 0))
        if catalog.hasTag(meta,'undead')then assert(worn.ringCount==2)end
        assert(worn.amuletId==recordId)
    end
end
for _, def in ipairs(summonDefs) do
    local meta = assert(catalog.get(def.spellId))
    assert(catalog.hasTag(meta,'undead') ~= catalog.hasTag(meta,'daedra'), 'exclusive typed family')
    local registered = {}
    for _, seconds in ipairs(status.possibleDurations(meta)) do registered[status.recordId(meta.id,seconds)] = true end
    local function covered(seconds)
        assert(registered[status.recordId(meta.id,seconds)], meta.id .. ' missing LOAD timer ' .. seconds)
    end
    local base = cfg.spells[meta.id].duration
    for _, bonus in ipairs(durations.possibleSummonBonuses(meta)) do
        local item = 1 + bonus/100
        covered(base*item); covered(base*2*item)
        if catalog.hasTag(meta,'daedra') then
            for value=catalog.rankOrder[meta.rank],100 do
                local seconds=base*durations.stabilizedMultiplier(meta.rank,value)*item
                covered(seconds); covered(seconds*2)
            end
            covered(base*durations.stabilizedMultiplier(meta.rank,25)*item)
        else
            for _, mult in ipairs({balance.perks.conjuration.necromancy.undeadDurationMultiplier,
                balance.perks.conjuration.ritualism.undeadDurationMultiplier}) do
                covered(base*mult*item); covered(base*mult*2*item)
            end
        end
    end
    for _, all in ipairs({false,true}) do
        setPerks(all); skill=100
        local ordinary=base
        if all and catalog.hasTag(meta,'daedra') then ordinary=ordinary*durations.stabilizedMultiplier(meta.rank,100) end
        if all and catalog.hasTag(meta,'undead') then ordinary=ordinary*balance.perks.conjuration.ritualism.undeadDurationMultiplier end
        for _, worn in ipairs(cases) do
            local item=itemMultiplier(meta,unpack(worn))
            for _, mode in ipairs({'normal','quick','empowered','staff'}) do
                summons.engineHandlers.onInit(); active={}; equip(unpack(worn))
                local empowered=mode=='empowered'
                local cast=empowered and 2 or 1
                assert(summons.interface.castDirect(meta.id,{source=mode,empowered=empowered,durationMultiplier=cast}))
                local entry=summons.interface.getActiveSummons()[1]
                near(entry.duration,ordinary*cast*item)
                assert(spellRecords[status.recordId(meta.id,entry.duration)], meta.id .. ' missing timer record '
                    .. status.recordId(meta.id,entry.duration))
                assert(entry.variantTier==(all and catalog.hasTag(meta,'daedra') and 'superior' or nil))
                local preview=assert(summons.interface.getDurationPreview(meta.id))
                near(preview.normalDuration,ordinary*item)
                if preview.empoweredAvailable then near(preview.empoweredDuration,ordinary*2*item) end
                summons.engineHandlers.onUpdate(.05)
                assert(summons.interface.getActiveSummons()[1].statusActiveSpellId,
                    meta.id .. ' ' .. mode .. ' has no native timer at bonus ' .. (item-1)*100)
            end
            for _, actual in ipairs({0,175}) do
                summons.engineHandlers.onInit();active={};equip(unpack(worn));skill=actual;skillReads=0
                local source=acquire(def,2)
                local expected=base
                if all and catalog.hasTag(meta,'daedra') then expected=expected*durations.stabilizedMultiplier(meta.rank,25) end
                if all and catalog.hasTag(meta,'undead') then expected=expected*balance.perks.conjuration.ritualism.undeadDurationMultiplier end
                local preview=assert(summons.interface.getDurationPreview(meta.id,source))
                near(preview.normalDuration,expected*item);assert(not preview.empoweredAvailable)
                local beforeSpent=spent
                assert(summons.interface.castDirect(meta.id,{castSource=source,empowered=true,durationMultiplier=99}))
                local entry=summons.interface.getActiveSummons()[1]
                near(entry.duration,expected*item)
                assert(not entry.empowered and skillReads==0 and spent==beforeSpent)
                finish(source);summons.engineHandlers.onUpdate(.05)
                assert(summons.interface.getActiveSummons()[1].statusActiveSpellId)
            end
        end
    end
end
-- Native marker detection reaches the same owner as direct/Quick/item routes.
setPerks(false);skill=0
for _, generic in ipairs({40,50,65}) do
    equip(generic,0,25);summons.engineHandlers.onInit()
    active={native={id='requiem_conj_summon_scamp',activeSpellId='native'}}
    summons.engineHandlers.onUpdate(.05)
    near(summons.interface.getActiveSummons()[1].duration,60*(1+(generic+25)/100))
end
for _,recordId in ipairs(amuletIds)do
    for _,id in ipairs({'requiem_conj_summon_ancestral_ghost','requiem_conj_summon_scamp'})do
        local worn,mult=maxWorn(recordId,assert(catalog.get(id)))
        equip(unpack(worn));summons.engineHandlers.onInit()
        active={native={id=id,activeSpellId='native'}}
        summons.engineHandlers.onUpdate(.05)
        near(summons.interface.getActiveSummons()[1].duration,cfg.spells[id].duration*mult)
    end
end
-- Save the already released lifetime at65/75/90%; swapping all four slots
-- changes only future summons/UI. Loading never spawns/reapplies item bonuses.
for _, id in ipairs({'requiem_conj_summon_scamp','requiem_conj_summon_ancestral_ghost'}) do
 local meta=assert(catalog.get(id))
 for _, generic in ipairs({40,50,65}) do
    summons.engineHandlers.onInit();active={}
    equip(generic,catalog.hasTag(meta,'undead') and 25 or 0,catalog.hasTag(meta,'daedra') and 25 or 0)
    assert(summons.interface.castDirect(id,{source='quick'}))
    summons.engineHandlers.onUpdate(.05);summons.engineHandlers.onUpdate(17)
    local before=summons.interface.getActiveSummons()[1]
    near(before.duration,60*(1+(generic+25)/100))
    local saved=copy(summons.engineHandlers.onSave())
    local spawnCount=eventCount('RequiemConjurationSpawn')
    equip(0,0,0);summons=dofile('scripts/Requiem/conjuration.lua');I.RequiemConjuration=summons.interface
    summons.engineHandlers.onLoad(saved)
    near(summons.interface.getActiveSummons()[1].remaining,before.remaining)
    near(summons.interface.getDurationPreview(id).normalDuration,60)
    assert(eventCount('RequiemConjurationSpawn')==spawnCount)
    summons.engineHandlers.onUpdate(before.remaining-.01);assert(#summons.interface.getActiveSummons()==1)
    summons.engineHandlers.onUpdate(.02);assert(#summons.interface.getActiveSummons()==0)
 end
end
-- Save a lifetime released with each actual generic/typed amulet. Matching
-- belt+amulet typed50 and a mismatched amulet both retain the released value.
for _,recordId in ipairs(amuletIds)do
 for _,id in ipairs({'requiem_conj_summon_scamp','requiem_conj_summon_ancestral_ghost'})do
    local worn,mult=maxWorn(recordId,assert(catalog.get(id)))
    summons.engineHandlers.onInit();active={};equip(unpack(worn))
    assert(summons.interface.castDirect(id,{source='quick'}))
    summons.engineHandlers.onUpdate(.05);summons.engineHandlers.onUpdate(17)
    local before=summons.interface.getActiveSummons()[1]
    near(before.duration,cfg.spells[id].duration*mult)
    local saved=copy(summons.engineHandlers.onSave());local spawnCount=eventCount('RequiemConjurationSpawn')
    equip(0,0,0);summons=dofile('scripts/Requiem/conjuration.lua');I.RequiemConjuration=summons.interface
    summons.engineHandlers.onLoad(saved)
    near(summons.interface.getActiveSummons()[1].remaining,before.remaining)
    near(summons.interface.getDurationPreview(id).normalDuration,cfg.spells[id].duration)
    assert(eventCount('RequiemConjurationSpawn')==spawnCount)
    summons.engineHandlers.onUpdate(before.remaining-.01);assert(#summons.interface.getActiveSummons()==1)
    summons.engineHandlers.onUpdate(.02);assert(#summons.interface.getActiveSummons()==0)
 end
end
-- NPCs inherit the same effect reader. Bound and control spells remain outside
-- creature admission, while the pure Bound duration helpers remain unchanged.
self.type=types.NPC
for _, generic in ipairs({40,50,65}) do
    equip(generic,0,25);summons.engineHandlers.onInit();active={}
    assert(summons.interface.castDirect('requiem_conj_summon_scamp',{}))
    near(summons.interface.getActiveSummons()[1].duration,60*(1+(generic+25)/100))
end
for _,def in ipairs(summonDefs)do
    local meta=assert(catalog.get(def.spellId))
    for _,recordId in ipairs(amuletIds)do
        local worn,mult=maxWorn(recordId,meta)
        equip(unpack(worn));summons.engineHandlers.onInit();active={}
        assert(summons.interface.castDirect(meta.id,{}))
        near(summons.interface.getActiveSummons()[1].duration,cfg.spells[meta.id].duration*mult)
    end
end
for _, id in ipairs({'requiem_conj_bound_dagger','requiem_conj_bound_armor','requiem_conj_bound_shield',
    'requiem_conj_command_daedra','requiem_conj_banish_daedra','summon flame atronach'}) do
    assert(not summons.interface.castDirect(id,{}));assert(summons.interface.getDurationPreview(id)==nil)
end
assert(durations.boundDuration(120,100)==360 and durations.boundArmorDuration(120,100)==360
    and durations.boundShieldDuration(120,100)==360)
-- The real MWE, IE and staff callbacks display high75/90% lifetimes and
-- update one existing row after removal. Their read-only previews must match
-- the same actual creature owner rather than clamp to the earlier65% maximum.
self.type=Player;summons.engineHandlers.onInit();active={}
setPerks(false);skill=0;I.RequiemConjuration=summons.interface
local scamp=assert(rules.bySpell('requiem_conj_summon_scamp'))
local uiCases={{total=75},{total=90}}
for count=0,2 do uiCases[#uiCases+1]={total=90+25*count,ringCount=count,spellId='requiem_conj_summon_ancestral_ghost'}end
for _,recordId in ipairs(amuletIds)do uiCases[#uiCases+1]={amuletId=recordId}end
for _,uiCase in ipairs(uiCases)do
    local scroll=uiCase.spellId and assert(rules.bySpell(uiCase.spellId))or scamp
    local totalBonus=uiCase.total
    if not totalBonus then local _,mult=maxWorn(uiCase.amuletId,assert(catalog.get(scamp.spellId)));totalBonus=(mult-1)*100 end
    local function bonus(value,spellId)
        if value==0 then equip(0,0,0);return 0 end
        local meta=assert(catalog.get(spellId or scroll.spellId))
        if uiCase.ringCount then
            local undead=catalog.hasTag(meta,'undead')
            local extra=undead and 25*uiCase.ringCount or 0
            equip(65,undead and 25+extra or 0,undead and 0 or 25)
            return 90+extra
        end
        if uiCase.amuletId then
            local worn,mult=maxWorn(uiCase.amuletId,meta);equip(unpack(worn));return(mult-1)*100
        end
        equip(value-25,catalog.hasTag(meta,'undead') and 25 or 0,
            catalog.hasTag(meta,'daedra') and 25 or 0)
        return value
    end
    bonus(totalBonus)
    local durationText='Duration: '..math.floor(60*(1+totalBonus/100)+.5)..' s'
-- Existing IE and MWE scroll descriptions keep their base/virtual25 text while
-- appending a live duration; reused layouts update instead of accumulating rows.
local function l10n(key,params)
 if key=='MagicWindowSecondsShort'then return tostring(params.seconds)..' s'end
 if key=='MagicWindowSummonDurationLabel'then return 'Duration'end
 return key
end
local function content(rows)rows=rows or {};function rows:add(row)table.insert(self,row)end;return rows end
local function find(layout,name)
 if layout.name==name then return layout end
 for _,child in pairs(layout.content or {})do if type(child)=='table'then local row=find(child,name);if row then return row end end end
end
local mwe=read('scripts/Requiem/magic_window_extender_integration.lua')
local commonEnv=setmetatable({I=I,channelScrollRules=rules,l10n=l10n,
 secondsLabel=function(value)return l10n('MagicWindowSecondsShort',{seconds=math.floor(value+.5)})end,
 findNamedLayout=find,util={vector2=function()return {}end}}, {__index=_G})
local previewBody=assert(mwe:match('(local function summonDurationPreview.-)\nlocal function mageArmorDurationPreview'))
local modifierBody=assert(mwe:match('(local function makeChannelScrollTooltipModifier.-)\nlocal function install'))
local chunk=assert(loadstring(previewBody..'\n'..modifierBody..'\nreturn makeChannelScrollTooltipModifier'));setfenv(chunk,commonEnv)
local mw={Templates={BASE={textParagraph={}}},Constants={Colors={DEFAULT={}}}}
local modify=chunk()(mw)
local view={name='tooltip',content=content()};local book={recordId=scroll.recordId}
modify(book,view);assert(#view.content==1 and view.content[1].props.text:find(durationText,1,true))
bonus(0);modify(book,view);assert(#view.content==1 and view.content[1].props.text:find('Duration: 60 s',1,true))
local ie=read('scripts/Requiem/inventory_extender_integration.lua')
local ieBody=assert(ie:match('(local function ensureArmorTooltipIntegration.-)\nlocal function ensureWeightColumn'))
local callback
I.InventoryExtender={Templates=mw.Templates,registerTooltipModifier=function(_,fn)callback=fn end}
local identity=function(_,layout)return layout end
local ieEnv=setmetatable({I=I,channelScrollRules=rules,l10n=l10n,util=commonEnv.util,
 tooltipInner=function(layout)return layout.content end,
 findNamed=function(rows,name)for _,row in ipairs(rows)do if row.name==name then return row end end end,
 patchTemperedTooltipName=identity,patchEquipmentTooltipWeight=identity,patchEquipmentTooltipValue=identity,
 patchEquipmentTooltipMetadata=identity,patchWeaponPoisonTooltip=identity,patchBlockingReflectionTooltip=identity,patchEquipmentSmithingDebug=identity,
 stripSunsDuskSectionFromNonFoodIngredient=identity,patchFoodTooltip=identity,patchIngredientTooltipKnowledge=identity,
 requiemDebugEnabled=function()return false end}, {__index=_G})
chunk=assert(loadstring(ieBody..'\nreturn ensureArmorTooltipIntegration'));setfenv(chunk,ieEnv);assert(chunk()())
local inventoryView={content=content()};callback(book,inventoryView)
assert(#inventoryView.content==1 and inventoryView.content[1].props.text:find('Duration: 60 s',1,true))
bonus(totalBonus);callback(book,inventoryView)
assert(#inventoryView.content==1 and inventoryView.content[1].props.text:find(durationText,1,true))
-- Actual staff tooltip callback quotes the same owned lifetime for both
-- creature-summoning items, updates after unequip and leaves Bound items alone.
local tooltipPrefix=assert(read('tools/test_staff_tooltips.lua'):match('^(.-)\nlocal staff={weapon=true'))
local tooltipCheck=assert(loadstring(tooltipPrefix..'\n'..[==[
local api,setBonus,totalBonus=...
I.RequiemConjuration=api
for _,profile in ipairs({cfg.scourge,cfg.fleshChannel})do
 local actualBonus=setBonus(totalBonus,profile.spellId)
 local durationText='Duration: '..math.floor(60*(1+actualBonus/100)+.5)..' s'
 local item={recordId=profile.recordId,enchant=profile.enchantmentId,weapon=true,
  weaponType=profile==cfg.scourge and 3 or 5,isValid=function()return true end}
 local view=layout();callbacks.inventory(item,view)
 local rows=view.content.padding.content.tooltip.content
 assert(rows.requiemStaffSummonDuration.props.text==durationText)
 setBonus(0);callbacks.inventory(item,view)
 rows=view.content.padding.content.tooltip.content
 assert(rows.requiemStaffSummonDuration.props.text=='Duration: 60 s')
 local count=0;for _,row in ipairs(rows)do if row.name=='requiemStaffSummonDuration'then count=count+1 end end
 assert(count==1,'reused item tooltip accumulated lifetimes')
end
]==]));tooltipCheck(summons.interface,bonus,totalBonus)
end
report('PASS typed summon duration: all18 creatures over648 actual slot combinations including zero/one/two Ancestor or Nervion rings, undead maximum140/daedra90, generic Heartrime vs Igniis/Bone/Graveward/Shades and matching belt+amulet typed50; normal/Quick/Empowered/item/native/NPC/virtual25 scroll owners, rounding/LOAD statuses, actual IE/MWE/staff matching/mismatched previews including90/115/140, removal and retained current-save lifetimes')
]=]))
execute()
