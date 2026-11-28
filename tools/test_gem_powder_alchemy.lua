-- Actual matrix, ingredient filters, knowledge/tasting and brewing authority.
local report = print
local function read(path)
    local f = assert(io.open(path)); local text = f:read('*a'); f:close(); return text
end
local function copy(value)
    if type(value) ~= 'table' then return value end
    local out = {}; for key, v in pairs(value) do out[key] = copy(v) end; return out
end
local function compiled(source, env)
    local chunk = assert(loadstring(source))
    setfenv(chunk, setmetatable(env, { __index = _G })); return chunk()
end
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.alchemyMvp
local powders = require('scripts.Requiem.gem_powder_catalog').powders
local data = require('scripts.Requiem.alchemy_mvp_data')
local db = require('scripts.Requiem.ingredient_database')
local effects = require('scripts.Requiem.alchemy_mvp_effects')
local potions = require('scripts.Requiem.potion_catalog')
local pricing = require('scripts.Requiem.potion_balance_rules')
-- Independent accepted four-slot matrix; output IDs and slots are not inferred
-- from the data under test. Raw gemstone IDs remain resources, never recipes.
local expected = {
    diamond = {'ingred_diamond_01',250,'fortifyMagicka:3,lockpickingPrecision:3,resistMagic:2,spellAbsorption:1'},
    ruby = {'ingred_ruby_01',200,'restoreHealth:3,restoreStamina:3,meleeDamage:2,resistFire:2'},
    emerald = {'ingred_emerald_01',150,'staminaRegeneration:3,waterBreathing:3,restoreStamina:2,resistPoison:2'},
    pearl = {'ingred_pearl_01',100,'waterBreathing:2,resistPoison:2,restoreHealth:1,magickaRegeneration:1'},
    amber = {'ab_ingmine_amber_01',75,'fortifyHealth:2,healthRegeneration:2,resistShock:1,lingeringDamageHealth:1'},
    amethyst = {'ab_ingmine_amethyst_01',200,'magickaRegeneration:3,spellCostReduction:3,resistMagic:2,fortifyMagicka:2'},
    blackpearl = {'ab_ingmine_blackpearl_01',300,'spellAbsorption:3,invisibility:3,waterBreathing:2,lingeringDamageHealth:2'},
    blacktourmaline = {'ab_ingmine_blacktourmaline_01',125,'resistPoison:3,resistMagic:2,impactResistance:2,spellAbsorption:1'},
    bluediamond = {'ab_ingmine_bluediamond',300,'restoreMagicka:3,magickaRegeneration:3,resistFrost:2,fortifyMagicka:2'},
    firejade = {'ab_ingmine_firejade_01',150,'resistFire:3,fortifyHealth:2,impactResistance:2,restoreHealth:1'},
    garnet = {'ab_ingmine_garnet_01',125,'fortifyStamina:3,meleeDamage:2,restoreStamina:2,lingeringDamageHealth:1'},
    goldpearl = {'ab_ingmine_goldpearl_01',200,'healthRegeneration:3,fortifyHealth:3,waterBreathing:2,resistMagic:1'},
    peridot = {'ab_ingmine_peridot_01',150,'marksmanDamage:3,movementSpeed:2,restoreStamina:2,resistPoison:1'},
    reddiamond = {'ab_ingmine_reddiamond',300,'meleeDamage:3,impactResistance:3,fortifyHealth:2,fortifyStamina:2'},
    sapphire = {'ab_ingmine_sapphire_01',150,'resistFrost:3,restoreMagicka:2,magickaRegeneration:2,waterBreathing:1'},
    topaz = {'ab_ingmine_topaz_01',125,'resistShock:3,block:2,carryWeight:2,lockpickingPrecision:1'},
    tourmaline = {'ab_ingmine_tourmaline_01',125,'resistPoison:2,resistShock:2,impactResistance:2,staminaRegeneration:2'},
}
assert(#powders == 17 and db.catalog.counts.requiem == 25 and db.catalog.counts.total == 950)
local seen, sourceCounts, powderIds = {}, { Morrowind = 0, ['OAAB Data'] = 0 }, {}
for _, powder in ipairs(powders) do
    local spec = assert(expected[powder.key], 'unapproved powder '..tostring(powder.key))
    assert(not seen[powder.key]); seen[powder.key] = true
    assert(powder.inputId == spec[1] and powder.inputValue == spec[2])
    assert(powder.resultId == 'requiem_gem_powder_'..powder.key)
    assert(powder.nameKey == 'GemPowder'..powder.key:sub(1,1):upper()..powder.key:sub(2))
    local source = powder.inputId:sub(1,3) == 'ab_' and 'OAAB Data' or 'Morrowind'
    assert(powder.source == source); sourceCounts[source] = sourceCounts[source] + 1
    local row = assert(data.get(powder.resultId:upper()))
    assert(row.source == 'Requiem' and row.fallbackName == powder.nameKey and #row.effects == 4)
    local matrix, strong = {}, 0
    for slot, effect in ipairs(row.effects) do
        assert(effect.slot == slot and effects.get(effect.key))
        matrix[#matrix+1] = effect.key..':'..effect.potency
        if effect.potency == 3 then strong = strong + 1 end
    end
    assert(table.concat(matrix, ',') == spec[3] and strong <= 2)
    assert(db.isAlchemyIngredient({id='runtime-object',recordId=powder.resultId}))
    assert(not db.isNonAlchemy(powder.resultId) and not db.isMiscRouted(powder.resultId))
    assert(db.sourceInfo(powder.resultId).sourceGroup == 'requiem')
    assert(db.isGemstone(powder.inputId) and db.isMiscRouted(powder.inputId))
    assert(not db.isAlchemyIngredient(powder.inputId) and not data.get(powder.inputId))
    powderIds[powder.key] = powder.resultId
end
for key in pairs(expected) do assert(seen[key], 'missing powder '..key) end
assert(sourceCounts.Morrowind == 4 and sourceCounts['OAAB Data'] == 13)
local ingredientCount = 0; for _ in pairs(data.ingredients) do ingredientCount = ingredientCount + 1 end
assert(ingredientCount == 96)

local records, apparatus, events, magicRecords = {}, {}, {}, {}
local serial, generated = 0, 0
local function L(key, params)
    if params then return (params.quality or '')..': '..(params.effects or params.effect or key) end
    return key
end
for key, def in pairs(effects.effects) do
    magicRecords[def.magicEffectId] = {name=key,icon='effect-icon:'..key}
end
local core = {l10n=function() return L end,magic={effects={records=magicRecords}}}
local types = {Actor={},Player={},NPC={stats={skills={}}},Apparatus={},Ingredient={},Potion={records=records}}
types.Player.objectIsInstance = function(a) return a and a.isPlayer == true end
types.Actor.inventory = function(a) return a.inv end
types.NPC.stats.skills.alchemy = function(a) return a.skill end
types.Apparatus.record = function(id) return apparatus[id] end
types.Apparatus.records = apparatus
types.Apparatus.objectIsInstance = function(o) return o and o.type == types.Apparatus end
types.Ingredient.objectIsInstance = function(o) return o and o.type == types.Ingredient end
types.Potion.createRecordDraft = function(draft)
    assert(draft.template); local record = copy(draft.template)
    for k,v in pairs(draft) do if k ~= 'template' then record[k] = copy(v) end end; return record
end
local world = {}
world.createRecord = function(draft)
    generated = generated + 1; local record = copy(draft)
    record.id = 'Generated:powder:'..generated; records[record.id] = record; return record
end
world.createObject = function(id, count)
    assert(records[id] or data.get(id) or apparatus[id] or db.isGemstone(id), 'unknown fixture '..id)
    serial = serial + 1
    local object = {id='object:'..serial,recordId=id,count=count,
        type=apparatus[id] and types.Apparatus or (data.get(id) or db.isGemstone(id)) and types.Ingredient or types.Potion}
    function object:isValid() return self.count > 0 end
    function object:remove(n) assert(self.count >= (n or self.count)); self.count = self.count - (n or self.count) end
    function object:moveInto(inv) self.parentContainer=inv.actor; inv.objects[#inv.objects+1]=self end
    return object
end
local interfaces = {}
package.loaded['openmw.core'] = core
package.loaded['openmw.types'] = types
package.loaded['openmw.world'] = world
package.loaded['openmw.interfaces'] = interfaces
package.loaded['openmw.content'] = {RANGE={Self=0},magicEffects={records={}},potions={records=records}}
package.loaded['scripts.Requiem.debug_log'] = {enabled=function() return false end,print=function() end}
dofile('scripts/Requiem/potion_catalog_content.lua').engineHandlers.onContentFilesLoaded()
local actor = {isPlayer=true,recordId='player',skill={base=75,modified=75}}
actor.inv = {actor=actor,objects={}}
function actor.inv:countOf(id)
    local count=0; for _,object in ipairs(self.objects) do if object.recordId==id then count=count+object.count end end; return count
end
function actor.inv:findAll(id)
    local found={}; for _,object in ipairs(self.objects) do if object.recordId==id then found[#found+1]=object end end; return found
end
function actor:sendEvent(name, result) events[#events+1] = {name=name,result=result} end
local function own(id, count) local object=world.createObject(id,count or 1); object:moveInto(actor.inv); return object end

-- Execute the real Inventory Extender Ingredient filter registration in isolation.
local ingredientCategory
local filterSource = assert(read('scripts/Requiem/inventory_extender_integration.lua'):match(
    '(local oldIngredient =.-)\n    %-%- Extend the existing Misc'))
compiled(filterSource, {I={InventoryExtender={getCategory=function() return {} end,
    registerCategory=function(category) ingredientCategory=category end}},types=types,ingredientDb=db,ingredientVisual={}})
for _,powder in ipairs(powders) do
    assert(ingredientCategory.filter(world.createObject(powder.resultId,1)))
    assert(not ingredientCategory.filter(world.createObject(powder.inputId,1)))
end

-- Actual PLAYER slot discovery and filters: unknown slots never expose keys or potency.
local playerSource = read('scripts/Requiem/alchemy_mvp_player.lua')
local knowledge = {}
local knowledgeSource = assert(playerSource:match('(local function effectKnown%b().-)\nlocal function ingredientRecord'))
local filtering = assert(playerSource:match('(local function knownEffectFilters%b().-)\nlocal function numberText'))
local api = compiled(knowledgeSource..'\n'..filtering..
    '\nreturn {slots=ingredientEffectSlots,learn=learnSlot,known=knownIngredientEffects,copy=copyKnowledge,filters=knownEffectFilters,filter=filterInventoryRows}',
    {cfg=cfg,knowledge=knowledge,data=data,effectCatalog=effects,core=core,L=L,
        lower=function(value) return value:lower() end,texture=function(path) return path end})
assert(cfg.allEffectsKnownForMvp == false)
local tasting
interfaces.ItemUsage = {addHandlerForType=function(kind, handler) assert(kind==types.Ingredient); tasting=handler end}
dofile('scripts/Requiem/alchemy_ingredient_usage_global.lua')
local inventoryRows = {}
for _,powder in ipairs(powders) do
    local before = api.slots(powder.resultId)
    assert(#before==4)
    for _,slot in ipairs(before) do assert(not slot.known and not slot.key and not slot.potency) end
    local object = own(powder.resultId,2)
    assert(tasting(object,actor)==false and object.count==1)
    local event=events[#events]
    assert(event.name=='RequiemAlchemyIngredientTasted' and event.result.recordId==powder.resultId
        and event.result.slot==1 and event.result.effectKey==powder.effects[1].key)
    assert(api.learn(event.result.recordId,event.result.slot))
    local after=api.slots(powder.resultId)
    assert(after[1].known and after[1].key==powder.effects[1].key and after[1].potency==powder.effects[1].potency)
    for slot=2,4 do assert(not after[slot].known and not after[slot].key) end
    inventoryRows[#inventoryRows+1]={recordId=powder.resultId,row=data.get(powder.resultId)}
end
assert(#api.filter(inventoryRows,'invisibility')==0,'hidden higher slots cannot filter ingredients')
assert(api.learn(powderIds.blackpearl,2))
assert(#api.filter(inventoryRows,'invisibility')==1 and #api.known(powderIds.blackpearl)==2)
assert(not api.learn(powderIds.blackpearl,2),'discovery remains once per slot')
local savedKnowledge=api.copy(knowledge)
assert(savedKnowledge[powderIds.blackpearl][1] and savedKnowledge[powderIds.blackpearl][2]
    and not savedKnowledge[powderIds.blackpearl][3])
local raw=own('ingred_ruby_01',2); local eventCount=#events
assert(tasting(raw,actor)==nil and raw.count==2 and #events==eventCount,'native raw gem use stays untouched')
local failed={recordId=powderIds.ruby,remove=function() return false end}
assert(tasting(failed,actor)==false and #events==eventCount,'failed tasting cannot reveal knowledge')

-- Real crafting authority: exclusive routes, hidden weak links, skill/perk/tool caps,
-- potion/poison separation and current save/load of a new powder mixture.
interfaces.ItemUsage = nil
local global=dofile('scripts/Requiem/alchemy_mvp_global.lua')
local tools={}
for _,kind in ipairs({'mortar','retort','alembic','calcinator'}) do
    local id='test_'..kind..'_powder'; apparatus[id]={id=id,quality=1}
    cfg.apparatusTierCaps[id]='exclusive'; tools[kind]=id; own(id)
end
local function perk(tier)
    global.eventHandlers.RequiemAlchemyPerkCapChanged({actor=actor,canBrew=true,potionTierKey=tier,poisonTierKey=tier})
end
local function request(a,b,kind)
    own(a); own(b)
    local counts={actor.inv:countOf(a),actor.inv:countOf(b)}
    global.eventHandlers.RequiemAlchemyMvpCraft({actor=actor,token=serial,ingredients={a,b},craftKind=kind or 'potion',
        apparatusId=tools.mortar,toolIds={retort=tools.retort,alembic=tools.alembic,calcinator=tools.calcinator}})
    local event=events[#events]; assert(event.name=='RequiemAlchemyMvpCraftResult')
    local result=event.result
    for i,id in ipairs({a,b}) do assert(actor.inv:countOf(id)==counts[i]-(result.ok and 1 or 0)) end
    if result.ok then
        local record=assert(records[result.potionId])
        assert(actor.inv:countOf(result.potionId)>0 and record.weight==0.5)
        assert(record.value==pricing.mixtureValue(result.effectKeys,result.tierKey))
        for _,discovery in ipairs(result.discovery) do api.learn(discovery.recordId,discovery.slot) end
    end
    return result
end
local function single(a,b,key,tier)
    local result=request(a,b)
    assert(result.ok,tostring(result.reason)); assert(result.tierKey==tier and #result.effectKeys==1 and result.effectKeys[1]==key)
    assert(result.potionId==potions.recordId(key,tier)); return result
end
perk('exclusive')
single(powderIds.ruby,'ingred_resin_01','restoreHealth','exclusive')
single(powderIds.emerald,'ingred_resin_01','staminaRegeneration','exclusive')
single(powderIds.diamond,'ingred_kresh_fiber_01','lockpickingPrecision','exclusive')
single(powderIds.bluediamond,'ingred_void_salts_01','restoreMagicka','exclusive')
actor.skill.modified=25
local locked=request(powderIds.amethyst,'ingred_bittergreen_petals_01')
assert(not locked.ok and locked.reason=='no_common_effect')
actor.skill.modified=50
single(powderIds.amethyst,'ingred_bittergreen_petals_01','spellCostReduction','exclusive')
actor.skill.modified=75
perk('standard'); single(powderIds.ruby,'ingred_resin_01','restoreHealth','standard')
perk('exclusive'); cfg.apparatusTierCaps[tools.retort]='cheap'
single(powderIds.ruby,'ingred_resin_01','restoreHealth','cheap')
cfg.apparatusTierCaps[tools.retort]='exclusive'
local mixed=request(powderIds.diamond,'ingred_comberry_01')
assert(mixed.ok and mixed.ingredientTier=='bargain' and mixed.tierKey=='bargain')
assert(table.concat(mixed.effectKeys,',')=='fortifyMagicka,spellAbsorption','weakest matching effect still limits all effects')
local saved, beforeGenerated=global.engineHandlers.onSave(),generated
global=dofile('scripts/Requiem/alchemy_mvp_global.lua'); global.engineHandlers.onLoad(saved); perk('exclusive')
local repeated=request(powderIds.diamond,'ingred_comberry_01')
assert(repeated.ok and repeated.potionId==mixed.potionId and generated==beforeGenerated)
local automaticPoison=request(powderIds.amber,powderIds.blackpearl)
assert(automaticPoison.ok and #automaticPoison.effectKeys==1 and automaticPoison.effectKeys[1]=='lingeringDamageHealth',
    'A harmful-only recipe becomes a poison without selecting a brewing mode')
actor.skill.modified=50
local poisonLocked=request(powderIds.amber,powderIds.blackpearl,'poison')
assert(not poisonLocked.ok and poisonLocked.reason=='no_common_effect')
actor.skill.modified=75
local poison=request(powderIds.amber,powderIds.blackpearl,'poison')
assert(poison.ok and poison.tierKey=='cheap' and #poison.effectKeys==1 and poison.effectKeys[1]=='lingeringDamageHealth')
local rawCraft=request('ingred_ruby_01','ingred_resin_01')
assert(not rawCraft.ok and rawCraft.reason=='unsupported_ingredient:ingred_ruby_01')
report('PASS: 17 accepted powder matrices/68 slots, 4 base +13 OAAB inputs, Requiem provenance, actual ingredient filter and original gem resource routing')
report('PASS: actual tasting/PLAYER discovery, hidden effect filtering, knowledge copies and raw gemstone use preservation')
report('PASS: actual powder brewing, exclusive singles, weakest shared effect, skill/perk/tool caps, automatic potion/poison classification and current mixture cache reload')
