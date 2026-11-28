-- Actual weapon input/timeline, GLOBAL charge owner and common native-effect
-- channel provider. Engine APIs are modeled; native gameplay remains UNTESTED.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_staff_healing.lua'):match('^(.-)\n%-%- Early release'))
fixture=fixture:gsub('local profile=cfg.healing','local profile=cfg.waterSpear',1)
fixture=fixture:gsub("recordId='healing%-staff'",'recordId=profile.recordId',1)
assert(loadstring('local report=print\n'..fixture..'\n'..[=[
local core=require('openmw.core')
local types=require('openmw.types')
local Actor=types.Actor
assert(profile.recordId=='water spear' and profile.enchantmentId=='requiem_water_spear_en'
 and profile.kind=='channel' and profile.targetSelf and profile.prefetchPayment
 and profile.spellId=='requiem_alt_water_breathing'
 and profile.channelProvider==profile.spellId and profile.channelInterface=='RequiemDetectChannel')
assert(profile.maxCharge==300 and profile.chargeCost==1 and profile.tickSeconds==.5
 and profile.chargePerSecond==2 and profile.markerTemplate=='waterbreathing')
self.id='player';self.type=types.Player;self.position={z=-100}
self.cell.hasWater=true;self.cell.waterLevel=0
magicka=0
staff.id='water-spear';staff.count=1;staff.parentContainer=self
types.Player.objectIsInstance=function(a)return a==self end
Actor.objectIsInstance=function(a)return a==self end
Actor.getSelectedSpell=function()error('item channel queried selected spell')end
Actor.stats={dynamic={magicka=function()error('item channel accessed Magicka')end}}
types.Weapon.TYPE={SpearTwoWide=6,BluntTwoWide=5}
types.Weapon.record=function(item)return {id=item.recordId,type=6,enchant=profile.enchantmentId}end
local origins,originObjectReads,originStringReads={},0,0
package.loaded['scripts.Requiem.smithing_upgrade_cache']={originalRecordId=function(value)
 local id
 if type(value)=='string' then originStringReads=originStringReads+1;id=value
 else originObjectReads=originObjectReads+1;id=value and value.recordId end
 return origins[id]
end}
local nativeData=setmetatable({}, {__index=function()return charge end,
 __newindex=function(_,key,value)assert(key=='enchantmentCharge');charge=value end})
types.Item={itemData=function(item)assert(item==staff);return nativeData end}
core.magic={RANGE={Self=0},ENCHANTMENT_TYPE={CastOnUse=2,CastOnStrike=1},
 spells={records={[profile.spellId]={id=profile.spellId,effects={{id='waterbreathing'}}}}},
 enchantments={records={[profile.enchantmentId]={cost=1,charge=300,type=2}}}}
local baseEffects={waterbreathing=9,waterwalking=7,levitate=5}
local magnitude={waterbreathing=9,waterwalking=7,levitate=5}
local modifications={}
Actor.activeEffects=function()return {
 getEffect=function(_,id)return {magnitude=magnitude[id] or 0}end,
 modify=function(_,amount,id)
  magnitude[id]=(magnitude[id] or 0)+amount
  modifications[#modifications+1]={id=id,amount=amount}
 end}end
package.loaded['openmw.input'].ACTION={Use=1,Activate=2}
package.loaded['openmw.world']={}
package.loaded['openmw.camera']={}
package.loaded['openmw.nearby']={}
package.loaded['openmw.util']={}
package.loaded['scripts.Requiem.staff_charge']=nil
package.loaded['scripts.Requiem.enchanting_rules']=nil
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function()
 error('item channel calculated spell Magicka cost')end}
package.loaded['scripts.Requiem.casting_vfx']={release=function()end,start=function()error('item replaced weapon pose')end,
 maintainHands=function()error('item replaced weapon pose')end,stop=function()end}
package.loaded['scripts.Requiem.stream_channel']={reset=function()end,start=function()
 error('native water effect entered a projectile stream')end,
 update=function()end,stop=function()end,save=function()end,hit=function()end}
I.RequiemSpellNoise=nil
I.SkillProgression={skillUsed=function()xp=xp+1 end}
script=dofile('scripts/Requiem/staff_test_player.lua');h=script.engineHandlers
script.eventHandlers.RequiemStaffTestRecord({records={}})
I.RequiemStaffCasting=script.interface
local provider=dofile('scripts/Requiem/detect_channel_player.lua')
I.RequiemDetectChannel=provider.interface
local acceptedSource
local external=provider.interface.setExternalActive
provider.interface.setExternalActive=function(enabled,reason,id,options)
 local result=external(enabled,reason,id,options)
 if enabled and result then
  local source=assert(options.castSource)
  acceptedSource={kind=source.kind,token=source.token,recordId=source.recordId}
 end
 return result
end
local chargeOwner=dofile('scripts/Requiem/staff_test_global.lua')
function self:sendEvent(name,data)script.eventHandlers[name](data)end
local send=core.sendGlobalEvent
core.sendGlobalEvent=function(name,data)
 send(name,data)
 if name=='RequiemStaffTestCancel' or name=='RequiemStaffTestFinalize' then
  chargeOwner.eventHandlers[name](data)
 end
end
local delay=false
advance=function(seconds)
 for _=1,math.floor(seconds/.01+.5)do
  now=now+.01
  if not delay then
   local ready=queue;queue={}
   for _,data in ipairs(ready)do chargeOwner.eventHandlers.RequiemStaffTestPay(data)end
  end
  if group then animTime=math.min(keys.stop,animTime+speed*.01)end
  provider.engineHandlers.onUpdate(.01);h.onUpdate(.01);frame()
 end
end
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function baseline()
 assert(not provider.interface.isActive())
 for id,value in pairs(baseEffects)do near(magnitude[id],value)end
 assert(magicka==0 and xp==0)
end
local function active()
 assert(provider.interface.isActive() and provider.interface.getProvider()==profile.spellId)
 near(magnitude.waterbreathing,baseEffects.waterbreathing+1)
 near(magnitude.waterwalking,baseEffects.waterwalking);near(magnitude.levitate,baseEffects.levitate)
 assert(magicka==0 and xp==0)
end
-- Free preparation and cancellation; READY transitions into a held channel,
-- preserving the exact weapon pose instead of releasing a normal spell.
charge=300;press();advance(.2);release();baseline();assert(charge==300)
press();advance(.9);active()
local pose,count,heldCharge=animTime,plays,charge
advance(5);active()
near(heldCharge-charge,10)
assert(group:find('requiemcastaimed',1,true)==1 and speed==0 and animTime==pose and plays==count)
-- Exact item/spell/token authority; a stale release cannot stop this channel.
local source=assert(acceptedSource)
for _,bad in ipairs({
 {kind='staff',recordId=source.recordId,token='forged'},
 {kind='staff',recordId='foreign-water-spear',token=source.token},
 {kind='scroll',recordId=source.recordId,token=source.token},
})do
 assert(not provider.interface.setExternalActive(true,'forged',profile.spellId,{castSource=bad}))
 assert(not provider.interface.setExternalActive(false,'stale',profile.spellId,{castSource=bad}))
 active()
end
assert(not provider.interface.setExternalActive(true,'wrong-spell','requiem_alt_water_walking',
 {castSource=source}));active()
release();baseline();advance(2)
assert(not group and self.controls.use==1)
for _,why in ipairs({'menu','unequip','pose','death','cell','load','payment-delay'})do
 charge=100;press();advance(.9);active()
 local oldCell=self.cell
 if why=='menu' then menu='Inventory';frame();menu=nil
 elseif why=='unequip' then equipped=nil;frame();equipped=staff
 elseif why=='pose' then group=nil;advance(.01)
 elseif why=='death' then dead=true;advance(.01);dead=false
 elseif why=='cell' then self.cell={id='other'};frame();self.cell=oldCell
 elseif why=='load' then
  -- Native modifiers survive a save. Remove only our saved +1; preserve a
  -- potion/spell contribution acquired while the channel was running.
  magnitude.waterbreathing=magnitude.waterbreathing+4
  baseEffects.waterbreathing=baseEffects.waterbreathing+4
  local saved=provider.engineHandlers.onSave()
  assert(saved.nativeEffectId=='waterbreathing' and saved.applied==1 and saved.castSource==nil)
  h.onLoad(h.onSave())
  provider=dofile('scripts/Requiem/detect_channel_player.lua')
  I.RequiemDetectChannel=provider.interface
  provider.engineHandlers.onLoad(saved);provider.engineHandlers.onUpdate(0)
 else delay=true;advance(1.5);delay=false;advance(.1)end
 baseline();held=false;frame();advance(2)
end
-- One final paid packet works; depletion removes just our breathing bonus.
charge=1;press();advance(2);baseline();assert(charge==0 and not group)
charge=0;press();advance(.2);baseline();assert(not group)
local info=require('scripts.Requiem.enchanting_rules').rechargeInfo(staff)
assert(info.maxCharge==300 and info.currentCharge==0)
local enchanting=require('scripts.Requiem.enchanting_rules')
local policy=require('scripts.Requiem.enchanting_item_overrides')
local function cannotDisenchant()
 local before=charge
 local row=assert(enchanting.disenchantPlan(staff,{}))
 assert(not row.allowed and row.reason=='channel-weapon' and #row.teaches==0,
  'held Water Breathing became a transferable weapon enchantment')
 assert(policy.resolvePolicy(staff,types.Weapon.record(staff)).reason=='channel-weapon')
 assert(charge==before,'read-only disenchant plan changed the reserve')
end
cannotDisenchant()
held=false;frame();advance(2)
-- Only registered tempering/poison origins inherit the held-item contract.
-- Admission reads the actual item; each provider update resolves its saved
-- record ID through the same origin API, without reverting to a free spell.
for _,variant in ipairs({'$water_spear_tempered','$water_spear_poisoned_tempered'})do
 origins[variant]=profile.recordId
 staff.recordId=variant
 local objectReads,stringReads=originObjectReads,originStringReads
 charge=100;press();advance(.9);active();cannotDisenchant()
 local paid=charge
 advance(1);active();near(paid-charge,2)
 assert(originObjectReads>objectReads and originStringReads>stringReads,
  'registered variant did not exercise item admission and record-ID update fallback')
 release();baseline();advance(2)
end
staff.recordId=profile.recordId
for _,change in ipairs(modifications)do
 assert(change.id=='waterbreathing','water spear modified an unrelated effect')
 assert(math.abs(change.amount)==1,'water spear changed more than its owned native contribution')
end
report('PASS Water Spear real PLAYER/GLOBAL/channel integration: free prepare, held eqcastr, 2charge/s, exact source/spell/token, registered temper/poison origins, original/derived disenchant denial, zero Magicka/XP, release/source/menu/pose/death/cell/delayed-payment/empty/load cleanup, foreign native breathing retained; gameplay UNTESTED')
]=]))()

