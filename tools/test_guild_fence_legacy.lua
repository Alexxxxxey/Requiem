-- Exercise the actual optional IE hooks using the existing integration fixture.
local f=assert(io.open('tools/test_daedra_equipment_trade.lua'));local source=f:read('*a');f:close()
local run=assert(loadstring(source..'\n'..[=[
local cfg=balance.economy.guildFences
local rank,expelled=10,false
local journals={}
types.Player={quests=function(who)
 assert(who==player)
 return setmetatable({},{__index=function(_,key)return {stage=journals[key]or 0}end})
end}
types.NPC.getFactionRank=function()return rank end
types.NPC.isExpelled=function()return expelled end
local guild=require('scripts.Requiem.guild_fence_rules')
perkStatus={merchant=false,fencing=false}
for _,p in ipairs(cfg.profiles)do
 local merchant={kind='npc',id=p.recordId,recordId=p.recordId,isValid=function()return true end}
 context.windowArgs={Trade=merchant}
 local wares=item('ordinary.'..p.key)
 context.stolenItems={[wares.recordId]={victim=2}}
 context.barterState={buying={},selling={selected={item=wares,count=1}},currentBalance=10,currentMerchantOffer=10}
 local row={item=wares,isBartered=false,getCount=function()return 1 end}
 local win,state=window('Inventory',merchant,function()return false end)
 assert(install(win));local filter=state.filters.barterFilter
 assert(not filter(row),'locked fence exposed an IE sale')
 local handled,accepted,xp=trade.interface.resolveHaggle(merchant,10,10)
 assert(handled and not accepted and xp==0 and messages[#messages]=='GuildReferralRequired')
 journals[p.questId]=cfg.discoveryStage
 context.barterState.selling={}
 assert(filter(row),'authorized fence did not bypass stolen/category gates without perks')
 rank=p.minimumRank-1;assert(not filter(row));rank=10
 expelled=true;assert(not filter(row));expelled=false
 row.item=ordinary;assert(filter(row),'fence refused legal goods')
 row.item=item('generated:poison');assert(not filter(row),'fence laundered an intrinsic curse')
 -- The existing IE cleanup now recognizes authorized guild fences without Fencing.
 local queue=upvalue(trade.interface.resolveHaggle,'queueFencedStolenCleanup')
 types.Actor.inventory=function()return {countOf=function()return 3 end}end
 context.stolenItems={[wares.recordId]={victim=2}}
 queue({selling={selected={item=wares,count=3}}},merchant)
 local pending=upvalue(queue,'pendingFencedStolen')
 assert(pending[wares.recordId]==2,'legacy fence failed legal-copy-first stolen cleanup')
 journals[p.questId]=nil
 queue({selling={selected={item=wares,count=3}}},merchant)
 assert(upvalue(queue,'pendingFencedStolen')==nil,'locked legacy fence planned laundering')
end
report('PASS guild fences optional IE: actual sale filters, locked final-offer veto, rank/referral/expulsion, all-category and stolen permission without perks, intrinsic no-sale, existing legal-first cleanup')
]=]))
assert(xpcall(run,debug.traceback))
