-- Shared flat actor-perk owner: humanoid creatures use the same runtime set and
-- current save/load contract as NPCs, without assigning any new balance perks.
local report=print
local Player,NPC,Creature={},{},{}
Player.objectIsInstance=function(actor)return actor.type==Player end
NPC.objectIsInstance=function(actor)return actor.type==NPC end
Creature.objectIsInstance=function(actor)return actor.type==Creature end
Creature.record=function(actor)return actor.record end
package.loaded['openmw.types']={Player=Player,NPC=NPC,Creature=Creature}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.npcs']={byRecordId={}}
local improved='requiem.mysticism.improved_wards'
local mastery='requiem.mysticism.master'
for _,kind in ipairs({NPC,Creature})do
    local actor={type=kind,id='actor',recordId='fixture',record={isBiped=true}}
    package.loaded['openmw.self']=actor
    package.loaded['openmw.interfaces']={}
    local owner=dofile('scripts/Requiem/actor_perks.lua')
    owner.engineHandlers.onInit()
    assert(not owner.interface.isActive(improved))
    owner.eventHandlers.RequiemNpcPerksSet({replace={improved,mastery}})
    assert(owner.interface.isActive(improved) and owner.interface.hasMagicMastery('mysticism','master'))
    local save=owner.engineHandlers.onSave()
    owner.engineHandlers.onInit();assert(not owner.interface.isActive(improved))
    owner.engineHandlers.onLoad(save);assert(owner.interface.isActive(improved))
    owner.eventHandlers.RequiemNpcPerksSet({remove={improved}})
    assert(not owner.interface.isActive(improved) and owner.interface.isActive(mastery))
    if kind==Creature then
        actor.record.isBiped=false;owner.engineHandlers.onInit()
        owner.eventHandlers.RequiemNpcPerksSet({replace={improved}})
        assert(not owner.interface.isActive(improved),'animal must not acquire humanoid-only runtime perks')
        owner.engineHandlers.onLoad(save);assert(not owner.interface.isActive(improved))
    end
end
report('PASS: shared NPC/humanoid Creature Ward perk/mastery set, current save/load and nonhumanoid exclusion')
