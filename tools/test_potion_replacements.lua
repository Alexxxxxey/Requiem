-- The approved CSV is an independent policy fixture. Exercise the real mapping,
-- LOAD adapter, poison selectors and positive-potion priority consumer.
local report=print
local catalog=require('scripts.Requiem.potion_catalog')
local replacements=require('scripts.Requiem.potion_replacements')
local effects=require('scripts.Requiem.alchemy_mvp_effects')
local poisonRules=require('scripts.Requiem.weapon_poison_rules')
local balance=require('scripts.Requiem.balance_config')
local fixture=assert(io.open('tools/fixtures/potion_replacements_approved.csv','r'))
local approved,protected,allIds={},{},{}
local statusCounts={}
assert(fixture:read('*l'):gsub('\r','')=='source_id,status,target_key,target_tier')
for line in fixture:lines() do
 local id,status,key,tier=line:gsub('\r',''):match('^([^,]+),([^,]+),([^,]*),([^,]*)$')
 assert(id and not allIds[id:lower()],'malformed/duplicate approved row: '..line)
 id=id:lower();allIds[id]=true;statusCounts[status]=(statusCounts[status] or 0)+1
 if status=='PROPOSED' or status=='PROPOSED_ALIAS' then approved[id]={effectKey=key,tierKey=tier}
 elseif status=='EXCLUDE' or status=='REVIEW' then protected[id]=status end
end
fixture:close()
local function count(map) local n=0;for _ in pairs(map) do n=n+1 end;return n end
assert(count(allIds)==675 and count(approved)==396 and count(protected)==150)
assert(statusCounts.EXCLUDE==139 and statusCounts.REVIEW==11)
assert(count(replacements.aliases)==396 and count(replacements.protected)==150)
local targets={}
for id,expected in pairs(approved) do
 local actual=assert(replacements.get(id),'approved alias absent: '..id)
 assert(actual.effectKey==expected.effectKey and actual.tierKey==expected.tierKey,id)
 assert(replacements.get(id:upper())==actual,'record identity must be case insensitive')
 local target=assert(catalog.recordId(expected.effectKey,expected.tierKey))
 assert(replacements.targetId(id)==target and replacements.targetId(id:upper())==target,id)
 targets[target]=true
end
for id in pairs(replacements.aliases) do assert(approved[id],'unapproved alias: '..id) end
for id in pairs(protected) do
 assert(replacements.protected[id] and replacements.get(id)==nil and replacements.targetId(id)==nil,id)
end
for id in pairs(replacements.protected) do assert(protected[id],'unapproved protected record: '..id) end
assert(replacements.targetId('unknown_mod_unique_potion')==nil)
assert(replacements.targetId(nil)==nil)
assert(replacements.protected.p_heroism_s,'Heroism remains reviewed/protected')
local canonicalIds={}
for key in pairs(catalog.lines) do
 for _,tier in ipairs(catalog.tiers(key)) do canonicalIds[catalog.recordId(key,tier)]=true end
end
assert(count(catalog.lines)==33 and count(canonicalIds)==153)
for id in pairs(targets) do assert(canonicalIds[id],'alias target is not canonical: '..id) end

local function copy(value)
 if type(value)~='table' then return value end
 local out={};for k,v in pairs(value) do out[k]=copy(v) end;return out
