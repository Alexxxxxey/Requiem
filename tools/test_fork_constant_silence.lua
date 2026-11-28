-- The inert Fork must leave the existing aggregate spell-status gate open.
-- Reuse real PLAYER input/transaction functions, not a second Silence rule.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local actorPrefix=assert(read('tools/test_daedra_normal_weapons.lua'):match('^(.-)\n%-%- Ordinary, quest/unique'))
local ledger=assert(loadstring(actorPrefix..'\n'..[=[
local profile=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey.fork)
local types=require('openmw.types')
Actor.getEquipment=function(a,slot)if slot~=nil then return a.equipment[slot]end;return a.equipment end
types.Weapon={objectIsInstance=function(item)return item.weapon end,
 record=function(item)return {id=item.recordId,enchant=item.enchant}end}
local a,runtime=fixture({kind='player',id='player',race='nord'},Player)
a.values.ResistMagicka=100
local fork={recordId=profile.recordId,enchant=profile.enchantmentId,weapon=true,isValid=function()return true end}
local foreign=0
return {
 update=function(equipped,value)
  a.values.Silence=(a.values.Silence or 0)-foreign+value;foreign=value
  a.equipment[Actor.EQUIPMENT_SLOT.CarriedRight]=equipped and fork or nil
  tick(runtime)
  return a.values.Silence or 0
 end,
 own=function()return runtime.engineHandlers.onSave().applied.equippedWeaponSilence end,
}
]=]))()
print=report
local source=read('tools/test_illusion_silence_casting.lua')
local prefix=assert(source:match('^(.-)\n%-%- Native aggregate'))
local run=assert(loadstring(prefix..'\nreturn function(ledger)\n'..[=[
local fork=assert(require('scripts.Requiem.balance_config').enchantingMvp.reviewedUniqueMelee.byKey.fork)
assert(#fork.effects==0 and fork.passive==nil)
local function aggregate(equipped,foreign)
 silence=ledger.update(equipped,foreign or 0)
 assert(ledger.own()==0)
end
for _,quick in ipairs({true,false})do
 selectSpell();aggregate(true,0)
 assert(not e.castingStatus.blocksSpell(f.self),'equipped Fork still silences ordinary spells')
 local before=reserves
 held(quick,.01)
 assert(reserves==before+1 and bank==90,'Fork blocked normal spell preparation')
 aggregate(false,0);f.frame(.01)
 assert(bank==90 and next(owed)~=nil,'removing Fork canceled normal preparation')
 -- An independent Silence still cancels/refunds the same actual cast once.
 aggregate(true,1);f.frame(.01)
 assert(bank==100 and next(owed)==nil and not e.readyProfile)
 assert(e.castingStatus.blocksSpell(f.self))
 aggregate(false,1);assert(e.castingStatus.blocksSpell(f.self))
 aggregate(true,0);assert(not e.castingStatus.blocksSpell(f.self))
 f.quick(false);f.use(false);f.frame(0)
end
report('PASS Fork: real Quick/Prepared casting allowed while held; independent Silence still blocks/cancels/refunds normally')
]=]..'\nend'))()
assert(xpcall(function()run(ledger)end,debug.traceback))
