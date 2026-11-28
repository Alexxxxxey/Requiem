---@omw-context global
-- Morrowind Requiem v0.65: smithing book usage + integrated test-book grant.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local I = require('openmw.interfaces')
local types = require('openmw.types')
local world = require('openmw.world')
local balance = require('scripts.Requiem.balance_config')
local knowledge = require('scripts.Requiem.crafting_book_index')
local records = require('scripts.Requiem.crafting_records')

local currentPlayer = nil

local function report(book, actor, source)
    local knowledge = knowledge.identifyBook(book)
    if not knowledge or not actor then return end
    actor:sendEvent('RequiemSmithingBookRead', {
        knowledge = knowledge,
        recordId = tostring(book.recordId or ''),
        source = source,
    })
end

if I.ItemUsage and type(I.ItemUsage.addHandlerForType) == 'function' then
    I.ItemUsage.addHandlerForType(types.Book, function(book, actor)
        report(book, actor, 'inventory-use')
        -- nil: do not consume/override the normal book-use handler.
    end)
end

local function grantTestingBooks(player)
    local cfg = (((balance.crafting or {}).debug) or {})
    if cfg.grantAllSmithingBooksOnStart ~= true or not player or not player:isValid() then
        return
    end
    local inv = types.Actor.inventory(player)
    local granted = 0
    for _, bookId in pairs((records or {}).books or {}) do
        local id = string.lower(tostring(bookId))
        if inv:countOf(id) < 1 then
            world.createObject(id, 1):moveInto(player)
            granted = granted + 1
        end
    end
    if cfg.logKnowledge ~= false then
        if requiemDebugEnabled() then print(string.format('[Requiem:Crafting] Integrated testing books grant complete: %d added', granted)) end
    end
end

return {
    engineHandlers = {
        onPlayerAdded = function(player)
            currentPlayer = player
        end,
    },
    eventHandlers={RequiemDeveloperTestGrant=function(data)
        local actor=type(data)=='table' and data.actor
        if actor==currentPlayer then grantTestingBooks(actor)end
    end},
}
