-- Regression for the actual player script with OpenMW-style deferred native
-- additions/removals. NoDuration effects remain visible with native lifetime
-- 1 second even though their potion record duration is zero.
-- Run from the project root with Lua/LuaJIT.
local rawPrint = print
package.loaded['openmw.core']=package.loaded['openmw.core'] or {
    getGameTime=function()return 0 end,getSimulationTime=function()return 0 end,getGameTimeScale=function()return 30 end}
local builtinPairs = pairs
pairs = function(value)
    local mt = getmetatable(value)
    if type(mt) == 'table' and mt.__pairs then return mt.__pairs(value) end
    return builtinPairs(value)
end

local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.potion_catalog')
local effectCatalog = require('scripts.Requiem.alchemy_mvp_effects')
local quality = require('scripts.Requiem.alchemy_quality')
local potionRules = require('scripts.Requiem.potion_balance_rules')
local poisonPayload = require('scripts.Requiem.poison_payload_rules')
local records = {}
for key, effect in builtinPairs(effectCatalog.effects) do
    for _, tier in ipairs(catalog.tiers(key)) do
        local id = catalog.recordId(key, tier)
        local index = quality.index(tier)
        local profile = potionRules.profile(key)
        local visual = catalog.visual(tier)
        local payload = {
            id = effect.bottleEffectId or effect.magicEffectId,
            range = 0, duration = profile.durations[index],
        }
        if not effect.noMagnitude then
            payload.magnitudeMin = profile.magnitudes[index]
            payload.magnitudeMax = profile.magnitudes[index]
        end
        records[id] = {
            id = id, name = id, weight = balance.alchemyMvp.tierWeights[tier],
            value = potionRules.value(key, tier), model = visual.model, icon = visual.icon,
            isAutocalc = false, effects = {payload},
        }
        if effectCatalog.isPoison(key) then
            local active={}
            for field,value in builtinPairs(payload) do active[field]=value end
            active.id=effect.magicEffectId
            local payloadId=catalog.drinkPayloadRecordId(key,tier)
            records[payloadId]={id=payloadId,name=id,weight=balance.alchemyMvp.tierWeights[tier],
                value=potionRules.value(key,tier),model=visual.model,icon=visual.icon,isAutocalc=false,
                effects=poisonPayload.withParalysisWitness({active})}
        end
    end
end
balance.alchemyMvp.potionEffectPriority = { enabled = true, scanIntervalSeconds = 0, debugLogging = true }
local function copy(source)
    local result = {}
    for key, value in builtinPairs(source) do result[key] = value end
    return result
