local delivery=require('scripts.Requiem.elemental_hit_delivery')
local function read(path)
    local file=assert(io.open(path,'r'))
    local source=file:read('*a')
    file:close()
    return source
end
local source=read('scripts/Requiem/combat.lua')
local armorSource=assert(source:match('(local function applyArmor%b().-)'..string.char(10)..'%-%- v0%.43 physical hit response'))
local difficultySource=assert(source:match('(interface%.adjustDamageForDifficulty = function%b().-)'..string.char(10)..'end'))..'\nend'
local baseArmor,baseDifficulty=0,0
local combat={ATTACK_SOURCE_TYPES={Magic='Magic',Melee='Melee'}}
local environment=setmetatable({
    elementalHitDelivery=delivery,I={Combat=combat},interface={},self={},
    baseCombat={
        applyArmor=function(attack)baseArmor=baseArmor+1;attack.damage.health=attack.damage.health*.5 end,
        adjustDamageForDifficulty=function(attack)baseDifficulty=baseDifficulty+1;attack.damage.health=attack.damage.health*2 end,
    },
    damageInfoByAttack={},rescuedAttacks={},glancingAttacks={},
},{__index=_G})
local compile=assert(loadstring(armorSource..'\n'..difficultySource..'\nreturn applyArmor,interface.adjustDamageForDifficulty'))
setfenv(compile,environment)
local applyArmor,adjustDifficulty=compile()
local elemental={
    sourceType='Magic',requiemResolvedElemental=true,damage={health=2,fatigue=2},
}
applyArmor(elemental);adjustDifficulty(elemental)
assert(elemental.damage.health==2 and elemental.damage.fatigue==2)
assert(baseArmor==0 and baseDifficulty==0)
local physical={sourceType='Melee',damage={health=10}}
applyArmor(physical);adjustDifficulty(physical)
assert(physical.damage.health==10 and baseArmor==1 and baseDifficulty==1)
local untaggedMagic={sourceType='Magic',damage={health=10}}
applyArmor(untaggedMagic);adjustDifficulty(untaggedMagic)
assert(untaggedMagic.damage.health==10 and baseArmor==2 and baseDifficulty==2)
local captured={}
combat.onHit=function(attack)captured[#captured+1]=attack end
local stoppedSound,stoppedVictim
package.loaded['openmw.core']={sound={isSoundPlaying=function()return true end,stopSound3d=function(sound,victim)
    stoppedSound,stoppedVictim=sound,victim
end}}
local victim={}
delivery.apply(combat,{},2,3,nil,victim)
assert(#captured==2 and captured[1].attacker and captured[1].damage.health==0)
assert(captured[2].attacker==nil and captured[2].requiemResolvedElemental
    and captured[2].sourceType=='Magic')
assert(captured[2].damage.health==2 and captured[2].damage.fatigue==3
    and captured[2].damage.magicka==0)
assert(captured[2].hitPos==nil)
assert(stoppedSound=='Health Damage' and stoppedVictim==victim)
stoppedSound=nil
delivery.apply(combat,{},0,3,nil,victim)
assert(stoppedSound==nil,'resource-only hits must not stop a Health sound')
captured={}
local killer={}
delivery.apply(combat,killer,2,3,nil,victim,true)
assert(#captured==1 and captured[1].attacker==killer,
    'lethal damage must keep the attacker for actorKilled')
captured={}
delivery.apply(combat,killer,2,0,0,victim,false,'sun')
assert(#captured==2 and captured[1].requiemResolvedSun
    and captured[2].requiemResolvedSun and not captured[2].requiemResolvedElemental,
    'Sun damage must use the same attributed combat route without an elemental tag')
print('PASS: only explicitly tagged elemental Combat.onHit bypasses physical armor/difficulty; normal attacks retain both')
