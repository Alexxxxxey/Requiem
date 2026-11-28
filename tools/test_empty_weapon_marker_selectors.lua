-- Connect the real LOAD output to the actual source/recharge/manual-Use guards.
-- The existing Goldbrand/Razor models cover paid contact delivery separately.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local registered=dofile('tools/test_equipment_world_summaries.lua')
for _,key in ipairs({'goldbrand','eltonbrand','razor'})do
    local profile=registered.balance.enchantingMvp.weaponOnStrike[key]
    local enchant=assert(registered.content.enchantments.records[profile.enchantmentId])
    assert(#enchant.effects==1 and enchant.isAutocalc==false)
    assert(enchant.cost==profile.cost and enchant.charge==profile.charge)
end
local fixture=assert(read('tools/test_bow_enchantments.lua'):match('^(.-)\nlocal a=attack%(%)'))
local guardChecks=[=[
local cfg=balance.enchantingMvp.weaponOnStrike
local rules=require('scripts.Requiem.bow_enchantments')
for _,profile in ipairs({cfg.goldbrand,cfg.eltonbrand,cfg.razor})do
 local actual=assert(registered.content.enchantments.records[profile.enchantmentId])
 assert(actual.type==registered.content.enchantments.TYPE.CastOnUse and #actual.effects==1)
 enchantments[profile.enchantmentId]=f.copy(actual)
 enchantments[profile.enchantmentId].id=profile.enchantmentId
 -- This fixture deliberately renumbers the public API enum. LOAD's serialized
 -- TYPE and gameplay's named enum denote the same CastOnUse transport.
 enchantments[profile.enchantmentId].type=core.magic.ENCHANTMENT_TYPE.CastOnUse
 f.records[profile.recordId]={id=profile.recordId,kind='weapon',type=1,enchant=profile.enchantmentId}
 local item=f.object(profile.recordId);item.data.enchantmentCharge=23.5
 local record,enchant,owner=rules.meleeSource(item)
 assert(record and enchant==enchantments[profile.enchantmentId] and owner==profile)
 assert(rules.shotCost(enchant,.4,owner,shooter)==6,'Empty selector changed the paid-contact quote')
 local recharge=assert(require('scripts.Requiem.enchanting_rules').rechargeInfo(item))
 assert(recharge.currentCharge==23.5 and recharge.maxCharge==1000)
 assert(item.data.enchantmentCharge==23.5,'Source/quote/recharge query wrote the live charge')
 local foreignId='foreign-empty-'..profile.recordId
 f.records[foreignId]={id=foreignId,kind='weapon',type=1,enchant=profile.enchantmentId}
 assert(not rules.meleeSource(f.object(foreignId)),'Empty selector lost exact source protection')
end
-- Use the actual source resolver with the empty records from this fixture,
-- rather than a stub that claims all marked test objects are owned.
local selected,learned=nil,nil
local controller=read('scripts/Requiem/casting_controller_player.lua')
local selectedBody=assert(controller:match('(local function selectedStaffEnchantment%b().-)\nlocal function spellStance'))
local guardEnvironment=setmetatable({self=shooter,
 Actor={getSelectedEnchantedItem=function()return selected end},
 selectedSpellId=function()return learned end,
 require=function(name)
  if name=='scripts.Requiem.staff_charge'then return {isStaff=function()return false end}end
  if name=='scripts.Requiem.channel_item_profiles'then return {forItem=function()return nil end}end
  assert(name=='scripts.Requiem.bow_enchantments');return rules
 end,
},{__index=_G})
local loader=assert(loadstring(selectedBody..'\nreturn selectedStaffEnchantment'))
setfenv(loader,guardEnvironment);local selectedGuard=loader()
local player=read('scripts/Requiem/staff_test_player.lua')
local frameBody=assert(player:match('(local function frame%b().-)\nlocal function update'))
local stance=1
local frameOwner={object=shooter,controls={use=77},ATTACK_TYPE={NoAttack=0}}
local frameEnvironment=setmetatable({isPlayer=true,self=frameOwner,
 gameplayInput={allowed=function()return true end},
 cfg={enabled=true},state=nil,heldLast=false,cooldownUntil=0,
 heldInput=function()return false end,equipped=function()return nil end,
 charge={isStaff=function()return false end},
 types={Actor={STANCE={Spell=1,Weapon=2},getStance=function()return stance end,
  getSelectedSpell=function()return learned end,getSelectedEnchantedItem=function()return selected end}},
 require=guardEnvironment.require,core=core,promoteReady=function()end,
},{__index=_G})
loader=assert(loadstring(frameBody..'\nreturn frame'));setfenv(loader,frameEnvironment)
local actualFrame=loader()
for _,profile in ipairs({cfg.goldbrand,cfg.eltonbrand,cfg.razor})do
 selected=f.object(profile.recordId)
 assert(#enchantments[profile.enchantmentId].effects==1)
 assert(select(3,rules.meleeSource(selected))==profile,'Empty selector lost exact source authentication')
 assert(selectedGuard(),'Empty selector entered native/OSSC casting')
 frameOwner.controls.use=77;actualFrame()
 assert(frameOwner.controls.use==0,'Native item Use was not blocked for empty selector')
 learned='ordinary-spell';frameOwner.controls.use=77;actualFrame()
 assert(not selectedGuard() and frameOwner.controls.use==77,'Empty selector blocked a learned spell')
 learned=nil;stance=2;frameOwner.controls.use=77;actualFrame()
 assert(frameOwner.controls.use==77,'Empty selector blocked an ordinary physical attack')
 stance=1
end
print('PASS actual LOAD to gameplay: empty selector source authentication,6-charge quote/native1000 pool, read-only recharge, native Use suppression and physical/learned-spell isolation')
]=]
local run=assert(loadstring(fixture..'\n'..guardChecks,'@tools/test_empty_weapon_marker_selectors.lua:bridge'))
setfenv(run,setmetatable({registered=registered,read=read},{__index=_G}))
run()