end
local function mixture(keys, tier, id)
    local sorted={};for _,key in ipairs(keys) do sorted[#sorted+1]=key end;table.sort(sorted)
    local first = sorted[1]
    for _, key in ipairs(sorted) do if not catalog.isFixed(key) then first = key; break end end
    local rec = copy(assert(records[catalog.recordId(first, tier)]))
    rec.id, rec.name, rec.effects = id, 'Mixed potion', {}
    rec.effects=assert(potionRules.mixtureEffects(keys,tier,records))
    rec.value = potionRules.mixtureValue(keys, tier)
    records[id] = rec
    return rec
end
package.loaded['scripts.Requiem.consumable_database'] = {
    isBeverage = function(id) return id == 'beverage' end,
    isSkooma = function(id) return id == 'skooma' end,
}
package.loaded['openmw.self'] = { id = 'player' }

local tasteRecords, magicRecords = {}, {}
for key, def in pairs(effectCatalog.effects) do magicRecords[def.magicEffectId]={name=key} end
package.loaded['openmw.content'] = {RANGE={Self=0},potions={records=records},magicEffects={records=magicRecords},
    spells={TYPE={Spell=0},records=tasteRecords}}
package.loaded['openmw.core'].magic = {spells={records=tasteRecords}}
dofile('scripts/Requiem/ingredient_taste_content.lua').engineHandlers.onContentFilesLoaded()
local ingredients = require('scripts.Requiem.alchemy_mvp_data')
for _, row in pairs(ingredients.ingredients) do
    local key = row.effects[1].key
    local spell = assert(tasteRecords[catalog.tasteSpellId(key)],key)
    local src = records[catalog.recordId(key,'bargain')].effects[1]
    local first = spell.effects[1]
    assert(first.id == effectCatalog.get(key).magicEffectId and first.range == 0)
    if effectCatalog.get(key).noMagnitude then
        assert(first.duration == math.ceil(src.duration / 2))
    else
        assert(first.duration == src.duration and first.magnitudeMin + first.magnitudeMax == src.magnitudeMin)
    end
end
local function scenario(returnAddedId)
    local rows, removals, additions = {}, {}, {}
    local sequence, calls, cureExecutions = 0, {}, 0
    local logs, failures, attempts = {}, {}, {}
    package.loaded['scripts.Requiem.debug_log'] = {
        print = function(line) logs[#logs + 1] = tostring(line) end,
        enabled = function() return true end,
    }
    local function makeRow(recordId, activeId)
        local rec = assert(records[recordId] or tasteRecords[recordId])
        local row = { id = recordId, name = rec.name, activeSpellId = activeId, temporary = true, effects = {} }
        for index, effect in ipairs(rec.effects) do
            row.effects[#row.effects + 1] = {
                id = effect.id, index=index-1,
                duration = effect.duration > 0 and effect.duration or nil,
                durationLeft = effect.duration > 0 and effect.duration or nil,
                minMagnitude=effect.magnitudeMin,maxMagnitude=effect.magnitudeMax,
                magnitudeThisFrame=effect.magnitudeMin,
            }
            if effect.id == 'curepoison' then cureExecutions = cureExecutions + 1 end
        end
        return row
    end
    local native = setmetatable({}, { __pairs = function() return next, rows, nil end })
    native.getByActiveSpellId = function(_, id) return rows[id] end
    native.remove = function(_, id) removals[#removals + 1] = id end
    native.add = function(_, options)
        assert(options.stackable == true or tasteRecords[options.id])
        assert(options.ignoreReflect == true and options.ignoreSpellAbsorption == true)
        local adverse=options.id:find('requiem_drink_',1,true)==1
            or options.id==catalog.tasteSpellId('damageHealth') or options.id==catalog.tasteSpellId('paralysis')
            or options.id==catalog.tasteSpellId('lingeringDamageHealth')
        assert(options.ignoreResistances==(not adverse),
            'Already-applied positive effects skip rerolls; fresh adverse effects must resolve native Poison resistance')
        local record=assert(records[options.id] or tasteRecords[options.id])
        assert(#options.effects==(adverse and #record.effects or 1))
        for index,value in ipairs(options.effects) do assert(value==index-1,'Apply each requested native payload index once') end
        attempts[options.id]=(attempts[options.id] or 0)+1
        if (failures[options.id] or 0)>0 then failures[options.id]=failures[options.id]-1;error('Modeled native add refusal') end
        sequence = sequence + 1
        local id = 'generated:' .. sequence
        calls[#calls + 1] = options
        additions[#additions + 1] = { id = id, recordId = options.id }
        -- The generated spell is not iterable until a native update.
        assert(rows[id] == nil)
        if returnAddedId then return id end
    end
    package.loaded['openmw.types'] = { Actor = {objectIsInstance=function()return true end,
        activeEffects=function()return {getEffect=function(_,id)
            local magnitude=0
            for _,row in pairs(rows)do for _,effect in ipairs(row.effects)do
                if effect.id==id then magnitude=magnitude+effect.magnitudeThisFrame end
            end end
            return {magnitude=magnitude}
        end}end,activeSpells = function() return native end }, Potion = { records = records }, Ingredient={record=function(id) return {name=id} end} }
    local script = assert(loadfile('scripts/Requiem/potion_effect_priority_player.lua'))()
    local api = {}
    function api.consume(recordId)
        sequence = sequence + 1
        local id = 'consumed:' .. sequence
        rows[id] = makeRow(recordId, id)
        return id
    end
    function api.update(count)
        for _ = 1, count or 1 do
            script.engineHandlers.onUpdate(1 / 60)
            for _, id in ipairs(removals) do rows[id] = nil end
            for _, addition in ipairs(additions) do rows[addition.id] = makeRow(addition.recordId, addition.id) end
            removals, additions = {}, {}
        end
    end
    function api.reload(data)
        script = assert(loadfile('scripts/Requiem/potion_effect_priority_player.lua'))()
        script.engineHandlers.onLoad(data)
    end
    function api.taste(id) script.eventHandlers.RequiemAlchemyIngredientTasted({recordId=id}) end
    function api.save() return script.engineHandlers.onSave() end
    function api.calls() return calls end
    function api.cures() return cureExecutions end
    function api.rows() return rows end
    function api.logs() return logs end
    function api.failAdd(recordId,count) failures[recordId]=count end
    function api.attempts(recordId) return attempts[recordId] or 0 end
    return api
end

-- Explicit special perfume uses this same slot/queue/save owner. It must not
-- join the ingredient catalogue or stack, even if ordinary priority is disabled.
local musk=balance.alchemyMvp.telvanniBugMusk
records[musk.recordId]={id=musk.recordId,name='Telvanni Bug Musk',effects={{
    id=musk.effectId,range=0,duration=musk.durationSeconds,
    magnitudeMin=musk.dispositionBonus,magnitudeMax=musk.dispositionBonus}}}
assert(not effectCatalog.isSupported('telvanniBugMusk'))
for _,returnsId in ipairs({true,false})do
    for _,enabled in ipairs({true,false})do
        balance.alchemyMvp.potionEffectPriority.enabled=enabled
        local p=scenario(returnsId)
        p.consume(musk.recordId);p.update(4)
        local s=assert(p.save().managed.telvanniBugMusk)
        local id=s.activeSpellId
        assert(p.rows()[id].effects[1].durationLeft==600)
        p.rows()[id].effects[1].durationLeft=7
        p.consume(musk.recordId);p.consume(musk.recordId);p.update(6)
        s=assert(p.save().managed.telvanniBugMusk)
        assert(s.activeSpellId~=id and not p.rows()[id])
        local function check()
            local n,total=0,0
            for _,row in pairs(p.rows())do
                for _,e in ipairs(row.effects)do if e.id==musk.effectId then
                    n=n+1;total=total+e.magnitudeThisFrame
                    assert(e.durationLeft==600)
                end end
            end
            assert(n==1 and total==30,'One perfume30 source, refreshed600 seconds')
        end
        check()
        local saved=p.save();p.reload(saved);p.update(4);check()
        p.rows()[s.activeSpellId]=nil;p.update(4)
        assert(p.save().managed.telvanniBugMusk==nil)
    end
end
balance.alchemyMvp.potionEffectPriority.enabled=true
rawPrint('PASS Bug Musk single source: equal-use refresh, two drinks in one queue, native nil/ID add, current save/expiry and ordinary-priority toggle isolation')

-- A native Cure Poison source must not regenerate itself for every frame.
local instant = scenario(true)
instant.consume(catalog.recordId('curePoison', 'standard'))
instant.update(240)
assert(instant.cures() == 1, 'native instant cure must execute once')
assert(#instant.calls() == 0, 'an already-applied cure must never be re-added')
assert(next(instant.rows()) == nil, 'consumed instant source is removed once')

-- Deferred timed addition must be claimed before the next scanner pass.
local timed = scenario(true)
timed.consume(catalog.recordId('restoreHealth', 'standard'))
timed.update(240)
assert(#timed.calls() == 1, 'queued native timed source must not feed back')
local state = timed.save().managed.restoreHealth
assert(state and state.activeSpellId ~= '' and state.tierKey == 'standard')
for _, line in ipairs(timed.logs()) do assert(not line:find('APPLY FAILED', 1, true)) end

-- Stronger replaces, weaker never changes active identity, equal refreshes.
timed.consume(catalog.recordId('restoreHealth', 'bargain'))
timed.update(3)
assert(#timed.calls() == 1 and timed.save().managed.restoreHealth.activeSpellId == state.activeSpellId)
timed.consume(catalog.recordId('restoreHealth', 'exclusive'))
timed.update(3)
assert(#timed.calls() == 2 and timed.save().managed.restoreHealth.tierKey == 'exclusive')
local strongId = timed.save().managed.restoreHealth.activeSpellId
assert(timed.rows()[state.activeSpellId] == nil)
timed.consume(catalog.recordId('restoreHealth', 'exclusive'))
timed.update(3)
assert(#timed.calls() == 3 and timed.rows()[strongId] == nil)

-- A mixed potion's cure has already executed; normalize only timed health.
mixture({'curePoison', 'restoreHealth'}, 'standard', 'mixture')
local mixed = scenario(true)
mixed.consume('mixture')
mixed.update(240)
assert(mixed.cures() == 1 and #mixed.calls() == 1, 'mixture must not re-execute its instant cure')
assert(mixed.calls()[1].id == catalog.recordId('restoreHealth', 'standard') and mixed.calls()[1].name == 'Mixed potion')

-- Craft prices are family-specific; every tier must be recognized from its
-- canonical effects and appearance rather than the retired universal price.
for _, tier in ipairs(quality.tiers) do
    local id = 'priced_resources_' .. tier
    local rec = mixture({'restoreHealth', 'restoreMagicka'}, tier, id)
    assert(potionRules.tierForRecord(rec, records) == tier)
    assert(rec.value == potionRules.mixtureValue({'restoreMagicka', 'restoreHealth'}, tier))
    local priced = scenario(true)
    priced.consume(id)
    priced.update(4)
    assert(#priced.calls() == 2 and priced.save().managed.restoreHealth.tierKey == tier
        and priced.save().managed.restoreMagicka.tierKey == tier)
    local healthId = priced.save().managed.restoreHealth.activeSpellId
    priced.rows()[healthId].effects[1].durationLeft = 7
    local currentSave = priced.save()
    priced.reload(currentSave)
    priced.update(4)
    assert(#priced.calls() == 2 and priced.save().managed.restoreHealth.activeSpellId == healthId
        and priced.rows()[healthId].effects[1].durationLeft == 7,
        'current-save reload must preserve a priced mixture and its remaining duration')
end

-- A weaker mixture can cost more than a stronger single bottle. Price must
-- never change the logical tier ordering; an equal tier still refreshes.
local weakPrice = mixture({'restoreHealth', 'curePoison'}, 'cheap', 'expensive_weak_mix')
local equalPrice = mixture({'restoreHealth', 'curePoison'}, 'exclusive', 'expensive_equal_mix')
assert(weakPrice.value > records[catalog.recordId('restoreHealth', 'exclusive')].value)
assert(equalPrice.value > weakPrice.value)
local variable = scenario(true)
variable.consume(catalog.recordId('restoreHealth', 'exclusive'))
variable.update(4)
local originalStrong = variable.save().managed.restoreHealth.activeSpellId
variable.consume(weakPrice.id)
variable.update(4)
assert(#variable.calls() == 1 and variable.save().managed.restoreHealth.activeSpellId == originalStrong)
variable.consume(equalPrice.id)
variable.update(4)
assert(#variable.calls() == 2 and variable.rows()[originalStrong] == nil)
local stronger = scenario(true)
stronger.consume(weakPrice.id)
stronger.update(4)
stronger.consume(catalog.recordId('restoreHealth', 'exclusive'))
stronger.update(4)
assert(#stronger.calls() == 2 and stronger.save().managed.restoreHealth.tierKey == 'exclusive')

-- A matching-looking foreign mixture with an altered price or payload stays
-- outside priority ownership; neither old economics nor an approximate match
-- may silently canonicalize it.
local wrongPrice = copy(weakPrice)
wrongPrice.id, wrongPrice.value = 'foreign_wrong_price', weakPrice.value + 5
records[wrongPrice.id] = wrongPrice
local wrongPayload = copy(equalPrice)
wrongPayload.id, wrongPayload.effects = 'foreign_wrong_payload', {}
for _, effect in ipairs(equalPrice.effects) do wrongPayload.effects[#wrongPayload.effects + 1] = copy(effect) end
wrongPayload.effects[1].magnitudeMin = wrongPayload.effects[1].magnitudeMin + 1
records[wrongPayload.id] = wrongPayload
assert(potionRules.tierForRecord(wrongPrice, records) == nil and potionRules.tierForRecord(wrongPayload, records) == nil)
local foreign = scenario(true)
local wrongPriceActive = foreign.consume(wrongPrice.id)
local wrongPayloadActive = foreign.consume(wrongPayload.id)
foreign.update(4)
assert(#foreign.calls() == 0 and foreign.rows()[wrongPriceActive] and foreign.rows()[wrongPayloadActive])

-- Simultaneous rows choose one strongest source while native adds are pending.
local batch = scenario(true)
batch.consume(catalog.recordId('restoreHealth', 'standard'))
batch.consume(catalog.recordId('restoreHealth', 'exclusive'))
batch.consume(catalog.recordId('restoreHealth', 'bargain'))
batch.update(4)
assert(#batch.calls() == 1 and batch.save().managed.restoreHealth.tierKey == 'exclusive')
local activeCount = 0
for _ in builtinPairs(batch.rows()) do activeCount = activeCount + 1 end
assert(activeCount == 1, 'one active native source must remain after a batch')

-- Save/load and regenerated native IDs rebind without refreshing duration.
local saved = batch.save()
batch.reload(saved)
batch.update(5)
assert(#batch.calls() == 1)
local oldId = saved.managed.restoreHealth.activeSpellId
local row = assert(batch.rows()[oldId])
batch.rows()[oldId] = nil
row.activeSpellId = 'regenerated:save'
batch.rows()[row.activeSpellId] = row
batch.reload(saved)
batch.update(5)
assert(#batch.calls() == 1 and batch.save().managed.restoreHealth.activeSpellId == row.activeSpellId)

-- Nil-return API fallback binds the queued result on its following scan.
local legacy = scenario(false)
legacy.consume(catalog.recordId('restoreHealth', 'standard'))
legacy.update(240)
assert(#legacy.calls() == 1 and legacy.save().managed.restoreHealth.activeSpellId ~= '')

-- Instant effect beside an unsupported effect is left to native behavior.
records.unowned = { id = 'unowned', name = 'Unowned', weight = 1, value = 3, effects = {
    { id = 'curepoison', duration = 0 }, { id = 'quest_effect', duration = 30 },
}}
local unowned = scenario(true)
local unownedId = unowned.consume('unowned')
local poisonId = unowned.consume(catalog.recordId('damageHealth', 'standard'))
unowned.update(10)
assert(unowned.rows()[unownedId] and unowned.rows()[poisonId] and #unowned.calls() == 0)

-- A drinkable mixed bottle submits every adverse component once, independently
-- of whether its beneficial component wins, loses or refreshes priority.
do
    local adverseKeys={'damageHealth','lingeringDamageHealth','paralysis'}
    local ids={}
    for _,tier in ipairs(quality.tiers) do
        ids[tier]='adverse_mixture_'..tier
        mixture({'restoreHealth','damageHealth','lingeringDamageHealth','paralysis'},tier,ids[tier])
    end
    local function countCalls(api,id)
        local total=0
        for _,call in ipairs(api.calls()) do if call.id==id then total=total+1 end end
        return total
    end
    local function adverseCalls(api,tier,expected)
        for _,key in ipairs(adverseKeys) do
            local id=catalog.drinkPayloadRecordId(key,tier)
            assert(countCalls(api,id)==expected,'Each consumed bottle submits '..key..' exactly once')
            assert(potionRules.tierForRecord(records[id],records)==nil,
                'Internal active adverse payloads cannot feed back into potion normalization')
        end
    end
    for _,returnsId in ipairs({true,false}) do
        local api=scenario(returnsId)
        api.consume(ids.standard);api.update(4)
        assert(#api.calls()==4 and api.save().managed.restoreHealth.tierKey=='standard')
        local healthId=api.save().managed.restoreHealth.activeSpellId
        api.rows()[healthId].effects[1].durationLeft=7
        api.consume(ids.bargain);api.update(4)
        assert(#api.calls()==7 and api.save().managed.restoreHealth.activeSpellId==healthId
            and api.rows()[healthId].effects[1].durationLeft==7,
            'A weaker mixed potion must not refresh healing, but all adverse components still apply')
        api.consume(ids.exclusive);api.update(4)
        assert(#api.calls()==11 and api.save().managed.restoreHealth.tierKey=='exclusive' and not api.rows()[healthId])
        healthId=api.save().managed.restoreHealth.activeSpellId
        api.consume(ids.exclusive);api.update(4)
        assert(#api.calls()==15 and api.save().managed.restoreHealth.activeSpellId~=healthId and not api.rows()[healthId],
            'Equal mixed potion refreshes healing and adds a new set of adverse effects')
        adverseCalls(api,'standard',1);adverseCalls(api,'bargain',1);adverseCalls(api,'exclusive',2)
        for _,call in ipairs(api.calls()) do
            if call.id==catalog.drinkPayloadRecordId('paralysis','exclusive') then
                assert(#call.effects==2 and call.effects[1]==0 and call.effects[2]==1,
                    'Paralysis and its zero-Poison Cure witness must share the same active source')
            end
        end
        local savedMixed=api.save()
        assert(next(savedMixed.pendingAdverse)==nil)
        api.reload(savedMixed);api.update(240)
        assert(#api.calls()==15,'Repeated scans/current-save reload cannot replay already submitted adverse effects')
    end

    local simultaneous=scenario(false)
    simultaneous.consume(ids.standard);simultaneous.consume(ids.standard)
    simultaneous.update(240)
    assert(#simultaneous.calls()==7 and countCalls(simultaneous,catalog.recordId('restoreHealth','standard'))==1,
        'Same-frame healing batches to one source while two consumed mixtures each retain their own adverse payloads')
    adverseCalls(simultaneous,'standard',2)

    local retry=scenario(false)
    local failedId=catalog.drinkPayloadRecordId('lingeringDamageHealth','exclusive')
    retry.failAdd(failedId,3)
    retry.consume(ids.exclusive);retry.update(2)
    assert(#retry.calls()==3 and retry.attempts(failedId)==2)
    local retrySave=retry.save()
    local pendingCount=0
    for _,request in builtinPairs(retrySave.pendingAdverse) do
        pendingCount=pendingCount+1
        assert(#request.keys==1 and request.keys[1]=='lingeringDamageHealth' and request.tierKey=='exclusive',
            'Only a refused payload remains pending; accepted sibling effects must not be retried')
    end
    assert(pendingCount==1)
    retry.reload(retrySave);retry.update(5)
    assert(#retry.calls()==4 and retry.attempts(failedId)==4 and next(retry.save().pendingAdverse)==nil,
        'Current save/load preserves a refused payload and retries it once accepted without replaying siblings')
    adverseCalls(retry,'exclusive',1)

    -- Disabling beneficial nonstacking must not make mixed potions harmless.
    -- Their original positive source is retained and adverse receipts retire.
    balance.alchemyMvp.potionEffectPriority.enabled=false
    local disabled=scenario(false)
    local original=disabled.consume(ids.standard)
    local pure=disabled.consume(catalog.recordId('damageHealth','standard'))
    disabled.update(20)
    assert(disabled.rows()[original] and disabled.rows()[pure] and #disabled.calls()==3
        and next(disabled.save().managed)==nil,
        'Disabled priority leaves native positive and pure-poison sources intact, while applying mixed harm once')
    adverseCalls(disabled,'standard',1)
    local disabledSave=disabled.save();disabled.reload(disabledSave);disabled.update(20)
    assert(#disabled.calls()==3 and disabled.rows()[original],'Disabled-priority reload cannot replay mixed harm')
    balance.alchemyMvp.potionEffectPriority.enabled=true
end

local tasted=scenario(false)
local healthId=catalog.tasteSpellId('restoreHealth')
tasted.taste('ingred_resin_01');tasted.update(3)
assert(tasted.save().managed.restoreHealth.recordId==healthId)
tasted.reload(tasted.save()); tasted.update(3)
assert(tasted.attempts(healthId)==1)
tasted.taste('ingred_resin_01'); tasted.update(3)
assert(tasted.attempts(healthId)==2)
local bargainHealth=catalog.recordId('restoreHealth','bargain')
tasted.consume(bargainHealth); tasted.update(3)
tasted.taste('ingred_resin_01'); tasted.update(3)
assert(tasted.save().managed.restoreHealth.recordId==bargainHealth and tasted.attempts(healthId)==2)
tasted.taste('ingred_scrib_jelly_02'); tasted.update(3)
assert(tasted.cures()==1)
tasted.taste('ingred_scathecraw_01'); tasted.taste('ingred_racer_plumes_01'); tasted.update(3)
assert(tasted.attempts(catalog.tasteSpellId('paralysis'))==1 and tasted.attempts(catalog.tasteSpellId('damageHealth'))==1)
rawPrint('PASS tasting: all first-slot payloads, repeat doses, priority, save/load, instant cure and adverse effects')
print = rawPrint
rawPrint('PASS potion effect priority: exact priced mixtures, native queue, instant/mixed cures, strengths, batching, save rebind, exclusions')
rawPrint('PASS mixed drinking: unchanged positive priority, every adverse component per bottle, native resistance flags and paralysis witness, nil-return queue, batch receipts, failed-payload retry/current-save no replay, pure-poison exclusion and disabled-priority harm')
