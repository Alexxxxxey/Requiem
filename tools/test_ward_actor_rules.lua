local Player,NPC,Creature={},{},{}
Player.objectIsInstance=function(actor)return actor.kind=='player'end
NPC.objectIsInstance=function(actor)return actor.kind=='npc'or actor.kind=='player'end
Creature.objectIsInstance=function(actor)return actor.kind=='creature'end
Creature.record=function(actor)if actor.fail then error('invalid record')end;return actor.record end
package.loaded['openmw.types']={Player=Player,NPC=NPC,Creature=Creature}
local rules=require('scripts.Requiem.ward_actor_rules')
assert(rules.isEligible({kind='player'}) and rules.isEligible({kind='npc'}))
assert(rules.isEligible({type=Player}) and rules.isEligible({type=NPC}))
for _,category in ipairs({'Daedra','Undead','Humanoid'})do
    local actor={kind='creature',record={type=category,isBiped=true}}
    assert(rules.isEligible(actor) and rules.isHumanoidCreature(actor))
    actor.record.isBiped=false
    assert(not rules.isEligible(actor),'native category must not substitute for anatomy')
end
assert(not rules.isEligible({kind='creature',record={isBiped=nil}}))
assert(not rules.isEligible({kind='creature',fail=true}))
assert(not rules.isEligible(nil) and not rules.isEligible({kind='item'}))
assert(not rules.isHumanoidCreature({kind='npc'}))
print('PASS: shared Player/NPC/native biped Creature eligibility; category/generated identity independent; invalid/nonhumanoid rejection')
