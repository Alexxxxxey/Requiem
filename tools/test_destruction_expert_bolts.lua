local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local bolts=balance.destructionProjectiles
local expert=balance.destructionExpertBolts
local pairsToCheck={
    {base='requiem_firebolt',upgrade='requiem_incinerate',cost=90,
        elemental=65,physical=0,fatigue=0,magicka=0},
    {base='requiem_icy_shard',upgrade='requiem_icy_lance',cost=100,
        elemental=35,physical=35,fatigue=35,magicka=0},
    {base='requiem_lightning_bolt',upgrade='requiem_lightning_strike',cost=90,
        elemental=65,physical=0,fatigue=0,magicka=32.5},
}
assert(expert.prepareTime>bolts.prepareTime and expert.projectileVisualScaleMultiplier==1.5)
for _,pair in ipairs(pairsToCheck) do
    local base=assert(bolts.spells[pair.base])
    local upgraded=assert(bolts.spells[pair.upgrade])
    local meta=assert(catalog.get(pair.upgrade))
    local profile=assert(profiles.get(pair.upgrade))
    assert(meta.school=='destruction' and meta.rank=='expert'
        and meta.tags.elementalProjectile)
    assert(upgraded.effect==base.effect and upgraded.element==base.element
        and upgraded.speed==base.speed and upgraded.boltModel==base.boltModel
        and upgraded.resistance==base.resistance and upgraded.weakness==base.weakness)
    assert(upgraded.cost==pair.cost and upgraded.healthElemental==pair.elemental
        and (upgraded.healthPhysical or 0)==pair.physical
        and (upgraded.fatigueDamage or 0)==pair.fatigue
        and (upgraded.magickaDamage or 0)==pair.magicka)
    assert(upgraded.visualScale==(base.visualScale or bolts.visualScale)*1.5
        and upgraded.impactScale==(base.impactScale or 1)*1.5)
    assert(upgraded.collisionVisual=='area' and base.collisionVisual==nil)
    assert(upgraded.collisionRadius==nil and upgraded.radiusFeet==nil
        and upgraded.delivery==nil and upgraded.rangeFeet==nil)
    assert(profile.type=='release' and profile.releaseExecutor=='targeted-direct'
        and profile.ownedProjectile and profile.prepareTime==expert.prepareTime)
    assert(profiles.quickCastEnabled(profile) and profiles.empoweredDefinition(profile)
        and profile.empowered.magickaMultiplier==1.5)
end
assert(bolts.spells.requiem_firebolt.visualScale==nil and bolts.visualScale==1
    and bolts.spells.requiem_firebolt.healthElemental==25
    and bolts.spells.requiem_icy_shard.healthElemental==15
    and bolts.spells.requiem_lightning_bolt.healthElemental==25)
assert(balance.destructionStreams.ownedDelivery.collisionRadius==12)
print('PASS Expert direct bolt profiles: 0.90s preparation, inherited mechanics/speed, TEST damage/cost, 1.5x presentation and unchanged collision radius')
