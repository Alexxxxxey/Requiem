-- Execute selected functions from installed SFP read-only, never its complete
-- GLOBAL owner. This is a mock regression, not a native engine/gameplay test.
local function read(path)
 local f=assert(io.open(path),'cannot read '..path);local s=f:read('*a');f:close();return s
end
local function exists(path)local f=io.open(path);if f then f:close();return true end return false end
local relative='/scripts/OMW_MagExp/magexp_global.lua'
local sfpRoot=os.getenv('REQUIEM_SFP_ROOT')
if not sfpRoot then
 local base=os.getenv('HOME')or ''
 local explicit=os.getenv('REQUIEM_OPENMW_CFG')
 local configs=explicit and {explicit}or {base..'/Library/Preferences/openmw/openmw.cfg',
  (os.getenv('XDG_CONFIG_HOME')or base..'/.config')..'/openmw/openmw.cfg'}
 for _,path in ipairs(configs)do
  if path and exists(path)then
   for line in read(path):gmatch('[^\r\n]+')do
    local candidate=line:match('^%s*data%s*=%s*"(.-)"%s*$')
    if candidate and exists(candidate..relative)then sfpRoot=candidate end
   end
   if sfpRoot then break end
  end
 end
end
assert(sfpRoot,'set REQUIEM_SFP_ROOT to the installed SFP data directory')
local sfp=read(sfpRoot..relative)
local function between(first,last)
 local a=assert(sfp:find(first,1,true),'SFP function start changed: '..first)
 local b=assert(sfp:find(last,a+#first,true),'SFP function end changed: '..last)
 return sfp:sub(a,b-1)
end
local visualCode=between('local function staticOrWeaponRecord(',
 '--- Fallback hit static record id')
local fallbackCode=between('local function deriveMagicEffectImpactStaticId(',
 '--- Fallback area static record id')
local applyCode=between('local function applySpellToActor(',
 'local function getObjectCenter(')
local collisionCode=between('local function onProjectileCollision(',
 'local function canCreateAnchor(')
local function compile(code,export,env)
 local fn=assert(loadstring(code..'\nreturn '..export,'@installed SFP impact regression'))
 setfenv(fn,env);return fn()
end
local function copy(row)local out={}for k,v in pairs(row)do out[k]=v end return out end
local function forbidden()error('inert impact performed unrelated gameplay')end
local function noop()end
local function visuals()
 local f={spawns={},events={},audio={},retired={}}
 local npc,creature,player={},{},{}
 local statics={fire_area={model='fire-area.nif'},fire_hit={model='fire-hit.nif'},
  fallback_bolt={model='fallback-bolt.nif'}}
 local effects={carrier={id='carrier',name='inert selector',harmful=false,
  school='alteration',hitStatic='fire_hit',hitVfx='fire_hit'}}
 local core={magic={RANGE={Self=0,Touch=1,Target=2},spells={records={
  inert={id='inert',effects={{id='carrier',range=2,area=0,duration=0}}}}},
  enchantments={records={}},effects={records=effects}},sound={playSound3d=function(...)
   f.audio[#f.audio+1]={...}
  end}}
 local types={NPC=npc,Creature=creature,Player=player,Static={records=statics},Weapon={records={}},
  Actor={objectIsInstance=function(o)return o and(o.type==npc or o.type==creature or o.type==player)end,
   isDead=function()return false end,activeSpells=function()return nil end}}
 local vec={length=function()return 900 end}
 f.target={id='target',recordId='victim',type=npc,enabled=true,position={},isValid=function()return true end,
  sendEvent=function(_,name,data)f.events[#f.events+1]={name=name,data=data}end}
 f.caster={id='caster',recordId='player',type=player,enabled=true,cell={},isValid=function()return true end}
 local env=setmetatable({core=core,types=types,world={vfx={spawn=function(model,pos,options)
   f.spawns[#f.spawns+1]={model=model,pos=pos,options=options}
  end}},util={vector3=function()return vec end},debugLog=noop,
  STACK_CONFIG={SPELL_LIMITS={},DEFAULT_LIMIT=1,PERSISTENT_EFFECTS={},LOCKABLE_EFFECTS={}},
  projectileItemRegistry={},activeSpellRegistry={},creationOwnership={retire=function(o)
   f.retired[#f.retired+1]=o
  end},clearProjectileRegistries=noop,fireMagicHitEvent=noop,
  checkTarget=function()return true end,userDataIgnoresActor=function()return false end,
  spellEffectRangeIsSelf=function(range)return range==0 end,
  coerceEffectScale=function()return 1 end,effectPenaltyExemptSpell=function()return false end,
  reducedSpellSourceKey=function()return 'inert' end,
  isFriendlyFireSpell=function()return false end,scaledEffectParams=function(effect)return effect end,
  heightCache={},detonateSpellAtPos=forbidden,handleDoorLockUnlock=forbidden,
 },{__index=_G})
 env.spawnProjectileImpactVfx=compile(visualCode,'spawnProjectileImpactVfx',env)
 env.deriveMagicEffectImpactStaticId=compile(fallbackCode,'deriveMagicEffectImpactStaticId',env)
 env.applySpellToActor=compile(applyCode,'applySpellToActor',env)
 f.collide=compile(collisionCode,'onProjectileCollision',env)
 function f.data(launch,target)
  return {attacker=f.caster,spellId='inert',projectileId='carrier',hitObject=target,
   hitPos={},velocity=vec,area=0,hitModel=launch.hitModel,hitModelExplicit=true,
   areaVfxRecId='fire_area',vfxRecId='fallback_bolt',userData=copy(launch.userData),
   muteAudio=launch.muteAudio,muteLight=launch.muteLight,impactImpulse=0}
 end
 function f.totalVfx()
  local count=#f.spawns
  for _,event in ipairs(f.events)do if event.name=='AddVfx'then count=count+1 end end
  return count
 end
 f.effects=effects
 return f
end

-- Reuse only the fixture definition, which loads the actual Requiem GLOBAL
-- launch owner; the contact test's scenarios are not executed here.
local contact=read('tools/test_offhand_throw_contact.lua')
local fixtureCode=assert(contact:match('^(.-)\nlocal f=fixture%('),'contact fixture boundary changed')
local fixture=assert(loadstring(fixtureCode..'\nreturn fixture'))()
local launches={}
for _,enchanted in ipairs({false,true})do
 local f=fixture(enchanted and 'elemental' or nil);f.fire()
 local launch=assert(f.launches[1]).data
 assert(launch.hitModel==''and launch.area==0 and launch.muteAudio and launch.muteLight)
 assert(launch.userData.suppressImpactVfx==true,'actual Requiem launch omitted inert impact suppression')
 launches[#launches+1]=launch
end

for _,launch in ipairs(launches)do
 -- Regression reproduction: an empty explicit hitModel falls through to the
 -- inherited Fire Damage-template area static even for an ordinary wall hit.
 local old=visuals();local data=old.data(launch,nil)
 data.userData.suppressImpactVfx=nil;old.collide(data)
 assert(#old.spawns==1 and old.spawns[1].model=='fire-area.nif',
  'old empty-hitModel scenery fallback was not reproduced from installed SFP')
 assert(#old.audio==0,'muted inert carrier played stock impact audio')
 local fixed=visuals();fixed.collide(fixed.data(launch,nil))
 assert(fixed.totalVfx()==0 and #fixed.audio==0,'fixed wall collision retained stock magic VFX/audio')

 -- Cover each actual fallback source, rather than assuming empty hitModel is
 -- a suppression API: explicit mesh, area static and final bolt static.
 for _,variant in ipairs({'explicit','area','bolt'})do
  for _,suppressed in ipairs({false,true})do
   local f=visuals();local d=f.data(launch,nil)
   if variant=='explicit'then d.hitModel='explicit-hit.nif'
   elseif variant=='bolt'then d.areaVfxRecId=nil end
   d.userData.suppressImpactVfx=suppressed;f.collide(d)
   assert(f.totalVfx()==(suppressed and 0 or 1),'scenery fallback escaped suppression: '..variant)
  end
 end

 -- Actual SFP actor application has separate attached-static and derived-hit
 -- branches. Both must stay suppressed, including an explicit hit model.
 for _,variant in ipairs({'attached','derived','explicit'})do
  for _,suppressed in ipairs({false,true})do
   local f=visuals();local d=f.data(launch,f.target)
   if variant=='derived'then d.areaVfxRecId=nil;f.effects.carrier.hitStatic=''
   elseif variant=='explicit'then d.hitModel='explicit-hit.nif' end
   d.userData.suppressImpactVfx=suppressed;f.collide(d)
   assert(f.totalVfx()==(suppressed and 0 or 1),'actor stock VFX escaped suppression: '..variant)
   assert(#f.audio==0,'inert actor collision played magic audio')
  end
 end
end

-- Carrier suppression is separate from the actual native enchantment owner.
-- It must not silence a landed original fire/frost/shock Strike payload.
for _,effect in ipairs({'firedamage','frostdamage','shockdamage'})do
 local f=fixture('elemental',true)
 package.loaded['openmw.core'].magic.enchantments.records.elemental.effects[1].id=effect
 f.fire();assert(f.launches[1].data.userData.suppressImpactVfx==true)
 f.collide();f.resolve(true,10)
 assert(#f.magic==1 and f.magic[1].id=='selected dart'and f.magic[1].effects[1]==0,
  'inert carrier suppression removed genuine native Strike delivery')
 local played=0
 for _,event in ipairs(f.events)do
  if event.name=='RequiemBowEnchantPayload'then
   assert(event.data.visuals[1]==effect);played=played+1
  end
 end
 assert(played==1,'genuine elemental contact lost its independent visuals: '..effect)
end

-- Native audit boundary: OpenMW0.51 spellcasting.cpp:48 skips physical
-- projectile explosion VFX when area<=0. Pin the current reviewed roster's
-- zero-area premise; this is not execution of the native C++ implementation.
local reviewed=0
for _,profile in ipairs(require('scripts.Requiem.projectile_enchantments').profiles)do
 if profile.sourceWeaponType==11 then
  reviewed=reviewed+1
  for _,effect in ipairs(profile.effects)do assert(effect.area==0,'review nonzero-area thrown collision separately')end
 end
end
assert(reviewed==19,'reviewed thrown enchantment roster changed')
print('PASS: installed SFP empty-model wall regression; all stock carrier wall/actor VFX suppressed; actual launch flags and separate native fire/frost/shock Strike retained; current19 area0 premise')
