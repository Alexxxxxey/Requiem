local streamStarts,streamUpdates,streamStops=0,0,0
local streamEmpowered
package.loaded['scripts.Requiem.stream_channel']={reset=function()end,
 start=function(_,empowered)streamStarts=streamStarts+1;streamEmpowered=empowered;return true end,
 update=function()streamUpdates=streamUpdates+1 end,
 stop=function()streamStops=streamStops+1 end,save=function()end,hit=function()end}
local report=print
local balance=require('scripts.Requiem.balance_config')
local current,selected,dead=100,nil,false
local effects,noise={},0
local Actor={STANCE={Spell=1},canMove=function()return true end,isDead=function()return dead end,
 getStance=function()return 1 end,getSelectedSpell=function()return {id=selected} end,
 activeEffects=function()return {getEffect=function(_,id)return {magnitude=effects[id] or 0}end,
 modify=function(_,amount,id)effects[id]=(effects[id] or 0)+amount end}end,
 stats={dynamic={magicka=function()return setmetatable({},{__index=function()return current end,__newindex=function(_,_,v)current=v end})end}}}
package.loaded['openmw.types']={Actor=Actor}
package.loaded['openmw.self']={}
package.loaded['openmw.camera']={}
package.loaded['openmw.nearby']={}
package.loaded['openmw.util']={}
package.loaded['openmw.core']={isWorldPaused=function()return false end,l10n=function()return function(k)return k end end}
package.loaded['openmw.ui']={showMessage=function()end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
package.loaded['scripts.Requiem.casting_vfx']={update=function()end,release=function()end,start=function()end,stop=function()end,maintainHands=function()end}
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function(_,rate)return rate*.45 end}
local animation=false
local animationMode,occupied
Actor.EQUIPMENT_SLOT={CarriedLeft=0,CarriedRight=1}
Actor.getEquipment=function()return occupied end
package.loaded['openmw.interfaces']={RequiemChannelAnimation={start=function(_,_,_,mode)animationMode=mode;animation=true;return true end,
 stop=function()animation=false end,isActive=function()return animation end},RequiemSpellNoise={emitCast=function()noise=noise+1 end},
 RequiemCastingController={channelStopped=function()end}}
local script=dofile('scripts/Requiem/detect_channel_player.lua');local api=script.interface
for _,d in pairs(balance.detection.spells)do
 selected=d.spellId
 for _,fps in ipairs({30,60,144})do
  current=100;local before=noise
  assert(api.setExternalActive(true,'channel-prepared',selected))
  for i=1,fps do script.engineHandlers.onUpdate(1/fps)end
  assert(math.abs(current-(100-d.upkeep*.45))<1e-6 and noise==before+1)
  api.setExternalActive(false,'release');assert(effects[d.channelEffectId]==0 and not animation)
 end
 current=.0011;assert(api.setExternalActive(true,'channel-prepared',selected));script.engineHandlers.onUpdate(1)
 assert(not api.isActive() and effects[d.channelEffectId]==0)
 current=100;assert(api.setExternalActive(true,'channel-prepared',selected))
 -- Dedicated custom modifiers are cleared after reload without touching passive effects.
 effects[d.effectId]=50;script.engineHandlers.onLoad({});assert(effects[d.channelEffectId]==0 and effects[d.effectId]==50)
end
report('PASS: seven actual providers, fractional modified upkeep at30/60/144FPS, one noise/start, release/zero/reload cleanup, passive-source preservation')
local I=package.loaded['openmw.interfaces']
for _,id in ipairs({'requiem_fireshock','requiem_iceshock','requiem_lightning_ray'}) do
 selected=id
 for _,fps in ipairs({30,60,144}) do
  current=100;local before=noise;local updates=streamUpdates
  assert(api.setExternalActive(true,'channel-prepared',id))
  for _=1,fps do script.engineHandlers.onUpdate(1/fps) end
  assert(math.abs(current-91)<1e-6 and noise==before+1)
  assert(streamUpdates-updates==fps)
  api.setExternalActive(false,'release')
  assert(not api.isActive() and not animation)
 end
