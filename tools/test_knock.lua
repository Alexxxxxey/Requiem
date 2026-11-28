-- Run from repository root with LuaJIT. Mocked regressions, not in-game tests.
local function source(path)
    local f=assert(io.open(path)); local s=f:read('*a'); f:close(); return s
end
-- Shared status rules can load during content registration, before the later
-- targeting/cost fixtures. Keep one interface table throughout the model.
local I={}
package.loaded['openmw.interfaces']=I
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local security=require('scripts.Requiem.security_rules')
local knock=require('scripts.Requiem.knock')
local unlocks=0
local types={
 Actor={objectIsInstance=function(o)return o.kind=='player' or o.kind=='actor' end},
 Door={objectIsInstance=function(o)return o.kind=='door'end},
 Container={objectIsInstance=function(o)return o.kind=='container'end},
 Player={objectIsInstance=function(o)return o.kind=='player'end},
 Lockable={isLocked=function(o)return o.locked end,getKeyRecord=function(o)return o.key end,
 getLockLevel=function(o)return o.level end,unlock=function(o)o.locked=false;unlocks=unlocks+1 end},
}
package.loaded['openmw.types']=types
local function target(level,key,kind)
 return {kind=kind or 'door',level=level,key=key and {id=key},recordId='test_lock',locked=true,
 trap='active_trap',owner='owner',faction='faction',stolen=true,crime=17,script='quest_script',
 isValid=function()return true end}
end
for i=1,3 do
 local id='requiem_alt_knock_'..i
 assert(catalog.get(id).rank==({'novice','adept','master'})[i])
 for _,empowered in ipairs({false,true}) do
  local ceiling=empowered and ({2,4,5})[i] or ({1,3,5})[i]
  for tier=1,5 do
   for _,kind in ipairs({'door','container'}) do
    local o=target(tier*20,nil,kind)
    local state=knock.apply(o,id,empowered)
    assert(state.tier==security.lockTier(o.level,o.recordId,'').tier)
    assert(state.maxTier==ceiling)
    assert(state.result==(tier<=ceiling and 'OPEN' or 'TOO_STRONG'))
    assert(o.locked==(tier>ceiling))
    assert(o.trap=='active_trap' and o.owner=='owner' and o.faction=='faction' and o.stolen and o.crime==17)
    assert(o.script=='quest_script') -- A script alone must NOT block Knock.
   end
  end
  local keyOnly=target(1,'KEY_NUNCIUS')
  assert(knock.apply(keyOnly,id,empowered).result=='KEY_ONLY' and keyOnly.locked)
 end
