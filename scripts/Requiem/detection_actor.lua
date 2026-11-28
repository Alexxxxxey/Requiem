local types=require('openmw.types')
local rules=require('scripts.Requiem.actor_tag_rules')
local M={}
function M.classify(actor, includeDead)
    if not actor then return nil end
    local ref=actor.object or actor
    if (ref.isValid and not ref:isValid()) or (not includeDead and types.Actor.isDead(actor)) then return nil end
    if (types.Player and types.Player.objectIsInstance(actor)) or types.NPC.objectIsInstance(actor) then
        local r=types.NPC.record(actor)
        local effects=types.Actor.activeEffects(actor)
        local vampire=effects and effects:getEffect('vampirism')
        local spells=types.Actor.spells(actor)
        local vampireAbility=spells and (spells['vampire attributes'] or spells['vampire sun damage'])
        return rules.detectionCategory({kind='npc',id=actor.recordId,class=r.class,
            vampire=vampireAbility~=nil or (vampire and vampire.magnitude>0)}), 'humanoid'
    end
    if types.Creature.objectIsInstance(actor) then
        local r=types.Creature.record(actor)
        local t=types.Creature.TYPE
        local category=r.type==t.Undead and 'undead' or r.type==t.Daedra and 'daedra' or 'creature'
        return rules.detectionCategory({kind='creature',id=actor.recordId,model=r.model,creatureType=category}),
            r.type==t.Humanoid and 'humanoid' or 'creature'
    end
end
return M