end
I.RequiemActorPerks={isActive=function()return true end}
selected='requiem_lightning_ray';current=100
assert(api.setExternalActive(true,'channel-prepared',selected,{empowered=true}))
for _=1,60 do script.engineHandlers.onUpdate(1/60) end
assert(math.abs(current-82)<1e-6,'empowered Expert upkeep must double before common modifiers')
api.setExternalActive(false,'release')
assert(streamStarts==10 and streamStops==10)
current=.0011
assert(api.setExternalActive(true,'channel-prepared',selected))
script.engineHandlers.onUpdate(1)
assert(not api.isActive() and not animation and current==0)
report('PASS: Expert channel 20/40 base upkeep via shared cost modifiers at 30/60/144 FPS; one noise, release and zero-Magicka cleanup')

local absorb=balance.mysticismAbsorbMagicka
selected=absorb.spellId
local preview=api.getPreview(selected)
assert(preview.empoweredMechanicsKey=='AbsorbMagickaEmpoweredMechanics')
assert(preview.resourceDps==40 and preview.empoweredResourceDps==80 and preview.empoweredDps==0)
assert(math.abs(preview.empoweredUpkeep-9)<1e-6)
local staffPreview=api.getPreview(absorb.staffSpellId)
assert(staffPreview.resourceDps==150 and not staffPreview.empoweredResourceDps and not staffPreview.empoweredDps)
for _,case in ipairs({
 {perk=false,request=true,expected=false},
 {perk='requiem.destruction.empowered_casting',request=true,expected=false},
 {perk='requiem.mysticism.empowered_casting',request=false,expected=false},
 {perk='requiem.mysticism.empowered_casting',request=true,expected=true},
})do
 I.RequiemActorPerks={isActive=function(id)return id==case.perk end}
 for _,fps in ipairs({30,60,144})do
  current=100
  assert(api.setExternalActive(true,'channel-prepared',selected,{empowered=case.request}))
  assert(streamEmpowered==case.expected,'Absorb empowerment must use its Mysticism perk and explicit mode')
  for _=1,fps do script.engineHandlers.onUpdate(1/fps)end
  local expectedCost=absorb.upkeepPerSecond*.45*(case.expected and balance.destructionStreams.empoweredUpkeepMultiplier or 1)
  assert(math.abs(current-(100-expectedCost))<1e-6)
  api.setExternalActive(false,'release')
  assert(not api.isActive() and not animation and effects[balance.magicCasting.spells[selected].channel.effectId]==0)
 end
end
current=100
assert(api.setExternalActive(true,'channel-prepared',selected,{empowered=true}) and streamEmpowered)
script.engineHandlers.onLoad(script.engineHandlers.onSave())
assert(not api.isActive() and not animation and effects[balance.magicCasting.spells[selected].channel.effectId]==0)
current=.0011
assert(api.setExternalActive(true,'channel-prepared',selected,{empowered=true}))
script.engineHandlers.onUpdate(1)
assert(not api.isActive() and not animation and current==0)
report('PASS: Absorb Mysticism-only empowerment, ordinary Quick mode, 40/80 preview, double modified upkeep at 30/60/144 FPS, release/exhaustion/load cleanup; Magnus stays normal')
selected='requiem_lightning_storm';current=100;occupied={}
assert(not api.setExternalActive(true,'channel-prepared',selected),'Storm accepted an occupied hand')
occupied=nil
assert(api.setExternalActive(true,'channel-prepared',selected))
assert(animationMode=='channelPrepared' and not streamEmpowered,'Storm confused its two-hand visual with empowered gameplay')
script.engineHandlers.onUpdate(1)
assert(math.abs(current-77.5)<1e-6,'Storm upkeep changed')
occupied={};script.engineHandlers.onUpdate(.1)
assert(not api.isActive() and not animation,'Storm retained its channel after an equipment change')
occupied=nil
report('PASS Lightning Storm provider: free hands, prepared-pose adoption, normal gameplay upkeep and equipment-interrupt cleanup')
