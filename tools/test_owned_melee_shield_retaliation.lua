-- Actual shared actor owner + Combat's resolved-Magic adapters. Native formula
-- inputs are independent fixtures; no engine or temporary grant playtest.
local function read(path)local file=assert(io.open(path));local s=file:read('*a');file:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b))end
local Player,Creature={},{}
local messages,hits={},{}
local function actor(id)
    local value={id=id,type=Player,effects={},health={current=100},fatigue={base=100,current=100,modifier=0},
        destruction=0,magicSkill=0,willpower=0,luck=0,isActor=true,isValid=function()return true end}
    value.object=value
    function value:sendEvent(name,data)messages[#messages+1]={target=self,name=name,data=data}end
    return value
end
local player,defender=actor('player'),actor('defender');defender.type={}
local activeSource=player
local effectsReads=0
local creatureSkillReads=0
local types={Player=Player,Creature=Creature,NPC={stats={skills={destruction=function(a)
        assert(a.type~=Creature,'Creature must not read NPC-only skill stats')
        return{modified=a.destruction}
    end}}},
    Actor={objectIsInstance=function(a)return a and a.isActor end,isDead=function(a)return a.health.current<=0 end,
        activeEffects=function(a)
            effectsReads=effectsReads+1
            return{getEffect=function(_,id)return{magnitude=a.effects[id] or 0}end}
        end,stats={attributes={willpower=function(a)return{modified=a.willpower}end,
            luck=function(a)return{modified=a.luck}end},dynamic={fatigue=function(a)return a.fatigue end,
            health=function(a)return a.health end}}}}
Player.objectIsInstance=function(a)return a.type==Player end
Creature.objectIsInstance=function(a)return a.type==Creature end
Creature.record=function(a)assert(a.type==Creature);creatureSkillReads=creatureSkillReads+1;return{magicSkill=a.magicSkill}end
local baseDifficulty,baseArmor=0,0
local Combat={ATTACK_SOURCE_TYPES={Melee='melee',Ranged='ranged',Magic='magic'}}
local I={Combat=Combat}
local paused,pauseReads=false,0
local core={isWorldPaused=function()pauseReads=pauseReads+1;return paused end,
    getGMST=function(key)assert(key=='fElementalShieldMult');return .1 end}
package.loaded['openmw.core']=core;package.loaded['openmw.types']=types;package.loaded['openmw.interfaces']=I
package.loaded['scripts.Requiem.bow_enchantments']={source=function()end,meleeSource=function()end}
local combatSource=read('scripts/Requiem/combat.lua')
local armorSource=assert(combatSource:match('(local function applyArmor%b().-)\n%-%- v0%.43 physical hit response'))
local difficultySource=assert(combatSource:match('(interface%.adjustDamageForDifficulty = function%b().-)\nend'))..'\nend'
local env=setmetatable({self=player,I=I,interface={},damageInfoByAttack={},rescuedAttacks={},glancingAttacks={},
    baseCombat={applyArmor=function()baseArmor=baseArmor+1 end,
        adjustDamageForDifficulty=function(a,victim)
            assert(a.attacker==defender and victim==activeSource)
            baseDifficulty=baseDifficulty+1;a.damage.health=a.damage.health*2
        end}},{__index=_G})
local chunk=assert(loadstring(armorSource..'\n'..difficultySource..'\nreturn applyArmor,interface.adjustDamageForDifficulty'))
setfenv(chunk,env);local applyArmor,adjustDifficulty=chunk();Combat.adjustDamageForDifficulty=adjustDifficulty
Combat.onHit=function(a)
    applyArmor(a);adjustDifficulty(a,activeSource)
    assert(a.sourceType=='magic' and a.requiemResolvedElemental and not a.weapon and not a.hitPos)
    hits[#hits+1]=a
    if not activeSource.godmode then activeSource.health.current=activeSource.health.current-a.damage.health end
end
local nativeRoll,rolls=50,0
local modelMath=setmetatable({random=function(lo,hi)assert(lo==0 and hi==99);rolls=rolls+1;return nativeRoll end},{__index=math})
local function newOwner()
    local load=assert(loadfile('scripts/Requiem/bow_enchantments_actor.lua'))
    setfenv(load,setmetatable({math=modelMath},{__index=_G}));return load()
end
local victimOwner,owner=newOwner(),newOwner()
for _=1,60 do victimOwner.update(defender,1/60) end
assert(pauseReads==0,'idle contact owner queried the engine')
local function attack(extra)
    local a={attacker=player,sourceType='melee',successful=true,requiemOwnedMelee=true,
        requiemContactId='owned-melee:player:1',damage={health=0}}
    for k,v in pairs(extra or {})do a[k]=v end
    victimOwner.observeHit(defender,a);return a
end
local function flushAck()
    local e=assert(table.remove(messages,1))
    assert(e.name=='RequiemElementalShieldRetaliationAck' and e.target==defender)
    victimOwner.shieldRetaliationAck(defender,e.data)
end
local function take(expectedSource)
    local e=assert(table.remove(messages,1));assert(e.name=='RequiemElementalShieldRetaliation' and e.target==(expectedSource or player))
    return e.data
end
-- Contact is successful even when Guard absorbs all physical damage. Snapshot
-- all three native shields once; later source expiry cannot change this hit.
defender.effects={fireshield=40,lightningshield=50,frostshield=60}
local first=attack();local data=take()
assert(data.defender==defender and data.magnitudes.fire==40 and data.magnitudes.shock==50 and data.magnitudes.frost==60)
defender.effects={};victimOwner.observeHit(defender,first);assert(#messages==0)
owner.shieldRetaliation(player,data)
flushAck();assert(next(victimOwner.save().shieldOutbox)==nil)
near(player.health.current,70) -- (40+50+60)*.1, difficulty x2 exactly once.
assert(baseDifficulty==1 and baseArmor==0 and #hits==2)
assert(hits[1].attacker==defender and hits[1].damage.health==0 and hits[2].attacker==nil)
local priorRolls=rolls
owner.shieldRetaliation(player,data);flushAck()
assert(baseDifficulty==1 and player.health.current==70 and rolls==priorRolls)
local saved=owner.save();owner.load(saved);owner.shieldRetaliation(player,data)
flushAck()
assert(baseDifficulty==1 and player.health.current==70,'current load replayed a consumed shield contact')
-- Native resistance includes the attacker's own matching shield; an unrelated
-- element, MR, Ward, Reflect and Absorption never enter this direct retaliation.
player.effects={resistfire=20,weaknesstofire=5,fireshield=10,resistmagicka=100,
    reflect=100,spellabsorption=100};player.destruction=20;player.willpower=50;player.luck=50
player.fatigue.current=50;nativeRoll=10
data.contactId='owned-melee:player:2';data.magnitudes={fire=40}
owner.shieldRetaliation(player,data)
flushAck()
-- save=(20+.2*50+.1*50)*1.25*.5=21.875; protection=11.875+20-5+10=36.875.
near(player.health.current,70-4*(1-.36875)*2)
assert(baseDifficulty==2 and baseArmor==0)
-- Empty maximum Fatigue uses the engine's normalized=1 exception; full save
-- and own resistance cap at100 and produce no damage/difficulty transaction.
player.fatigue.base=0;player.destruction=200;data.contactId='owned-melee:player:3'
local health=player.health.current;owner.shieldRetaliation(player,data)
flushAck()
near(player.health.current,health);assert(baseDifficulty==2)
-- Snapshot only native shields, after successful player-owned melee admission.
local count=#messages
defender.effects={resistfire=90,requiem_fire_cloak=1,firedamage=20}
attack({requiemContactId='cloak-only'});assert(#messages==count,'Cloak/King Oath Self Fire became a native shield')
defender.effects.fireshield=40
attack({successful=false});attack({sourceType='ranged'});attack({requiemOwnedMelee=false})
local npc=actor('npc');npc.type={};attack({attacker=npc,requiemOwnedMelee=false})
assert(#messages==count,'native/avoided/ranged contact duplicated shield retaliation')
-- A lethal accepted contact retains the shield holder as native kill source;
-- the actual native Combat tail preserves the player's existing god mode.
player.effects={};player.destruction=0;player.willpower=0;player.luck=0;player.fatigue.base=100;player.fatigue.current=100
player.health.current=1;data.contactId='owned-melee:player:4';data.magnitudes={fire=40}
owner.shieldRetaliation(player,data);assert(player.health.current<0 and hits[#hits].attacker==defender)
flushAck()
player.health.current=100;player.godmode=true;data.contactId='owned-melee:player:5'
owner.shieldRetaliation(player,data);assert(player.health.current==100)
flushAck()
-- Save with a completely lost outgoing event (ordinary unenchanted contact).
-- Victim replay restores the same snapshot; a lost acknowledgement can be
-- replayed again without a second damage/save roll in the attacker's context.
player.godmode=false;defender.effects={fireshield=40}
attack({requiemContactId='save-outgoing'});take()
local victimSave=victimOwner.save();victimOwner=newOwner();victimOwner.load(victimSave)
victimOwner.update(defender,0);assert(#messages==0)
paused=true;victimOwner.update(defender,.016);assert(#messages==0);paused=false
victimOwner.update(defender,.016);local outgoing=take()
assert(outgoing.magnitudes.fire==40)
owner.shieldRetaliation(player,outgoing)
local pendingAck=table.remove(messages,1);assert(pendingAck.name=='RequiemElementalShieldRetaliationAck')
local attackerSave=owner.save();victimSave=victimOwner.save()
health=player.health.current;priorRolls=rolls
owner=newOwner();owner.load(attackerSave);victimOwner=newOwner();victimOwner.load(victimSave)
victimOwner.update(defender,.016);owner.shieldRetaliation(player,take());flushAck()
near(player.health.current,health);assert(rolls==priorRolls and next(victimOwner.save().shieldOutbox)==nil)
victimSave=victimOwner.save();victimOwner=newOwner();victimOwner.load(victimSave)
victimOwner.update(defender,.016);assert(#messages==0,'acknowledged snapshot reappeared after load')
for n=1,require('scripts.Requiem.balance_config').combat.meleeContact.recentHitLimit+1 do
    data.contactId='bounded:'..n;data.magnitudes={};owner.shieldRetaliation(player,data);flushAck()
    attack({requiemContactId='bounded-outbox:'..n});take()
end
assert(#owner.save().shieldOrder==require('scripts.Requiem.balance_config').combat.meleeContact.recentHitLimit)
assert(#victimOwner.save().shieldOutboxOrder==require('scripts.Requiem.balance_config').combat.meleeContact.recentHitLimit)

-- The same snapshot, source-local native formula and current-save receipts
-- also serve owned NPC/creature contacts. Native/failed/ranged contacts stay
-- outside this route; no second shield transport or generic NPC skill read.
messages={};victimOwner=newOwner();owner=newOwner()
for _,kind in ipairs({'npc','creature'})do
    local attacker=actor('owned-'..kind);attacker.type=kind=='creature' and Creature or {}
    activeSource=attacker;env.self=attacker
    attacker.destruction=kind=='creature' and 999 or 20
    attacker.magicSkill=20;attacker.willpower=50;attacker.luck=50
    attacker.fatigue.current=50;attacker.effects={resistfire=20,weaknesstofire=5,fireshield=10,
        resistmagicka=100,reflect=100,spellabsorption=100}
    defender.effects={fireshield=40};nativeRoll=10
    local base=baseDifficulty
    local owned={attacker=attacker,sourceType='melee',successful=true,requiemOwnedCreature=kind=='creature',requiemOwnedMelee=kind=='npc',
        requiemContactId='owned-'..kind,damage={health=0}}
    victimOwner.observeHit(defender,owned)
    local packet=take(attacker)
    assert(packet.magnitudes.fire==40 and owned.requiemShieldRetaliationQueued)
    victimOwner.observeHit(defender,owned);assert(#messages==0,'one snapshot per accepted bite')
    owner.shieldRetaliation(attacker,packet);flushAck()
    near(attacker.health.current,100-4*(1-.36875)*2)
    assert(baseDifficulty==base+1 and baseArmor==0)
    local before=attacker.health.current;priorRolls=rolls
    owner.load(owner.save());owner.shieldRetaliation(attacker,packet);flushAck()
    near(attacker.health.current,before);assert(rolls==priorRolls,'current load repeats neither save roll nor damage')
    for _,change in ipairs({{successful=false},{sourceType='ranged'},{requiemOwnedCreature=false,requiemOwnedMelee=false}})do
        local rejected={};for k,val in pairs(owned)do rejected[k]=val end
        rejected.requiemShieldRetaliationQueued=nil
        for k,val in pairs(change)do rejected[k]=val end
        victimOwner.observeHit(defender,rejected)
        assert(#messages==0,'native/avoided/ranged owned-actor contact duplicated retaliation')
    end
end
assert(creatureSkillReads==1,'one native Creature magicSkill read, never a player/NPC read')
activeSource=player;env.self=player
assert(combatSource:find('RequiemElementalShieldRetaliation=function(data)',1,true)
    and combatSource:find(".shieldRetaliation(self,data)",1,true),'Combat event registration missing')
print('PASS owned melee/creature shield preservation: Player/NPC/Creature native skill/formula/Fatigue/resistance, Guard0, unchanged Cloaks/Self Fire/native/ranged, one difficulty/no Armor, attributed resolved Magic/GodMode tail, independent current-save outbox/replay/ack/dedup and bounded receipts; gameplay UNTESTED')