end
local function equal(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~='table' then return a==b end
 for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local tierNames={AlchemyMvpTierBargain='TIER_bargain',AlchemyMvpTierCheap='TIER_cheap',
 AlchemyMvpTierStandard='TIER_standard',AlchemyMvpTierQuality='TIER_quality',AlchemyMvpTierExclusive='TIER_exclusive'}
local function L(key,params)
 if not params then return tierNames[key] or key end
 local name=params.effect or params.effects or key
 if key:find('Fixed',1,true) then return name end
 return params.quality and (params.quality..': '..name) or name
end
local core={l10n=function() return L end}
package.loaded['openmw.core']=core
package.loaded['scripts.Requiem.debug_log']={print=function() end,enabled=function() return false end}
local comparable={'name','model','icon','weight','value','effects','isAutocalc'}
local function loadScenario(include,scriptedId)
 local records,writes,untouched={},{},{}
 for id in pairs(approved) do
  if include(id) then
   records[id]={id=id,name='Original '..id,model='original.nif',icon='original.dds',
    weight=9,value=9999,isAutocalc=true,effects={{id='reflect',duration=300,magnitudeMin=90,magnitudeMax=90}}}
   if id==scriptedId then records[id].mwscript='QuestSideEffect';untouched[id]=records[id] end
  end
 end
 for id in pairs(protected) do
  records[id]={id=id,name='Protected '..id,weight=1,value=17,effects={{id='restorehealth',duration=3}}}
  untouched[id]=records[id]
 end
 records.unknown_mod_unique_potion={id='unknown_mod_unique_potion',name='Named unique potion',effects={{id='reflect'}}}
 untouched.unknown_mod_unique_potion=records.unknown_mod_unique_potion
 -- A typed native template merges into the existing source ID. Every write gets
 -- its own immutable effects snapshot rather than sharing the template table.
 local store=setmetatable({},{__index=function(_,id) return records[id:lower()] end,
  __newindex=function(_,id,draft)
   local rec=copy(draft.template or {})
   for k,v in pairs(draft) do if k~='template' then rec[k]=copy(v) end end
   rec.id=id:lower();records[rec.id]=rec;writes[rec.id]=(writes[rec.id] or 0)+1
  end})
 package.loaded['openmw.content']={RANGE={Self=0},magicEffects={records={}},potions={records=store}}
 local loader=dofile('scripts/Requiem/potion_catalog_content.lua')
 loader.engineHandlers.onContentFilesLoaded()
 for id,old in pairs(untouched) do
  if id=='p_sinyaramen_unique' or id=='p_quarrablood_unique' then
   local profile=balance.alchemyMvp.uniquePotionOverrides[id]
   local new=records[id]
   assert(new.name==old.name and new.weight==old.weight and new.value==old.value)
   assert(#new.effects==1 and new.effects[1].id==balance.pureBonuses.effects[profile.effectKey].id)
   assert(writes[id]==1,'only the two approved quest bottles override this protected source')
  elseif id==balance.alchemyMvp.telvanniBugMusk.recordId or id==balance.alchemyMvp.skooma.recordId then
   local special=id==balance.alchemyMvp.skooma.recordId and balance.alchemyMvp.skooma or balance.alchemyMvp.telvanniBugMusk
   local new=records[id]
   assert(new.name==old.name and new.weight==old.weight and new.value==old.value)
   assert(#new.effects==1 and new.effects[1].id==special.effectId)
   assert(writes[id]==1,'one LOAD override per approved special bottle')
  else assert(records[id]==old,'script/protected/unique source changed: '..id) end
 end
 for id,row in pairs(approved) do
  if include(id) and id~=scriptedId then
   local source=assert(records[id]);local target=assert(records[replacements.targetId(id)])
   assert(source.id==id,'world placements must retain their source record ID')
   for _,field in ipairs(comparable) do assert(equal(source[field],target[field]),id..' field '..field) end
   assert(not source.mwscript or source.mwscript=='','canonical potion must not inherit a source script')
   assert(writes[id]==1,'one LOAD override per authored source')
  elseif not include(id) then
   assert(records[id]==nil and writes[id]==nil,'missing mod potion must not be created: '..id)
  end
 end
 for id in pairs(canonicalIds) do assert(records[id] and writes[id]==1,id) end
 return records,writes
end
local missing='t_com_potion_sanctuary_s'
local scripted='p_light_s'
assert(approved[missing] and approved[scripted],'test fixtures must be approved aliases')
local records,writes=loadScenario(function(id) return id~=missing end,scripted)
assert(count(writes)==153+15+394+4,'153 canonical,15 internal drink payloads,394 eligible aliases and four approved special/quest overrides')
local baseOnly=loadScenario(function(id) return not id:match('^t_') and not id:match('^ab_') end)
for id in pairs(approved) do if id:match('^t_') or id:match('^ab_') then assert(baseOnly[id]==nil,id) end end
for id,row in pairs(approved) do
 local rec=records[id]
 if rec and id~=scripted then
  local bottle=poisonRules.bottle(rec)
  if effects.isPoison(row.effectKey) then
   assert(bottle and #bottle.keys==1 and bottle.keys[1]==row.effectKey,id)
   assert(bottle.effects[1].id==effects.get(row.effectKey).magicEffectId,id)
  else assert(bottle==nil,'ordinary positive alias accidentally became a weapon poison: '..id) end
 end
end

-- Consume an alias before its inventory ID is converted. Authored tier identity
-- must win even if a later value/weight adjustment makes economic inference fail.
local alias='p_reflection_q'
assert(replacements.get(alias).effectKey=='spellAbsorption')
records[alias].weight=123;records[alias].value=456
local sourceEffect=records[alias].effects[1]
assert(sourceEffect.id~='reflect','the approved replacement must not issue native Reflect')
local builtinPairs=pairs
pairs=function(value)
 local mt=getmetatable(value)
 if type(mt)=='table' and mt.__pairs then return mt.__pairs(value) end
 return builtinPairs(value)
end
local rows,removals,additions,calls={},{},{},{}
local native=setmetatable({},{__pairs=function() return next,rows,nil end})
native.getByActiveSpellId=function(_,id) return rows[id] end
native.remove=function(_,id) removals[#removals+1]=id end
native.add=function(_,options)
 assert(options.stackable and options.ignoreResistances and options.ignoreReflect and options.ignoreSpellAbsorption)
 calls[#calls+1]=options;local id='priority:'..#calls
 additions[#additions+1]={id=id,recordId=options.id};return id
end
package.loaded['openmw.self']={id='player'}
package.loaded['openmw.types']={Actor={activeSpells=function() return native end},Potion={records=records}}
package.loaded['scripts.Requiem.consumable_database']={isBeverage=function() return false end,isSkooma=function() return false end}
local priority=dofile('scripts/Requiem/potion_effect_priority_player.lua')
local function consume(id,activeId)
 local rec=assert(records[id]);rows[activeId]={id=id,activeSpellId=activeId,name=rec.name,temporary=true,effects=copy(rec.effects)}
end
local function update()
 priority.engineHandlers.onUpdate(1)
 for _,id in ipairs(removals) do rows[id]=nil end
 for _,addition in ipairs(additions) do
  consume(addition.recordId,addition.id)
 end
 removals,additions={},{}
end
consume(alias,'native:alias');update();update();update()
assert(#calls==1 and calls[1].id==catalog.recordId('spellAbsorption','quality'),'positive alias lost its approved tier before ID normalization')
local state=priority.engineHandlers.onSave().managed.spellAbsorption
assert(state and state.tierKey=='quality')
local poisonAlias='p_burden_s'
consume(poisonAlias,'native:poison');update();update()
assert(rows['native:poison'] and #calls==1,'positive priority layer must not dismantle poison selector sources')
pairs=builtinPairs
report('PASS: approved396 alias/150 protection oracle,153 canonical LOAD templates, missing mods/script guards, poison selectors, positive alias tier priority')
