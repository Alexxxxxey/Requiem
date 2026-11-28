-- One presentation path must select bolt/impact particles for every element.
local cfg=require('scripts.Requiem.balance_config').destructionStreams.ownedDelivery
local now=0
local spawned,removed={},{}
package.loaded['openmw.core']={
    magic={effects={records={
        firedamage={bolt='fire_bolt_static',hitStatic='fire_hit_static',areaStatic='fire_area_static',particle='fire.tga'},
        frostdamage={bolt='frost_bolt_static',hitStatic='frost_hit_static',areaStatic='frost_area_static',particle='frost.tga'},
        shockdamage={hitStatic='shock_hit_static',areaStatic='shock_area_static',particle='shock.tga'}, -- vanilla Shock Damage has no bolt static
        restorehealth={particle='restoration.tga'},
        damagehealth={hitStatic='magic_hit_static',particle='magic.tga'},
    }}},
    getSimulationTime=function()return now end,
    isWorldPaused=function()return false end,
}
local static={}
for _,element in ipairs({'fire','frost','shock'})do
    static[element..'_bolt_static']={model='meshes/'..element..'_bolt.nif'}
    static[element..'_hit_static']={model='meshes/'..element..'_hit.nif'}
    static[element..'_area_static']={model='meshes/'..element..'_area.nif'}
end
static.magic_hit_static={model='meshes/magic_hit.nif'}
static.vfx_restorationhit={model='meshes/e/magic_hit_rest.nif'}
static.vfx_restorationarea={model='meshes/e/magic_area_rest.nif'}
local weapon={vfx_destructbolt={model='meshes/w/magic_target_dst.nif'},
    vfx_restorebolt={model='meshes/w/magic_target_rest.nif'}}
