-- Apply the native contact disease roll when Requiem owns the interaction.
return function(victim,attacker,types,core)
    local Actor=types.Actor
    if types.Player and types.Player.objectIsInstance(attacker) then return end
    local victimSpells=Actor.spells(victim)
    local effects=Actor.activeEffects(victim)
    local E,S=core.magic.EFFECT_TYPE,core.magic.SPELL_TYPE
    local chance=core.getGMST('fDiseaseXferChance')
    local function magnitude(id)
        local effect=effects:getEffect(id)
        return effect and tonumber(effect.magnitude) or 0
    end
    for _,spell in pairs(Actor.spells(attacker)) do
        if not victimSpells[spell.id] then
            local resist,weakness
            for _,effect in ipairs(spell.effects) do
                if effect.id==E.Corprus then
                    resist,weakness=E.ResistCorprusDisease,E.WeaknessToCorprusDisease
                    break
                end
            end
            if not resist then
                if spell.type==S.Disease then
                    resist,weakness=E.ResistCommonDisease,E.WeaknessToCommonDisease
                elseif spell.type==S.Blight then
                    resist,weakness=E.ResistBlightDisease,E.WeaknessToBlightDisease
                end
            end
            if resist then
                local threshold=chance*100*(1-(magnitude(resist)-magnitude(weakness))/100)
                -- Equivalent to the positive branch of native integer truncation
                -- and rollDice(10000); nonpositive thresholds cannot infect.
                if threshold>0 and math.random(0,9999)<math.floor(threshold) then
                    victimSpells:add(spell.id)
                    if types.Player and types.Player.objectIsInstance(victim) then
                        local message=core.getGMST('sMagicContractDisease'):gsub('%%[sS]',function()return spell.name end)
                        require('openmw.ui').showMessage(message)
                    end
                end
            end
        end
    end
end
