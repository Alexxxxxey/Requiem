local report = print
local f = dofile('tools/test_staff_enchanting.lua')
local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.enchantment_catalog')
local service = require('scripts.Requiem.enchanting_service')
local profiles = balance.npcCraftServices.enchanting.artisans
local witnesses=require('scripts.Requiem.enchanting_found_sources')
assert(#catalog.learnableKeys()==53)
for key,id in pairs(witnesses) do assert(catalog.isLearnable(key),id..' lost '..key) end
for _,key in ipairs(catalog.learnableKeys()) do assert(witnesses[key],key..' lacks an obtainable source') end
for _,key in ipairs({'spell_cost_reduction','absorb_magicka','absorb_stamina','soul_trap'}) do
    assert(not catalog.isLearnable(key))
end
assert(witnesses.staff_requiem_staff_soultrap=='silver staff of hunger')
local coverage, ranks = {}, {}
f.actor.factions={['mages guild']=8,telvanni=8}
for id, profile in pairs(profiles) do
    assert(service.profile(f.artisan(id), f.actor) == profile)
    local status = service.status(profile)
    ranks[profile.rank] = (ranks[profile.rank] or 0) + 1
    assert(status.maxSoulPower == balance.perks.enchanting[profile.rank].maxSoulPower)
    assert(status.maxEffects == (profile.rank == 'master' and 2 or 1))
    local effects=service.knownEffects(profile)
    assert(effects.fortify_health and not effects.absorb_health)
    if profile.rank=='master' then
        for _,key in ipairs(catalog.learnableKeys()) do assert(effects[key],id..' lacks '..key) end
    end
    for key in pairs(effects) do
        assert(catalog.isLearnable(key), id..' offers '..key)
        assert((catalog.get(key).minimumSoulPower or 0) <= status.maxSoulPower, id..' cannot make '..key)
        coverage[key] = true
    end
end
assert(ranks.fundamentals==2 and ranks.experienced==3 and ranks.expert==7 and ranks.master==3)
for _,key in ipairs(catalog.learnableKeys()) do assert(coverage[key], 'Unobtainable commission: '..key) end

local removed = {'qorwynn','ilen faveran','miraso seran','ureso drath','llandris thirandus',
    'crulius pontanian','sauleius cullian','felayn andral','todd'}
for _,id in ipairs(removed) do assert(not service.profile(f.artisan(id),f.actor)) end
local tanar = f.artisan('tanar llervi')
for field,value in pairs({enabled=false,dead=true,cell={},offersEnchanting=false}) do
    local other = f.artisan(tanar.recordId)
    other[field] = value
    assert(not service.profile(other,f.actor),field)
end
local function reject(vendor, keys, power, reason)
    local sword, gem = f.object('sword'), f.gem(power)
    f.global.eventHandlers.RequiemEnchantingCreate({
        actor=f.actor,serviceActor=vendor,item=sword,soulGem=gem,effectKeys=keys,serviceMode=true,
        maxSoulPower=600,allowDual=true,dualMultiplier=1,
    })
    local reply=f.last('RequiemEnchantingCreateResult')
    assert(not reply.ok and reply.reason==reason, tostring(reply.reason))
    assert(sword.count==1 and gem.count==1)
end
reject(nil, {'frost_damage'}, 10, 'service-unavailable')
reject(tanar, {'frost_damage'}, 61, 'soul-too-strong')
reject(tanar, {'fire_damage'}, 60, 'effect-not-known')
reject(tanar, {'frost_damage','fire_damage'}, 60, 'dual-effect-locked')
for faction,id in pairs({['mages guild']='folms mirel',telvanni='galar rothan'}) do
    local vendor=f.artisan(id)
    for _,rank in ipairs({0,7,8,9}) do
        f.actor.factions[faction]=rank
        assert((service.profile(vendor,f.actor)~=nil)==(rank>=8))
        if rank<8 then reject(vendor,{'frost_damage'},100,'service-rank') end
    end
    f.actor.expelled[faction]=true
    reject(vendor,{'frost_damage'},100,'service-expelled')
    local item,gem=f.object('sword'),f.gem(100)
    f.global.eventHandlers.RequiemEnchantingRecharge({actor=f.actor,serviceMode=true,
        serviceActor=vendor,item=item,soulGem=gem})
    assert(f.last('RequiemEnchantingRechargeResult').reason=='service-expelled' and gem.count==1)
    f.actor.expelled[faction]=false
end
f.actor.factions={}
assert(service.profile(f.artisan('hlendrisa seleth'),f.actor).rank=='expert')

local ring, soul, gold = f.object('ring'), f.gem(400), f.object('gold_001', 50000)
function f.inv:countOf(id) return id == gold.recordId and gold.count or 0 end
function f.inv:findAll(id) return id == gold.recordId and {gold} or {} end
local health = catalog.get('fortify_health').aliases[1]
f.effects[health] = {id=health, hasMagnitude=true, hasDuration=true}
local keys = {'shield','fortify_health'}
local expected = assert(f.rules.creationPlan(ring,soul,keys,{maxSoulPower=600,allowDual=true}))
local full = assert(f.rules.creationPlan(ring,soul,keys,{maxSoulPower=600,allowDual=true,dualMultiplier=1}))
assert(expected.effects[1].magnitude < full.effects[1].magnitude)
f.global.eventHandlers.RequiemEnchantingCreate({
    actor=f.actor,serviceActor=f.artisan('elbert nermarc'),item=ring,soulGem=soul,
    effectKeys=keys,serviceMode=true,allowDual=false,maxSoulPower=60,dualMultiplier=1,
})
local result = f.last('RequiemEnchantingCreateResult')
assert(result.ok and result.serviceCost>0 and gold.count==50000-result.serviceCost, tostring(result.reason))
assert(ring.count==0 and soul.count==0)
local effects = f.enchants[f.records[result.resultRecordId].enchant].effects
assert(#effects==2)
for i,effect in ipairs(effects) do assert(effect.magnitudeMin==expected.effects[i].magnitude) end
report('PASS: 15 artisan profiles, four perk tiers, complete obtainable catalogue, enforced limits and paid dual-effect creation at master strength')
