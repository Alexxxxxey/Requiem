-- Execute the actual LOAD handler against a write-tracked public GMST store.
for _, spellmakingLabel in ipairs({'Создание заклинаний', 'Spellmaking'}) do
    local records = {
        sSpellmakingMenuTitle = spellmakingLabel,
        sPersuasion = 'Persuasion',
        sBarter = 'Barter',
        sSpells = 'Spells',
        sTravel = 'Travel',
        sEnchanting = 'Enchanting',
        sServiceTrainingTitle = 'Training',
        sRepair = 'Smithing',
        sCompanionShare = 'Companion Share',
        fTrainingMult = 10,
    }
    local original = {}
    for id, value in pairs(records) do original[id] = value end
    local writes = {}
    local gmst = setmetatable({}, {
        __index = records,
        __newindex = function(_, id, value)
            writes[#writes + 1] = {id = id, value = value}
            records[id] = value
        end,
    })
    package.loaded['openmw.content'] = setmetatable({gameSettings = {records = gmst}}, {
        __index = function(_, name)
            error('Dialogue service visibility must not access other record stores: ' .. tostring(name))
        end,
        __newindex = function(_, name)
            error('Dialogue service visibility must not replace content stores: ' .. tostring(name))
        end,
    })

    local script = dofile('scripts/Requiem/dialogue_services_content.lua')
    assert(#writes == 0, 'Wait for content files before overriding the winning label')
    script.engineHandlers.onContentFilesLoaded()
    assert(#writes == 1 and writes[1].id == 'sSpellmakingMenuTitle' and writes[1].value == '',
        'Only the spellmaking label may be changed')
    for id, value in pairs(records) do
        assert(value == (id == 'sSpellmakingMenuTitle' and '' or original[id]),
            'Unrelated GMST changed: ' .. id)
    end
    for id in pairs(original) do assert(records[id] ~= nil, 'GMST removed: ' .. id) end
end

print('PASS: dialogue LOAD hides only the RU/EN spellmaking label; other labels/settings untouched')
