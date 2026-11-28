-- Real shared rules, GLOBAL settlement, PLAYER dialogue and wallet functions.
-- Engine inventories/journals/actions are mocked; this is not a native test.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_owned_trade.lua'):match('^(.-)\nlocal gold=item'))
local run=assert(loadstring(fixture..'\n'..[=[
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local core=require('openmw.core')
local cfg=require('scripts.Requiem.balance_config').economy.guildFences
local guild=require('scripts.Requiem.guild_fence_rules')
local rules=require('scripts.Requiem.trade_rules')
local rank,expelled=0,false
local journals={}
types.NPC.getFactionRank=function(who,faction)assert(who==player and faction==cfg.factionId);return rank end
types.NPC.isExpelled=function(who,faction)assert(who==player and faction==cfg.factionId);return expelled end
types.Player.quests=function(who)
 assert(who==player)
 return setmetatable({},{__index=function(_,key)return {stage=journals[key]or 0}end})
end
local token=0
local function commit(fence,goods,amount)
 token=token+1
 api.RequiemTradeCommit{player=player,merchant=fence,session=42,token=token,
  buying={},selling=goods,balance=amount,perks={}}
 if global.engineHandlers.onSave().settlement then api.RequiemTradeVerify{token=token}end
 return events[#events][2]
end
for _,p in ipairs(cfg.profiles)do
 local fence=obj(types.NPC,p.recordId,{servicesOffered={Barter=false},baseGold=0})
 fence.gold=p.gold
 assert(guild.profile(fence)==p)
 rank=p.minimumRank;journals[p.questId]=nil
 assert(not rules.merchant(player,fence),'rank alone unlocked a contact')
 local n=#events
 api.RequiemTradeOpen{player=player,merchant=fence,session=42}
 assert(#events==n,'locked contact exposed stock')
 local goods=item(types.Weapon,'sword.'..p.key,1,player)
 assert(not rules.allowed(goods,fence,false,{fencing=true,merchant=true},{},nil,player))
 assert(not commit(fence,{line={item=goods,count=1}},10).ok and goods.parentContainer==player)
 journals[p.questId]=cfg.discoveryStage;rank=p.minimumRank-1
 assert(not rules.merchant(player,fence),'one-based rank threshold opened early')
 rank=p.minimumRank;expelled=true
 assert(not rules.merchant(player,fence),'expelled member traded')
 expelled=false
 assert(rules.merchant(player,fence),'referral did not enable a nonmerchant NPC')
 for _,kind in ipairs({types.Weapon,types.Armor,types.Clothing,types.Book,types.Potion,
  types.Ingredient,types.Lockpick,types.Probe,types.Light,types.Apparatus,types.Repair,types.Miscellaneous})do
  local ordinary=item(kind,'category.'..p.key..tostring(kind),1,player)
  assert(rules.allowed(ordinary,fence,false,{}, {[ordinary.recordId]={victim=1}},nil,player))
 end
 local skooma=item(types.Potion,'potion_skooma_01',1,player)
 local sugar=item(types.Ingredient,'ingred_moon_sugar_01',1,player)
 stolen[skooma.recordId]={victim=1};stolen[sugar.recordId]={victim=1}
 api.RequiemTradeOpen{player=player,merchant=fence,session=42}
 local before=inventory(player):countOf('gold_001')
 local purse=fence.gold
 local result=commit(fence,{a={item=goods,count=1},b={item=skooma,count=1},c={item=sugar,count=1}},30)
 assert(result.ok and goods.parentContainer==fence and skooma.parentContainer==fence and sugar.parentContainer==fence)
 assert(fence.gold==purse-30 and inventory(player):countOf('gold_001')==before+30)
 assert(not stolen[skooma.recordId] and not stolen[sugar.recordId],'fence sale retained confirmed claims')
 -- Revoke access after opening: the GLOBAL recheck must refuse the whole offer.
 api.RequiemTradeOpen{player=player,merchant=fence,session=42}
 local late=item(types.Weapon,'late.'..p.key,1,player)
 rank=0
 assert(not commit(fence,{a={item=late,count=1}},10).ok and late.parentContainer==player)
 rank=p.minimumRank
 -- Their own stolen property still produces one confiscation, without payment.
 local own=item(types.Weapon,'own.'..p.key,1,player)
 stolen[own.recordId]={[fence.recordId]=1}
 api.RequiemTradeOpen{player=player,merchant=fence,session=42}
 local money=fence.gold;local paid=inventory(player):countOf('gold_001');local crime=crimes
 result=commit(fence,{a={item=own,count=1}},10)
 assert(not result.ok and result.reason=='Property' and own.parentContainer==fence)
 assert(fence.gold==money and inventory(player):countOf('gold_001')==paid and crimes==crime+1)
 assert(not stolen[own.recordId])
 local key=item(types.Miscellaneous,'test-key',1,player,{isKey=true})
 local bound=item(types.Weapon,'requiem_bound_test',1,player)
 local cursed=item(types.Weapon,'cursed-test',1,player);cursed.cursed=true
 for _,bad in ipairs({key,bound,cursed})do assert(not rules.allowed(bad,fence,false,{}, {},nil,player))end
end
-- Another town's referral never grants this contact; ordinary traders still need perks.
local p=cfg.profiles[1];local fence=obj(types.NPC,p.recordId,{servicesOffered={Barter=false}})
rank=10;journals[p.questId]=nil
assert(not guild.authorized(player,fence))
local normal=item(types.Weapon,'ordinary-stolen',1,player)
assert(not rules.allowed(normal,merchant,false,{}, {[normal.recordId]={victim=1}},nil,player))
assert(rules.allowed(normal,merchant,false,{fencing=true}, {[normal.recordId]={victim=1}},nil,player))

-- Actual PLAYER handler: no unlock on load or merely learning the topic.
local mode='Dialogue';local opened,known={},{}
I.UI={getMode=function()return mode end,addMode=function(value,args)opened[#opened+1]=args.target;mode=value end}
core.contentFiles={has=function(id)return id=='Requiem_RU.omwaddon'end}
types.Player.addTopic=function(who,name)assert(who==player);known[#known+1]=name end
package.loaded['openmw.self']=player
local bridge=dofile('scripts/Requiem/guild_fences_player.lua')
bridge.engineHandlers.onInit();bridge.engineHandlers.onLoad({})
assert(known[1]==cfg.topic.ru and #opened==0 and not journals[p.questId])
assert(bridge.eventHandlers.UiModeChanged==nil,'Guild conversation must not teach topics automatically')
for _,name in ipairs(known)do assert(name~=cfg.guildTopic.ru and name~=cfg.guildTopic.en)end
core.contentFiles.has=function(id)return id=='Requiem_EN.omwaddon'end
bridge.engineHandlers.onLoad({});assert(known[#known]==cfg.topic.en)
core.contentFiles.has=function()return false end
bridge.engineHandlers.onLoad({});assert(known[#known]==cfg.topic.ru)
local function response(actor,id)
 bridge.eventHandlers.DialogueResponse{type='topic',actor=actor,infoId=id}
end
response(fence,guild.tradeInfoId(p));assert(#opened==0)
journals[p.questId]=cfg.discoveryStage
response(merchant,guild.tradeInfoId(p));response(fence,'req_fence_pelagiad_leader');assert(#opened==0)
response(fence,guild.tradeInfoId(p));assert(#opened==1 and opened[1]==fence and mode=='Barter')
mode='Dialogue';expelled=true;response(fence,guild.tradeInfoId(p));assert(#opened==1);expelled=false
-- Journals are engine-owned saved state; loading the Lua handler neither grants nor clears them.
bridge.engineHandlers.onLoad({});assert(guild.authorized(player,fence))

-- Run the actual shared wallet functions, not a separate fence-gold algorithm.
local source=read('scripts/Requiem/economy_restock_global.lua')
local merchantCode=assert(source:match('(local function isMerchantActor.-)\nlocal entryFor'))
local walletCode=assert(source:match('(local function goldResetSeconds.-)\nlocal function sendGoldStatus'))
local goldManaged=assert(source:match('(local function goldManaged.-)\nlocal function investmentCost'))
local clock=0
local env=setmetatable({cfg={manageMerchantGold=true,goldResetHours=24,debugLogging=false},
 guildFences=guild,Actor=types.Actor,NPC=types.NPC,Creature=types.Creature,HOUR=3600,
 number=function(n,f)return tonumber(n)or f or 0 end,now=function()return clock end}, {__index=_G})
local chunk=assert(loadstring(merchantCode..'\n'..goldManaged..'\n'..walletCode..
 '\nreturn isMerchantActor,applyGoldAuthority,recordGoldTransaction'));setfenv(chunk,env)
local isMerchant,apply,spent=chunk()
for _,profile in ipairs(cfg.profiles)do
 local actor=obj(types.NPC,profile.recordId,{servicesOffered={Barter=false},baseGold=0});actor.gold=0
 assert(isMerchant(actor))
 local entry={};apply(actor,entry,'first');assert(actor.gold==profile.gold and not entry.gold.nextResetAt)
 actor.gold=actor.gold-100;spent(actor,entry)
 apply(actor,entry,'reopen');assert(actor.gold==profile.gold-100,'reopen refilled the fence')
 local saved={gold={}};for k,v in pairs(entry.gold)do saved.gold[k]=v end
 apply(actor,saved,'current-load');assert(actor.gold==profile.gold-100)
 clock=clock+24*3600+1;apply(actor,saved,'due');assert(actor.gold==profile.gold)
end
print('PASS guild fences: three exact refs/ranks/referrals, all categories and stolen Skooma/sugar without perks, GLOBAL late revocation, original-owner confiscation, native-dialogue bridge, current state, shared wallets/no reopen refill')
]=]))
assert(xpcall(run,debug.traceback))
