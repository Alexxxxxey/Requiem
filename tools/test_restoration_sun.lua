-- Data and one-outcome damage checks. World VFX and combat still need a game test.
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local resolver=require('scripts.Requiem.elemental_hit_resolver')
local delivery=require('scripts.Requiem.elemental_hit_delivery')
local categories=require('scripts.Requiem.actor_tag_rules')
assert(categories.detectionCategory({kind='npc',id='vampire',vampire=true})=='undead')
assert(categories.detectionCategory({kind='creature',id='summoned_dremora',creatureType='daedra'})=='daedra')
assert(categories.detectionCategory({kind='creature',id='summoned_skeleton',creatureType='undead'})=='undead')
assert(categories.detectionCategory({kind='creature',id='ordinary_actor',creatureType='creature'})=='living')
local expected={requiem_rest_sunfire={'apprentice',50,30,'single'},
    requiem_rest_sunburst={'adept',100,70,'explosion'}}
local file=assert(io.open('scripts/Requiem/content.lua'))
local source=file:read('*a');file:close()
local registerSource=assert(source:match(
    '(local function registerCuratedRestorationSpell%b().-)\nlocal function registerCuratedAlterationSpell'))
local content={magicEffects={records={restorehealth={id='restorehealth'}}},
    spells={records={},TYPE={Spell=1}},RANGE={Self=0}}
local chunk=assert(loadstring(registerSource..'\nreturn registerCuratedRestorationSpell'))
setfenv(chunk,setmetatable({balance=balance,content=content,
    LPreferred=function(key)return key end},{__index=_G}))
local register=chunk()
for id,values in pairs(expected) do
    local def=assert(balance.restorationSun.spells[id])
    local meta=assert(catalog.get(id))
    local profile=assert(profiles.get(id))
    assert(meta.school=='restoration' and meta.rank==values[1])
    assert(def.damageType=='sun' and def.healthSun==values[2]
        and def.cost==values[3] and def.delivery==values[4])
    assert(def.healthElemental==nil and def.resistance==nil)
    assert(profile.type=='release' and profile.ownedProjectile
        and profile.releaseExecutor=='targeted-direct' and profile.prepareTime>0
        and profile.quickCast.enabled and profiles.empoweredDefinition(profile))
    assert(register(meta))
    local record=assert(content.spells.records[id])
    assert(record.cost==values[3] and #record.effects==1)
    local selector=assert(content.magicEffects.records[id..'_selector'])
    assert(selector.school=='restoration' and selector.harmful==false
        and selector.hasMagnitude==false and selector.hasDuration==false)
    assert(record.effects[1].id==id..'_selector'
        and record.effects[1].range==content.RANGE.Self
        and record.effects[1].magnitudeMin==nil)
end
assert(balance.restorationSun.spells.requiem_rest_sunburst.radiusFeet==15)
local restorationPerks=require('scripts.Requiem.restoration_perks')
local absorption=require('scripts.Requiem.spell_absorption')
local vector={}
vector.__index={normalize=function(v)return v end}
vector.__add=function(a,b)return setmetatable({x=a.x+b.x},vector)end
vector.__mul=function(a,n)return setmetatable({x=a.x*n},vector)end
local function point(x)return setmetatable({x=x},vector)end
package.loaded['openmw.types']={NPC={stats={skills={restoration=function()
    return {base=100}
end}}}}
local projectiles={}
local boltSource=assert(io.open('scripts/Requiem/elemental_stream_player.lua')):read('*a')
local boltBlock=assert(boltSource:match('(function M%.emitBolt.-)\nlocal function advanceZone'))
local boltEnv=setmetatable({M={},probe={enabled=true,visualUpdateInterval=.02},
    bolts={spells={},visualUpdateInterval=.02,flightDiagnosticSamples=0},
    adept={spells={}},sun=balance.restorationSun,serial=0,projectiles=projectiles,
    flightViewport=function()return nil end,self={baseSkill=100},
    I={RequiemPerks={isActive=function(id)return id==restorationPerks.ids.exorcism end}},
    restorationPerks=restorationPerks,absorption=absorption}, {__index=_G})
local boltChunk=assert(loadstring(boltBlock..'\nreturn M'))
setfenv(boltChunk,boltEnv)
local bolts=boltChunk()
for _,row in ipairs({{'requiem_rest_sunfire',62.5,125},
    {'requiem_rest_sunburst',125,250}}) do
    assert(bolts.emitBolt(row[1],point(0),point(1),1,false))
    assert(projectiles[#projectiles].damage==row[2]
        and projectiles[#projectiles].spellId==row[1]..'_bolt')
    assert(projectiles[#projectiles].absorptionMagicka==expected[row[1]][3]*balance.spellAbsorptionReturn.magickaPerCost
        and not projectiles[#projectiles].fromWeapon,'a real Sun spell must retain its projectile origin')
    assert(bolts.emitBolt(row[1],point(0),point(1),2,true))
    assert(projectiles[#projectiles].damage==row[3]
        and projectiles[#projectiles].spellId==row[1]..'_empowered_bolt')
    assert(projectiles[#projectiles].absorptionMagicka==expected[row[1]][3]
        *balance.restorationEmpowerment.magickaMultiplier*balance.spellAbsorptionReturn.magickaPerCost
        and not projectiles[#projectiles].fromWeapon)
end
-- The actual private-weapon definition helper now precedes ordinary Sun lookup.
-- Its lookup uses central profiles only; no native spell/weapon record is read.
package.loaded['openmw.core']={magic={}}
local actorSource=assert(io.open('scripts/Requiem/elemental_stream_actor.lua')):read('*a')
local definitionBlock=assert(actorSource:match('(local function spellDefinition.-)\nlocal function stopControl'))
local actorEnv=setmetatable({cfg={spells={}},boltCfg={spells={}},
    adeptCfg={spells={}},sunCfg=balance.restorationSun,cloakCfg={spells={}},
    expertCfg={}}, {__index=_G})
local definitionChunk=assert(loadstring(definitionBlock..'\nreturn spellDefinition'))
setfenv(definitionChunk,actorEnv)
local definition=definitionChunk()
for id in pairs(balance.restorationSun.spells) do
    local def,bolt,empowered,_,publicId=definition(id..'_empowered_bolt')
    assert(def==balance.restorationSun.spells[id] and bolt and empowered and publicId==id)
end
local randomCalls=0
local function roll()randomCalls=randomCalls+1;return .5 end
local hit=resolver.resolvePayload({healthMagic=50},40,10,0,20,roll,false)
assert(hit.outcome=='damage' and hit.health==35 and hit.resource==0
    and hit.physical==0 and randomCalls==1)
local absorbed=resolver.resolvePayload({healthMagic=100},0,0,0,80,roll,false)
assert(absorbed.outcome=='absorb' and absorbed.health==0 and randomCalls==2)
local combat={ATTACK_SOURCE_TYPES={Magic='Magic'},onHit=function()end}
assert(delivery.isResolvedElemental({sourceType='Magic',requiemResolvedSun=true},combat))
assert(not delivery.isResolvedElemental({sourceType='Magic',requiemResolvedSun=false},combat))
print('PASS Restoration Sun catalog/profiles, TEST balance, one magic-defense outcome and owned Sun combat tag')