-- Reuse the actual public IE/MWE adapter's engine fixtures, then inspect the
-- Water Spear's rate/description/current reserve and exact-item exclusion.
package.loaded['scripts.Requiem.staff_profiles']=nil
fixture=assert(read('tools/test_staff_tooltips.lua'):match('^(.-)\nlocal staff='))
assert(loadstring(fixture..'\n'..[=[
local water=assert(cfg.waterSpear)
enchantments[water.enchantmentId]={id=water.enchantmentId,type=2,isAutocalc=false,
 cost=water.chargeCost,charge=water.maxCharge,effects={{id=water.markerEffectId}}}
local spear={weapon=true,recordId=water.recordId,enchant=water.enchantmentId,
 charge=175,weaponType=6,isValid=function()return true end}
local view=layout();callbacks.inventory(spear,view)
local rows=view.content.padding.content.tooltip.content
assert(rows.requiemStaffBaseCharge.props.text=='2 charge/s'
 and rows.requiemStaffCharge.props.text=='175 / 300'
 and rows.requiemStaffDescription.props.text=='WaterSpearEnchantDescription')
assert(not rows.castCost and rows.effects and rows.charge and rows.castType)
local line=I.MagicWindow.LineBuilders.MAGIC_ITEM(spear,false)
assert(line.value().string==' 2/s/175')
spear.charge=0;callbacks.magic(spear,view)
assert(line.value().string==' 2/s/0'
 and view.content.padding.content.tooltip.content.requiemStaffCharge.props.text=='0 / 300')
local foreign={weapon=true,recordId='foreign-water-spear',enchant=water.enchantmentId,
 isValid=function()return true end}
local untouched=layout();callbacks.inventory(foreign,untouched)
assert(not untouched.content.padding.content.tooltip.content.requiemStaffDescription,
 'same native selector made another weapon a Water Spear')
for _,lang in ipairs({'ru','en'})do
 local f=assert(io.open('l10n/Requiem/'..lang..'.yaml'));local text=f:read('*a');f:close()
 assert(text:find('\n'..water.effectNameKey..':',1,true)
  and text:find('\n'..water.descriptionKey..':',1,true),'missing '..lang..' Water Spear text')
end
]=]))()
