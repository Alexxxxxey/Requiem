-- Actual canonical resolvers with engine-shaped fixtures, not an in-game test.
local database=require('scripts.Requiem.ingredient_database')
local balance=require('scripts.Requiem.balance_config')
local types={}
for _,kind in ipairs({'Ingredient','Miscellaneous','Weapon','Armor','Clothing','Book','Container','Actor','NPC','Creature'})do
 types[kind]={objectIsInstance=function(o)return o.kind==kind or kind=='Actor' and (o.kind=='NPC' or o.kind=='Creature')end,
 record=function(o)return o.record or {} end,inventory=function(o)return o.inventory end}
end
local resolutions=0
package.loaded['openmw.types']=types
package.loaded['openmw.core']={sendGlobalEvent=function()resolutions=resolutions+1 end}
local C=require('scripts.Requiem.detection_classification')
local function item(id,kind,r)return {recordId=id,kind=kind or 'Ingredient',count=1,record=r}end
local function host(organic,items,kind)
 return {kind=kind or 'Container',record={isOrganic=organic},inventory={isResolved=function()return true end,getAll=function()return items end}}
end
local ingredient=item('ingred_ectoplasm_01')
assert(database.isAlchemyIngredient(ingredient) and C.item(ingredient).ingredient)
for _,id in ipairs({'ingred_bread_01','ingred_diamond_01','ingred_guar_hide_01','ingred_scrap_metal_01','t_ingmine_oreiron_01','unknown_mod_ingredient'})do
 assert(not C.item(item(id)).ingredient,id)
end
for id in pairs(require('scripts.Requiem.resource_categories'))do assert(C.item(item(id)).ore,id)end
assert(not C.item(item('ingred_scrap_metal_01')).ore)
assert(not C.item(item('ingred_diamond_01')).ore)
local ore=item('t_ingmine_oreiron_01')
local plant=host(true,{ingredient});assert(C.object(plant,'container').ingredient and not C.object(plant,'container').container)
local vein=host(true,{ore});assert(C.object(vein,'container').ore and not C.object(vein,'container').container)
vein.inventory.getAll=function()return {}end;assert(not C.object(vein,'container').ore)
vein.inventory.getAll=function()return {ore}end;assert(C.object(vein,'container').ore)
local mixed=host(true,{ore,ingredient});local tags=C.object(mixed,'container');assert(tags.ore and tags.ingredient and not tags.container)
for _,contents in ipairs({{ore},{ingredient},{}})do assert(C.object(host(false,contents),'container').container)end
for _,contents in ipairs({{}, {item('ordinary_loot','Miscellaneous')}})do
 assert(not C.object(host(true,contents),'container').container)
end
local key=item('key','Miscellaneous',{isKey=true});local enchanted=item('sword','Weapon',{enchant='ench'})
for _,kind in ipairs({'container','actor'})do
 local h=host(false,{key,enchanted},kind=='actor' and 'NPC' or nil)
 tags=C.object(h,kind);assert(tags.key and tags.enchantment)
end
local h=host(true,{ore});h.inventory.isResolved=function()return false end
h.inventory.resolve=function()error('Detection must not resolve a mining vein')end
for i=1,3 do
 assert(C.object(h,'container').ore)
 assert(not h.inventory:isResolved()) -- Simply Mining directHit remains eligible.
end
assert(resolutions==0)
h.inventory.getAll=function()return {}end
assert(not C.object(h,'container').ore)

-- Reproduce real unopened inventory: getAll returns nothing until activation.
for _,row in ipairs({{'rock_ebony_01','ore'},{'sm_coal_vein','ore'},{'flora_bc_shelffungus_01','ingredient'}})do
 local unopened=host(true,{})
 unopened.recordId=row[1]
 local resolved=false
 unopened.inventory.isResolved=function()return resolved end
 unopened.inventory.resolve=function()error('Must not break Simply Mining')end
 local found=C.object(unopened,'container')
 assert(found[row[2]] and not found.container,row[1])
 resolved=true
 found=C.object(unopened,'container')
 assert(not found.ore and not found.ingredient and not found.container,'depleted organic source must remain hidden')
 resolved=false
 assert(C.object(unopened,'container')[row[2]],'respawned unresolved source')
 unopened.record.isOrganic=false
 assert(C.object(unopened,'container').container and not C.object(unopened,'container')[row[2]])
end
assert(resolutions==0)
local rules=require('scripts.Requiem.actor_tag_rules')
for _,d in ipairs({{kind='npc',vampire=true},{kind='npc',class='Vampire'},{kind='creature',creatureType='undead',id='dwarven ghost'}})do assert(rules.detectionCategory(d)=='undead')end
for _,id in ipairs({'scamp','clannfear','daedroth','atronach','golden saint','winged twilight','hunger','ogrim','summoned scamp'})do
 assert(rules.detectionCategory({kind='creature',creatureType='daedra',id=id})=='daedra')
end
for _,id in ipairs({'centurion_spider','centurion_sphere','centurion_steam','fabricant_hulking','fabricant_verminous','imperfect','t_dwe_cre_centarmor_01'})do
 assert(rules.detectionCategory({kind='creature',id=id})=='construct',id)
