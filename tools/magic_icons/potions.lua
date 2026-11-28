-- Approved direct potion/spell equivalents, not native-school inference.
-- Read actual effect identities and current public spell schools at build time.
-- Resist Poison has an explicit bottle pigment in the builder instead.
local alchemy=require('scripts.Requiem.alchemy_mvp_effects')
local catalog=require('scripts.Requiem.spell_catalog')
local matches={
    {'waterBreathing','requiem_alt_water_breathing'},
    {'invisibility','requiem_illusion_invisibility'},
    {'cureCommonDisease','requiem_rest_cure_common'},
    {'cureBlightDisease','requiem_rest_cure_blight'},
    {'curePoison','requiem_rest_cure_poison'},
}
for _,match in ipairs(matches) do
    local key,spellId=match[1],match[2]
    local effect=assert(alchemy.get(key),'Unknown potion outcome: '..key)
    local spell=assert(catalog.get(spellId),'Unknown public spell: '..spellId)
    assert(effect.supported and not alchemy.isPoison(key) and spell.implemented~=false)
    print(key..'\t'..effect.magicEffectId..'\t'..spellId..'\t'..spell.school)
end