package.loaded['openmw.types']={Static={records=static},Weapon={records=weapon}}
package.loaded['openmw.world']={vfx={
    spawn=function(model,position,options)
        spawned[#spawned+1]={model=model,position=position,options=options}
    end,
    remove=function(id)removed[#removed+1]=id end,
}}
local visual=dofile('scripts/Requiem/elemental_stream_visual_global.lua')
local move=visual.eventHandlers.RequiemElementalStreamVisualMove
local stop=visual.eventHandlers.RequiemElementalStreamVisualStop
local impact=visual.eventHandlers.RequiemElementalStreamVisualImpact
local collision=visual.eventHandlers.RequiemElementalStreamVisualCollision
for _,profile in pairs(require('scripts.Requiem.balance_config').enchantingMvp.weaponOnStrike)do
if not profile.nativeStrike then
local before=#spawned
impact({spellId=profile.hitSpellId,position={x=0,y=100,z=0},scale=profile.impactScale})
local magic=profile.damageType=='magic'
assert(#spawned==before+1 and spawned[#spawned].model==(magic and 'meshes/magic_hit.nif' or 'meshes/fire_hit.nif')
    and spawned[#spawned].options.particleTextureOverride==(magic and 'magic.tga' or 'fire.tga')
    and spawned[#spawned].options.scale==profile.impactScale)
impact({spellId=profile.hitSpellId..'_bolt',position={x=0,y=100,z=0}})
assert(#spawned==before+1,'private contact definition must not enroll a spell variant')
end
end
for index,spell in ipairs({'requiem_firesparks','requiem_icewind','requiem_lightning_sparks'})do
    local element=({fire='fire',frost='frost',shock='shock'})[require('scripts.Requiem.balance_config').destructionStreams.spells[spell].element]
    local id='requiem_stream_bolt_'..index
    local spellId=spell..'_segment'
    move({id=id,spellId=spellId,position={x=0,y=100,z=0}})
    assert(spawned[#spawned].model==(element=='shock' and 'meshes/w/magic_target_dst.nif'
        or 'meshes/'..element..'_bolt.nif'))
    assert(spawned[#spawned].options.loop and spawned[#spawned].options.scale==
        (element=='shock' and require('scripts.Requiem.balance_config').destructionStreams.spells.requiem_lightning_sparks.visualScale or cfg.visualScale))
    if element=='shock' then assert(spawned[#spawned].options.particleTextureOverride=='shock.tga') end
    impact({spellId=spellId,position={x=0,y=200,z=0}})
    assert(spawned[#spawned].model=='meshes/'..element..'_hit.nif')
    assert(spawned[#spawned].options.loop==false)
    if element=='shock' then assert(spawned[#spawned].options.particleTextureOverride==nil) end
    stop(id)
    assert(removed[#removed]~=id,'the short bolt must remain visible briefly')
    now=now+cfg.minimumBoltVisibilitySeconds
    visual.engineHandlers.onUpdate()
    assert(removed[#removed]==id)
end
local boltCfg=require('scripts.Requiem.balance_config').destructionProjectiles
for index,spell in ipairs({'requiem_firebolt','requiem_icy_shard','requiem_lightning_bolt','requiem_lightning_jolt'})do
    local id='requiem_stream_bolt_'..(index+20)
    local def=boltCfg.spells[spell]
    move({id=id,spellId=spell..'_bolt',position={x=0,y=100,z=0}})
    assert(spawned[#spawned].model==(def.boltModel or 'meshes/'..def.element..'_bolt.nif'))
    assert(spawned[#spawned].options.scale==boltCfg.visualScale)
    assert(spawned[#spawned].options.particleTextureOverride==
        (def.element=='fire' and 'fire.tga' or def.element=='shock' and 'shock.tga' or 'frost.tga'))
    impact({spellId=spell..'_bolt',position={x=0,y=200,z=0}})
    assert(spawned[#spawned].model=='meshes/'..def.element..'_hit.nif')
    stop(id)
    now=now+cfg.minimumBoltVisibilitySeconds
    visual.engineHandlers.onUpdate()
end
local expert=require('scripts.Requiem.balance_config').destructionExpertBolts
local pairsOfBolts={{'requiem_firebolt','requiem_incinerate'},
    {'requiem_icy_shard','requiem_icy_lance'},
    {'requiem_lightning_bolt','requiem_lightning_strike'}}
for index,pair in ipairs(pairsOfBolts) do
    local apprentice=boltCfg.spells[pair[1]]
    local upgraded=boltCfg.spells[pair[2]]
    assert(upgraded.visualScale==(apprentice.visualScale or boltCfg.visualScale)
        *expert.projectileVisualScaleMultiplier)
    assert(upgraded.impactScale==(apprentice.impactScale or 1)
        *expert.projectileVisualScaleMultiplier)
    local id='requiem_stream_bolt_'..(index+40)
    move({id=id,spellId=pair[2]..'_bolt',position={x=0,y=100,z=0}})
    assert(spawned[#spawned].model==apprentice.boltModel
        and spawned[#spawned].options.scale==upgraded.visualScale)
    impact({spellId=pair[2]..'_bolt',position={x=0,y=200,z=0},scale=upgraded.impactScale})
    assert(spawned[#spawned].options.scale==upgraded.impactScale)
    collision({spellId=pair[2]..'_bolt',position={x=0,y=200,z=0},scale=upgraded.impactScale})
    assert(spawned[#spawned].model=='meshes/'..upgraded.element..'_area.nif'
        and spawned[#spawned].options.scale==upgraded.impactScale
            *boltCfg.areaCollisionVisualScaleMultiplier)
    stop(id)
    now=now+cfg.minimumBoltVisibilitySeconds
    visual.engineHandlers.onUpdate()
end
local adept=require('scripts.Requiem.balance_config').destructionAdept
for index,spell in ipairs({'requiem_fireball','requiem_icesphere','requiem_chain_lightning'}) do
    local id='requiem_stream_bolt_'..(index+30)
    local def=adept.spells[spell]
    move({id=id,spellId=spell..'_bolt',position={x=0,y=100,z=0}})
    assert(spawned[#spawned].model==def.boltModel
        and spawned[#spawned].options.scale==def.visualScale)
    impact({spellId=spell..'_bolt',position={x=0,y=200,z=0},scale=def.impactScale})
    assert(spawned[#spawned].options.scale==(def.impactScale or 1))
    collision({spellId=spell..'_bolt',position={x=0,y=200,z=0},scale=def.impactScale})
    assert(spawned[#spawned].model=='meshes/'..def.element..'_area.nif'
        and spawned[#spawned].options.scale==(def.impactScale or 1)
            *boltCfg.areaCollisionVisualScaleMultiplier)
    stop(id)
    now=now+cfg.minimumBoltVisibilitySeconds
    visual.engineHandlers.onUpdate()
end
assert(visual.eventHandlers.RequiemElementalChainArc==nil)
move({id='requiem_stream_bolt_10',spellId='requiem_icewind_segment',position={x=0,y=300,z=0}})
now=now+1
visual.engineHandlers.onUpdate()
assert(removed[#removed]=='requiem_stream_bolt_10')
move({id='requiem_stream_bolt_11',spellId='requiem_firesparks_segment',position={x=0,y=400,z=0}})
visual.engineHandlers.onLoad()
assert(removed[#removed]=='requiem_stream_bolt_11')
local mt={}
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},mt)end
mt.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
mt.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
mt.__mul=function(a,n)return vec(a.x*n,a.y*n,a.z*n)end
mt.__index={length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end}
local expertChannels=require('scripts.Requiem.balance_config').destructionExpert.channels
assert(require('scripts.Requiem.balance_config').destructionExpert.firenova.visualScale==9.0)
assert(boltCfg.areaCollisionVisualScaleMultiplier==3.0)
visual.eventHandlers.RequiemElementalNovaVisual({
    position=vec(0,0,0),spellId='requiem_firenova_nova'})
assert(spawned[#spawned].model=='meshes/fire_area.nif'
    and spawned[#spawned].options.scale==require('scripts.Requiem.balance_config').destructionExpert.firenova.visualScale)
local master=require('scripts.Requiem.balance_config').masterDestruction
visual.eventHandlers.RequiemElementalNovaVisual({
    position=vec(0,0,0),spellId='requiem_fire_storm_nova'})
assert(spawned[#spawned].model=='meshes/fire_area.nif'
    and spawned[#spawned].options.scale==master.fireStorm.visualScale)
move({id='requiem_stream_bolt_50',spellId='requiem_icewind_segment',position=vec(0,100,0)})
local icewindModel=spawned[#spawned].model
move({id='requiem_stream_bolt_51',spellId='requiem_frost_storm_segment',position=vec(0,100,0)})
assert(spawned[#spawned].model==icewindModel
    and spawned[#spawned].options.scale==master.frostStorm.visualScale)
stop('requiem_stream_bolt_50');stop('requiem_stream_bolt_51')
local before=#spawned
visual.eventHandlers.RequiemElementalBeamUpdate({token='beam-test',
    spellId='requiem_lightning_ray_segment',origin=vec(0,0,0),endpoint=vec(0,100,0)})
assert(#spawned-before==expertChannels.beamPoints)
assert(spawned[before+1].position.y==0)
assert(spawned[before+1].model=='meshes/requiem/elemental_bolt_straight.nif'
    and spawned[before+1].options.particleTextureOverride=='shock.tga')
assert(spawned[#spawned].position.y==100)
now=now+expertChannels.beamVisualInterval
visual.eventHandlers.RequiemElementalBeamUpdate({token='beam-test',
    spellId='requiem_lightning_ray_segment',origin=vec(0,0,0),endpoint=vec(0,200,0)})
assert(spawned[#spawned].position.y==200)
local removedBefore=#removed
visual.eventHandlers.RequiemElementalBeamStop({token='beam-test'})
assert(#removed-removedBefore==expertChannels.beamPoints)
local beforeMaster=#spawned
visual.eventHandlers.RequiemElementalBeamUpdate({token='master-beam',
    spellId='requiem_lightning_storm_segment',origin=vec(0,0,0),endpoint=vec(0,100,0)})
assert(#spawned-beforeMaster==expertChannels.beamPoints
    and spawned[#spawned].model=='meshes/requiem/elemental_bolt_straight.nif'
    and spawned[#spawned].options.scale==master.lightningStorm.beamScale)
visual.eventHandlers.RequiemElementalBeamStop({token='master-beam'})
move({id='requiem_stream_bolt_80',spellId='requiem_rest_sunfire_bolt',position=vec(0,100,0)})
assert(spawned[#spawned].model=='meshes/w/magic_target_rest.nif'
    and spawned[#spawned].options.particleTextureOverride==nil)
impact({spellId='requiem_rest_sunfire_bolt',position=vec(0,100,0)})
assert(spawned[#spawned].model=='meshes/e/magic_hit_rest.nif')
local sunburst=require('scripts.Requiem.balance_config').restorationSun.spells.requiem_rest_sunburst
local fireball=adept.spells.requiem_fireball
assert(sunburst.impactScale==fireball.impactScale
    and sunburst.collisionVisualScaleMultiplier==boltCfg.areaCollisionVisualScaleMultiplier)
collision({spellId='requiem_rest_sunburst_bolt',position=vec(0,100,0),scale=sunburst.impactScale})
assert(spawned[#spawned].model=='meshes/e/magic_area_rest.nif'
    and spawned[#spawned].options.scale==fireball.impactScale*boltCfg.areaCollisionVisualScaleMultiplier)
print('PASS shared elemental VFX, Nova burst, Shock beam endpoint/cleanup, existing bolt minimum visibility and load cleanup')

local absorb=require('scripts.Requiem.balance_config').mysticismAbsorbMagicka
package.loaded['openmw.core'].magic.effects.records.absorbmagicka={particle='mysticism.tga'}
for _,id in ipairs({absorb.spellId,absorb.staffSpellId})do
    local count=#spawned
    visual.eventHandlers.RequiemElementalBeamUpdate({token=id,
        spellId=id..'_segment',origin=vec(0,0,0),endpoint=vec(0,100,0)})
    assert(#spawned-count==absorb.beamPoints)
    assert(spawned[#spawned].options.particleTextureOverride=='mysticism.tga'
        and spawned[#spawned].options.scale==absorb.beamScale
        and spawned[#spawned].position.y==100)
    local removedCount=#removed
    visual.eventHandlers.RequiemElementalBeamStop({token=id})
    assert(#removed-removedCount==absorb.beamPoints)
end
print('PASS: both non-elemental transfer profiles reuse beam geometry, native Mysticism particles and shared cleanup')
