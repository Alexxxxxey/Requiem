-- Approved DLC mapping against independent native master evidence. Actual
-- LOAD preservation and casting/defense behavior have separate runtime models.
local balance=require('scripts.Requiem.balance_config')
local rules=require('scripts.Requiem.channel_scroll_rules')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local catalog=require('scripts.Requiem.spell_catalog')
local plans=require('scripts.Requiem.reqtificator_consumable_policy').plans()
local cfg=balance.channelScrolls
local expected={sc_chridittepanacea='panaceaTouch',sc_savagetyranny='commandDaedra',
 sc_bodily_restoration='healSelf2',sc_hiddenkiller='illusionInvisibility',
 sc_chappy_sniper_test='illusionInvisibility'}
local fixture=dofile('tools/fixtures/dlc_scroll_native.lua')
assert(#fixture==5)
for _,row in ipairs(fixture)do
 local key=assert(expected[row.id]);assert(row.key==key and row.isScroll and row.mwscript=='')
 local def=assert(rules.byRecord(row.id));local canonical=cfg[key]
 assert(def.recordId==row.id and def.templateBookId==row.id and def.spellId==canonical.spellId)
 local source={kind='scroll',recordId=row.id}
 assert(rules.skillValue(def.spellId,source,function()error('actual school skill read')end)==25)
 assert(def.castType=='release' and profiles.get(def.spellId))
 assert(plans[row.id] and plans[row.id].kind=='scroll')
 for _,locale in ipairs({'ru','en'})do
  local f=assert(io.open('l10n/Requiem/'..locale..'.yaml'));local text=f:read('*a');f:close()
  local description=assert(text:match('\n'..def.descriptionKey..': ([^\n]+)'))
  local params=rules.descriptionParams(def)
  for param in description:gmatch('{([%w]+)}')do assert(params[param]~=nil,param)end
 end
end
assert(rules.descriptionParams(cfg.healSelf2).restoreHealth==40)
local hidden=rules.byRecord('sc_hiddenkiller')
local test=rules.byRecord('sc_chappy_sniper_test')
assert(hidden.illusionKind=='invisibility' and hidden.durationSeconds==60)
assert(test.spellId==hidden.spellId and test.durationSeconds==hidden.durationSeconds
 and test.lifetimeSpellId~=hidden.lifetimeSpellId)
local params=rules.descriptionParams(cfg.commandDaedra)
assert(params.power==30 and params.baseDuration==60)
assert(not catalog.get(balance.restorationPanacea.spellId),'private Panacea leaked into learned spells')
assert(#balance.restorationPanacea.cureSpellIds==3)
assert(cfg.economy.values.panaceaTouch==150 and cfg.economy.values.commandDaedra==150)
assert(cfg.economy.weight==.2)
print('PASS: all5 official DLC identities, approved Heal40/Invisibility60/Command30+60/Panacea mappings, virtual25, RU/EN parameters, private-only Panacea and Reqtificator coverage')
