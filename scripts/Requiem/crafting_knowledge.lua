-- Canonical complete knowledge API; recipe consumers keep ordinary eager tables.
local books = require('scripts.Requiem.crafting_book_index')
local recipeData = require('scripts.Requiem.crafting_recipe_data')
local defs = books.definitions

for _, def in pairs(defs) do
    def.recipes = {}
    def.recipeIds = {}
end

for _, r in ipairs(recipeData.smithing or {}) do
    local def = defs[r.knowledge]
    if def then
        def.recipeIds[#def.recipeIds + 1] = r.result
        def.recipes[#def.recipes + 1] = {
            id = r.result,
            perkKey = r.perkKey,
        }
    end
end

return {
    definitions = defs,
    bookToKnowledge = books.bookToKnowledge,
    identifyBook = books.identifyBook,
}
