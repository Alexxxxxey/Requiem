-- The spell and its preview pay the same unrounded Apprentice Mysticism rate.
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.telekinesis
local records={}
records[cfg.spellId]={id=cfg.spellId,cost=10}
records.unknown={id='unknown',cost=50}
local mastered=false
package.loaded['openmw.core']={magic={spells={records=records}}}
package.loaded['openmw.self']={}
package.loaded['openmw.interfaces']={RequiemPerks={hasMagicMastery=function(school,rank)
 assert(school=='mysticism' and rank=='apprentice');return mastered
end}}
package.loaded['openmw.types']={Actor={EQUIPMENT_SLOT={Helmet=1,Cuirass=2,Greaves=3,Boots=4,
 LeftPauldron=5,RightPauldron=6,LeftGauntlet=7,RightGauntlet=8},stats={attributes={intelligence=function()return {modified=30} end}}},Armor={}}
package.loaded['scripts.Requiem.derived_attributes']={}
package.loaded['scripts.Requiem.armor_weight']={}
package.loaded['scripts.Requiem.pure_bonuses']={effectMagnitude=function()return 0 end}
local cost=require('scripts.Requiem.magic_cost_rules')
assert(cost.isImplementedSpell(cfg.spellId))
local b=assert(cost.getCostBreakdown(cfg.spellId))
assert(b.rank=='apprentice' and b.school=='mysticism')
mastered=true
assert(cost.getChannelCost(cfg.spellId,10)==4.5 and cost.getCostBreakdown(cfg.spellId).masteryActive)
mastered=false
assert(cost.getChannelCost(cfg.spellId,10)==10)
assert(cost.getChannelCost(cfg.spellId,999)==10,'central base rate is authoritative')
assert(cost.getChannelCost(records[cfg.spellId],10)==10)
assert(cost.getChannelCost(cfg.spellId:upper(),10)==10)
assert(cost.getChannelCost('unknown',10)==nil)
assert(cost.getChannelCost('missing',10)==nil)
local record=records[cfg.spellId];records[cfg.spellId]=nil
assert(cost.getChannelCost(cfg.spellId,10)==nil)
records[cfg.spellId]=record
local enabled=cfg.enabled;cfg.enabled=false
assert(cost.getChannelCost(cfg.spellId,10)==nil);cfg.enabled=enabled
local rate=cfg.magickaPerSecond
for _,value in ipairs({0,2.5,12})do
 cfg.magickaPerSecond=value;assert(cost.getChannelCost(cfg.spellId,10)==value)
end
for _,value in ipairs({-1,math.huge,0/0,'invalid'})do
 cfg.magickaPerSecond=value;assert(cost.getChannelCost(cfg.spellId,10)==nil)
end
cfg.magickaPerSecond=rate
print('PASS: ranked Telekinesis base upkeep 10, Apprentice mastery 4.5, central tuning/free rate; missing/disabled/unknown/invalid rates remain unavailable')
