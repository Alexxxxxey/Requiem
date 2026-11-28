-- Actual existing PLAYER stealth/casting owners with the final two pure effects.
-- Native rendering/AI/animation remain an in-game check.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(type(a)=='number'and math.abs(a-b)<1e-7,debug.traceback(tostring(a)..' ~= '..tostring(b)))end
local balance=require('scripts.Requiem.balance_config')
local defs=balance.pureBonuses.effects
local prefix=assert(read('tools/test_stealth_native_gate.lua'):match('^(.-)local player=dofile'))
local f=assert(loadstring(prefix..[[
local effects={}
local types=package.loaded['openmw.types']
types.Actor.activeEffects=function()return{getEffect=function(_,id)return{magnitude=effects[id]or 0}end}end
local player=dofile('scripts/Requiem/stealth_player.lua');interfaces.RequiemStealth=player.interface
player.engineHandlers.onInit()
return{player=player,effects=effects,self=package.loaded['openmw.self'],stat=stat,
    setMastery=function(value)mastered=value end,setArmor=function(value)heavy=value end}
]]))()
for _,sneaking in ipairs({false,true})do
 for _,mastered in ipairs({false,true})do
  for _,heavy in ipairs({false,true})do
   f.self.controls.sneak=sneaking;f.setMastery(mastered);f.setArmor(heavy)
   f.effects[defs.visualDetectionReduction.id]=nil
   f.player.engineHandlers.onUpdate(1);local ordinary=f.player.interface.getProfile()
   f.effects[defs.visualDetectionReduction.id]=25
   f.player.engineHandlers.onUpdate(1);local worn=f.player.interface.getProfile()
   near(worn.visualDetectionMultiplier,ordinary.visualDetectionMultiplier*.75)
   near(worn.visualDetectionReductionPercent,25);near(worn.itemVisualDetectionMultiplier,.75)
   for _,key in ipairs({'hearingDetectionMultiplier','emittedNoiseMultiplier','displayNoiseModifier','skillDetectionMultiplier',
       'stanceDetectionMultiplier','unperkedPenaltyMultiplier','nativeChameleonMagnitude','muffleMagicPercent','baseSkill','effectiveSkill'})do
    near(worn[key],ordinary[key])
   end
   assert(worn.sneakMastery==ordinary.sneakMastery and worn.skillScalingBlockedByHeavyArmor==ordinary.skillScalingBlockedByHeavyArmor)
   assert(not worn.invisibilityActive and not worn.nativeMagicalHidden)
   f.effects[defs.visualDetectionReduction.id]=-5
   near(f.player.interface.getProfile().visualDetectionMultiplier,ordinary.visualDetectionMultiplier)
   f.effects[defs.visualDetectionReduction.id]=nil
   near(f.player.interface.getProfile().visualDetectionMultiplier,ordinary.visualDetectionMultiplier)
  end
 end
end
f.effects[defs.visualDetectionReduction.id]=25
local before=f.player.interface.getProfile();local saved=f.player.engineHandlers.onSave()
f.player.engineHandlers.onLoad(saved)
near(f.player.interface.getProfile().visualDetectionMultiplier,before.visualDetectionMultiplier)
f.effects[defs.visualDetectionReduction.id]=nil
f.player.engineHandlers.onLoad(saved);near(f.player.interface.getProfile().itemVisualDetectionMultiplier,1)
report('PASS: actual stealth visual25 always multiplies notice0.75 across stance/mastery/heavyarmor; source skill/perk/armor/hearing/noise/hidden gates intact, removal and current-load recompute')

-- Reuse the existing complete PLAYER/controller/animation fixture. The shared
-- helper is also the NPC controller's preparation multiplier.
local fixtureSource=read('tools/test_illusion_sound_casting.lua')
local fixturePrefix=assert(fixtureSource:match('^(.-)\nlocal f=playerFixture%(%)'))
local make=assert(loadstring(fixturePrefix..'\nreturn playerFixture'))()
local current=make()
local penalty=0
local function installEffects()
 current.f.Actor.activeEffects=function()return{getEffect=function(_,id)
  if id=='sound'then return{magnitude=current.status.native}end
  if id=='silence'then return{magnitude=current.status.silence}end
  assert(id==defs.spellPreparationPenalty.id);return{magnitude=penalty}
 end}end
end
installEffects()
local status=current.e.castingStatus
for _,case in ipairs({{0,0,25,1.25},{50,100,25,2.25},{100,50,25,2.25},{50,25,25,1.75},{0,0,-5,1},{0,0,0/0,1},{0,0,math.huge,1}})do
 current.status.native,current.status.owned,penalty=case[1],case[2],case[3]
 near(status.castTimeMultiplier(current.f.self),case[4])
 near(status.castTimeMultiplier({type='npc'}),case[4])
 near(status.castTimeMultiplier(current.f.self,{kind='scroll'}),1)
 near(status.castTimeMultiplier(current.f.self,{kind='enchantedItem'}),1)
end
for _,mode in ipairs({'normal','quick','empowered'})do
 current=make();installEffects();current.choose('requiem_alt_knock_1',mode=='empowered')
 penalty=25;current.status.native=50;current.status.owned=25
 local dispatched=current.f.counters().dispatch
 current.begin(mode=='quick'and'quick'or'normal')
 local expected=balance.magicCasting.spells.requiem_alt_knock_1.prepareTime*1.75
 near(current.windup,expected)
 if mode=='quick'then near(current.e.pressPreparationSeconds,expected)
 else near(current.e.readyPreparationSeconds,expected)end
 -- Expiring the worn modifier after press cannot move the latched deadline.
 penalty=0;current.step(expected-.02);assert(not current.isReady(mode=='quick'and'quick'or'normal'))
 current.step(.05);assert(current.isReady(mode=='quick'and'quick'or'normal'))
 current.release(mode=='quick'and'quick'or'normal',60)
 assert(current.f.counters().dispatch==dispatched+1)
end
report('PASS: owned preparation25 adds to strongest Sound in actual shared Player/NPC helper; finite/negative/removal and item/scroll exemptions; actual Normal/Quick/Empowered controller windup/deadline snapshot and single release retained')