end
assert(profiles.empoweredDefinition(profiles.get('requiem_alt_knock_3'))==nil)
local special=balance.security.overhaul.specialLocks.keyOnlyRecordIds
special[#special+1]='test_lock'
local flagged=target(1)
assert(knock.apply(flagged,'requiem_alt_knock_3',false).result=='KEY_ONLY' and flagged.locked)
special[#special]=nil
assert(knock.apply(target(500),'requiem_alt_knock_3',false).result=='OPEN')
assert(knock.apply(target(50,'key_nuncius2'),'requiem_alt_knock_2',false).result=='OPEN')
local open=target(20);open.locked=false;local before=unlocks
assert(knock.apply(open,'requiem_alt_knock_1',false).result=='UNLOCKED' and unlocks==before)
assert(knock.apply(nil,'requiem_alt_knock_1',false).result=='INVALID_TARGET')
assert(knock.apply(target(1,nil,'npc'),'requiem_alt_knock_3',false).result=='INVALID_TARGET')
print('PASS: all tiers x normal/empowered x door/container; Key Only record/key; scripted ordinary locks; trap/ownership; unlocked/invalid; >100 is Master')

-- Actual LOAD registration, no native Open effect or empowered duplicate records.
local content={RANGE={Self=0,Target=2},magicEffects={records={open={}}},spells={TYPE={Spell=0},records={}}}
local src=source('scripts/Requiem/content.lua')
local chunk=assert(src:match('(local function alterationSpellBalance.-)\nlocal function registerConjurationStatusSpells'))
local env=setmetatable({balance=balance,content=content,LPreferred=function(x)return x end},{__index=_G})
local loader=assert(loadstring(chunk..'\nreturn registerCuratedAlterationSpell'));setfenv(loader,env);local register=loader()
for i=1,3 do
 local id='requiem_alt_knock_'..i;assert(register(catalog.get(id)))
 local rec=content.spells.records[id];rec.id=id
 assert(rec.cost==({40,120,300})[i] and #rec.effects==1 and rec.effects[1].id~='open')
 local fx=content.magicEffects.records[rec.effects[1].id]
 assert(fx.school=='alteration' and not fx.hasMagnitude and not fx.hasDuration and fx.onTarget)
 assert(not content.spells.records[id..'_empowered'])
end

-- Execute the actual controller branch: one payment, shared boost, no native cast.
local controller=source('scripts/Requiem/casting_controller_player.lua')
local branch=assert(controller:match('(local function executeProfiledRelease.-)\n    if executor == \'self%-buff%-direct\' then'))
local paid,committed,released,sounds,allowed=0,0,0,0,true
local ce=setmetatable({profiles=profiles,number=function(v,d)return tonumber(v) or d end,
 I={RequiemTargetedSpells={release=function()released=released+1 end}},
 commitDirectMagicCost=function(_,mult)paid=paid+mult;return allowed end,
 commitReservedMagicCost=function()committed=committed+1;return true end,
 playPreparedReleaseSound=function()sounds=sounds+1 end,setCastMode=function()end},{__index=_G})
loader=assert(loadstring(branch..'\nend\nreturn executeProfiledRelease'));setfenv(loader,ce);local release=loader()
local p=profiles.get('requiem_alt_knock_1')
assert(p.empowered.magickaMultiplier==profiles.get('requiem_conj_summon_scamp').empowered.magickaMultiplier)
assert(release('requiem_alt_knock_1',p,'test',true,p.empowered))
assert(paid==1.5 and released==1 and sounds==1)
assert(release('requiem_alt_knock_1',p,'test',false,nil,'reservation'))
assert(paid==1.5 and committed==1 and released==2)
allowed=false;assert(not release('requiem_alt_knock_1',p,'test',false));assert(released==2)

-- End-to-end mocked player aim -> global unlock -> result -> standard XP/noise.
local events,noise,xp,messages,rayCallbacks={},{},{},{},{}
I.RequiemSpellNoise={emitCast=function(id,emp)noise[#noise+1]={id,emp}end}
I.SkillProgression={SKILL_USE_TYPES={Spellcast_Success=0},skillUsed=function(id,options)
 assert(id=='alteration' and options.useType==0 and options.skillGain==nil);xp[#xp+1]=id end}
package.loaded['openmw.interfaces']=I
local player={kind='player',isValid=function()return true end,cell={isInSameSpace=function()return true end}}
local lastResult
player.sendEvent=function(_,event,data)assert(event=='RequiemTargetedSpellResult');lastResult=data end
package.loaded['openmw.self']={object=player}
package.loaded['openmw.core']={sendGlobalEvent=function(event,data)assert(event=='RequiemTargetedSpellCast');events[#events+1]=data end,
 l10n=function()return function(key)return key end end,magic={spells={records=content.spells.records},effects=content.magicEffects}}
local vec;vec=setmetatable({normalize=function(v)return v end},{__add=function()return vec end,__mul=function()return vec end})
package.loaded['openmw.util']={vector2=function()return {}end}
package.loaded['openmw.camera']={getPosition=function()return vec end,viewportToWorldVector=function()return vec end}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
package.loaded['openmw.nearby']={asyncCastRenderingRay=function(cb)rayCallbacks[#rayCallbacks+1]=cb end}
package.loaded['openmw.ui']={showMessage=function(m)messages[#messages+1]=m end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
-- Touch targeting does not inspect arm poses; the shared target owner still
-- imports the engine animation API. The real VFX fixture replaces this below.
package.loaded['openmw.animation']={}
local client=dofile('scripts/Requiem/targeted_spells_player.lua')
local impacts={}
content.magicEffects.records.open={hitStatic='open_hit',castStatic='open_cast',particle='open.dds'}
types.Static={record=function(id)return {model=id..'.nif'}end}
package.loaded['openmw.world']={vfx={spawn=function(model,pos,options)
 assert(model=='open_hit.nif' and pos==vec and options.loop==false and options.particleTextureOverride=='open.dds')
 impacts[#impacts+1]=pos
end}}
local server=dofile('scripts/Requiem/targeted_spells_global.lua')
local function cast(id,emp,o)
 client.interface.release(id,emp);rayCallbacks[#rayCallbacks]({hitObject=o,hitPos=o and vec})
 server.eventHandlers.RequiemTargetedSpellCast(events[#events])
 client.eventHandlers.RequiemTargetedSpellResult(lastResult)
 client.eventHandlers.RequiemTargetedSpellResult(lastResult)
end
cast('requiem_alt_knock_1',false,target(40));assert(#xp==0 and messages[#messages]=='KnockTooStrong')
cast('requiem_alt_knock_1',true,target(40));assert(#xp==1 and noise[#noise][2]==true)
cast('requiem_alt_knock_3',true,target(100));assert(#xp==2 and noise[#noise][2]==false)
cast('requiem_alt_knock_3',false,target(1,'key_nuncius'));assert(#xp==2)
assert(#noise==4 and #impacts==4)
local beforeMessages=#messages
cast('requiem_alt_knock_1',false,nil)
assert(#messages==beforeMessages+1 and messages[#messages]=='TargetedSpellInvalidTarget'
    and #xp==2 and #impacts==4,'Knock must retain its locked door/container hint')
client.interface.release('requiem_alt_knock_1',false);local prior=#events
client.engineHandlers.onLoad();rayCallbacks[#rayCallbacks]({hitObject=target(1)});assert(#events==prior)
print('PASS: custom records; actual controller branch payment; async aim/global effect; shared noise and success-only Alteration XP; duplicate reply/load safety')

-- Actual noise pipeline: suppress input double pulse, emit at release for both modes.
package.loaded['openmw.input']={ACTION={Use=1}}
types.Actor={STANCE={Spell=1},getStance=function()return 1 end,getSelectedSpell=function()return content.spells.records.requiem_alt_knock_1 end}
local noiseScript=dofile('scripts/Requiem/spell_noise_player.lua')
noiseScript.engineHandlers.onInputAction(1);assert(noiseScript.interface.getState().remaining==0)
noiseScript.interface.emitCast('requiem_alt_knock_1',true)
local state=noiseScript.interface.getState()
assert(state.remaining>0 and state.multiplier==balance.stealthPrototype.spellCastingNoise.loudnessMultiplier and state.empowered)
io.write('PASS: existing noise pulse, no double input noise\n')

-- Actual cost rules/API/transactions with neutral equipment and attributes.
local report=io.write
local mastered=false
I.RequiemPerks={hasMagicMastery=function(school,rank)
 assert(school=='alteration');return mastered end}
types.Actor.EQUIPMENT_SLOT={Helmet=1,Cuirass=2,Greaves=3,Boots=4,LeftPauldron=5,RightPauldron=6,LeftGauntlet=7,RightGauntlet=8}
local magicka={current=1000,base=1000,modifier=0}
types.Actor.stats={attributes={intelligence=function()return {modified=0}end},dynamic={magicka=function()return magicka end}}
types.Actor.getEquipment=function()return {}end
package.loaded['scripts.Requiem.derived_attributes']={intelligenceSpellCostMultiplier=function()return 1 end}
package.loaded['scripts.Requiem.armor_weight']={}
package.loaded['scripts.Requiem.pure_bonuses']={get=function()return {}end}
types.Armor={}
local rules=require('scripts.Requiem.magic_cost_rules')
local api=dofile('scripts/Requiem/magic_cost_api.lua').interface
local transaction=dofile('scripts/Requiem/magic_cost.lua').interface
for i=1,3 do
 local id='requiem_alt_knock_'..i
 mastered=false;local normal=rules.getCostBreakdown(id)
 assert(normal.baseCost==({40,120,300})[i] and normal.finalCost==normal.baseCost)
 assert(api.getRank(id)==({'novice','adept','master'})[i])
 mastered=true;local b=rules.getCostBreakdown(id)
 assert(b.masteryActive and b.masteryMultiplier==0.45 and math.abs(b.finalCostRaw-normal.baseCost*0.45)<1e-6)
 local boost=profiles.empoweredDefinition(profiles.get(id));local multiplier=boost and boost.magickaMultiplier or 1
 local before=magicka.current
 local ok=transaction.commitDirectCast(id,multiplier,'test')
 assert(ok and before-magicka.current==math.ceil(b.finalCost*multiplier-0.000001))
end
report('PASS: real cost rules/API/direct transaction; matching mastery x0.45; shared empowered x1.5 and existing rounding\n')
local oldMastery=I.RequiemPerks.hasMagicMastery
for _,id in ipairs({'requiem_conj_banish_daedra','requiem_conj_command_daedra'})do
 local base=id:find('banish') and balance.perks.conjuration.daedraControl.banishCost or balance.perks.conjuration.daedraControl.commandCost
 content.spells.records[id]={id=id,cost=base}
 assert(api.getRank(id)=='adept' and profiles.get(id).releaseExecutor=='targeted-direct')
 for _,perk in ipairs({'novice','adept','master'})do
  I.RequiemPerks.hasMagicMastery=function(school,rank)assert(school=='conjuration' and rank=='adept');return rank==perk end
  local b=rules.getCostBreakdown(id)
  assert(b.masteryActive==(perk=='adept'))
  assert(math.abs(b.finalCostRaw-base*(perk=='adept' and .45 or 1))<1e-6)
 end
end
I.RequiemPerks.hasMagicMastery=oldMastery
report('PASS: Daedra utilities Adept catalog/API; matching Conjuration mastery only; prepared targeted casting profiles\n')
for _,id in ipairs({'requiem_random_teleport','requiem_aimed_teleport','requiem_illusion_muffle','requiem_test_invisibility'})do
 content.spells.records[id]={id=id,cost=30}
 magicka.current=100
 local ok,token=transaction.reserveDirectCast(id,1,'test')
 assert(ok and magicka.current==70)
 assert(transaction.refundDirectReservation(token,'early-release') and magicka.current==100)
 ok,token=transaction.reserveDirectCast(id,1,'test')
 assert(ok and transaction.commitDirectReservation(token,id,'release') and magicka.current==70)
 magicka.current=29;assert(not transaction.reserveDirectCast(id,1,'test') and magicka.current==29)
end
magicka.current=1000
report('PASS: four unranked utilities use shared reservation/commit/refund at native base cost; insufficient Magicka rejects\n')



-- New selectors retain shared rank/cost metadata and no vanilla duration.
content.magicEffects.records.jump={};content.magicEffects.records.slowfall={}
for _,entry in ipairs({'requiem_alt_jump','requiem_alt_slowfall'})do
 assert(register(catalog.get(entry)))
 local rec=content.spells.records[entry];rec.id=entry
 assert(rec.cost==(entry=='requiem_alt_jump' and 30 or 0))
 assert(rec.effects[1].duration==0 and rec.effects[1].id~=entry)
end
-- New timed mobility payloads use ONE record each and custom IDs.
content.magicEffects.records.feather={};content.magicEffects.records.burden={}
for _,kind in ipairs({'feather','burden'})do
 local id='requiem_alt_'..kind
 assert(register(catalog.get(id)))
 local rec=content.spells.records[id];rec.id=id
 assert(#rec.effects==4 and rec.effects[1].id==id..'_mobility')
 assert(rec.effects[1].duration==balance.mobilityMagic[kind].duration)
 assert(rec.effects[3].duration==rec.effects[1].duration*1.5 and rec.effects[4].duration==rec.effects[2].duration*1.5)
 assert(rec.effects[3].magnitudeMin==rec.effects[1].magnitudeMin and rec.effects[4].magnitudeMin==rec.effects[2].magnitudeMin)
 assert(rec.effects[1].magnitudeMin==40 and rec.effects[2].magnitudeMin==60)
 assert(content.magicEffects.records[id..'_mobility'].harmful==(kind=='burden'))
end
-- LOAD setters consume Lua tables; getters return immutable engine userdata.
-- This catches the real startup abort caused by copying registered effects.
do
 local original=content.spells.records
 local written={}
 local readonly=newproxy(true)
 getmetatable(readonly).__index=function()return readonly end
 getmetatable(readonly).__newindex=function()error('read-only engine record')end
 content.spells.records=setmetatable({}, {
  __index=function()return readonly end,
  __newindex=function(_,id,record)written[id]=record end,
 })
 for _,id in ipairs({'requiem_alt_feather','requiem_alt_burden','requiem_alt_knock_1','requiem_alt_transmute_muscles'})do
  assert(register(catalog.get(id)))
  assert(written[id])
 end
 for _,kind in ipairs({'feather','burden'})do
  local rec=written['requiem_alt_'..kind]
  assert(#rec.effects==4)
  assert(rec.effects[3].duration==rec.effects[1].duration*1.5)
  assert(rec.effects[4].magnitudeMin==rec.effects[2].magnitudeMin)
 end
 assert(#written.requiem_alt_transmute_muscles.effects==12)
 for _,effect in ipairs(written.requiem_alt_transmute_muscles.effects)do
  assert(content.magicEffects.records[effect.id].school=='alteration')
 end
 content.spells.records=original
 report('PASS: LOAD read-only userdata getters; complete mobility payloads submitted before registration; following spell registration continues\n')
end
-- Projectile transport is a separate inert INTERNAL carrier, never a second
-- normal/empowered player spell and never native Feather/Burden payloads.
local carrier=content.spells.records.requiem_alt_burden_projectile
assert(carrier and carrier.cost==0 and #carrier.effects==1)
local visual=content.magicEffects.records[carrier.effects[1].id]
assert(carrier.effects[1].duration==0 and carrier.effects[1].magnitudeMin==0)
assert(not visual.harmful and visual.unreflectable and not visual.hasMagnitude)
assert(carrier.effects[1].id~='burden' and carrier.effects[1].id~='requiem_alt_burden_mobility')
assert(not content.spells.records.requiem_alt_feather_projectile)
-- Cumulative bootstrap keeps all implemented schools and earlier utility spells.
content.spells.records.requiem_alt_slowfall={id='requiem_alt_slowfall'}
content.spells.records.requiem_alt_jump={id='requiem_alt_jump'}
content.spells.records.requiem_alt_water_walking={id='requiem_alt_water_walking'}
content.spells.records.requiem_alt_water_breathing={id='requiem_alt_water_breathing'}
content.spells.records.requiem_alt_levitation={id='requiem_alt_levitation'}
for i=1,3 do content.spells.records['requiem_alt_mage_armor_'..i]={id='requiem_alt_mage_armor_'..i} end
content.spells.records.requiem_test_max_magicka={id='requiem_test_max_magicka'}
local catalog=require('scripts.Requiem.spell_catalog')
local expected={}
for _,meta in ipairs(catalog.implemented()) do
 content.spells.records[meta.id]={id=meta.id};expected[meta.id]=true
end
local starterExtras={}
for _,id in ipairs(balance.magic.alteration.testBootstrap.additionalSpellIds)do starterExtras[id]=true end
assert(expected.requiem_conj_banish_daedra and expected.requiem_conj_command_daedra)
assert(not starterExtras.requiem_conj_banish_daedra and not starterExtras.requiem_conj_command_daedra)
for _,id in ipairs(require('scripts.Requiem.balance_config').magic.alteration.testBootstrap.additionalSpellIds) do
 content.spells.records[id]={id=id};expected[id]=true
end
local granted,activeAdded={},nil
local alteration,mysticism={base=0},{base=0}
types.NPC={stats={skills={alteration=function()return alteration end,mysticism=function()return mysticism end}}}
types.Actor.spells=function()return {add=function(_,rec)granted[rec.id]=true end}end
types.Actor.activeSpells=function()return setmetatable({},{__index={add=function(_,opts)activeAdded=opts end}})end
magicka.modifier=1000;magicka.current=1
local bootstrap=dofile('scripts/Requiem/alteration_test_starter_player.lua')
assert(not bootstrap.interface.isActive())
bootstrap.eventHandlers.RequiemAlterationMageArmorTestSetup()
assert(mysticism.base==0 and next(granted)==nil,'Setup events cannot grant before developer console activation')
types.Player={isCharGenFinished=function()return true end}
local requested
local previousSend=package.loaded['openmw.core'].sendGlobalEvent
package.loaded['openmw.core'].sendGlobalEvent=function(name)requested=name end
local previousUi=package.loaded['openmw.ui']
package.loaded['openmw.ui']={printToConsole=function()end,CONSOLE_COLOR={Info=1}}
bootstrap.engineHandlers.onConsoleCommand('lua','requiemtest')
assert(requested=='RequiemDeveloperTestGrant' and bootstrap.interface.isActive())
package.loaded['openmw.core'].sendGlobalEvent=previousSend
package.loaded['openmw.ui']=previousUi
bootstrap.eventHandlers.RequiemAlterationMageArmorTestSetup()
assert(mysticism.base==100)
bootstrap.engineHandlers.onUpdate(1)
assert(alteration.base==100 and activeAdded.id=='requiem_test_max_magicka' and magicka.current==2000)
local count=0;for id in pairs(granted)do assert(expected[id]);count=count+1 end
for id in pairs(expected)do assert(granted[id],id)end
assert(not granted.requiem_alt_burden_projectile and not granted.requiem_conj_summon_dremora_lord)
report('Cumulative starter count: '..count)
report('PASS: all implemented catalog and utility starter spells, skill 100, test Magicka effect and refill\n')

local gateSource=assert(controller:match('(local function empoweredForReady.-)\nlocal function channelSpellProvider'))
local hasEmpowerment=false
loader=assert(loadstring(gateSource..'\nreturn empoweredForReady'))
setfenv(loader,setmetatable({profiles=profiles,hasPerk=function(id)
 assert(id=='requiem.alteration.empowered_casting');return hasEmpowerment end},{__index=_G}))
local gate=loader()
for i=1,3 do
 local profile=profiles.get('requiem_alt_knock_'..i)
 hasEmpowerment=false;assert(gate(profile)==false)
 hasEmpowerment=true;assert(gate(profile)==(i<3))
end
report('PASS: actual Ready empowerment gate; existing Alteration perk; Knock III always normal\n')

-- Same bound-weapon animation profile; explicit native Open presentation source.
local hands={}
package.loaded['openmw.animation']={removeVfx=function()end,addVfx=function(_,model,options)
 hands[#hands+1]={model=model,options=options}
end}
local castingVfx=dofile('scripts/Requiem/casting_vfx.lua')
for i=1,3 do
 local id='requiem_alt_knock_'..i
 assert(profiles.get(id).animationProfile==profiles.get('requiem_conj_bound_dagger').animationProfile)
 local ok,details=castingVfx.start(id)
 assert(ok and details.effectId=='open' and details.left and not details.right and details.cast)
 assert(details.particle=='open.dds' and details.castModel=='open_cast.nif')
end
assert(#hands==6)
report('PASS: Knock bound-weapon animation profile, Open hand/cast VFX and one-shot surface impacts including failed casts\n')

assert(math.abs(api.getChannelCost('requiem_alt_levitation',2)-.9)<1e-7)
assert(math.abs(api.getChannelCost('requiem_alt_levitation',10)-4.5)<1e-7)
report('PASS: actual concentration cost API uses matching Adept mastery without minimum charge/rounding\n')

assert(math.abs(api.getChannelCost('requiem_alt_water_breathing',3)-1.35)<1e-7)
report('PASS: actual Water Breathing upkeep uses Apprentice mastery: 3 * 0.45 = 1.35/s')

assert(math.abs(api.getChannelCost('requiem_alt_water_walking',1)-.45)<1e-7)
assert(math.abs(api.getChannelCost('requiem_alt_water_walking',5)-2.25)<1e-7)

assert(math.abs(api.getChannelCost('requiem_alt_slowfall',2)-.9)<1e-7)
-- Bootstrap mock records were inert placeholders; restore the actual cost record.
assert(register(catalog.get('requiem_alt_jump')))
content.spells.records.requiem_alt_jump.id='requiem_alt_jump'
local jumpCost=api.getCostBreakdown('requiem_alt_jump')
assert(jumpCost.baseCost==30 and jumpCost.masteryActive and math.abs(jumpCost.finalCostRaw-13.5)<1e-7)
types.Actor.getSelectedSpell=function()return content.spells.records.requiem_alt_jump end
noiseScript.engineHandlers.onLoad();noiseScript.engineHandlers.onInputAction(1)
assert(noiseScript.interface.getState().remaining==0)
noiseScript.interface.emitCast('requiem_alt_jump',true)
assert(noiseScript.interface.getState().spellId=='requiem_alt_jump')
report('PASS: Slowfall Novice cost0.9/s, Jump Apprentice cost13.5 before rounding, Jump input emits no duplicate noise')

-- Armor cost remains based on EAW even while mobility reads a different load.
local armor={weight=60}
types.Armor.objectIsInstance=function(item)return item==armor end
types.Actor.getEquipment=function()return {[2]=armor}end
package.loaded['scripts.Requiem.armor_weight'].getItemBreakdown=function()return {effectiveWeight=60,skillId='heavyarmor'}end
local activeMobility={}
types.Actor.activeSpells=function()return activeMobility end
-- Custom Burden's gameplay view now reads native MR/Weakness through the
-- common resolver. This neutral armor-cost fixture has neither effect.
types.Actor.activeEffects=function()return {getEffect=function(_,id)
 assert(id=='resistmagicka' or id=='weaknesstomagicka');return {magnitude=0}
end}end
local mobility=dofile('scripts/Requiem/mobility_load.lua')
local baseline=api.getCostBreakdown('requiem_alt_jump')
assert(baseline.armorEffectiveWeight==60)
for _,kind in ipairs({'feather','burden'})do
 local id='requiem_alt_'..kind
 activeMobility={{id=id,activeSpellId=1,effects={{id=id..'_mobility',magnitudeThisFrame=60,durationLeft=60}}}}
 assert(mobility.get(player,60).load~=60)
 local current=api.getCostBreakdown('requiem_alt_jump')
 assert(current.armorEffectiveWeight==60 and current.finalCost==baseline.finalCost and current.armorMultiplier==baseline.armorMultiplier)
end
report('\nPASS: actual magic-cost API keeps EAW60, same armor multiplier/final cost during Feather and Burden\n')
-- Feather takes the shared direct release path without an aim ray; result owns XP.
local xpBefore,noiseBefore,raysBefore=#xp,#noise,#rayCallbacks
client.interface.release('requiem_alt_feather',true)
local event=events[#events]
assert(event.spellId=='requiem_alt_feather' and event.target==player and event.empowered)
assert(#rayCallbacks==raysBefore and #noise==noiseBefore+1 and #xp==xpBefore)
client.eventHandlers.RequiemTargetedSpellResult({token=event.token,result='APPLIED'})
client.eventHandlers.RequiemTargetedSpellResult({token=event.token,result='APPLIED'})
assert(#xp==xpBefore+1)
report('PASS: Feather self-target direct release, one noise, confirmed-only XP and duplicate reply protection\n')
