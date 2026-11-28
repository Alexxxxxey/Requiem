-- Actual shared identity owner: role titles never depend on class/faction,
-- respawning or duplicate records; personal introductions stay per reference.
local mode,modes=nil,{}
local types={NPC={races={records={imperial={name='Имперец'},dunmer={name='Dunmer'}}}},Actor={}}
types.NPC.objectIsInstance=function(actor)return actor.kind=='NPC'end
types.Actor.isDead=function(actor)return actor.dead==true end
package.loaded['openmw.types']=types
package.loaded['openmw.interfaces']={UI={getMode=function()return mode end,modes=modes}}
package.loaded['openmw.core']={l10n=function()return function(key)return key end end}
local owner=dofile('scripts/Requiem/actor_identity_player.lua')
local function npc(name,id)
 local record={name=name,race='imperial',class='Guard',isRespawning=true}
 return {id=id or name,kind='NPC',isValid=function()return true end,type={record=function()return record end},record=record}
end
for _,title in ipairs({'Охранник','Ординатор','Высший ординатор','Стражник Редорана','Скаал Почетный Страж',
 'Шахтер','Скотина','Guard','Imperial Guard','Ordinator','High Ordinator','Royal Guard','Miner'})do
 local actor=npc(title);actor.record.isRespawning=false
 assert(owner.interface.name(actor)==title,title..': role was replaced by race')
end
local named=npc('Капитан Фальх Кариус','falx carius')
assert(owner.interface.name(named)=='Имперец','guard class/respawn inferred a generic title')
local another=npc('Капитан Фальх Кариус','second reference')
assert(owner.interface.name(another)=='Имперец','duplicate name bypassed introduction')
local prefixed=npc('Ordinator Dralas');assert(owner.interface.name(prefixed)=='Имперец','substring revealed personal name')
owner.eventHandlers.UiModeChanged{newMode='Dialogue',arg=named}
assert(owner.interface.name(named)=='Имперец','failed dialogue revealed name')
mode='Dialogue';owner.eventHandlers.UiModeChanged{newMode='Dialogue',arg=named}
assert(owner.interface.name(named)=='Капитан Фальх Кариус' and owner.interface.name(another)=='Имперец')
local saved=owner.engineHandlers.onSave();local copy=owner.engineHandlers.onSave();copy[named.id]=nil
assert(owner.engineHandlers.onSave()[named.id],'saved copy aliases introductions')
owner.engineHandlers.onLoad(saved);assert(owner.interface.name(named)=='Капитан Фальх Кариус')
owner.engineHandlers.onLoad(nil);assert(owner.interface.name(named)=='Имперец' and owner.interface.name(npc('Ординатор'))=='Ординатор')
local dead=npc('Personal name');dead.dead=true;owner.eventHandlers.UiModeChanged{newMode='Dialogue',arg=dead}
assert(owner.interface.name(dead)=='Имперец','dead actor introduced itself')
local creature=npc('Rat');creature.kind='Creature';assert(owner.interface.name(creature)=='Rat')
local unknown=npc('Unknown add-on title');unknown.record.race='mod_race'
assert(owner.interface.name(unknown)=='ActorUnknownNpc','unreviewed role/title guessed')
print('PASS shared identity: RU/EN role exceptions, named guards, duplicate records, exact matching, actual dialogue and reference/current-save isolation')
