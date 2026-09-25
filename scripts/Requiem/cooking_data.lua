-- Morrowind Requiem v0.96z81bg — cooking recipe catalog.
-- Recipes use ingredients[] so simple cooking and multi-ingredient dishes share
-- the same UI/transaction path. `nutrients` on a requirement describes what
-- that ingredient contributes to the cooked dish when the raw record itself is
-- not a directly edible Requiem Food item (for example saltrice/comberry).

local M = {}

M.recipes = {
    -- Basic raw -> cooked foods. These results are Requiem-owned records and
    -- deliberately reuse the source model/icon for now.
    {
        key='kwama_egg_small',
        ingredients={{recordId='food_kwama_egg_01',count=1}},
        resultId='rq_food_kwama_egg_small_cooked', resultCount=1,
        resultNameKey='CookingFoodKwamaEggSmallCooked', createResult=true,
    },
    {
        key='kwama_egg_large',
        ingredients={{recordId='food_kwama_egg_02',count=1}},
        resultId='rq_food_kwama_egg_large_cooked', resultCount=1,
        resultNameKey='CookingFoodKwamaEggLargeCooked', createResult=true,
    },
    {
        key='crab_meat',
        ingredients={{recordId='ingred_crab_meat_01',count=1}},
        resultId='rq_food_crab_meat_cooked', resultCount=1,
        resultNameKey='CookingFoodCrabMeatCooked', createResult=true,
    },
    {
        key='durzog_meat',
        ingredients={{recordId='ingred_durzog_meat_01',count=1}},
        resultId='rq_food_durzog_meat_cooked', resultCount=1,
        resultNameKey='CookingFoodDurzogMeatCooked', createResult=true,
    },
    {
        key='hound_meat',
        ingredients={{recordId='ingred_hound_meat_01',count=1}},
        resultId='rq_food_hound_meat_cooked', resultCount=1,
        resultNameKey='CookingFoodHoundMeatCooked', createResult=true,
    },
    {
        key='rat_meat',
        ingredients={{recordId='ingred_rat_meat_01',count=1}},
        resultId='rq_food_rat_meat_cooked', resultCount=1,
        resultNameKey='CookingFoodRatMeatCooked', createResult=true,
    },
    {
        key='scrib_jelly',
        ingredients={{recordId='ingred_scrib_jelly_01',count=1}},
        resultId='rq_food_scrib_jelly_cooked', resultCount=1,
        resultNameKey='CookingFoodScribJellyCooked', createResult=true,
    },
    {
        key='scuttle',
        ingredients={{recordId='ingred_scuttle_01',count=1}},
        resultId='rq_food_scuttle_cooked', resultCount=1,
        resultNameKey='CookingFoodScuttleCooked', createResult=true,
    },

    -- Existing OAAB / Tamriel Data dishes. Requiem does not replace their
    -- records or visuals; cooking simply creates the existing food record.
    {
        key='saltrice_bread',
        ingredients={{recordId='ingred_saltrice_01',count=2,nutrients={'flour'}}},
        resultId='ab_ingfood_saltricebread', resultCount=1, createResult=false,
    },
    {
        key='saltrice_porridge',
        ingredients={{recordId='ingred_saltrice_01',count=2,nutrients={'flour'}}},
        resultId='ab_ingfood_saltriceporridge', resultCount=1, createResult=false,
    },
    {
        key='scuttle_pie',
        ingredients={
            {recordId='ingred_scuttle_01',count=1},
            {recordId='ingred_saltrice_01',count=1,nutrients={'flour'}},
        },
        resultId='ab_ingfood_scuttlepie', resultCount=1, createResult=false,
    },
    {
        key='scrib_pie',
        ingredients={
            {recordId='ingred_scrib_jelly_01',count=1},
            {recordId='ingred_saltrice_01',count=1,nutrients={'flour'}},
        },
        resultId='t_ingfood_scribpie_01', resultCount=1, createResult=false,
    },
    {
        key='goros',
        ingredients={
            {recordId='food_kwama_egg_02',count=1},
            {recordId='ingred_saltrice_01',count=1,nutrients={'flour'}},
        },
        resultId='ab_ingfood_kwamaloaf', resultCount=1, createResult=false,
    },
    {
        key='wickwheat_dumpling',
        ingredients={{recordId='ingred_wickwheat_01',count=2,nutrients={'flour'}}},
        resultId='ab_ingfood_wickwheatdumpling', resultCount=1, createResult=false,
    },
    {
        key='comberry_jam',
        ingredients={{recordId='ingred_comberry_01',count=3,nutrients={'vegan','sweets'}}},
        resultId='ab_ingfood_comjam', resultCount=1, createResult=false,
    },
    {
        key='sweetroll',
        ingredients={
            {recordId='ab_ingfood_saltricebread',count=1},
            {recordId='ab_ingfood_comjam',count=1},
        },
        resultId='ab_ingfood_sweetroll', resultCount=1, createResult=false,
    },
}

M.byKey = {}
M.byResultId = {}
M.byIngredientId = {}
for _, recipe in ipairs(M.recipes) do
    M.byKey[string.lower(recipe.key)] = recipe
    M.byResultId[string.lower(recipe.resultId)] = recipe
    for _, req in ipairs(recipe.ingredients or {}) do
        local id = string.lower(tostring(req.recordId or ''))
        if id ~= '' then
            M.byIngredientId[id] = M.byIngredientId[id] or {}
            M.byIngredientId[id][#M.byIngredientId[id] + 1] = recipe
        end
    end
end

return M
