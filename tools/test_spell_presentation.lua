local costMode='normal'
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function(id,rate)
 if costMode=='missing' then return nil end
 return rate*.5
end}
package.loaded['openmw.interfaces']={}
-- LuaJIT, repository root. Exercises real MWE layout for the complete starter library.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local presentation=require('scripts.Requiem.spell_presentation')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local mysticismRanks={
 ['requiem_random_teleport']='novice',['requiem_aimed_teleport']='apprentice',
 ['almsivi intervention']='adept',['divine intervention']='adept',mark='expert',recall='expert',
 requiem_detect_key_spell='novice',requiem_detect_container_spell='novice',
 requiem_detect_enchantment_spell='apprentice',requiem_detect_life_spell='adept',
}
for id,rank in pairs(mysticismRanks)do
 assert(catalog.get(id).rank==rank and catalog.get(id).school=='mysticism')
 assert(presentation.get(id).rank==rank)
end
local src=read('scripts/Requiem/magic_window_extender_integration.lua')
local ids={}
for _,meta in ipairs(catalog.implemented())do ids[#ids+1]=meta.id end
for _,id in ipairs(balance.magic.alteration.testBootstrap.additionalSpellIds)do ids[#ids+1]=id end
assert(#ids==133)
local record={cost=30}
local env=setmetatable({balance=balance,spellCatalog=catalog,knock=require('scripts.Requiem.knock'),
 I={RequiemMagicCost={getCostBreakdown=function(id)
  local m=catalog.get(id);if m then local def=balance.illusion.controls[id];local base=def and def.baseCost or 30
   return {school=m.school,rank=m.rank,baseCost=base,finalCost=base}end
 end}},core={magic={spells={records=setmetatable({},{__index=function()return record end})}}},
 ui={TYPE={Flex=1},ALIGNMENT={Start=1},content=function(x)return x end},
 util={round=function(n)return math.floor(n+.5)end,vector2=function(x,y)return {x,y}end},
 alterationPerks=require('scripts.Requiem.alteration_perks'),hasAlterationPerk=function()return false end,
 types={Actor={objectIsInstance=function()return true end,
  activeEffects=function()return {getEffect=function()return {magnitude=0}end}end},
  NPC={stats={skills={alteration=function()return {base=100}end,
   destruction=function()return {base=100}end}}}},
 rankL10nKeys=catalog.rankNameKeys,
 summonDurationPreview=function(id)if catalog.hasTag(id,'summon')then return {normalDuration=60,empoweredAvailable=true,empoweredDuration=120}end end,
 boundDurationPreview=function(id)local m=catalog.get(id);if m and (m.kind=='boundWeapon' or m.kind=='boundArmor' or m.kind=='boundShield')then return {normalDuration=120}end end,
 mageArmorDurationPreview=function(id)if catalog.hasTag(id,'mageArmor')then return {normalDuration=60,empoweredAvailable=true,empoweredDuration=120}end end,
 channelPreview=function(id)local p=profiles.get(id);if p and p.type=='channel' and p.channel then local d=balance.destructionStreams.spells[id] or {};return {upkeep=2,preparation=2,mechanicsKey=p.channel.mechanicsKey or 'SlowfallMechanics',range=p.channel.touchTarget and balance.magicCasting.touchRange or p.channel.range,dps=p.channel.healingPerSecond or p.channel.dps,resourceDps=d.resourceDps or (d.hitscan and 0) or 20,resourceEffect=d.resourceEffect,expertHitscan=d.hitscan,empoweredMechanicsKey=d.empoweredMechanicsKey,empoweredDps=p.channel.stream and p.empowered.enabled and (p.channel.dps or 0)*balance.destructionStreams.empoweredDamageMultiplier or nil,empoweredResourceDps=(d.resourceDps or 0)*2,empoweredUpkeep=p.channel.stream and 20 or nil}end end,
},{__index=_G})
package.loaded['openmw.types']=env.types
package.loaded['openmw.self']={}
local function install(name,nextName)
 local part=assert(src:match('(local function '..name..'%b().-)\nlocal function '..nextName))
 local f=assert(loadstring(part..'\nreturn '..name));setfenv(f,env);env[name]=f()
end
install('number','rankLabel');install('rankLabel','rounded');install('rounded','percentFromMultiplier')
install('percentFromMultiplier','breakdown')
-- breakdown is followed by a module require, so isolate its exact function.
local part=assert(src:match('(local function breakdown.-)\nlocal alterationPerks'))
local f=assert(loadstring(part..'\nreturn breakdown'));setfenv(f,env);env.breakdown=f()
install('listCost','playerConjurationBaseSkill')
do
 local quote=env.listCost
 local function cost(id) return quote({id=id,cost=999},presentation.get(id)) end
 assert(cost('vanilla_fireball')==999 and cost('requiem_random_teleport')==30)
 local old=env.channelPreview
 env.channelPreview=function()return {outOfCombat=1.5,combat=4} end
 local normal,rate,combat=cost('requiem_rest_healing_touch_1')
 assert(normal==1.5 and rate and combat==4)
 env.channelPreview=function()return nil end
 assert(cost('requiem_rest_healing_touch_1')==nil,'missing channel quote must never become native dummy cost')
 env.I.RequiemReflectChannel={getPreview=function(_,empowered) assert(not empowered);return {upkeep=3.75}end}
 normal,rate=cost(balance.reflectChannel.wardSpell.selectorSpellId)
 assert(normal==3.75 and rate)
 env.I.RequiemReflectChannel=nil
 env.channelPreview=old
end
install('secondsLabel','textLine');install('textLine','intervalV');install('intervalV','findNamedLayout')
install('findNamedLayout','insertBeforeEffects');install('insertBeforeEffects','removeNativeEffectsBlock')
install('removeNativeEffectsBlock','abilityCooldownLabel');install('makeTooltipModifier','customPercentEffectIds')
local mw={Templates={BASE={textNormal={}}},Constants={Colors={DEFAULT='normal',POSITIVE='positive'}}}
for _,lang in ipairs({'ru','en'})do
 local strings={}
 for key,value in read('l10n/Requiem/'..lang..'.yaml'):gmatch('\n([%w_]+): "([^\n]*)"')do
  assert(not strings[key],'duplicate key '..key)
  strings[key]=value:gsub('\\n','\n'):gsub('\\"','"')
 end
 env.l10n=function(key,params)
  local text=assert(strings[key],lang..' missing '..tostring(key))
  return (text:gsub('{([%w_]+)}',function(k)return tostring(assert(params and params[k],key..' missing parameter '..k))end))
 end
 local channels=0
 for _,id in ipairs(ids)do
  local meta=assert(presentation.get(id),id)
  assert(strings[meta.descriptionKey],id..' description missing')
  local layout={name='tooltip',content={{name='effects'}}}
  env.makeTooltipModifier(mw)(id,layout)
  local block=assert(env.findNamedLayout(layout,'requiemSpellInfo'),id)
  local nativeFields=env.makeTooltipModifier(nil)(id)
  assert(#nativeFields==#block.content,id..' standalone Magic field count')
  local seen={}
  for index,line in ipairs(block.content)do
   assert(nativeFields[index].name==line.name and presentation.wrap(nativeFields[index].text)==line.props.text,
       id..' standalone field mismatch: '..tostring(line.name))
   assert(not seen[line.name],id..' duplicate '..line.name);seen[line.name]=line
   for row in line.props.text:gmatch('[^\n]+')do
    local _,len=row:gsub('[^\128-\191]','');assert(len<=58,id..' overflow: '..row)
   end
   assert(not line.props.text:find('{[%w_]+}'),id..' unresolved placeholder')
  end
  assert(block.content[1].name=='requiemSchool' and block.content[2].name=='requiemRank')
  assert(block.content[4].name=='requiemDescription' and seen.requiemCastModes)
  if meta.school=='restoration' then
   local eligible=profiles.empoweredDefinition(profiles.get(id))~=nil
   assert((seen.requiemRestorationEmpowered~=nil)==eligible,id..' Restoration Empowered tooltip')
  end
  if id=='requiem_rest_sunfire' or id=='requiem_rest_sunburst' then
   assert(seen.requiemSunDamage and seen.requiemFinalCost and not seen.requiemEmpoweredCost)
   assert(seen.requiemSunDamage.props.text:find(id=='requiem_rest_sunfire' and '50' or '100',1,true))
  end
  if balance.illusion.controls[id] then
   local def=balance.illusion.controls[id]
   local prefix=def.tooltipPrefix
   if def.impactArea then
    assert(seen[prefix..'Scope'] and seen[prefix..'Scope'].props.text:find('20',1,true))
    assert(not seen.requiemChannelHold and not seen.requiemMaintainedToggle)
   end
   if def.durationScaling then
    assert(seen[prefix..'Duration'] and seen[prefix..'Duration'].props.text:find(tostring(def.durationSeconds),1,true))
    assert(seen[prefix..'Empowered'] and seen[prefix..'Empowered'].props.text:find(tostring(def.durationSeconds*def.empoweredDurationMultiplier),1,true))
    assert(not seen[prefix..'Power'],'Duration-scaled controls must not display a level/power ceiling')
    if def.kind=='courage' then assert(strings.IllusionFearCourageProtected)end
   else
    assert(strings[def.resistedMessage] and strings[def.strongerMessage])
    assert(strings[def.strongerMessage]:find(def.kind=='charm' and (lang=='ru' and 'Очарование' or 'Charm')
     or def.kind=='sound' and (lang=='ru' and 'Шум' or 'Sound')
     or def.kind=='blind' and (lang=='ru' and 'Слепота' or 'Blindness')
     or (lang=='ru' and 'ментальный эффект' or 'mental effect'),1,true))
    assert(seen[prefix..'Power'] and seen[prefix..'Power'].props.text:find(tostring(def.basePower),1,true))
    assert(seen[prefix..'Power'].props.text:find(tostring(def.durationSeconds),1,true))
    assert(seen[prefix..'Empowered'] and seen[prefix..'Empowered'].props.text:find(tostring(def.basePower*def.empoweredPowerMultiplier),1,true))
   end
   local scalingRow=def.scalingMechanicsKey and prefix..'Scaling'
    or (def.family=='mind' and 'requiemMindScaling' or 'requiemEmotionScaling')
   local otherScalingRow=def.family=='mind' and 'requiemEmotionScaling' or 'requiemMindScaling'
   assert(seen[scalingRow] and not seen[otherScalingRow]
    and seen[prefix..'Resistance'] and seen[prefix..'Experience'])
   assert(not seen.requiemMaintainedToggle and not seen.requiemChannelUpkeep)
   if def.kind=='fear' then
    assert(not seen.requiemCalmPower and not seen.requiemCalmExperience)
    assert(seen.requiemDescription.props.text:find(lang=='ru' and 'не снимает' or 'does not end',1,true))
    assert(seen.requiemDescription.props.text:find(lang=='ru' and (def.impactArea and 'могут' or 'может') or 'may',1,true))
    assert(seen[prefix..'Experience'].props.text:find(lang=='ru' and (def.impactArea and 'испуганную' or 'страх') or 'Fear',1,true))
    for _,line in ipairs(block.content)do
     assert(not line.props.text:find(lang=='ru' and 'успоко' or 'Calm',1,true),
        'Fear tooltip must not describe Calm')
    end
   elseif def.kind=='sleep' then
    assert(not seen.requiemCalmPower and not seen.requiemFearTargetPower and not seen.requiemFrenzyTargetPower)
    assert(seen.requiemDescription.props.text:find(lang=='ru' and 'бо' or 'combat',1,true))
    assert(seen.requiemDescription.props.text:find(lang=='ru' and 'Враждебное попадание' or 'hostile hit',1,true))
    assert(seen[prefix..'Empowered'].props.text:find(lang=='ru' and 'Искажением разума' or 'Mental Manipulation',1,true))
    assert(seen[prefix..'Experience'].props.text:find(lang=='ru' and (def.impactArea and 'спящую' or 'спит')
     or (def.impactArea and 'sleeping' or 'sleeps'),1,true))
    assert(seen.requiemDescription.props.text:find(lang=='ru' and 'кроме Кошмара' or 'except Nightmare',1,true))
   elseif def.kind=='charm' then
    assert(seen[prefix..'Scope'] and seen[prefix..'Scaling'])
    assert(seen[prefix..'Power'].props.text:find(lang=='ru' and 'отношение +' or 'disposition +',1,true))
    assert(not seen[prefix..'Power'].props.text:find(lang=='ru' and 'уров' or 'level',1,true))
    assert(seen[prefix..'Scope'].props.text:find('NPC',1,true))
    assert(seen[prefix..'Experience'].props.text:find(lang=='ru' and 'очарование' or 'Charm',1,true))
    assert(seen.requiemDescription.props.text:find(lang=='ru' and 'Не считается преступлением' or 'not a crime',1,true))
    assert(not seen.requiemEmotionScaling and not seen.requiemMindScaling)
   elseif def.kind=='nightmare' then
    assert(seen[prefix..'Scope'] and not seen.requiemMindScaling and not seen.requiemEmotionScaling)
    assert(seen[prefix..'Power'].props.text:find(lang=='ru' and 'здоровья/с' or 'Health damage/s',1,true))
    assert(not seen[prefix..'Power'].props.text:find(lang=='ru' and 'уров' or 'level',1,true))
    assert(seen[prefix..'Scope'].props.text:find(lang=='ru' and 'пробуждение' or 'waking',1,true))
    assert(seen[prefix..'Empowered'].props.text:find(lang=='ru' and 'Болью и страданием' or 'Pain and Suffering',1,true))
    assert(seen[prefix..'Experience'].props.text:find(lang=='ru' and 'наносит урон' or 'deals damage',1,true))
    assert(seen.requiemDescription.props.text:find(lang=='ru' and 'посторонними' or 'bystander',1,true))
   elseif def.kind=='frenzy' then
    assert(not seen.requiemCalmPower and not seen.requiemFearTargetPower)
    assert(seen.requiemDescription.props.text:find(lang=='ru' and 'не снимает' or 'does not end',1,true))
    assert(seen[prefix..'Experience'].props.text:find(lang=='ru' and 'Ярост' or 'Frenzy',1,true))
    assert(seen[prefix..'Empowered'].props.text:find(lang=='ru' and 'Искажением разума' or 'Mental Manipulation',1,true))
    for _,line in ipairs(block.content)do
     assert(not line.props.text:find('1000',1,true),'Frenzy must not display technical native magnitude')
     assert(not line.props.text:find(lang=='ru' and 'Влияние на эмоции' or 'Emotional Manipulation',1,true),
      'Frenzy must not describe Emotion strength')
    end
   end
  end
  if id=='requiem_alt_light_target' then
   assert(seen.requiemAlterationLight.props.text:find('60') and seen.requiemAlterationLight.props.text:find('120'))
  end
  if id=='requiem_alt_light' then
   assert(seen.requiemAlterationLight and seen.requiemAlterationLight.props.text:find('240'))
   assert(seen.requiemAlterationLight.props.text:find('480'))
  end
  assert(not env.findNamedLayout(layout,'effects'),id..' native marker still shown')
  local channel=meta.concentration or meta.lifetime=='channelled'
  if channel then
   channels=channels+1
   assert(seen.requiemChannelUpkeep and seen.requiemChannelHold and not seen.requiemFinalCost)
   assert(not seen.requiemBaseCost)
  else assert(seen.requiemFinalCost)end
  if id==balance.mysticismAbsorbMagicka.spellId then
   local empowered=assert(seen.requiemStreamEmpowered).props.text:gsub('%s+',' ')
   assert(empowered:find(lang=='ru' and 'передача до 80' or 'transfers up to 80',1,true),empowered)
   assert(empowered:find('20.00',1,true),empowered)
   assert(not seen.requiemStreamSecondary)
  end
  if id=='requiem_fire_storm' then
   assert(seen.requiemReleaseHold and seen.requiemReleaseHold.props.text==strings.SpellReleaseHold)
   local ritual=seen.requiemMasterRitual.props.text:gsub('%s+',' ')
   assert(ritual:find(lang=='ru' and 'отпустите' or 'release cast',1,true),ritual)
  elseif id=='requiem_frost_storm' then
   local ritual=seen.requiemMasterRitual.props.text:gsub('%s+',' ')
   assert(ritual:find(lang=='ru' and 'на ходу' or 'while moving',1,true),ritual)
  end
  if meta.legacy then
   if catalog.get(id) then assert(meta.rank==catalog.get(id).rank and not env.breakdown(id).legacy)
   else assert(env.breakdown(id).legacy and not meta.rank) end
  end
 end
 assert(channels==30 and #ids-channels==103)
 -- Real Emotion preview at the starter's base100, alongside the unperked
 -- all-library audit above. Fear Target shares mechanics, not Touch's labels.
 env.types.NPC.stats.skills.illusion=function(actor)return {base=actor.baseIllusion,modified=actor.modifiedIllusion}end
 env.self={baseIllusion=100,modifiedIllusion=200}
 env.perkActive=function(id)return id=='requiem.illusion.emotional_manipulation'end
 local fear='requiem_illusion_fear_target'
 local meta=assert(presentation.get(fear))
 assert(meta.rank=='apprentice' and meta.school=='illusion')
 assert(strings[meta.descriptionKey]:find(lang=='ru' and 'на расстоянии' or 'at range',1,true))
 local layout={name='tooltip',content={{name='effects'}}}
 env.makeTooltipModifier(mw)(fear,layout)
 local block=assert(env.findNamedLayout(layout,'requiemSpellInfo'))
 local seen={}
 for _,line in ipairs(block.content)do
  assert(not seen[line.name]);seen[line.name]=line
  for row in line.props.text:gmatch('[^\n]+')do
   local _,length=row:gsub('[^\128-\191]','');assert(length<=58,fear..' overflow: '..row)
  end
  assert(not line.props.text:find('{[%w_]+}') and not line.props.text:find('1000',1,true),
   'Fear displays technical native magnitude or unresolved parameters')
 end
 assert(seen.requiemFearTargetPower.props.text:find('40',1,true))
 assert(seen.requiemFearTargetPower.props.text:find('30',1,true))
 assert(seen.requiemFearTargetEmpowered.props.text:find('80',1,true))
 assert(seen.requiemEmotionScaling.props.text:find('100',1,true))
 assert(seen.requiemFearTargetResistance and seen.requiemFearTargetExperience)
 assert(seen.requiemFinalCost.props.text:find('35',1,true))
 assert(not seen.requiemFearPower and not seen.requiemCalmPower and not seen.requiemCalmTargetPower)
 assert(not seen.requiemMaintainedToggle and not seen.requiemChannelUpkeep)
 assert(not env.findNamedLayout(layout,'effects'))
 -- Mass Fear uses the same actual Emotion preview, with Adept impact scope
 -- and experience awarded independently while each victim remains afraid.
 local mass='requiem_illusion_fear_mass'
 assert(presentation.get(mass).rank=='adept' and presentation.get(mass).school=='illusion')
 local massLayout={name='tooltip',content={{name='effects'}}}
 env.makeTooltipModifier(mw)(mass,massLayout)
 local massBlock=assert(env.findNamedLayout(massLayout,'requiemSpellInfo'));local massSeen={}
 for _,line in ipairs(massBlock.content)do
  massSeen[line.name]=line
  for row in line.props.text:gmatch('[^\n]+')do
   local _,length=row:gsub('[^\128-\191]','');assert(length<=58,mass..' overflow: '..row)
  end
  assert(not line.props.text:find('{[%w_]+}') and not line.props.text:find('1000',1,true))
 end
 assert(massSeen.requiemFearMassPower.props.text:find('60',1,true))
 assert(massSeen.requiemFearMassEmpowered.props.text:find('120',1,true))
 assert(massSeen.requiemFearMassScope.props.text:find('20',1,true))
 assert(massSeen.requiemFinalCost.props.text:find('75',1,true))
 assert(massSeen.requiemFearMassExperience.props.text:find(lang=='ru' and 'каждую' or 'each target',1,true))
 assert(massSeen.requiemDescription.props.text:find(lang=='ru' and 'посторонними' or 'bystander',1,true))
 assert(massSeen.requiemEmotionScaling and not massSeen.requiemMindScaling)
 assert(not massSeen.requiemFearTargetPower and not massSeen.requiemCalmMassPower
  and not massSeen.requiemChannelHold and not massSeen.requiemMaintainedToggle)
 -- Charm displays disposition points, fixed lifetime and the same Emotion
 -- family bonus. Unrelated perks and modified skill do not raise its power.
 for _,case in ipairs({
  {base=100,modified=200,emotion=false,power='20',empowered='80',bonus='0'},
  {base=25,modified=200,emotion=true,power='25',empowered='50',bonus='25'},
  {base=100,modified=0,emotion=true,power='40',empowered='80',bonus='100'},
 })do
  env.self={baseIllusion=case.base,modifiedIllusion=case.modified}
  env.perkActive=function(id)return case.emotion and id=='requiem.illusion.emotional_manipulation'
   or id=='requiem.illusion.mind_manipulation' or id=='requiem.illusion.pain_and_suffering'end
  local charmLayout={name='tooltip',content={{name='effects'}}}
  env.makeTooltipModifier(mw)('requiem_illusion_charm_touch',charmLayout)
  local charmBlock=assert(env.findNamedLayout(charmLayout,'requiemSpellInfo'));local charmSeen={}
  for _,line in ipairs(charmBlock.content)do
   assert(not charmSeen[line.name]);charmSeen[line.name]=line
   for row in line.props.text:gmatch('[^\n]+')do
    local _,length=row:gsub('[^\128-\191]','');assert(length<=58,'Charm overflow: '..row)
   end
   assert(not line.props.text:find('{[%w_]+}'))
  end
  assert(charmSeen.requiemCharmPower.props.text:find('+'..case.power,1,true))
  assert(charmSeen.requiemCharmPower.props.text:find('60',1,true))
  assert(charmSeen.requiemCharmEmpowered.props.text:find('+'..case.empowered,1,true))
  assert(charmSeen.requiemCharmScaling.props.text:find('+'..case.bonus..'%',1,true))
  assert(charmSeen.requiemCharmScope and charmSeen.requiemCharmResistance and charmSeen.requiemCharmExperience)
  assert(not charmSeen.requiemMindScaling and not charmSeen.requiemEmotionScaling)
  assert(charmSeen.requiemFinalCost.props.text:find('30',1,true) and not env.findNamedLayout(charmLayout,'effects'))
 end
 -- Sound is Apprentice, scales additional preparation percent through
 -- Acoustic and always retains its fixed20s lifetime. Other families and
 -- modified Illusion do not strengthen its ordinary cast.
 for _,case in ipairs({
  {base=100,modified=200,acoustic=false,power='50',empowered='200',bonus='0'},
  {base=25,modified=200,acoustic=true,power='62.5',empowered='125',bonus='25'},
  {base=50,modified=200,acoustic=true,power='75',empowered='150',bonus='50'},
  {base=100,modified=0,acoustic=true,power='100',empowered='200',bonus='100'},
  {base=175,modified=0,acoustic=true,power='100',empowered='200',bonus='100'},
 })do
  env.self={baseIllusion=case.base,modifiedIllusion=case.modified}
  env.perkActive=function(id)return case.acoustic and id=='requiem.illusion.acoustic_manipulation'
   or id=='requiem.illusion.emotional_manipulation' or id=='requiem.illusion.mind_manipulation'
   or id=='requiem.illusion.visual_manipulation'end
  local soundId='requiem_illusion_sound_target'
  assert(presentation.get(soundId).rank=='apprentice' and presentation.get(soundId).school=='illusion')
  local soundLayout={name='tooltip',content={{name='effects'}}}
  env.makeTooltipModifier(mw)(soundId,soundLayout)
  local soundBlock=assert(env.findNamedLayout(soundLayout,'requiemSpellInfo'));local soundSeen={}
  for _,line in ipairs(soundBlock.content)do
   assert(not soundSeen[line.name]);soundSeen[line.name]=line
   for row in line.props.text:gmatch('[^\n]+')do
    local _,length=row:gsub('[^\128-\191]','');assert(length<=58,'Sound overflow: '..row)
   end
   assert(not line.props.text:find('{[%w_]+}'))
  end
  assert(soundSeen.requiemSoundPower.props.text:find('+'..case.power..'%',1,true))
  assert(soundSeen.requiemSoundPower.props.text:find('20'..(lang=='ru' and ' с.' or ' s.'),1,true))
  assert(soundSeen.requiemSoundEmpowered.props.text:find('+'..case.empowered..'%',1,true))
  assert(soundSeen.requiemSoundScaling.props.text:find('+'..case.bonus..'%',1,true))
  assert(soundSeen.requiemSoundScope and soundSeen.requiemSoundResistance and soundSeen.requiemSoundExperience)
  assert(not soundSeen.requiemSoundDuration and not soundSeen.requiemMindScaling and not soundSeen.requiemEmotionScaling)
  assert(not soundSeen.requiemChannelHold and not soundSeen.requiemMaintainedToggle and not soundSeen.requiemChannelUpkeep)
  assert(soundSeen.requiemFinalCost.props.text:find('35',1,true) and not env.findNamedLayout(soundLayout,'effects'))
  local description=soundSeen.requiemDescription.props.text
  assert(description:find(lang=='ru' and 'звуком Шума' or 'Sound effect audio',1,true))
  assert(description:find(lang=='ru' and 'свидетелях' or 'witnessed',1,true))
  assert(soundSeen.requiemSoundScope.props.text:find(lang=='ru' and 'Свитки' or 'Scrolls',1,true))
  assert(soundSeen.requiemSoundResistance.props.text:find(lang=='ru' and 'замедление' or 'slowing',1,true))
  assert(not soundSeen.requiemSoundResistance.props.text:find(lang=='ru' and 'длительность' or 'duration',1,true))
 end
 -- Blindness has a fixed20/40 percent preview at every skill and with other
 -- family perks. MWE must identify weapon misses rather than damage reduction.
 for _,case in ipairs({{base=0,modified=200,vision=false},
  {base=25,modified=200,vision=true},{base=100,modified=0,vision=true},
  {base=175,modified=0,vision=true}})do
  env.self={baseIllusion=case.base,modifiedIllusion=case.modified}
  env.perkActive=function(id)return case.vision and id=='requiem.illusion.visual_manipulation'
   or id=='requiem.illusion.emotional_manipulation' or id=='requiem.illusion.acoustic_manipulation'end
  local blindId='requiem_illusion_blind_target'
  assert(presentation.get(blindId).rank=='apprentice' and presentation.get(blindId).school=='illusion')
  local blindLayout={name='tooltip',content={{name='effects'}}}
  env.makeTooltipModifier(mw)(blindId,blindLayout)
  local blindBlock=assert(env.findNamedLayout(blindLayout,'requiemSpellInfo'));local blindSeen={}
  for _,line in ipairs(blindBlock.content)do
   assert(not blindSeen[line.name]);blindSeen[line.name]=line
   for row in line.props.text:gmatch('[^\n]+')do
    local _,length=row:gsub('[^\128-\191]','');assert(length<=58,'Blindness overflow: '..row)
   end
   assert(not line.props.text:find('{[%w_]+}'))
  end
  assert(blindSeen.requiemBlindPower.props.text:find('20%',1,true))
  assert(blindSeen.requiemBlindPower.props.text:find('20'..(lang=='ru' and ' с.' or ' s.'),1,true))
  assert(blindSeen.requiemBlindEmpowered.props.text:find('40%',1,true))
  assert(blindSeen.requiemBlindScaling.props.text:find(lang=='ru' and 'не усиливает' or 'does not strengthen',1,true))
  assert(blindSeen.requiemBlindScope.props.text:find(lang=='ru' and 'урон не снижается' or 'damage stays unchanged',1,true))
  assert(blindSeen.requiemBlindScope.props.text:find(lang=='ru' and 'слух сохраняется' or 'hearing still works',1,true))
  assert(blindSeen.requiemBlindResistance and blindSeen.requiemBlindExperience)
  assert(not blindSeen.requiemBlindDuration and not blindSeen.requiemMindScaling and not blindSeen.requiemEmotionScaling)
  assert(blindSeen.requiemFinalCost.props.text:find('35',1,true) and not env.findNamedLayout(blindLayout,'effects'))
 end
 -- Silence is Expert and grows in duration only through Acoustic. Other
 -- families and modified Illusion cannot raise its ordinary duration.
 for _,case in ipairs({
  {base=100,modified=200,acoustic=false,duration='5',empowered='20',bonus='0'},
  {base=25,modified=200,acoustic=true,duration='6.25',empowered='12.5',bonus='25'},
  {base=50,modified=200,acoustic=true,duration='7.5',empowered='15',bonus='50'},
  {base=100,modified=0,acoustic=true,duration='10',empowered='20',bonus='100'},
 })do
  env.self={baseIllusion=case.base,modifiedIllusion=case.modified}
  env.perkActive=function(id)return case.acoustic and id=='requiem.illusion.acoustic_manipulation'
   or id=='requiem.illusion.emotional_manipulation' or id=='requiem.illusion.mind_manipulation'
   or id=='requiem.illusion.visual_manipulation'end
  local silenceId='requiem_illusion_silence_target'
  assert(presentation.get(silenceId).rank=='expert' and presentation.get(silenceId).school=='illusion')
  local silenceLayout={name='tooltip',content={{name='effects'}}}
  env.makeTooltipModifier(mw)(silenceId,silenceLayout)
  local silenceBlock=assert(env.findNamedLayout(silenceLayout,'requiemSpellInfo'));local silenceSeen={}
  for _,line in ipairs(silenceBlock.content)do
   assert(not silenceSeen[line.name]);silenceSeen[line.name]=line
   for row in line.props.text:gmatch('[^\n]+')do
    local _,length=row:gsub('[^\128-\191]','');assert(length<=58,'Silence overflow: '..row)
   end
   assert(not line.props.text:find('{[%w_]+}'))
  end
  assert(silenceSeen.requiemSilenceDuration.props.text:find(case.duration..(lang=='ru' and ' с.' or ' s.'),1,true))
  assert(silenceSeen.requiemSilenceEmpowered.props.text:find(case.empowered..(lang=='ru' and ' с.' or ' s.'),1,true))
  assert(silenceSeen.requiemSilenceScaling.props.text:find('+'..case.bonus..'%',1,true))
  assert(silenceSeen.requiemSilenceScope and silenceSeen.requiemSilenceResistance and silenceSeen.requiemSilenceExperience)
  assert(not silenceSeen.requiemSilencePower and not silenceSeen.requiemMindScaling and not silenceSeen.requiemEmotionScaling)
  assert(not silenceSeen.requiemChannelHold and not silenceSeen.requiemMaintainedToggle and not silenceSeen.requiemChannelUpkeep)
  assert(silenceSeen.requiemFinalCost.props.text:find('75',1,true) and not env.findNamedLayout(silenceLayout,'effects'))
  local description=silenceSeen.requiemDescription.props.text
  assert(description:find(lang=='ru' and 'Свитки' or 'Scrolls',1,true))
  assert(description:find(lang=='ru' and 'свидетелях' or 'witnessed',1,true))
  assert(silenceSeen.requiemSilenceResistance.props.text:find(lang=='ru' and 'длительность' or 'duration',1,true))
  assert(not silenceSeen.requiemSilenceResistance.props.text:find(lang=='ru' and 'порог' or 'ceiling',1,true))
 end
 env.self={baseIllusion=100,modifiedIllusion=200}
 -- Emotion is Mind's prerequisite, but contributes no additional Mind-family
 -- strength. MWE retains its existing preview of the potential empowered cast.
 for _,controlId in ipairs({'requiem_illusion_frenzy_target','requiem_illusion_sleep_touch','requiem_illusion_sleep_target','requiem_illusion_frenzy_mass','requiem_illusion_sleep_mass'})do
  local mindMeta=assert(presentation.get(controlId))
  assert(mindMeta.rank==(controlId=='requiem_illusion_sleep_mass' and 'expert'
   or (controlId=='requiem_illusion_sleep_target' or controlId=='requiem_illusion_frenzy_mass') and 'adept' or 'apprentice') and mindMeta.school=='illusion')
  local rangedSleep=controlId=='requiem_illusion_sleep_target'
  local massFrenzy=controlId=='requiem_illusion_frenzy_mass'
  local massSleep=controlId=='requiem_illusion_sleep_mass'
  local adeptPower=rangedSleep or massFrenzy or massSleep
  local prefix=balance.illusion.controls[controlId].tooltipPrefix
  for _,case in ipairs({
   {owned={['requiem.illusion.emotional_manipulation']=true},power='20',empowered='80',bonus='0'},
   {owned={['requiem.illusion.mind_manipulation']=true},power='40',empowered='80',bonus='100'},
   {owned={['requiem.illusion.mind_manipulation']=true,
    ['requiem.illusion.emotional_manipulation']=true},power='40',empowered='80',bonus='100'},
  })do
   env.perkActive=function(id)return case.owned[id]==true end
   local mindLayout={name='tooltip',content={{name='effects'}}}
   env.makeTooltipModifier(mw)(controlId,mindLayout)
   local mindBlock=assert(env.findNamedLayout(mindLayout,'requiemSpellInfo'))
   local mindSeen={}
   for _,line in ipairs(mindBlock.content)do
    assert(not mindSeen[line.name]);mindSeen[line.name]=line
    for row in line.props.text:gmatch('[^\n]+')do
     local _,length=row:gsub('[^\128-\191]','');assert(length<=58,controlId..' overflow: '..row)
    end
    assert(not line.props.text:find('{[%w_]+}') and not line.props.text:find('1000',1,true))
    assert(not line.props.text:find(lang=='ru' and 'Влияние на эмоции' or 'Emotional Manipulation',1,true))
   end
   local power=adeptPower and (case.power=='20' and '30' or '60') or case.power
   local empowered=adeptPower and '120' or case.empowered
   assert(mindSeen[prefix..'Power'].props.text:find(power,1,true))
   assert(mindSeen[prefix..'Power'].props.text:find('30',1,true))
   assert(mindSeen[prefix..'Empowered'].props.text:find(empowered,1,true))
   assert(mindSeen.requiemMindScaling.props.text:find('+'..case.bonus..'%',1,true))
   assert(not mindSeen.requiemEmotionScaling)
   assert(mindSeen[prefix..'Resistance'] and mindSeen[prefix..'Experience'])
   assert(mindSeen.requiemFinalCost.props.text:find(massSleep and '100' or massFrenzy and '75' or rangedSleep and '50' or '35',1,true))
   assert(not mindSeen.requiemFearTargetPower and not mindSeen.requiemCalmPower
    and not mindSeen.requiemCalmTargetPower)
   assert(not mindSeen.requiemMaintainedToggle and not mindSeen.requiemChannelUpkeep)
   if massSleep then
    assert(mindSeen.requiemSleepMassScope.props.text:find('20',1,true))
    assert(mindSeen.requiemSleepMassExperience.props.text:find(lang=='ru' and 'каждую' or 'each sleeping',1,true))
   elseif massFrenzy then
    assert(mindSeen.requiemFrenzyMassScope.props.text:find('20',1,true))
    assert(mindSeen.requiemFrenzyMassExperience.props.text:find(lang=='ru' and 'каждую' or 'each target',1,true))
    assert(mindSeen.requiemDescription.props.text:find(lang=='ru' and 'посторонними' or 'bystander',1,true))
    assert(not mindSeen.requiemFrenzyTargetPower and not mindSeen.requiemChannelHold)
   end
   assert(not env.findNamedLayout(mindLayout,'effects'))
  end
 end
 -- Pain's prerequisite perks do not increase Nightmare damage. The real
 -- shared preview supplies DPS and a distinct scaling row, without level text.
 for _,case in ipairs({
  {owned={['requiem.illusion.mind_manipulation']=true,['requiem.illusion.emotional_manipulation']=true},damage='5',bonus='0'},
  {owned={['requiem.illusion.pain_and_suffering']=true},damage='10',bonus='100'},
  {owned={['requiem.illusion.pain_and_suffering']=true,['requiem.illusion.mind_manipulation']=true,
   ['requiem.illusion.emotional_manipulation']=true},damage='10',bonus='100'},
 })do
  env.perkActive=function(id)return case.owned[id]==true end
  local nightmareLayout={name='tooltip',content={{name='effects'}}}
  env.makeTooltipModifier(mw)('requiem_illusion_nightmare',nightmareLayout)
  local nightmareBlock=assert(env.findNamedLayout(nightmareLayout,'requiemSpellInfo'));local nightmareSeen={}
  for _,line in ipairs(nightmareBlock.content)do
   assert(not nightmareSeen[line.name]);nightmareSeen[line.name]=line
   for row in line.props.text:gmatch('[^\n]+')do
    local _,length=row:gsub('[^\128-\191]','');assert(length<=58,'Nightmare overflow: '..row)
   end
   assert(not line.props.text:find('{[%w_]+}'))
  end
  assert(nightmareSeen.requiemNightmarePower.props.text:find(case.damage,1,true))
  assert(nightmareSeen.requiemNightmarePower.props.text:find('15',1,true))
  assert(nightmareSeen.requiemNightmareEmpowered.props.text:find('20',1,true))
  assert(nightmareSeen.requiemNightmareScaling.props.text:find('+'..case.bonus..'%',1,true))
  assert(nightmareSeen.requiemNightmareScope and nightmareSeen.requiemNightmareResistance
   and nightmareSeen.requiemNightmareExperience and not nightmareSeen.requiemEmotionScaling and not nightmareSeen.requiemMindScaling)
  assert(nightmareSeen.requiemFinalCost.props.text:find('75',1,true))
  assert(not env.findNamedLayout(nightmareLayout,'effects'))
  assert(presentation.get('requiem_illusion_nightmare').rank=='expert')
 end
 env.types.NPC.stats.skills.illusion=nil;env.self=nil;env.perkActive=nil
end
-- Hovering must not compound a discount or erase the cached legacy upkeep.
-- The previous unconditional format(nil) aborted MWE tooltip construction.
local telekinesis=balance.telekinesis.spellId
for _,mode in ipairs({'normal','missing','normal'})do
 costMode=mode
 for _=1,5 do
  local layout={name='tooltip',content={{name='effects'}}}
  local original=presentation.get(telekinesis).upkeep
  env.makeTooltipModifier(mw)(telekinesis,layout)
  local block=assert(env.findNamedLayout(layout,'requiemSpellInfo'))
  local label
  for _,line in ipairs(block.content)do
   assert(type(line)=='table' and line.props and line.props.text)
   if line.name=='requiemChannelUpkeep' then label=line.props.text end
  end
  assert(original==balance.telekinesis.magickaPerSecond)
  assert(presentation.get(telekinesis).upkeep==original,'tooltip mutated shared upkeep')
  assert(label and (mode=='missing' and label==env.l10n('SpellUpkeepUnavailable')
   or mode=='normal' and label:find('5.00',1,true)),mode)
 end
end
costMode='normal'
assert(presentation.get('vanilla_fireball')==nil and env.breakdown('vanilla_fireball')==nil)
assert(presentation.wrap('Привет мир\nСледующая строка')=='Привет мир\nСледующая строка')
package.loaded['openmw.types']={NPC={stats={skills={restoration=function(actor)
 return {base=actor.baseSkill,modified=200} end}}}}
env.self={baseSkill=100}
env.perkActive=function(id)return id=='requiem.restoration.improved_healing'
 or id=='requiem.restoration.respite' or id=='requiem.restoration.exorcism' end
for _,row in ipairs({
 {'requiem_rest_heal_self_1','requiemConcentration','12.5'},
 {'requiem_rest_healing_touch_1','requiemConcentration','6.25'},
 {'requiem_rest_heal_self_2','requiemHealSelfInstant','50'},
 {'requiem_rest_healing_aura_1','requiemHealingAura','0.25'},
 {'requiem_rest_healing_aura_2_touch','requiemHealingAura','2.5'},
 {'requiem_rest_sunfire','requiemSunDamage','62.5'},
 {'requiem_rest_sunburst','requiemSunDamage','125'},
}) do
 local layout={name='tooltip',content={{name='effects'}}}
 env.makeTooltipModifier(mw)(row[1],layout)
 local block=assert(env.findNamedLayout(layout,'requiemSpellInfo'))
 local seen={}
 for _,line in ipairs(block.content)do seen[line.name]=line.props.text end
 assert(seen[row[2]] and seen[row[2]]:find(row[3],1,true),row[1]..' preview')
 assert((seen.requiemRestorationRespite~=nil)==(catalog.get(row[1]).tags.restorationHealing==true))
end
print('PASS: all'..#ids..' spells x RU/EN; descriptions, common layout,30channel upkeep, legacy rank/cost fallback, no markers/duplicates/unresolved parameters; UTF-8 line width; unrelated spells untouched')
