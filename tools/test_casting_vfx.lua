-- Actual presentation owner; clocks/vectors/render API mocked, no gameplay.
local self={};local selected,group;local live,calls={},{}
local effect={particle='fire.dds',castStatic='cast'}
package.loaded['openmw.self']=self;package.loaded['openmw.interfaces']={}
package.loaded['openmw.core']={sendGlobalEvent=function()error('casting glow must not respawn in world space')end,
 magic={spells={records={probe={effects={{id='fire'}}},other={effects={{id='ice'}}}}},
 effects={records={fire=effect,ice={particle='ice.dds'}}}}}
package.loaded['openmw.types']={Actor={getSelectedSpell=function()return selected end},Static={record=function(id)return {model=id..'.nif'}end}}
package.loaded['openmw.animation']={BONE_GROUP={LeftArm=3,RightArm=4},getActiveGroup=function()return group end,
 addVfx=function(actor,model,options)
  assert(actor==self);if live[options.vfxId]then return end
  live[options.vfxId]={model=model,options=options};calls[#calls+1]=options
 end,removeVfx=function(actor,id)assert(actor==self);live[id]=nil end}
local vfx=require('scripts.Requiem.casting_vfx')
local leftId,rightId='requiem_casting_vfx_left','requiem_casting_vfx_right'
selected={id='requiem_incinerate'}
assert(vfx.filterReadyMagicTextKey('spellcast','equip start')==false)
assert(vfx.filterReadyMagicTextKey('spellcast','target start')==nil)
selected={id='vanilla-spell'};assert(vfx.filterReadyMagicTextKey('spellcast','equip start')==nil)
vfx.update(0,'probe');assert(live[leftId]and live[rightId]and not vfx.isActive())
local left,right,count=live[leftId],live[rightId],#calls
for _=1,100 do vfx.update(.01,'probe')end
assert(#calls==count and live[leftId]==left and live[rightId]==right,'idle restarted emitters')
vfx.update(0,'other');assert(live[leftId].options.particleTextureOverride=='ice.dds'and live[rightId].options.particleTextureOverride=='ice.dds')
vfx.update(0);assert(not next(live),'stance exit left idle glow')
for _,row in ipairs({{'preparedNormal',nil,true},{'preparedNormal',{animationHand='right'},false}})do
 vfx.update(0,'probe');left,right=live[leftId],live[rightId]
 local ok,detail=vfx.start('probe',row[1],{preparing=true,profile=row[2]})
 assert(ok and vfx.isActive()and not detail.cast)
 assert((live[leftId]~=nil)==row[3]and(live[rightId]~=nil)~=row[3])
 assert((row[3]and live[leftId]==left)or(not row[3]and live[rightId]==right),'idle/cast glow restarted')
 for _=1,100 do vfx.update(.01);vfx.maintainHands()end
 assert(not live.requiem_casting_vfx_release)
 assert(vfx.release('probe'));local burst=live.requiem_casting_vfx_release
 assert(burst and not burst.options.loop)
 vfx.stop('release');assert(live.requiem_casting_vfx_release==burst and not live[leftId]and not live[rightId])
end
vfx.update(0,'probe')
assert(vfx.start('probe','preparedEmpowered',{preparing=true}))
local centerId='requiem_casting_vfx_center'
local center=assert(live[centerId]);local created=#calls
assert(not live[leftId]and not live[rightId],'duplicate empowered hand glow')
assert(center.options.boneName=='Bip01 L Requiem Cast'and center.model=='meshes/requiem/casting_center_glow.nif')
for _=1,600 do vfx.update(.01);vfx.maintainHands()end
assert(live[centerId]==center and #calls==created,'held center emitter was restarted')
-- A separate provider cache adopts exactly the same native VFX instance.
package.loaded['scripts.Requiem.casting_vfx']=nil
local channel=require('scripts.Requiem.casting_vfx');group='requiemcast_hold_aimedchannelboth'
channel.maintainHands('probe')
assert(live[centerId]==center and #calls==created,'provider recreated the center emitter')
-- External broad clear restores one center, without replaying a body burst.
live={foreign={}};channel.maintainHands()
assert(live[centerId]and #calls==created+1 and live.foreign)
live.foreign={};channel.stop('channel-ended');assert(live.foreign and not live[centerId])
vfx.stop('cleanup');live={}
assert(not vfx.start('missing','preparedNormal',{preparing=true})and not vfx.isActive()and not next(live))
-- Real profiles suppress the school body burst at both entry points, while
-- retaining hand/center particles and the existing channel handoff.
local balance=require('scripts.Requiem.balance_config')
do
 local spell='requiem_conj_bound_heavy_bow'
 package.loaded['openmw.core'].magic.spells.records[spell]={effects={{id='boundlongbow'}}}
 package.loaded['openmw.core'].magic.effects.records.boundlongbow={particle='bound.dds'}
 assert(vfx.start(spell,'preparedNormal',{preparing=true,profile=balance.magicCasting.spells[spell]}))
 assert(live[leftId] and live[leftId].options.boneName=='Bip01 L Hand' and not live[rightId])
 vfx.stop('release')
end
local native=package.loaded['openmw.core'].magic.effects.records
native.firedamage=effect;native.frostshield=effect;native.shockdamage=effect
native.absorbmagicka=effect
local channels=0
for id,def in pairs(balance.destructionStreams.spells)do
 if (def.school or 'destruction')=='destruction' then
  channels=channels+1
  for _,mode in ipairs({'channel','channelEmpowered'})do
   live={};group=nil
   assert(vfx.start(id,mode,{preparing=true}))
   assert(not vfx.release(id) and not live.requiem_casting_vfx_release)
   local emitterId=mode=='channel' and balance.magicCasting.spells[id].animationHand~='both' and leftId or centerId
   local emitter=assert(live[emitterId])
   vfx.maintainHands(id)
   assert(live[emitterId]==emitter,'channel replaced its hand particles')
   vfx.stop('channel-ended');assert(not next(live))
   local ok,detail=vfx.start(id,mode)
   assert(ok and not detail.cast and not live.requiem_casting_vfx_release,'unprepared start bypassed burst policy')
   vfx.stop('direct-ended');assert(not next(live))
  end
 end
end
assert(channels==8)
for _,id in ipairs({'requiem_firebolt','requiem_absorb_magicka'})do
 live={};assert(vfx.start(id,'preparedNormal',{preparing=true}))
 assert(vfx.release(id) and live.requiem_casting_vfx_release,'unrelated cast lost its release burst')
 vfx.stop('control-ended');live={}
end
print('PASS: eight Destruction channels omit body bursts at release/direct start, retain persistent hand/center particles and clean up; Firebolt/Absorb keep their bursts')
-- FP uses a separate alpha-safe core; keep original particles alive in both views.
local fp=true;local isPlayer=true
package.loaded['openmw.types'].Player={objectIsInstance=function()return isPlayer end}
package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function()return fp and 1 or 3 end}
effect.particle='VFX_FIREALPHA00A.TGA';group=nil
package.loaded['scripts.Requiem.casting_vfx']=nil
local player=require('scripts.Requiem.casting_vfx')
player.update(0,'probe')
local leftCore=assert(live[leftId..'_core']);local rightCore=assert(live[rightId..'_core'])
assert(leftCore.model=='meshes/requiem/casting_palm_core.nif')
assert(leftCore.options.particleTextureOverride=='textures/requiem/casting/vfx_firealpha00a.dds')
assert(leftCore.options.boneName=='Bip01 L Hand'and rightCore.options.boneName=='Bip01 R Hand')
assert(player.start('probe','preparedEmpowered',{preparing=true}))
local held=assert(live[centerId]);local core=assert(live[centerId..'_core']);local created=#calls
assert(core.model=='meshes/requiem/casting_center_core.nif'and core.options.boneName=='Bip01 L Requiem Cast')
assert(not live[leftId..'_core']and not live[rightId..'_core'])
for _=1,600 do player.update(.01)end
assert(#calls==created and live[centerId]==held and live[centerId..'_core']==core,'foreground restarted during hold')
fp=false;player.update(.01)
assert(live[centerId]==held and not live[centerId..'_core'],'TP changed native particles or kept FP core')
fp=true;player.update(.01);assert(live[centerId..'_core'])
player.stop('cancel');assert(not next(live),'cancel left a foreground core')
player.start('probe','preparedNormal',{preparing=true,profile={animationHand='right'}})
assert(live[rightId..'_core']and not live[leftId..'_core']);player.stop('right-cancel')
effect.particle='custom-unknown.dds';player.update(0,'probe')
assert(live[leftId]and live[rightId]and not live[leftId..'_core'],'unknown texture replaced native presentation')
player.stop('unknown-cleanup')
isPlayer=false;effect.particle='vfx_firealpha00A.tga'
package.loaded['openmw.camera']=nil
package.preload['openmw.camera']=function()error('NPC imported Player camera')end
player.start('probe','preparedEmpowered',{preparing=true});player.update(.01)
assert(live[centerId]and not live[centerId..'_core']);player.stop('npc-cleanup')
print('PASS FP foreground: dual idle, both/right hands, alpha-safe colour,600-tick persistence, camera transitions, cancel, unknown textures and NPC isolation')
print('PASS: dual readied glows, texture/stance changes, selected hand, one persistent bone-attached empowered emitter, long READY, cross-context same-emitter channel adoption, release/cancel and foreign VFX')
