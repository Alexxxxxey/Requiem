-- Additive item parity for humanoid creatures, using the actual Combat helper
-- and shared anatomy/pure-effect readers. Native engine combat is UNTESTED.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function copy(v)if type(v)~='table'then return v end;local r={};for k,x in pairs(v)do r[k]=copy(x)end;return r end
local function equal(a,b)
    if type(a)~='table'or type(b)~='table'then return a==b end
    for k,v in pairs(a)do if not equal(v,b[k])then return false end end
    for k in pairs(b)do if a[k]==nil then return false end end;return true
end
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local Actor,Player,NPC,Creature={},{},{},{}
Actor.objectIsInstance=function(a)return a and a.effects~=nil end
Actor.activeEffects=function(a)return{getEffect=function(_,id)return{magnitude=a.effects[id]or 0}end}end
Player.objectIsInstance=function(a)return a and a.type==Player end
NPC.objectIsInstance=function(a)return a and(a.type==NPC or a.type==Player)end
Creature.objectIsInstance=function(a)return a and a.type==Creature end
Creature.record=function(a)if a.failRecord then error('unavailable')end;return a.record end
package.loaded['openmw.types']={Actor=Actor,Player=Player,NPC=NPC,Creature=Creature}
local balance=require('scripts.Requiem.balance_config')
local pure=require('scripts.Requiem.pure_bonuses')
local defs=balance.pureBonuses.effects
local I={Combat={ATTACK_SOURCE_TYPES={Melee=1,Ranged=2,Magic=3}}}
local text=read('scripts/Requiem/combat.lua')
local body=assert(text:match('(local function applyHumanoidCreatureUnarmedItemBonuses%b().-)\nlocal function normalizeHumanUnarmedDamage'))
local fn=assert(loadstring(body..'\nreturn applyHumanoidCreatureUnarmedItemBonuses'))
setfenv(fn,setmetatable({I=I,pure=pure},{__index=_G}))
local apply=fn()
assert(text:find('I.Combat.addOnHitHandler(applyHumanoidCreatureUnarmedItemBonuses)',1,true))
assert(assert(text:find('I.Combat.addOnHitHandler(applyHumanoidCreatureUnarmedItemBonuses)',1,true))
    <assert(text:find('I.Combat.addOnHitHandler(normalizeHumanUnarmedDamage)',1,true)))
local biped={type=Creature,record={isBiped=true},effects={}}
local function hit(actor,damage)
    return{successful=true,attacker=actor,sourceType=1,strength=.37,
        type='native-creature-slash',damage=copy(damage)}
end
for _,native in ipairs({{health=30},{fatigue=17},{health=30,fatigue=17,magicka=9},
    {health=0,fatigue=-2,magicka=9},{health='foreign',fatigue=0}})do
    for _,strength in ipairs({0,.2,.37,1})do
        biped.effects={}
        local attack=hit(biped,native);attack.strength=strength
        local original=copy(attack);original.attacker=biped
        apply(attack)
        assert(equal(attack,original),'zero-item native creature attack changed')
    end
end
for _,values in ipairs({{10,0},{0,5},{10,5},{25,8}})do
    biped.effects={[defs.allMeleeDamage.id]=values[1],[defs.handToHandDamage.id]=values[2]}
    for _,resource in ipairs({'health','fatigue'})do
        local attack=hit(biped,{[resource]=20,magicka=11})
        apply(attack)
        near(attack.damage[resource],20*(1+values[1]/100)+values[2])
        near(attack.damage.magicka,11)
        near(attack.strength,.37);assert(attack.type=='native-creature-slash')
        assert(attack.damage[resource=='health'and'fatigue'or'health']==nil,
            'item effect changed native Health/Fatigue routing')
    end
end
-- Penalties/unknown fields and zero native damage cannot manufacture a hit.
biped.effects={[defs.allMeleeDamage.id]=10,[defs.handToHandDamage.id]=5}
local zero=hit(biped,{health=0,fatigue=-2,magicka=11});apply(zero)
near(zero.damage.health,0);near(zero.damage.fatigue,-2);near(zero.damage.magicka,11)
for _,case in ipairs({'player','npc','werewolf','animal','unknown','record-error','weapon',
    'ranged','magic','failed','no-damage','no-attacker'})do
    local attack=hit(biped,{health=30,fatigue=20})
    if case=='player'then attack.attacker={type=Player,effects=copy(biped.effects)}
    elseif case=='npc'or case=='werewolf'then attack.attacker={type=NPC,werewolf=case=='werewolf',effects=copy(biped.effects)}
    elseif case=='animal'then attack.attacker={type=Creature,record={isBiped=false},effects=copy(biped.effects)}
    elseif case=='unknown'then attack.attacker={type=Creature,record={},effects=copy(biped.effects)}
    elseif case=='record-error'then attack.attacker={type=Creature,failRecord=true,effects=copy(biped.effects)}
    elseif case=='weapon'then attack.weapon={id='sword'}
    elseif case=='ranged'then attack.sourceType=2
    elseif case=='magic'then attack.sourceType=3
    elseif case=='failed'then attack.successful=false
    elseif case=='no-damage'then attack.damage=nil
    elseif case=='no-attacker'then attack.attacker=nil end
    local original=copy(attack);original.attacker=attack.attacker
    apply(attack);assert(equal(attack,original),'creature item bonus escaped scope: '..case)
end
biped.effects={}
local removed=hit(biped,{health=30,fatigue=20});apply(removed)
near(removed.damage.health,30);near(removed.damage.fatigue,20)
print('PASS: actual Combat biped-unarmed item bonuses use native positive Health/Fatigue base plus explicit percentage/flat effects; zero-item baseline, charge/type/resource routing, removal, native-NPC/Werewolf/animal/weapon/magic/miss boundaries preserved')