end
assert(rules.detectionCategory({kind='creature',id='generated',model='r\\Sphere_Centurions.NIF'})=='construct')
for _,d in ipairs({{kind='npc'},{kind='creature',id='ash vampire'},{kind='creature',id='corprus stalker'},{kind='creature',id='dwemer named animal'}})do assert(rules.detectionCategory(d)=='living')end
local profiles=require('scripts.Requiem.spell_cast_profiles')
local catalog=require('scripts.Requiem.spell_catalog')
for category,def in pairs(balance.detection.spells)do
 local p=profiles.get(def.spellId)
 assert(p.type=='channel' and p.channelInterface=='RequiemDetectChannel' and not p.empowered.enabled)
 assert(p.prepareTime>0 and p.channel.magnitude==150 and catalog.get(def.spellId).rank==def.rank)
end
print('PASS: genuine matrix vs Food/gems/resources; current organic contents/mixed/depletion/refill; ordinary chests; inventory keys/enchantments; read-only unresolved veins remain mineable; native actors/vampires/constructs/fabricants; seven profiles/ranks')
-- Execute the production object scan: one classification per nearby host,
-- all five tags retained, no LOS calls and content changes reflected next scan.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=read('scripts/Requiem/detect_objects_player.lua')
local scan=assert(source:match('(local function scanTargets.-)\nlocal function onFrame'))
local calls=0
local env=setmetatable({targets={},self={id='player'},unitsPerFoot=22.1,maxMarkersPerEffect=48,markers={},
 nearby={items={ingredient,ore,key,enchanted},containers={plant,vein,mixed},actors={}},
 objectDistance=function()return 100 end,
 classification={object=function(o,k)calls=calls+1;return C.object(o,k)end},
 markerId=function(c,o)return c..o.id end,destroyMarker=function()end},{__index=_G})
for i,o in ipairs({ingredient,ore,key,enchanted,plant,vein,mixed})do o.id=tostring(i)end
local fn=assert(loadstring(scan..'\nreturn scanTargets'));setfenv(fn,env);fn=fn()
local ranges={key=150,enchantment=150,container=150,ingredient=150,ore=150}
fn(ranges);assert(calls==7 and #env.targets.ore==3 and #env.targets.ingredient==3 and #env.targets.key==1 and #env.targets.enchantment==1)
vein.inventory.getAll=function()return {}end;fn(ranges);assert(#env.targets.ore==2 and #env.targets.container==0)
-- Actual LOAD record registration, including seven selectors and inert effects.
local content={magicEffects={records={detectanimal={},detectkey={},detectenchantment={}}},spells={records={},TYPE={Spell=1}},RANGE={Self=0}}
package.loaded['openmw.content']=content
package.loaded['openmw.core'].l10n=function()return function(k)return k end end
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
dofile('scripts/Requiem/detect_life_content.lua')
for _,d in pairs(balance.detection.spells)do
 local r=assert(content.spells.records[d.spellId]);assert(r.effects[1].id==d.channelEffectId and r.effects[1].duration==0)
 assert(content.magicEffects.records[d.channelEffectId].isAppliedOnce)
end
io.write('PASS: actual single-pass object scan/multi-category signals/depletion and all seven LOAD selectors\n')
types.Creature.TYPE={Undead=2,Daedra=1,Humanoid=3}
types.Actor.isDead=function(o)return o.dead end
types.Actor.activeEffects=function(o)return {getEffect=function()return {magnitude=o.vampire and 1 or 0}end}end
types.Actor.spells=function(o)return o.spells or {}end
local A=require('scripts.Requiem.detection_actor')
local actors={
 {id='npc',kind='NPC',record={},spells={}},
 {id='vampire',kind='NPC',record={},spells={['vampire attributes']={}}},
 {id='ghost',kind='Creature',record={type=2}},
 {id='summoned scamp',kind='Creature',record={type=1}},
 {id='machine',recordId='generated',kind='Creature',record={type=0,model='r\\Sphere_Centurions.NIF'}},
}
local vector=setmetatable({},{__sub=function()return {length=function()return 100 end}end})
for _,a in ipairs(actors)do a.isValid=function()return true end;a.position=vector end
assert(A.classify(actors[1])=='living' and A.classify(actors[2])=='undead')
source=read('scripts/Requiem/detect_life_player.lua')
scan=assert(source:match('(local function scanTargets.-)\nlocal function getOrCreateMarker'))
env=setmetatable({targets={},self={id='player',position=vector},unitsPerFoot=22.1,maxMarkers=32,markers={},
 nearby={actors=actors},actorClassifier=A,categoryRanges={living=150,undead=0,daedra=0,construct=0},cfg={},
 destroyMarker=function()end},{__index=_G})
fn=assert(loadstring(scan..'\nreturn scanTargets'));setfenv(fn,env);fn=fn()
fn(150);assert(#env.targets==1 and env.targets[1].category=='living')
env.categoryRanges={living=150,undead=150,daedra=150,construct=150};fn(150);assert(#env.targets==5)
actors[3].dead=true;fn(150);assert(#env.targets==4)
io.write('PASS: actual actor adapter and HUD scan; Life only living, Presence all four categories, vampires and summoned daedra, dead actors excluded\n')
