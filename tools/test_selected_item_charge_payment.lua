-- Actual GLOBAL payment ledger/shared charge helper; inventory/engine handles
-- are modeled so PLAYER cannot write carried charge. Profile identity is a stub
-- here; the independent channel-item suite exercises its production resolver.
local context='player'
local actor={id='player',cell={id='cell'},isValid=function(self)return not self.invalid end}
local selected,spell,equipped,dead,weaponQuotes
local stance,canMove=1,true
local replies,values={},{}
function actor:sendEvent(name,data)replies[#replies+1]={name=name,data=data}end
local profiles={
    flight={recordId='flight-amulet',enchantmentId='flight-en',chargeCost=2,maxCharge=100},
    water={recordId='water-amulet',enchantmentId='water-en',chargeCost=3,maxCharge=100},
}
local staffProfile={recordId='staff',enchantmentId='staff-en',chargeCost=20,maxCharge=100}
local approved={['flight-amulet']=profiles.flight,['water-amulet']=profiles.water}
local function object(profile,charge,weapon)
    local item={recordId=profile.recordId,count=1,parentContainer=actor,profile=profile,
        enchant=profile.enchantmentId,clothing=not weapon,weapon=weapon==true,
        isValid=function(self)return not self.invalid end}
    values[item]={charge=charge}
    item.data=setmetatable({}, {
        __index=function(_,key)assert(key=='enchantmentCharge');return values[item].charge end,
        __newindex=function(_,key,value)
            assert(key=='enchantmentCharge' and context=='global','native GLOBAL-only ItemData write')
            if item.writeFailed then error('write failed') end
            values[item].charge=value
        end,
    })
    return item
end
package.loaded['openmw.types']={
    Player={objectIsInstance=function(value)return value==actor end},
    Actor={EQUIPMENT_SLOT={CarriedRight=1},getEquipment=function()return equipped end,
        STANCE={Spell=1,Weapon=2},getStance=function()return stance end,canMove=function()return canMove end,
        getSelectedSpell=function()return spell end,getSelectedEnchantedItem=function()return selected end,
        isDead=function()return dead==true end},
    Clothing={objectIsInstance=function(item)return item.clothing==true end},
    Item={itemData=function(item)return item.data end},
}
package.loaded['openmw.core']={l10n=function()return function(key)return key end end}
package.loaded['openmw.world']={}
package.loaded['scripts.Requiem.staff_profiles']={
    forItem=function(item)
        return item and item:isValid() and item.weapon and item.enchant==staffProfile.enchantmentId and staffProfile or nil
    end,
}
package.loaded['scripts.Requiem.channel_item_profiles']={
    byRecord=function(id)return approved[id]end,
    forItem=function(item)
        local profile=item and approved[item.recordId]
        return profile and item:isValid() and item.clothing and item.enchant==profile.enchantmentId and profile or nil
    end,
}
package.loaded['scripts.Requiem.enchanting_rules']={rechargeInfo=function(item)
    local max=item.profile.maxCharge
    local current=values[item].charge
    if current==nil then current=max end
    return {currentCharge=current,maxCharge=max,enchantment={cost=17,charge=max}}
end}
package.loaded['scripts.Requiem.weapon_charge_cost']={cost=function(value)
    weaponQuotes=(weaponQuotes or 0)+1
    return value/2
end}
local cfg=require('scripts.Requiem.balance_config').staffTest
local shared=require('scripts.Requiem.staff_charge')
local script=dofile('scripts/Requiem/staff_test_global.lua')
local events=script.eventHandlers
local function request(token,item,kind)
    item=item or selected
    return {actor=actor,token=tostring(token),item=item,recordId=item.recordId,
        cellId='cell',sourceKind=kind==false and nil or 'enchantedItem',perkReduction=.99}
end
local function call(name,data)
    context='global';events['RequiemStaffTest'..name](data);context='player'
end
local function last(event)
    local reply=assert(replies[#replies])
    assert(reply.name==(event or 'RequiemChannelItemPaid'),reply.name)
    return reply.data
end
local function reload()
    local saved=script.engineHandlers.onSave()
    script=dofile('scripts/Requiem/staff_test_global.lua')
    script.engineHandlers.onLoad(saved);events=script.eventHandlers
    return saved
end
selected=object(profiles.flight)
assert(shared.inspect(selected,actor,.99).cost==2 and not weaponQuotes,'weapon savings leaked into clothing')
assert(not pcall(function()selected.data.enchantmentCharge=99 end),'PLAYER inventory write allowed')
local one=request(1)
call('Pay',one);assert(last().ok and values[selected].charge==98)
call('Pay',one);assert(last().ok and values[selected].charge==98,'duplicate packet')
local other=object(profiles.flight,80)
call('Pay',request(1,other));assert(not last().ok and last().reason=='source-changed' and values[other].charge==80)
call('Cancel',request(1,other));assert(values[selected].charge==98,'foreign instance canceled receipt')
call('Cancel',one);assert(values[selected].charge==nil,'full native state not restored')
call('Cancel',one);call('Pay',one);assert(not last().ok and last().reason=='terminal')
-- Cancellation/finalization arriving first owns that token permanently.
local canceled=request(2);call('Cancel',canceled);call('Pay',canceled);assert(not last().ok)
local finalized=request(3);call('Finalize',finalized);call('Pay',finalized);assert(not last().ok)
-- Old staff serials, terminal keys and reply events are independent of clothing.
equipped=object(staffProfile,100,true)
local old=request(1,equipped,false);old.sourceKind=nil
call('Pay',old);assert(last('RequiemStaffTestPaid').ok and values[equipped].charge==91.5)
call('Finalize',old);call('Cancel',old);assert(values[equipped].charge==91.5)
local saved=reload()
assert(saved.terminal.player=='1' and saved.terminal['enchantedItem:player']=='3')
assert(weaponQuotes==1,'clothing called the weapon quote')
-- Incremental rollback preserves independent pool spending/recharge.
selected=object(profiles.flight,60)
local pending=request(4);call('Pay',pending);assert(last().ok and values[selected].charge==58)
values[selected].charge=48
call('Cancel',pending);assert(values[selected].charge==50,'refund erased another debit')
selected=object(profiles.water,60)
pending=request(5);call('Pay',pending);assert(last().ok and values[selected].charge==57)
values[selected].charge=99
call('Cancel',pending);assert(values[selected].charge==100,'refund exceeded capacity')
selected=object(profiles.flight)
pending=request(6);call('Pay',pending);values[selected].charge=88
call('Cancel',pending);assert(values[selected].charge==90,'nil snapshot erased concurrent debit')
-- The direct shared rollback has the same incremental semantics for clothing.
context='global';local reservation=assert(shared.reserve(selected,actor,.99));context='player'
values[selected].charge=80
context='global';shared.rollback(reservation);context='player'
assert(values[selected].charge==82)
-- No right-hand requirement and no coupling to the developer staff toggle.
local enabled=cfg.enabled;cfg.enabled=false;equipped=nil
selected=object(profiles.flight,80)
pending=request(7);call('Pay',pending);assert(last().ok and values[selected].charge==78)
call('Cancel',pending);cfg.enabled=enabled
-- Authenticated exact selected clothing, unchanged selection/cell/container and
-- alive Player are required before GLOBAL accepts each new payment.
for index,reason in ipairs({'unselected','spell','stance','incapacitated','dead','cell','container','count','invalid','record','enchantment','empty','write'})do
    selected=object(profiles.flight,50)
    local item=selected
    local data=request(10+index)
    if reason=='unselected' then selected=other
    elseif reason=='spell' then spell={id='spell'}
    elseif reason=='stance' then stance=2
    elseif reason=='incapacitated' then canMove=false
    elseif reason=='dead' then dead=true
    elseif reason=='cell' then actor.cell={id='elsewhere'}
    elseif reason=='container' then item.parentContainer={}
    elseif reason=='count' then item.count=0
    elseif reason=='invalid' then item.invalid=true
    elseif reason=='record' then item.recordId='unapproved'
    elseif reason=='enchantment' then item.enchant='foreign'
    elseif reason=='empty' then values[item].charge=1
    elseif reason=='write' then item.writeFailed=true end
    local before=values[item].charge
    call('Pay',data);assert(not last().ok and values[item].charge==before,reason)
    selected=item;spell=nil;stance=1;canMove=true;dead=false;actor.cell={id='cell'};item.parentContainer=actor
    item.count=1;item.invalid=nil;item.recordId=profiles.flight.recordId;item.enchant=profiles.flight.enchantmentId;item.writeFailed=nil
    call('Pay',data);assert(not last().ok and values[item].charge==before,'replayed rejected '..reason)
end
-- Saved paid reservations survive without replay and refund only their packet.
selected=object(profiles.flight,40)
pending=request(30);call('Pay',pending);assert(last().ok and values[selected].charge==38)
saved=reload();assert(saved.ledger['enchantedItem:player:30'].sourceKind=='enchantedItem')
call('Pay',pending);assert(last().ok and values[selected].charge==38)
values[selected].charge=28;call('Cancel',pending);assert(values[selected].charge==30)
reload();call('Pay',pending);assert(not last().ok and values[selected].charge==30)
selected=object(profiles.flight)
pending=request(31);call('Pay',pending);reload();call('Cancel',pending)
assert(values[selected].charge==nil,'saved unused/full reservation lost nil state')
selected=object(profiles.water,50)
pending=request(32);call('Pay',pending);reload();call('Finalize',pending);call('Cancel',pending)
assert(values[selected].charge==47,'consumed saved packet refunded')
-- A disposition survives a lost queued event/acknowledgment: paid save state
-- can finalize once, then safely acknowledge the same request after reload.
selected=object(profiles.flight,50)
pending=request(40);call('Pay',pending);assert(last().ok and values[selected].charge==48)
reload()
local mismatch=object(profiles.flight,50)
local mismatched=request(40,mismatch)
local beforeAck=#replies;call('Finalize',mismatched)
assert(#replies==beforeAck,'acknowledged a different source while receipt is pending')
call('Finalize',pending)
local ack=last('RequiemChannelItemClosed')
assert(ack.token==pending.token and ack.item==pending.item and ack.recordId==pending.recordId
    and ack.cellId==pending.cellId and ack.operation=='finalize')
assert(values[selected].charge==48,'finalize performed another payment')
local afterFinalize=reload()
assert(not afterFinalize.ledger['enchantedItem:player:40'])
call('Finalize',pending);assert(last('RequiemChannelItemClosed').token=='40' and last('RequiemChannelItemClosed').operation=='finalize')
call('Cancel',pending);assert(values[selected].charge==48,'saved finalized packet refunded')
-- A detached cancellation also remains retryable across saves. Failed refund
-- writes retain the paid receipt and never acknowledge closing it early.
selected=object(profiles.flight,50)
pending=request(41);call('Pay',pending);assert(last().ok and values[selected].charge==48)
values[selected].charge=38;selected.writeFailed=true
beforeAck=#replies;call('Cancel',pending)
assert(#replies==beforeAck,'failed refund acknowledged before completing')
local afterFailure=reload()
assert(afterFailure.ledger['enchantedItem:player:41'] and values[selected].charge==38)
selected.writeFailed=nil
call('Cancel',pending);ack=last('RequiemChannelItemClosed')
assert(ack.token=='41' and ack.operation=='cancel' and values[selected].charge==40)
reload();call('Cancel',pending)
assert(last('RequiemChannelItemClosed').operation=='cancel' and values[selected].charge==40,
    'duplicate saved cancellation refunded twice')
-- Repeated packets retain only bounded per-source terminal watermarks.
selected=object(profiles.water,50)
for token=100,300 do
    values[selected].charge=50
    local data=request(token);call('Pay',data);assert(last().ok and values[selected].charge==47)
    call('Pay',data);assert(last().ok and values[selected].charge==47)
    call('Finalize',data)
end
saved=script.engineHandlers.onSave();assert(next(saved.ledger)==nil)
local count=0;for _ in pairs(saved.terminal)do count=count+1 end
assert(count==2 and saved.terminal.player=='1' and saved.terminal['enchantedItem:player']=='300')
local replyCount=#replies
for _,token in ipairs({'0','-1','01','bad'})do call('Pay',request(token))end
local unknown=request(301);unknown.sourceKind='foreign';call('Pay',unknown)
assert(#replies==replyCount,'invalid source kind/token accepted')
assert(weaponQuotes==1,'clothing reserve applied weapon discounts')
print('PASS: selected clothing GLOBAL-only fixed charge; exact item/source/selection/spell/stance/mobility/owner/cell/life validation; independent staff tokens/events; once-only/cancel-first/finalize/cancel acknowledgments/refunds/current-save/bounded replay ledger and no weapon discount')
