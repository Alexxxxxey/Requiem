-- Native-like permissions: PLAYER can read carried ItemData; only GLOBAL writes.
-- Actual shared charge reader and GLOBAL receipt handlers execute below.
local cfg=require('scripts.Requiem.balance_config').staffTest
-- Keep this payment fixture scoped to the three casting prototypes.
cfg.originalStaffGrants.enabled=false
cfg.blankStaffGrants.enabled=false
cfg.filledSoulGemGrants.enabled=false
for _,profile in ipairs(require('scripts.Requiem.staff_profiles').all())do profile.testGrantCount=nil end
local context='player'
local cell,otherCell={id='cell'},{id='other'}
local actor={id='player',cell=cell,isValid=function()return true end}
local replies={}
function actor:sendEvent(name,data)replies[#replies+1]={name=name,data=data}end
local equipped,dead
local values={}
local function item(id,charge,profile)
    profile=profile or cfg
    local object={id=id,profile=profile,recordId=profile==cfg and 'generated-staff' or 'generated-'..profile.key,weapon=true,count=1,parentContainer=actor,
        isValid=function(self)return not self.invalid end}
    values[object]={charge=charge}
    object.data=setmetatable({}, {
        __index=function(_,key)assert(key=='enchantmentCharge');return values[object].charge end,
        __newindex=function(_,key,value)
            assert(key=='enchantmentCharge')
            if context~='global' then error('Only global or self scripts can set the value') end
            values[object].charge=value
        end,
    })
    return object
end
local types={Player={objectIsInstance=function(object)return object==actor end},
    Actor={EQUIPMENT_SLOT={CarriedRight=1},getEquipment=function()return equipped end,
        isDead=function()return dead==true end},
    Weapon={objectIsInstance=function(object)return object.weapon==true end,
        record=function(object)return {enchant=object.foreign and 'foreign' or object.profile.enchantmentId}end},
    Item={itemData=function(object)return object.data end}}
package.loaded['openmw.types']=types
-- Native charge quotes now share the bow/melee reader and live pure effects.
types.Weapon.TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,
    BluntOneHand=3,BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
    MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13}
package.loaded['scripts.Requiem.pure_bonuses']={effectMagnitude=function()return 0 end}
package.loaded['openmw.storage']={globalSection=function()
    return {get=function()return {}end,getCopy=function()return {}end}
end}
package.loaded['openmw.core']={l10n=function()return function(key)return key end end,
    sendGlobalEvent=function(name,data)assert(name=='RequiemBowEnchantTestRequest' and data.actor==actor)end,
    magic={enchantments={records={
        [cfg.enchantmentId]={cost=cfg.chargeCost,charge=cfg.maxCharge},
        [cfg.stream.enchantmentId]={cost=cfg.stream.chargeCost,charge=cfg.stream.maxCharge},
        [cfg.healing.enchantmentId]={cost=cfg.healing.chargeCost,charge=cfg.healing.maxCharge}}}}}
package.loaded['openmw.world']={}
local shared=require('scripts.Requiem.staff_charge')
local script=dofile('scripts/Requiem/staff_test_global.lua')
local saved={records={fireball='generated-staff',firesparks='generated-firesparks',healing='generated-healing'},
    granted={fireball=true,firesparks=true,healing=true}}
script.engineHandlers.onLoad(saved)
local events=script.eventHandlers
local function request(token,object)
    object=object or equipped
    return {actor=actor,token=tostring(token),item=object,recordId=object.recordId,cellId=cell.id}
end
local function call(name,data)
    context='global';events['RequiemStaffTest'..name](data);context='player'
