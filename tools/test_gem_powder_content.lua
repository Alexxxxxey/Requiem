-- Actual LOAD creation followed by actual ingredient authority; mocked stores.
local report = print
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.crafting.gemPowders
local catalog = require('scripts.Requiem.gem_powder_catalog')
local backing, writes = {}, 0
local function clone(t)
    local out = {}
    for k, v in pairs(t or {}) do out[k] = v end
    return out
end
local store = setmetatable({}, {
    __index = function(_, id) return backing[id] end,
    __newindex = function(_, id, draft)
        local record = clone(draft.template)
        for k, v in pairs(draft) do if k ~= 'template' then record[k] = v end end
        record.id = id
        backing[id] = record
        writes = writes + 1
    end,
})
local bone = {id='ingred_bonemeal_01',name='Bonemeal',weight=0.2,value=2,
    model='meshes/n/ingred_blonemeal_01.nif',icon='icons/n/tx_bonemeal_01.dds',
    effects={{id='restorefatigue'},{id='telekinesis'},{id='drainfatigue'},{id='burden'}}}
local flour = {id='t_ingfood_flour_01',name='Flour',weight=0.1,value=2,
    model='meshes/sky/n/sky_ingred_flour_01.nif',icon='icons/sky/n/tx_ingred_flour_01.dds',
    effects={{id='fortifyfatigue'},{id='restorefatigue'}}}
local function reset(oaab, td)
    backing = {ingred_bonemeal_01=clone(bone)}
    if td then backing.t_ingfood_flour_01=clone(flour) end
    for _, row in ipairs(catalog.powders) do
        if oaab or row.source=='Morrowind' then
            backing[row.inputId]={id=row.inputId,value=row.inputValue,effects={{id='fortifyfatigue'}}}
        end
    end
    writes = 0
end
local content = {ingredients={records=store},
    magicEffects={records={restorefatigue={id='restorefatigue'}}},
    gameSettings={records={fWortChanceValue=15}}}
package.loaded['openmw.content'] = content
package.loaded['openmw.core'] = {l10n=function() return function(key) return 'L:'..key end end}
package.loaded['scripts.Requiem.debug_log'] = {enabled=function() return false end,print=function() end}
local loader = dofile('scripts/Requiem/gem_powder_content.lua').engineHandlers.onContentFilesLoaded
reset(true,true)
loader()
assert(writes==17)
for _, row in ipairs(catalog.powders) do
    local record=assert(backing[row.resultId])
    assert(record.name=='L:'..row.nameKey and record.weight==cfg.portionWeight)
    assert(record.model=='meshes/Requiem/gem_powder_'..row.key..'.nif')
    assert(record.icon=='icons/Requiem/gem_powder_'..row.key..'.png')
    assert(record.value*cfg.yield<=row.inputValue and record.value==math.floor(row.inputValue/cfg.yield))
    assert(record.script==nil and record.effects==backing.ingred_bonemeal_01.effects)
end
assert(backing.ingred_bonemeal_01.name==bone.name and #bone.effects==4)
assert(backing.t_ingfood_flour_01.name==flour.name and #flour.effects==2)
-- Re-registering stable content IDs does not create inventory objects/variants.
loader(); assert(writes==34)
local classify = dofile('scripts/Requiem/ingredient_effect_suppression.lua').engineHandlers.onContentFilesLoaded
classify()
for _, row in ipairs(catalog.powders) do
    local record=assert(backing[row.resultId])
    assert(#record.effects==1 and record.effects[1].id=='requiem_alchemy_native_marker')
    assert(record.name=='L:'..row.nameKey and record.model=='meshes/Requiem/gem_powder_'..row.key..'.nif')
    assert(record.icon=='icons/Requiem/gem_powder_'..row.key..'.png')
end
local marker=assert(content.magicEffects.records.requiem_alchemy_native_marker)
assert(marker.harmful==false and marker.hasMagnitude==false and marker.hasDuration==false)
assert(marker.allowsSpellmaking==false and marker.allowsEnchanting==false)
-- Input prices are read from winning installed records, not frozen source gold.
reset(true,true); backing.ingred_ruby_01.value=203
loader(); assert(backing.requiem_gem_powder_ruby.value==50)
-- Configurable batch size also governs the value bound.
local original=cfg.yield;cfg.yield=8
loader();assert(backing.requiem_gem_powder_ruby.value==25)
cfg.yield=original
-- Missing optional OAAB inputs omit only their powders. Own visual paths do
-- not read source TD records; distribution retains the documented TD dependency.
reset(false,false);loader();assert(writes==4)
for _, row in ipairs(catalog.powders) do
    local record=backing[row.resultId]
    if row.source=='Morrowind' then
        assert(record and record.model=='meshes/Requiem/gem_powder_'..row.key..'.nif'
            and record.icon=='icons/Requiem/gem_powder_'..row.key..'.png')
    else assert(record==nil) end
end
cfg.enabled=false;reset(true,true);loader();assert(writes==0);cfg.enabled=true
report('PASS:17stable LOAD ingredients, distinct owned model/icon references, current gold/no grinding profit, missing optional gems, inert native arrays and no source mutation')
