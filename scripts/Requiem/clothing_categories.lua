-- Authored clothing subtypes in addition to the native OpenMW Clothing.TYPE values.
local categories = {
    req_ahem_robert_wrap = 'Dress',
    req_ahem_robert_linen = 'Dress',
    req_tel_n3_gown = 'Dress',
    req_redoran_n3_gown = 'Dress',
    req_ash_road_headwrap = 'Headwear',
    -- Pants entries use the native outer slot to cover detachable shirt panels.
    req_coast_road_trousers = 'Pants',
    req_ash_road_trousers = 'Pants',
}

function categories.forId(id)
    if type(id) ~= 'string' then return nil end
    if id:sub(1,10) == 'generated:' then
        id = require('scripts.Requiem.enchanting_item_overrides').sourceRecordId(nil, {id=id})
    end
    return categories[id]
end

-- Engine helmets also carry cloth headwear. Only actual armor qualifies for
-- physical protection, armor weight, training, spell costs and equipment perks.
function categories.isArmor(item)
    return require('openmw.types').Armor.objectIsInstance(item)
        and categories.forId(item.recordId) ~= 'Headwear'
end

return categories
