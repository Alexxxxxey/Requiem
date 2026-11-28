-- Actual LOAD registration/migration and pure-reader integration. Native NPC
-- disposition, item/quest recognition and rendering still require a game run.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function copy(v)
 if type(v)~='table'then return v end
 local out={};for k,x in pairs(v)do out[k]=copy(x)end;return out
end
local function equal(a,b)
 if type(a)~=type(b)then return false end;if type(a)~='table'then return a==b end
 for k,v in pairs(a)do if not equal(v,b[k])then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end;return true
end
local function compile(source,env)
 local fn=assert(loadstring(source));setfenv(fn,setmetatable(env,{__index=_G}));return fn()
end
local balance=require('scripts.Requiem.balance_config')
local defs=balance.pureBonuses.effects
assert(balance.speechcraft.moonAndStar.dispositionBonus==30)
assert(balance.speechcraft.moonAndStar.dialogueCheckBonus==30)
local source=read('scripts/Requiem/content.lua')
local labels=assert(source:match('local effectLocalization = %b{}'))
local registerBody=assert(source:match('(local function registerPureEffect%b().-)\nlocal function registerBlindPenaltyEffect'))
for _,locale in ipairs({'ru','en'})do
 local text=read('l10n/Requiem/'..locale..'.yaml');local strings={}
 for key,value in ('\n'..text):gmatch('\n([%w_]+): "([^\n]*)"')do strings[key]=value end
 local function L(key)return assert(strings[key],locale..' missing '..tostring(key))end
 local native={id='moon_and_star_en',type=3,cost=0,charge=0,
  effects={{id='fortifyattribute',affectedAttribute='personality',range=0,area=0,duration=0,magnitudeMin=5,magnitudeMax=5},
   {id='fortifyskill',affectedSkill='speechcraft',range=0,area=0,duration=0,magnitudeMin=5,magnitudeMax=5}}}
 local foreign={id='foreign_personality',effects={{id='fortifyattribute',affectedAttribute='personality',magnitudeMin=9,magnitudeMax=9}}}
 local before=copy(native)
 local ring={id='moon_and_star',name='Moon-and-Star',enchant=native.id,mwscript='MoonAndStar',model='ring.nif',icon='ring.dds'}
 local beforeRing=copy(ring)
 local nativeCharm={id='charm',harmful=true}
 local content={magicEffects={records={charm=nativeCharm}},enchantments={records={[native.id]=native,foreign_personality=foreign}},
  spells={records={}},potions={records={}},ingredients={records={}},clothing={records={[ring.id]=ring}},RANGE={Self=0}}
 local register=compile(labels..'\n'..registerBody..'\nreturn registerPureEffect',{
  content=content,L=L,LPreferred=L,requiemDebugEnabled=function()return false end})
 assert(register('disposition',defs.disposition))
 local effect=content.magicEffects.records[defs.disposition.id]
 assert(effect.template==nativeCharm and effect.name==L('FortifyDispositionEffectName')
  and effect.description==L('FortifyDispositionEffectDescription'))
 assert(effect.school=='illusion' and not effect.harmful and not effect.hasAttribute and not effect.hasSkill
  and effect.hasMagnitude and effect.hasDuration and not effect.isAppliedOnce and effect.unreflectable
  and effect.onSelf and not effect.allowsSpellmaking and not effect.allowsEnchanting)
 package.loaded['openmw.content']=content
 package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
 local loader=dofile('scripts/Requiem/pure_bonus_migration.lua')
 for _=1,2 do
  loader.engineHandlers.onContentFilesLoaded()
  local result=content.enchantments.records[native.id]
  assert(#result.effects==2)
  local seen={}
  for _,e in ipairs(result.effects)do
   assert(e.id==defs.speechChecks.id or e.id==defs.disposition.id)
   assert(not seen[e.id]);seen[e.id]=true
   assert(e.magnitudeMin==30 and e.magnitudeMax==30 and not e.affectedAttribute
    and not e.affectedSkill and e.range==0 and e.duration==0)
  end
  assert(seen[defs.speechChecks.id] and seen[defs.disposition.id])
 end
 assert(equal(native,before) and content.enchantments.records.foreign_personality==foreign)
 assert(equal(ring,beforeRing) and content.magicEffects.records.charm==nativeCharm)
 local actor={effects={}}
 for _,e in ipairs(content.enchantments.records[native.id].effects)do actor.effects[e.id]=e.magnitudeMin end
 package.loaded['openmw.types']={Actor={objectIsInstance=function(a)return a==actor end,
  activeEffects=function(a)return {getEffect=function(_,id)return {magnitude=a.effects[id] or 0}end}end}}
 local pure=dofile('scripts/Requiem/pure_bonuses.lua')
 assert(pure.get(actor,'dispositionBonus').dispositionBonus==30)
 assert(pure.get(actor,'speechCheckBonus').speechCheckBonus==30)
 actor.effects[defs.disposition.id]=nil
 assert(pure.get(actor,'dispositionBonus').dispositionBonus==0)
 assert(pure.get(actor,'speechCheckBonus').speechCheckBonus==30)
end
report('PASS Moon-and-Star: actual RU/EN MGEF/LOAD/pure reader, disposition30 + retained Speech30, no raw attributes/native Charm, repeat-LOAD no stacking, source/BOOK/story script and unrelated records preserved')
