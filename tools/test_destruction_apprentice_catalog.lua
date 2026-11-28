local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local expected={requiem_firebolt={25,22,3200},requiem_icy_shard={15,28,3200},
    requiem_lightning_bolt={25,22,6400},requiem_lightning_jolt={0,24,6400}}
assert(balance.destructionProjectiles.rangeFeet==nil)
assert(balance.destructionProjectiles.visualScale==1
    and balance.destructionProjectiles.visualUpdateInterval==0)
for id,values in pairs(expected) do
    local meta=assert(catalog.get(id));assert(meta.school=='destruction' and meta.rank=='apprentice')
    local def=assert(balance.destructionProjectiles.spells[id])
    assert((def.healthElemental or 0)==values[1] and def.cost==values[2] and def.speed==values[3])
    local profile=assert(profiles.get(id))
    assert(profile.type=='release' and profile.releaseExecutor=='targeted-direct'
        and profile.ownedProjectile and profile.prepareTime>0)
    assert(profiles.quickCastEnabled(profile))
    assert(profiles.empoweredDefinition(profile).requiredPerk=='requiem.destruction.empowered_casting')
    assert(profile.empowered.magickaMultiplier==1.5)
end
local bootstrap=balance.magic.alteration.testBootstrap
assert(bootstrap.grantAllImplementedSpells==true)
local ids={}
for _,meta in ipairs(catalog.implemented()) do ids[meta.id]=true end
for _,id in ipairs(bootstrap.additionalSpellIds or {}) do ids[id]=true end
local total=0
for _ in pairs(ids) do total=total+1 end
assert(total>=91,'cumulative startup library lost spells: '..total)
print('PASS four Apprentice catalog/config/casting profiles; cumulative startup library='..total)