end
local function last()return replies[#replies].data end
local staff=item('staff',nil);equipped=staff
assert(shared.inspect(staff).currentCharge==cfg.maxCharge)
local allowed,why=pcall(function()staff.data.enchantmentCharge=cfg.maxCharge-cfg.chargeCost end)
assert(not allowed and why:find('Only global or self scripts',1,true))
local one=request(1)
call('Pay',one);assert(last().ok and values[staff].charge==cfg.maxCharge-cfg.chargeCost)
call('Pay',one);assert(last().ok and values[staff].charge==cfg.maxCharge-cfg.chargeCost,'duplicate charge')
local other=item('same-record-other-instance',400)
call('Pay',request(1,other));assert(not last().ok and values[other].charge==400)
call('Cancel',request(1,other));assert(values[staff].charge==cfg.maxCharge-cfg.chargeCost)
call('Cancel',one);assert(values[staff].charge==nil,'refund must restore exact unused/full state')
call('Cancel',one);call('Pay',one);assert(not last().ok and values[staff].charge==nil)
local two=request(2);call('Cancel',two);call('Pay',two)
assert(not last().ok and values[staff].charge==nil,'cancel-before-pay leaked a debit')
local three=request(3);call('Pay',three);call('Finalize',three);call('Finalize',three)
call('Cancel',three);call('Pay',three)
assert(not last().ok and values[staff].charge==cfg.maxCharge-cfg.chargeCost,'launched charge refunded/repaid')
local four=request(4);call('Finalize',four);call('Pay',four)
assert(not last().ok and values[staff].charge==cfg.maxCharge-cfg.chargeCost)
-- Source validation: rejection becomes terminal, so repairing the source cannot reuse its token.
for index,kind in ipairs({'dead','unequipped','cell','container','invalid','record','enchantment','empty'})do
    local object=item('rejected-'..kind,200);equipped=object
    local data=request(10+index)
    if kind=='dead' then dead=true
    elseif kind=='unequipped' then equipped=nil
    elseif kind=='cell' then actor.cell=otherCell
    elseif kind=='container' then object.parentContainer={}
    elseif kind=='invalid' then object.invalid=true
    elseif kind=='record' then object.recordId='foreign-staff'
    elseif kind=='enchantment' then object.foreign=true
    elseif kind=='empty' then values[object].charge=cfg.chargeCost-1 end
    local before=values[object].charge
    call('Pay',data);assert(not last().ok and values[object].charge==before,kind)
    dead=false;actor.cell=cell;equipped=object;object.parentContainer=actor;object.invalid=nil
    object.recordId='generated-staff';object.foreign=nil
    call('Pay',data);assert(not last().ok and values[object].charge==before,'reused rejected token '..kind)
end
-- Current-version saves persist paid receipts and bounded terminal watermarks; load never repays.
staff=item('save-staff',300);equipped=staff
local pending=request(30);call('Pay',pending);assert(values[staff].charge==300-cfg.chargeCost)
saved=script.engineHandlers.onSave()
script=dofile('scripts/Requiem/staff_test_global.lua');script.engineHandlers.onLoad(saved);events=script.eventHandlers
call('Pay',pending);assert(last().ok and values[staff].charge==300-cfg.chargeCost)
call('Cancel',pending);assert(values[staff].charge==300)
saved=script.engineHandlers.onSave()
script=dofile('scripts/Requiem/staff_test_global.lua');script.engineHandlers.onLoad(saved);events=script.eventHandlers
call('Pay',pending);assert(not last().ok and values[staff].charge==300)
local launched=request(31);call('Pay',launched)
saved=script.engineHandlers.onSave();script.engineHandlers.onLoad(saved)
call('Finalize',launched);call('Cancel',launched)
assert(values[staff].charge==300-cfg.chargeCost)
-- Nil/full pending receipts also survive load and refund without a numeric snapshot.
staff=item('save-unused',nil);equipped=staff
local unused=request(32);call('Pay',unused)
saved=script.engineHandlers.onSave();script.engineHandlers.onLoad(saved);call('Cancel',unused)
assert(values[staff].charge==nil)
-- An older PAID request survives a newer terminal token until its own disposition.
local olderItem=item('older-pending',300);equipped=olderItem
local older=request(33);call('Pay',older)
local newerItem=item('newer-final',300);equipped=newerItem
local newer=request(34);call('Pay',newer);call('Finalize',newer)
call('Pay',older);assert(last().ok and values[olderItem].charge==300-cfg.chargeCost)
call('Cancel',older);assert(values[olderItem].charge==300)
assert(values[newerItem].charge==300-cfg.chargeCost)
-- Repeated stream payments spend exactly one interval and retain no terminal receipts.
local stream=item('stream',cfg.stream.maxCharge,cfg.stream);equipped=stream
for token=100,1100 do
    if values[stream].charge<cfg.stream.chargeCost then values[stream].charge=cfg.stream.maxCharge end
    local before=values[stream].charge
    local tick=request(token);call('Pay',tick)
    assert(last().ok and values[stream].charge==before-cfg.stream.chargeCost)
    call('Pay',tick);assert(last().ok and values[stream].charge==before-cfg.stream.chargeCost)
    call('Finalize',tick)
end
saved=script.engineHandlers.onSave()
assert(next(saved.ledger)==nil,'terminal tick receipts accumulate indefinitely')
local terminalCount=0;for _ in pairs(saved.terminal)do terminalCount=terminalCount+1 end
assert(terminalCount==1 and saved.terminal.player=='1100')
call('Pay',request(100));assert(not last().ok,'terminal replay after many ticks debited again')
local count=#replies
for _,token in ipairs({'0','-1','1.2','01','word'})do call('Pay',request(token))end
assert(#replies==count,'invalid token reached a receipt')
-- Healing uses the same GLOBAL once-only reservation/refund, without a native payload.
local healing=item('healing',600,cfg.healing);equipped=healing
local healReceipt=request(1101);call('Pay',healReceipt)
assert(last().ok and values[healing].charge==560)
call('Pay',healReceipt);assert(values[healing].charge==560)
call('Cancel',healReceipt);assert(values[healing].charge==600)
healReceipt=request(1102);call('Pay',healReceipt);call('Finalize',healReceipt)
call('Cancel',healReceipt);assert(values[healing].charge==560)
-- Native records/grants cover all three profiles once, including current save/load.
local world=package.loaded['openmw.world']
local created,moved={},0
local originalRecord=types.Weapon.record
types.Weapon.record=function(object)
    if type(object)=='string' then assert(object=='silver staff');return {id=object} end
    return originalRecord(object)
end
types.Weapon.createRecordDraft=function(draft)return draft end
types.Actor.inventory=function(object)assert(object==actor);return actor end
world.createRecord=function(draft)
    local id='created-'..tostring(#created+1);created[#created+1]=draft;return {id=id}
end
world.createObject=function(recordId,count)
    return {recordId=recordId,count=count,data={},moveInto=function(self,inventory)
        assert(inventory==actor and self.data.enchantmentCharge==cfg.maxCharge);moved=moved+1
    end}
end
script=dofile('scripts/Requiem/staff_test_global.lua');events=script.eventHandlers
call('Request',{actor=actor})
assert(#created==3 and moved==0,'Normal registration does not issue developer prototypes')
call('Request',{actor=actor,grant=true})
assert(#created==3 and moved==3)
assert(created[1].enchant==cfg.enchantmentId and created[2].enchant==cfg.stream.enchantmentId)
assert(created[3].enchant==cfg.healing.enchantmentId)
assert(last().records.healing=='created-3')
assert(last().records.fireball=='created-1' and last().records.firesparks=='created-2')
call('Request',{actor=actor});assert(#created==3 and moved==3)
saved=script.engineHandlers.onSave()
script=dofile('scripts/Requiem/staff_test_global.lua');script.engineHandlers.onLoad(saved);events=script.eventHandlers
call('Request',{actor=actor});assert(#created==3 and moved==3,'current load duplicated a staff grant')
print('PASS: native-like local write denial/GLOBAL charge payment, exact copy, once-only receipts, refunds, cancel-before-pay, validation, save/load')
-- The original artifact uses the same exact-item transaction without cloning.
local magnus=item('original-magnus',5700,cfg.magnus);magnus.recordId=cfg.magnus.recordId;equipped=magnus
package.loaded['openmw.core'].magic.enchantments.records[cfg.magnus.enchantmentId]={cost=6,charge=5700}
local payMagnus=request(2000);call('Pay',payMagnus);assert(last().ok and values[magnus].charge==5694)
call('Pay',payMagnus);assert(values[magnus].charge==5694)
call('Cancel',payMagnus);assert(values[magnus].charge==5700)
local fake=item('copied-enchantment',5700,cfg.magnus);equipped=fake
call('Pay',request(2001));assert(not last().ok and values[fake].charge==5700)
assert(#created==3 and moved==3,'disabled roster grants must not issue Magnus or clone its record')
print('PASS: original Magnus exact record/ENCH, shared charge/refund, fake artifact rejection and disabled roster grants')
