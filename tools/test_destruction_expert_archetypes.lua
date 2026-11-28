-- Config/profile contract for the four new Expert archetypes. Gameplay is
-- covered by the shared transport, victim, casting and visual model suites.
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local expert=balance.destructionExpert
local streams=balance.destructionStreams
local nova=expert.firenova
local audio=balance.magicCasting
local function soundFor(section,id)
    return section.soundBySpell[id] or section.soundBySchool.destruction
end
for _,section in ipairs({audio.preparedWindupAudio,audio.preparedReleaseAudio}) do
    local fireball=soundFor(section,'requiem_fireball')
    for _,id in ipairs({'requiem_incinerate','requiem_firenova','requiem_fire_storm'}) do
        assert(soundFor(section,id)==fireball,id..' must use Fireball casting sound')
    end
end
assert(expert.prepareTime==.60 and nova.cost==100 and nova.radiusFeet==28
    and nova.healthElemental==40 and nova.burnDps==streams.burnDps
    and nova.burnDuration==streams.burnDuration)
assert(expert.channels.rangeFeet==100 and expert.channels.tickInterval==.10
    and expert.channels.upkeep==20)
local expected={
    requiem_fireshock={'fire',40,0,false},
    requiem_iceshock={'frost',40,40,false},
    requiem_lightning_ray={'shock',40,20,true},
}
for id,values in pairs(expected) do
    local def=assert(streams.spells[id])
    local meta=assert(catalog.get(id))
    local profile=assert(profiles.get(id))
    assert(meta.school=='destruction' and meta.rank=='expert'
        and meta.lifetime=='channelled')
    assert(def.hitscan and def.element==values[1] and def.dps==values[2]
        and (def.resourceDps or 0)==values[3] and def.piercing==values[4])
    assert(profile.type=='channel' and profile.channelInterface=='RequiemDetectChannel'
        and profile.channel.stream and profile.channel.upkeepPerSecond==20
        and profile.channel.range==100 and profile.channel.dps==40)
    assert(profiles.quickCastEnabled(profile)
        and profiles.empoweredDefinition(profile)
        and profile.channelEmpowered==true)
    assert(profiles.prepareTime(profile,false)==.60
        and profiles.prepareTime(profile,true)==.60)
    assert(profile.empowered.prepareTime==nil,
        'Empowered must never add Expert preparation time')
end
local p=assert(profiles.get('requiem_firenova'))
assert(catalog.get('requiem_firenova').rank=='expert'
    and p.type=='release' and p.ownedNova and p.releaseOwnsNoise
    and p.releaseExecutor=='targeted-direct' and profiles.quickCastEnabled(p)
    and profiles.empoweredDefinition(p) and p.empowered.magickaMultiplier==1.5)
assert(profiles.prepareTime(p,false)==.60 and profiles.prepareTime(p,true)==.60)
assert(streams.empoweredDamageMultiplier==2 and streams.empoweredUpkeepMultiplier==2)
assert(balance.destructionExpertBolts.prepareTime==.90,
    'previous Expert bolts retain their accepted preparation')
local granted={}
for _,meta in ipairs(catalog.implemented()) do granted[meta.id]=true end
assert(granted.requiem_firenova)
for id in pairs(expected) do assert(granted[id],id) end
print('PASS four Expert archetypes: catalog, 0.60s Quick/Normal/Empowered preparation, TEST payload/range/upkeep and starter inclusion')
