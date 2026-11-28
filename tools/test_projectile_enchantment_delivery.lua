-- Existing ammo/poison GLOBAL+LOCAL owners and actual bow payer. The native
-- projectile ENCH boundary is explicit: OpenMW0.51 combat.cpp:259-272 applies
-- it before Lua onHit; spellcasting.cpp:267-305 exempts Ammo/Thrown from charge.
-- This models the boundary and does not execute C++ or establish gameplay.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local prefix=assert(read('tools/test_weapon_poison.lua'):match('^(.-)\n%-%- A normalization carrier'))
local run=assert(loadstring(prefix..'\n'..[=[
local balance=require('scripts.Requiem.balance_config')
local profiles=assert(balance.enchantingMvp.projectileEnchantments).profiles
assert(#profiles==56)
local byId={};for _,p in ipairs(profiles)do byId[p.recordId]=p end
core.magic.ENCHANTMENT_TYPE={CastOnUse=1,CastOnStrike=2,ConstantEffect=3}
core.magic.RANGE={Self=0,Touch=1,Target=2}
records.enchants={};core.magic.enchantments={records=records.enchants}
types.Actor.isDead=function(a)return actor(a).health.current<=0 end
local function install(id,kind)
 local p=assert(byId[id],id)
 assert(p.charge==0 and p.cost==0 and #p.effects==1 and p.effects[1].duration==1)
 local e=p.effects[1]
 records.enchants[p.enchantmentId]={id=p.enchantmentId,type=core.magic.ENCHANTMENT_TYPE.CastOnStrike,
  isAutocalc=false,charge=0,cost=0,effects={{id=e.id,range=1,area=0,duration=1,
   magnitudeMin=e.magnitude,magnitudeMax=e.magnitude}}}
 records.weapons[id]={id=id,type=kind,name=id,model=id..'.nif',enchant=p.enchantmentId,chopMin=1,chopMax=2}
 return p
end
local arrow=install('arrow of wasting flame',12)
local bolt=install('flame_bolt',13)
local dart=install('flamestar',11)
records.enchants.fixture_bow={id='fixture_bow',type=core.magic.ENCHANTMENT_TYPE.CastOnStrike,
 isAutocalc=false,cost=10,charge=100,effects={{id='shockdamage',range=1,area=0,duration=1,magnitudeMin=7,magnitudeMax=7}}}
records.weapons.bow.enchant='fixture_bow'
local ownedBow=require('scripts.Requiem.bow_enchantments_global')
I.RequiemEnchanting={releaseBowShot=ownedBow.release,hitBowShot=ownedBow.hit}
local bowApplications,nativeApplications=0,{}
local poisonAdd=getmetatable(target.spells).__index.add
getmetatable(target.spells).__index.add=function(self,opts)
 if records.weapons[opts.id]then
  assert(opts.item and opts.caster and opts.ignoreReflect
   and opts.ignoreResistances==false and opts.ignoreSpellAbsorption==false,
   'owned bow must retain one native MR/absorption boundary')
  assert(records.weapons[opts.id].enchant=='fixture_bow','ammo ENCH was replayed by bow owner')
  assert(#opts.effects==1 and opts.effects[1]==0)
  bowApplications=bowApplications+1
 else poisonAdd(self,opts)end
end
local function nativeImpact(id)
 -- A native physics projectile supplies this one engine application. None of
 -- the Lua relay/poison callbacks may repeat or strip that intrinsic ENCH.
 local rec=assert(records.weapons[id]);local en=assert(records.enchants[rec.enchant])
 assert(en.type==core.magic.ENCHANTMENT_TYPE.CastOnStrike and #en.effects==1
  and en.effects[1].range==1 and en.effects[1].area==0)
 nativeApplications[#nativeApplications+1]={id=id,enchant=rec.enchant}
end
local function savedReload()
 local state=global.engineHandlers.onSave()
 global=dofile('scripts/Requiem/weapon_poison_global.lua')
 global.engineHandlers.onLoad(state);drain()
end
local function launch(kind,ammoId,coated)
 local a=newActor('Player');local weapon=equip(a,kind)
 weapon.data.enchantmentCharge=100
 a.eq[1]=give(a,ammoId,5)
 if coated then
  local b=bottle(a);use(a,b);assert(b.count==0)
 else settle()end
 weapon=a.eq[0]
 -- Coating an enchanted bow first retires its old exact-bow reservation.
 -- Wait for the replacement's actual native equip/Ack, not a fixed frame.
 for _=1,20 do
  local r=global.engineHandlers.onSave().reservations[a.id]
  if r and r.paid and a.eq[1] and a.eq[1].recordId==r.ammoId then break end
  tick()
 end
 local carrier=assert(a.eq[1]);local generated=assert(records.weapons[carrier.recordId])
 assert(carrier.recordId~=ammoId and generated.enchant==records.weapons[ammoId].enchant,
  'ammo carrier lost/replaced the intrinsic private ENCH: '..kind..' '..carrier.recordId
   ..' '..tostring(generated.enchant)..' expected '..tostring(records.weapons[ammoId].enchant))
 assert(storageTables.RequiemWeaponPoisonCache.origins[carrier.recordId:lower()]==ammoId)
 assert(generated.type==records.weapons[ammoId].type and generated.model==records.weapons[ammoId].model)
 local coat=cache.entry(weapon);assert(not coated or coat and coat.charges==1)
 local beforeBow,beforePoison=bowApplications,#target.spells.added
 local nativeId=carrier.recordId;carrier:remove(1)
 a.text(kind,kind..': shoot release');drain();a.eq[0]=nil
 tick();settle()
 assert(not coated or not cache.entry(weapon),'one release did not consume its one poison charge')
 assert(weapon.data.enchantmentCharge==(kind=='bow' and 90 or 100))
 nativeImpact(nativeId)
 savedReload()
 hit(a,target,weapon,'ranged',nativeId)
 assert(bowApplications==beforeBow+(kind=='bow' and 1 or 0))
 assert(#target.spells.added==beforePoison+(coated and 1 or 0))
 local applications=#nativeApplications
 hit(a,target,weapon,'ranged',nativeId);savedReload();hit(a,target,weapon,'ranged',nativeId)
 assert(#nativeApplications==applications and bowApplications==beforeBow+(kind=='bow' and 1 or 0)
  and #target.spells.added==beforePoison+(coated and 1 or 0),'one flight relay replayed an effect')
 assert(weapon.data.enchantmentCharge==(kind=='bow' and 90 or 100))
end
launch('bow',arrow.recordId,true)
launch('bow',arrow.recordId,false)
launch('crossbow',bolt.recordId,true)
-- Uncoated crossbow ammunition and thrown weapons remain native, without a
-- bow receipt/ammo replacement or implicit poison. Consumption owns their use.
for _,p in ipairs({bolt,dart})do
 local kind=p==bolt and 'crossbow' or p.recordId
 local a=newActor('NPC');local weapon=equip(a,kind)
 local ammo=p==bolt and give(a,p.recordId,1) or weapon
 local beforeBow,beforePoison=bowApplications,#target.spells.added
 nativeImpact(p.recordId);ammo:remove(1)
 hit(a,target,weapon,'ranged',p.recordId)
 assert(bowApplications==beforeBow and #target.spells.added==beforePoison)
 assert(not global.engineHandlers.onSave().reservations[a.id])
end
assert(not rules.canCoatType(11,types.Weapon.TYPE),'thrown projectile gained launcher poison coating')
assert(#nativeApplications==5)
print('PASS projectile delivery: actual generated arrow/bolt ENCH preservation, bow receipt+native ammo+coating separation, one debit/poison charge, current-flight save and consumed receipt; native-only bolt/thrown boundary, no Lua ammo replay; C++ gameplay UNTESTED')
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}));run()

-- Existing actual Ward/Mirror owner must ignore every native contact ENCH,
-- while a genuine CastOnUse magical projectile still spends WardPower.
for name in pairs(package.loaded)do
 if name:match('^scripts%.Requiem%.') and name~='scripts.Requiem.balance_config'then package.loaded[name]=nil end
end
local bowSetup=assert(read('tools/test_bow_enchantments.lua'):match('^(.-)\nlocal a=attack%(%)'))
local wardTest=assert(loadstring(bowSetup..'\n'..[=[
local group=assert(balance.enchantingMvp.projectileEnchantments)
for _,p in ipairs(group.profiles)do
 enchantments[p.enchantmentId]={id=p.enchantmentId,type=core.magic.ENCHANTMENT_TYPE.CastOnStrike,
  effects={effect(p.effects[1].id,1,p.effects[1].magnitude)}}
end
balance.reflectChannel.visuals.firstPersonAura=false
balance.reflectChannel.testBootstrap.autoIncomingProjectile=false
local ward=dofile('scripts/Requiem/reflect_channel_global.lua')
types.Actor.stats={dynamic={health=function()return {current=1000}end}}
package.loaded['openmw.util'].vector3=function(x,y,z)return {x=x,y=y,z=z}end
local returns=0;I.MagExp={launchSpell=function()returns=returns+1;return {id='returned:'..returns}end}
local function current()
 for n=#queue,1,-1 do if queue[n].name=='RequiemWardPowerHudState'then return queue[n].data.current end end
 error('missing actual Ward state')
end
for _,provider in ipairs({'ward','reflect'})do
 queue={};ward.eventHandlers.RequiemReflectChannelState({active=false,player=victim})
 ward.eventHandlers.RequiemReflectChannelState({active=true,player=victim,provider=provider,
  snapshot={maxPower=100,refundFraction=0}})
 ward.engineHandlers.onUpdate(10)
 local power=current();local before=returns
 for _,p in ipairs(group.profiles)do
  ward.eventHandlers.MagExp_OnMagicHit({actor=victim,attacker=shooter,spellId=p.enchantmentId,hitPos=victim.position})
  assert(current()==power and returns==before,'projectile contact entered Ward/Mirror: '..p.recordId)
 end
 enchantments.fixture_magic_bolt={id='fixture_magic_bolt',type=core.magic.ENCHANTMENT_TYPE.CastOnUse,
  effects={effect('firedamage',2,15)}}
 ward.eventHandlers.MagExp_OnMagicHit({actor=victim,attacker=shooter,spellId='fixture_magic_bolt',
  projectile={id='incoming:'..provider},hitPos=victim.position})
 near(current(),power-15);assert(returns==before+(provider=='reflect' and 1 or 0))
end
print('PASS all projectile private ENCH contact Ward/Mirror bypass through actual SFP handler; real magical-projectile protection retained')
]=]))
wardTest()
