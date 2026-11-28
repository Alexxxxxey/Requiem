-- Actual creature owner, LOAD-safe status enumeration and read-only UI adapters.
-- Native records, actors/ActiveSpells and exact-copy scroll transport are modeled.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local balance=require('scripts.Requiem.balance_config')
local key=assert(balance.pureBonuses.effects.summonDuration)
assert(key.id=='requiem_fortify_summon_duration' and key.unit=='percent')
local found
for _,profile in ipairs(balance.enchantingMvp.glovePassives.profiles)do
 if profile.recordId=='aryongloveright'then
  assert(#profile.effects==1 and profile.effects[1].key=='summonDuration' and profile.effects[1].magnitude==15)
  found=true
 end
end
assert(found)
-- Both helpers must remain usable in LOAD without any actor or engine module.
for _,name in ipairs({'types','self','interfaces','core'})do
 package.preload['openmw.'..name]=function()error('engine import in pure duration/status helper')end
end
local duration=require('scripts.Requiem.conjuration_duration')
local status=require('scripts.Requiem.conjuration_status')
assert(duration.summonMultiplier(15)==1.15 and #status.possibleDurations('requiem_conj_summon_scamp')>0)
for _,name in ipairs({'types','self','interfaces','core'})do package.preload['openmw.'..name]=nil end
local prefix=assert(read('tools/test_conjuration_scroll_runtime.lua'):match('^(.-)\n%-%- Every summon,'))
local run=assert(loadstring(prefix..'\n'..[=[
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local effectId=balance.pureBonuses.effects.summonDuration.id
local function bonus(value)self.effects={[effectId]=value}end
limit=100
local nativeDurations={durations.boundDuration(120,100),durations.boundArmorDuration(120,100),durations.boundShieldDuration(120,100)}
-- Every supported creature family retains existing cap/variant/perk/placement
-- semantics, with one final multiplier for normal/quick/empowered/item origins.
for _,def in ipairs(summonDefs)do
 local meta=catalog.get(def.spellId)
 for _,all in ipairs({false,true})do
  setPerks(all);skill=100
  local ordinary=cfg.spells[meta.id].duration
  if all and catalog.hasTag(meta,'daedra')then ordinary=ordinary*durations.stabilizedMultiplier(meta.rank,100)end
  if all and catalog.hasTag(meta,'undead')then ordinary=ordinary*balance.perks.conjuration.ritualism.undeadDurationMultiplier end
  for _,mode in ipairs({'normal','quick','empowered','staff'})do
   summons.engineHandlers.onInit();active={};bonus(15)
   local empowered=mode=='empowered'
   local mult=empowered and 2 or 1
   assert(summons.interface.castDirect(meta.id,{source=mode,empowered=empowered,durationMultiplier=mult}))
   local entry=summons.interface.getActiveSummons()[1]
   near(entry.duration,ordinary*mult*1.15)
   assert(entry.source==mode and entry.empowered==empowered)
   assert(entry.variantTier==(all and catalog.hasTag(meta,'daedra')and 'superior'or nil))
   assert(lastEvent('RequiemConjurationSpawn').darkInfusion==(all and catalog.hasTag(meta,'undead')or false))
   local preview=assert(summons.interface.getDurationPreview(meta.id))
   near(preview.normalDuration,ordinary*1.15)
   if preview.empoweredAvailable then near(preview.empoweredDuration,ordinary*2*1.15)end
   summons.engineHandlers.onUpdate(.05)
   assert(summons.interface.getActiveSummons()[1].statusActiveSpellId,'missing boosted native timer')
  end
  -- Scrolls still use virtual25 at real0/175; no school stat reads or empowerment.
  for _,actual in ipairs({0,175})do
   summons.engineHandlers.onInit();active={};bonus(15);skill=actual;skillReads=0
   local source=acquire(def,2)
   local expected=cfg.spells[meta.id].duration
   if all and catalog.hasTag(meta,'daedra')then expected=expected*durations.stabilizedMultiplier(meta.rank,25)end
   if all and catalog.hasTag(meta,'undead')then expected=expected*balance.perks.conjuration.ritualism.undeadDurationMultiplier end
   local preview=assert(summons.interface.getDurationPreview(meta.id,source))
   near(preview.normalDuration,expected*1.15);assert(not preview.empoweredAvailable)
   local beforeSpent=spent
   assert(summons.interface.castDirect(meta.id,{castSource=source,source='quick',empowered=true,durationMultiplier=99}))
   near(summons.interface.getActiveSummons()[1].duration,preview.normalDuration)
   assert(not summons.interface.getActiveSummons()[1].empowered and skillReads==0 and spent==beforeSpent)
   assert(not summons.interface.castDirect(meta.id,{castSource=source}),'receipt replay')
   finish(source);summons.engineHandlers.onUpdate(.05)
   assert(summons.interface.getActiveSummons()[1].statusActiveSpellId)
  end
 end
 -- Every legitimate ordinary-skill and scroll25 result has a LOAD status key.
 local registered={};for _,seconds in ipairs(status.possibleDurations(meta))do registered[status.recordId(meta.id,seconds)]=true end
 local function covered(seconds)assert(registered[status.recordId(meta.id,seconds)],meta.id..' missing timer '..seconds)end
 local base=cfg.spells[meta.id].duration
 covered(base*1.15);covered(base*2*1.15)
 if catalog.hasTag(meta,'daedra')then
  for value=catalog.rankOrder[meta.rank],100 do
   local seconds=base*durations.stabilizedMultiplier(meta.rank,value)
   covered(seconds*1.15);covered(seconds*2*1.15)
  end
  covered(base*durations.stabilizedMultiplier(meta.rank,25)*1.15)
 elseif catalog.hasTag(meta,'undead')then
  for _,mult in ipairs({balance.perks.conjuration.necromancy.undeadDurationMultiplier,
    balance.perks.conjuration.ritualism.undeadDurationMultiplier})do covered(base*mult*1.15);covered(base*mult*2*1.15)end
 end
end
-- Changing worn equipment after release/load never extends or shrinks a summon.
local scamp=rules.bySpell('requiem_conj_summon_scamp')
setPerks(false);skill=0;bonus(15);summons.engineHandlers.onInit();active={}
assert(summons.interface.castDirect(scamp.spellId,{source='quick'}))
summons.engineHandlers.onUpdate(.05);summons.engineHandlers.onUpdate(17)
local before=summons.interface.getActiveSummons()[1]
near(before.duration,69)
local saved=copy(summons.engineHandlers.onSave())
local spawnCount=eventCount('RequiemConjurationSpawn')
bonus(0);summons=dofile('scripts/Requiem/conjuration.lua');I.RequiemConjuration=summons.interface
summons.engineHandlers.onLoad(saved)
near(summons.interface.getActiveSummons()[1].remaining,before.remaining)
near(summons.interface.getDurationPreview(scamp.spellId).normalDuration,60)
assert(eventCount('RequiemConjurationSpawn')==spawnCount,'load replayed spawn')
summons.engineHandlers.onUpdate(before.remaining-.01);assert(#summons.interface.getActiveSummons()==1)
summons.engineHandlers.onUpdate(.02);assert(#summons.interface.getActiveSummons()==0)
bonus(15)
for _,id in ipairs({'requiem_conj_bound_dagger','requiem_conj_bound_armor','requiem_conj_bound_shield',
 'requiem_conj_command_daedra','summon flame atronach','summon frost atronach','summon storm atronach'})do
 assert(not summons.interface.castDirect(id,{}));assert(summons.interface.getDurationPreview(id)==nil)
end
assert(durations.boundDuration(120,100)==nativeDurations[1]and durations.boundArmorDuration(120,100)==nativeDurations[2]
 and durations.boundShieldDuration(120,100)==nativeDurations[3])
-- NPC owner uses the same live magnitude, without inventing perks or a new timer.
self.type=types.NPC;summons.engineHandlers.onInit();active={}
assert(summons.interface.castDirect(scamp.spellId,{}));near(summons.interface.getActiveSummons()[1].duration,69)
self.type=Player;summons.engineHandlers.onInit();active={};I.RequiemConjuration=summons.interface

-- Existing IE and MWE scroll descriptions keep their base/virtual25 text while
-- appending a live duration; reused layouts update instead of accumulating rows.
local function l10n(key,params)
 if key=='MagicWindowSecondsShort'then return tostring(params.seconds)..' s'end
 if key=='MagicWindowSummonDurationLabel'then return 'Duration'end
 return key
end
local function content(rows)rows=rows or {};function rows:add(row)table.insert(self,row)end;return rows end
local function find(layout,name)
 if layout.name==name then return layout end
 for _,child in pairs(layout.content or {})do if type(child)=='table'then local row=find(child,name);if row then return row end end end
end
local mwe=read('scripts/Requiem/magic_window_extender_integration.lua')
local commonEnv=setmetatable({I=I,channelScrollRules=rules,l10n=l10n,
 secondsLabel=function(value)return l10n('MagicWindowSecondsShort',{seconds=math.floor(value+.5)})end,
 findNamedLayout=find,util={vector2=function()return {}end}}, {__index=_G})
local previewBody=assert(mwe:match('(local function summonDurationPreview.-)\nlocal function mageArmorDurationPreview'))
local modifierBody=assert(mwe:match('(local function makeChannelScrollTooltipModifier.-)\nlocal function install'))
local chunk=assert(loadstring(previewBody..'\n'..modifierBody..'\nreturn makeChannelScrollTooltipModifier'));setfenv(chunk,commonEnv)
local mw={Templates={BASE={textParagraph={}}},Constants={Colors={DEFAULT={}}}}
local modify=chunk()(mw)
local view={name='tooltip',content=content()};local book={recordId=scamp.recordId}
modify(book,view);assert(#view.content==1 and view.content[1].props.text:find('Duration: 69 s',1,true))
bonus(0);modify(book,view);assert(#view.content==1 and view.content[1].props.text:find('Duration: 60 s',1,true))
local ie=read('scripts/Requiem/inventory_extender_integration.lua')
local ieBody=assert(ie:match('(local function ensureArmorTooltipIntegration.-)\nlocal function ensureWeightColumn'))
local callback
I.InventoryExtender={Templates=mw.Templates,registerTooltipModifier=function(_,fn)callback=fn end}
local identity=function(_,layout)return layout end
local ieEnv=setmetatable({I=I,channelScrollRules=rules,l10n=l10n,util=commonEnv.util,
 tooltipInner=function(layout)return layout.content end,
 findNamed=function(rows,name)for _,row in ipairs(rows)do if row.name==name then return row end end end,
 patchTemperedTooltipName=identity,patchEquipmentTooltipWeight=identity,patchEquipmentTooltipValue=identity,
 patchEquipmentTooltipMetadata=identity,patchWeaponPoisonTooltip=identity,patchBlockingReflectionTooltip=identity,
 patchEquipmentSmithingDebug=identity,
 stripSunsDuskSectionFromNonFoodIngredient=identity,patchFoodTooltip=identity,patchIngredientTooltipKnowledge=identity,
 requiemDebugEnabled=function()return false end}, {__index=_G})
chunk=assert(loadstring(ieBody..'\nreturn ensureArmorTooltipIntegration'));setfenv(chunk,ieEnv);assert(chunk()())
local inventoryView={content=content()};callback(book,inventoryView)
assert(#inventoryView.content==1 and inventoryView.content[1].props.text:find('Duration: 60 s',1,true))
bonus(15);callback(book,inventoryView)
assert(#inventoryView.content==1 and inventoryView.content[1].props.text:find('Duration: 69 s',1,true))
-- Actual staff tooltip callback quotes the same owned lifetime for both
-- creature-summoning items, updates after unequip and leaves Bound items alone.
local tooltipPrefix=assert(read('tools/test_staff_tooltips.lua'):match('^(.-)\nlocal staff={weapon=true'))
local tooltipCheck=assert(loadstring(tooltipPrefix..'\n'..[==[
local api,setBonus=...
I.RequiemConjuration=api
for _,profile in ipairs({cfg.scourge,cfg.fleshChannel})do
 setBonus(15)
 local item={recordId=profile.recordId,enchant=profile.enchantmentId,weapon=true,
  weaponType=profile==cfg.scourge and 3 or 5,isValid=function()return true end}
 local view=layout();callbacks.inventory(item,view)
 local rows=view.content.padding.content.tooltip.content
 assert(rows.requiemStaffSummonDuration.props.text=='Duration: 69 s')
 setBonus(0);callbacks.inventory(item,view)
 rows=view.content.padding.content.tooltip.content
 assert(rows.requiemStaffSummonDuration.props.text=='Duration: 60 s')
 local count=0;for _,row in ipairs(rows)do if row.name=='requiemStaffSummonDuration'then count=count+1 end end
 assert(count==1,'reused item tooltip accumulated lifetimes')
end
]==]));tooltipCheck(summons.interface,bonus)
report('PASS Helper Aryon: all18 creatures normal/quick/empowered/item/scroll sources, one15% multiplier, virtual25/no stat reads, original caps/variants, exact LOAD timers, current-save retained lifetime/expiry, NPC/Bound/Command/native isolation and live IE/MWE reused-layout duration')
]=]));run()
