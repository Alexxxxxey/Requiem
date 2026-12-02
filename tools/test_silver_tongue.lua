-- Actual dialogue host and barter functions, with engine records/stats modeled.
local report = print
local function read(path)
    local file = assert(io.open(path)); local source = file:read('*a'); file:close(); return source
end
local function near(actual, expected)
    assert(math.abs(actual - expected) < 1e-6, tostring(actual) .. ' ~= ' .. tostring(expected))
end
local function upvalue(fn, key)
    for index = 1, 100 do
        local name, value = debug.getupvalue(fn, index)
        if name == key then return value end
        if not name then break end
    end
    error('Missing actual closure: ' .. key)
end
local balance = require('scripts.Requiem.balance_config')
local socialActors = require('scripts.Requiem.social_actor_rules')
local player = { id = 'player', record = { isMale = true }, npc = true }
local target = { id = 'target', recordId = 'target', record = { isMale = true }, npc = true }
local state = { silver = true, speech = 25, magic = 0, events = {}, logs = {} }
local NPC = {
    objectIsInstance = function(actor) return actor.npc == true end,
    record = function(actor)
        if actor.recordFault then error('record unavailable') end
        return actor.record
    end,
    getDisposition = function() return 50 end,
    getBaseDisposition = function() return 50 end,
    stats = { skills = { speechcraft = function() return { modified = 40 } end } },
}
local Actor = {
    stats = {
        attributes = { strength = function() return { modified = 40 } end },
        ai = { fight = function() return { modified = 40 } end, flee = function() return { modified = 0 } end },
        level = function() return { current = 10 } end,
    },
    inventory = function() return { countOf = function(_, id) assert(id == 'gold_001'); return 1000 end } end,
}
local interfaces = {
    RequiemLeveling = { getSkillBase = function(id) return id == 'speechcraft' and state.speech or 0 end },
    RequiemPerks = { getSpeechcraftStatus = function() return { silverTongue = state.silver } end },
}
local barrier = { key = 'test', topic = 'topic', sourceInfoId = 'source', category = 'test',
    requiredDisposition = 75, methods = { persuade = true, intimidate = true, bribe = true } }
