-- Read-only installed OpenMW builtin Combat handlers, reached by the actual
-- Requiem contact adapter. C++ HitAction is represented at the API boundary;
-- its audited weapon-ID semantics do not constitute native quest gameplay.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local root=os.getenv('REQUIEM_OPENMW_RESOURCES') or '/Applications/OpenMW.app/Contents/Resources/resources'
local I={}
local util={makeStrictReadOnly=function(t)return t end}
package.loaded['openmw.interfaces']=I
package.loaded['openmw.util']=util
package.loaded['openmw_aux.util']=dofile(root..'/vfs/openmw_aux/util.lua')
local builtin=dofile(root..'/vfs/scripts/omw/combat/interface.lua')
I.Combat=builtin.interface
local Weapon,Player={},{}
Weapon.TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,BluntOneHand=3,
 BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
 MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13}
local records={sunder={id='sunder',type=3},keening={id='keening',type=0},solvistapp={id='solvistapp',type=1}}
for _,r in pairs(records)do r.chopMinDamage=10;r.chopMaxDamage=20 end
Weapon.objectIsInstance=function(o)return o and records[o.recordId]~=nil end
Weapon.record=function(o)return records[type(o)=='string'and o or o.recordId]end
Player.objectIsInstance=function(o)return o and o.type==Player end
local Actor={objectIsInstance=function(o)return o and o.actor end,isDead=function(o)return o.dead==true end,
 stats={attributes={strength=function()return {modified=30}end}}}
package.loaded['openmw.types']={Actor=Actor,Weapon=Weapon,Player=Player}
package.loaded['openmw.storage']={globalSection=function()return {get=function()end,getCopy=function()end}end}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local core={magic={enchantments={records={}},ENCHANTMENT_TYPE={CastOnUse=1,CastOnStrike=2,ConstantEffect=3}},
 sound={playSound3d=function()end},
 getGMST=function(key)return assert(({fDamageStrengthBase=.5,fDamageStrengthMult=1})[key],key)end}
package.loaded['openmw.core']=core
local adapter=require('scripts.Requiem.charge_contact_fallback')
local cell={isInSameSpace=function(self,actor)return actor.cell==self end}
local attacker={id='player',actor=true,type=Player,cell=cell,isValid=function()return true end}
local victim={id='quest-target',actor=true,cell=cell,isValid=function()return true end}
local native={}
Actor._onHit=function(target,data)
 assert(target==victim)
 native[#native+1]={weapon=data.weapon,object=data.weapon and data.weapon.recordId,
  successful=data.successful,attacker=data.attacker,damage=data.damage.health or 0}
end
local source=read(root..'/vfs-mw/scripts/omw/combat/local.lua')
local body=assert(source:match('(local function onHit%(data%).-)\nI.Combat.addOnHitHandler%(onHit%)'))
local chunk=assert(loadstring(body..'\nreturn onHit'))
setfenv(chunk,setmetatable({I=I,Actor=Actor,Player=Player,self=victim,core=core,
 godMode=function()return false end,getDamage=function(data,key)return data.damage and data.damage[key]or 0 end,
},{__index=_G}))
I.Combat.addOnHitHandler(chunk())
-- Same public reverse-dispatch gate as the production Combat registration.
local combat=read('scripts/Requiem/combat.lua')
local gate=assert(combat:match('%-%- Run before every victim observer%..-(I.Combat.addOnHitHandler%(function%(attack%).-\nend%))'))
local register=assert(loadstring(gate));setfenv(register,setmetatable({I=I},{__index=_G}));register()
for index,id in ipairs({'sunder','keening','solvistapp'})do
 local weapon={id='instance:'..id,recordId=id,isValid=function()return true end}
 local before=#native
 -- Suppressing the engine's failed roll does not itself reach native HitAction.
 I.Combat.onHit({attacker=attacker,weapon=weapon,sourceType='melee',successful=false,damage={health=0}})
 assert(#native==before)
 local packet={attacker=attacker,weapon=weapon,weaponId=id,serial=index,
  contactId='owned-melee:player:'..index,attackType='Chop',mode='NORMAL',rawCharge=.5,hitPos={x=0,y=0,z=20}}
 assert(adapter.onFallback(victim,packet))
 assert(#native==before+1 and native[#native].successful and native[#native].weapon==weapon
  and native[#native].object==id and native[#native].attacker==attacker and native[#native].damage>0)
 assert(not adapter.onFallback(victim,packet) and #native==before+1,'contact replay reached native HitAction twice')
end
-- An unsuccessful post-Avoidance contact retains its native failed outcome;
-- it must not be represented as a successful weapon ID notification.
I.Combat.addOnHitHandler(function(data)if data.requiemOwnedMelee then data.successful=false;data.damage.health=0 end end)
local before=#native
local weapon={recordId='sunder',isValid=function()return true end}
assert(adapter.onFallback(victim,{attacker=attacker,weapon=weapon,weaponId='sunder',serial=4,
 contactId='owned-melee:player:4',attackType='Chop',mode='NORMAL',rawCharge=.5,hitPos={}}))
assert(#native==before+1 and not native[#native].successful and native[#native].damage==0)
report('PASS quest native-hit boundary: actual Requiem contact -> installed public Combat dispatch -> installed native Combat tail -> one original Sunder/Keening/Solvistapp weapon ID, failed native roll suppressed, receipt replay rejected and post-Avoidance failure retained; C++/vanilla quest progression gameplay UNTESTED')
