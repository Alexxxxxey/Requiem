-- Build-time identities from the real central catalogue, including disabled
-- profiles. No copied spell list or gameplay configuration lives in the art.
local rules=require('scripts.Requiem.channel_scroll_rules')
local balance=require('scripts.Requiem.balance_config')
for _,def in ipairs(rules.declaredDefinitions()) do
    local kind=def.armorSpellId and 'effects' or 'spells'
    local id=def.armorSpellId and balance.pureBonuses.effects.mageArmorScroll.id or def.spellId
    print(def.recordId..'\t'..kind..'\t'..id)
end
for recordId,effectId in pairs(rules.nativeMovementEffects) do
    print(recordId..'\teffects\t'..effectId)
end