package.loaded['openmw.self'] = player
package.loaded['openmw.types'] = { NPC = NPC, Actor = Actor }
package.loaded['openmw.interfaces'] = interfaces
package.loaded['openmw.ui'] = { showMessage = function() end }
package.loaded['openmw.core'] = {
    contentFiles = { has = function() return true end },
    sendGlobalEvent = function(name, data) state.events[#state.events + 1] = { name = name, data = data } end,
}
package.loaded['scripts.Requiem.speechcraft_mass_data'] = { byGate = { gate = barrier }, bySuccess = {} }
package.loaded['scripts.Requiem.pure_bonuses'] = { effectMagnitude = function(actor, effect)
    assert(actor == player)
    if effect == 'speechChecks' then return state.magic + (state.lover and 25 or 0) end
    if effect == 'dialogueSkillUnlock' then return state.lover and 1 or 0 end
    if effect == 'oppositeSexSpeech' then return state.lover and 15 or 0 end
    error('Unexpected social effect: '..effect)
end }
package.loaded['scripts.Requiem.debug_log'] = {
    enabled = function() return true end,
    print = function(value) state.logs[#state.logs + 1] = value end,
}
local chunk = assert(loadfile('scripts/Requiem/speechcraft.lua'))
setfenv(chunk, setmetatable({}, { __index = _G }))
local host = chunk()
local compute = upvalue(upvalue(host.eventHandlers.DialogueResponse, 'gateResponse'), 'compute')
local cfg = balance.perks.speechcraft.silverTongue
assert(cfg.dialogueCheckBonus == 15 and cfg.oppositeSexDialogueExtraBonus == 15)
for _, male in ipairs({ true, false }) do
    player.record.isMale = male
    for _, opposite in ipairs({ false, true }) do
        target.record.isMale = male
        if opposite then target.record.isMale = not male end
        local r = compute(barrier, target)
        near(r.checkSpeech, opposite and 55 or 40)
        near(r.silverTongueBonus, opposite and 30 or 15)
        near(r.dialogueSkillContribution, 25)
        assert(r.oppositeSex == opposite and r.persuade == opposite and r.intimidate == opposite)
        near(r.bribeCost, 170)
        host.eventHandlers.DialogueResponse({ type = 'topic', infoId = 'gate', actor = target })
        local event = state.events[#state.events]
        assert(event.name == 'RequiemSpeechcraftOutcomes' and event.data.persuade == opposite
            and event.data.intimidate == opposite and event.data.bribe)
        assert(state.logs[#state.logs]:find('oppositeSex=' .. tostring(opposite), 1, true))
    end
end
state.magic = 17
local r = compute(barrier, target)
near(r.checkSpeech, 72); near(r.magicSpeechBonus, 17); near(r.bribeCost, 170)
state.silver = false
r = compute(barrier, target)
near(r.checkSpeech, 17); near(r.silverTongueBonus, 0); near(r.dialogueSkillContribution, 0)
near(r.bribeCost, 200)
state.silver = true; state.magic = 100; state.speech = 175
r = compute(barrier, target)
near(r.playerSpeech, 100); near(r.checkSpeech, 150)
state.magic = 0; state.speech = 25
cfg.oppositeSexDialogueExtraBonus = 20
near(compute(barrier, target).checkSpeech, 60)
cfg.oppositeSexDialogueExtraBonus = 0
near(compute(barrier, target).checkSpeech, 40)
cfg.oppositeSexDialogueExtraBonus = 15
for _, actor in ipairs({ player, target }) do
    local original = actor.record
    for _, record in ipairs({ {}, { isMale = 'false' }, false }) do
        actor.record = record
        assert(not socialActors.oppositeSex(NPC, player, target))
        near(compute(barrier, target).silverTongueBonus, 15)
    end
    actor.record = original; actor.recordFault = true
    near(compute(barrier, target).silverTongueBonus, 15)
    actor.recordFault = nil
end
target.npc = false
assert(not socialActors.oppositeSex(NPC, player, target))
target.npc = true
assert(not socialActors.oppositeSex(NPC, player, nil))
host.engineHandlers.onLoad(host.engineHandlers.onSave())
near(compute(barrier, target).checkSpeech, 55)
target.record.isMale = player.record.isMale
near(compute(barrier, target).checkSpeech, 40)
report('PASS: actual dialogue outcomes in both sex directions, normal/unknown records, perk gating, magic/caps, live config, unchanged bribes and current load')

state.lover = true
for _, silver in ipairs({false,true}) do
    state.silver = silver
    for _, opposite in ipairs({false,true}) do
        target.record.isMale = opposite and not player.record.isMale or player.record.isMale
        -- Avoid Lua's false-value and/or selection pitfall.
        if opposite then target.record.isMale = not player.record.isMale end
        r = compute(barrier, target)
        near(r.dialogueSkillContribution, 25)
        near(r.checkSpeech, 25 + (opposite and 40 or 25) + (silver and (opposite and 30 or 15) or 0))
        near(r.bribeCost, 170)
    end
end
state.lover = false; state.silver = true
report('PASS: Lover25/40 alone and Silver Tongue40/70 together, raw skill counted once, unchanged bribe discount')

-- Exercise the shipped Sovor lookup on the English addon without the RU mass addon.
package.loaded['openmw.core'].contentFiles.has = function(name) return name == 'Requiem_EN.omwaddon' end
package.loaded['scripts.Requiem.speechcraft_mass_data'] = dofile('scripts/Requiem/speechcraft_mass_data.lua')
local enChunk = assert(loadfile('scripts/Requiem/speechcraft.lua'))
setfenv(enChunk, getfenv(chunk))
local enResponse = enChunk().eventHandlers.DialogueResponse
local function choose(suffix)
    enResponse({ type = 'topic', infoId = 'rq9101771' .. suffix, actor = target })
end
choose('gt')
local outcome = state.events[#state.events]
assert(outcome.name == 'RequiemSpeechcraftOutcomes' and outcome.data.bribe and not outcome.data.intimidate)
local before = #state.events
choose('pn'); choose('bn'); choose('lv'); choose('po')
assert(#state.events == before)
choose('gt'); choose('bo')
local paid = state.events[#state.events]
assert(paid.name == 'RequiemSpeechcraftPayBribe' and paid.data.cost > 0 and paid.data.barrierId == 'b01771')
assert(#state.events == before + 2)
report('PASS: Sovor English gate and success IDs use the shared resolver and charge only the bribe')

local source = read('scripts/Requiem/economy_barter_probe.lua')
local merchant = assert(source:match('(local function oppositeSexMerchant%b().-)\nend')) .. '\nend'
local prices = assert(source:match('(local function priceFor%b().-)\nend')) .. '\nend'
chunk = assert(loadstring(merchant .. '\n' .. prices .. '\nreturn oppositeSexMerchant, priceFor'))
setfenv(chunk, setmetatable({ NPC = NPC, self = player, socialActors = socialActors, balance = balance,
    tradeCfg = balance.economy.trade, number = function(v, fallback) return tonumber(v) or fallback or 0 end,
    clamp = function(v, lo, hi) return math.max(lo, math.min(hi, v)) end }, { __index = _G }))
local oppositeSexMerchant, priceFor = chunk()
for _, opposite in ipairs({ false, true }) do
    target.record.isMale = player.record.isMale
    if opposite then target.record.isMale = not player.record.isMale end
    local applies = oppositeSexMerchant(target)
    assert(applies == opposite)
    near(priceFor(100, 2, true, { silverTongue = true }, applies, 0), opposite and 180 or 200)
    near(priceFor(100, 2, false, { silverTongue = true }, applies, 0), opposite and 55 or 50)
    near(priceFor(100, 2, true, {}, applies, 0), 200)
end
report('PASS: actual merchant predicate and prices preserve opposite-sex buy/sell bonuses')

source = read('tools/test_perk_owner_integration.lua')
local fixture = assert(loadstring(assert(source:match('^(.-)\nlocal state = fixture%(%)')) .. '\nreturn fixture'))()
local owner = fixture()
local perk = owner.api.getPerk('requiem.speechcraft.silver_tongue')
local description = perk:description()
for key, value in pairs({ dialogue = 15, oppositeDialogue = 30, buy = 10, sell = 10 }) do
    assert(description:find(key .. '=' .. value, 1, true), description)
end
owner.balance.perks.speechcraft.silverTongue.oppositeSexDialogueExtraBonus = 20
assert(perk:description():find('oppositeDialogue=35', 1, true))
for _, language in ipairs({ 'ru', 'en' }) do
    local line = assert(read('l10n/Requiem/' .. language .. '.yaml'):match('\nPerkSpeechcraftSilverTongueDescription: ([^\n]+)'))
    local keys = {}; for key in line:gmatch('{(%w+)}') do keys[key] = true end
    for _, key in ipairs({ 'dialogue', 'oppositeDialogue', 'buy', 'sell' }) do
        assert(keys[key], language .. ': missing ' .. key); keys[key] = nil
    end
    assert(next(keys) == nil, 'Unprovided tooltip parameter')
end
report('PASS: actual perk description uses live balance values and matching RU/EN placeholders')
