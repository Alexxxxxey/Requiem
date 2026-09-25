-- Morrowind Requiem v0.96z81bg — explicit food nutrient mapping.
-- Persistent nutrient categories are exclusive per category at runtime.
-- Sweets are intentionally instantaneous (+Magicka/+Stamina), so they do not
-- occupy a persistent category slot after consumption.

local M = {}

local items = {
    -- Insect / native Vvardenfell products: flat Magicka regeneration.
    ['food_kwama_egg_01'] = { categories={'insect'}, duration='raw' },
    ['food_kwama_egg_02'] = { categories={'insect'}, duration='raw' },
    ['ingred_scrib_jelly_01'] = { categories={'insect'}, duration='raw' },
    ['ingred_scrib_jerky_01'] = { categories={'insect'}, duration='cooked' },
    ['ingred_scuttle_01'] = { categories={'insect'}, duration='raw' },

    -- Flour/grain products: flat Stamina regeneration.
    ['ingred_bread_01'] = { categories={'flour'}, duration='cooked' },
    ['ingred_bread_01_uni2'] = { categories={'flour'}, duration='cooked' },
    ['ingred_bread_01_uni3'] = { categories={'flour'}, duration='cooked' },

    -- Vegan food: disease resistance.
    ['ingred_ash_yam_01'] = { categories={'vegan'}, duration='raw' },

    -- Ordinary animal meat: carry-weight bonus.
    ['ingred_crab_meat_01'] = { categories={'meat'}, duration='raw' },
    ['ingred_durzog_meat_01'] = { categories={'meat'}, duration='raw' },
    ['ingred_hound_meat_01'] = { categories={'meat'}, duration='raw' },
    ['ingred_rat_meat_01'] = { categories={'meat'}, duration='raw' },

    -- Requiem cooked variants. Same nutrient, longer safe duration.
    ['rq_food_kwama_egg_small_cooked'] = { categories={'insect'}, duration='cooked' },
    ['rq_food_kwama_egg_large_cooked'] = { categories={'insect'}, duration='cooked' },
    ['rq_food_crab_meat_cooked'] = { categories={'meat'}, duration='cooked' },
    ['rq_food_durzog_meat_cooked'] = { categories={'meat'}, duration='cooked' },
    ['rq_food_hound_meat_cooked'] = { categories={'meat'}, duration='cooked' },
    ['rq_food_rat_meat_cooked'] = { categories={'meat'}, duration='cooked' },
    ['rq_food_scrib_jelly_cooked'] = { categories={'insect'}, duration='cooked' },
    ['rq_food_scuttle_cooked'] = { categories={'insect'}, duration='cooked' },

    -- Existing OAAB / Tamriel Data prepared food used by Requiem cooking.
    ['ab_ingfood_saltricebread'] = { categories={'flour'}, duration='cooked' },
    ['ab_ingfood_saltriceporridge'] = { categories={'flour'}, duration='complex' },
    ['ab_ingfood_scuttlepie'] = { categories={'insect','flour'}, duration='complex' },
    ['t_ingfood_scribpie_01'] = { categories={'insect','flour'}, duration='complex' },
    ['ab_ingfood_kwamaloaf'] = { categories={'insect','flour'}, duration='complex' },
    ['ab_ingfood_wickwheatdumpling'] = { categories={'flour'}, duration='complex' },
    ['ab_ingfood_comjam'] = { categories={'vegan','sweets'}, duration='cooked' },
    ['ab_ingfood_sweetroll'] = { categories={'flour','sweets'}, duration='complex' },
}

M.items = items

function M.get(recordId)
    return items[string.lower(tostring(recordId or ''))]
end

return M
