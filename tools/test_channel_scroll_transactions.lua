-- Actual LOCAL/GLOBAL receipt implementation with mocked public engine APIs.
-- Native inventory operations and event deliveries are independently stepped.
local report=print
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.channelScrolls
local rules=require('scripts.Requiem.channel_scroll_rules')
local def=assert(rules.byRecord('sc_uthshandofheaven'))
local scrollId, spellId=def.recordId, def.spellId
local actors, inventory, selected, selectedSpell, globalEvents, playerEvents={}, {}, nil,nil,{},{}
local removals, restores, refreshes, payments, messages=0,0,0,0,{}
local held, releasedCurrent=true,true
local function actor(id,player)
    local a={id=id,player=player}
    function a:isValid()return true end
    function a:sendEvent(name,data)playerEvents[#playerEvents+1]={name=name,data=data,actor=self}end
    actors[#actors+1]=a;return a
end
local player=actor('player',true)
local other=actor('npc',false)
local records={other={id='other',isScroll=true,enchant=def.enchantmentId}}
local enchantments={}
for _,definition in ipairs(rules.recordDefinitions())do
    records[definition.recordId]={id=definition.recordId,isScroll=true,enchant=definition.enchantmentId}
    enchantments[definition.enchantmentId]={type=0}
end
local nextItem=0
local function item(recordId,count,owner,parent)
    nextItem=nextItem+1
    local o={id='item'..nextItem,recordId=recordId or scrollId,count=count or 1,
        owner=owner or {},data={},parentContainer=parent or player,book=true}
    function o:isValid()return self.count>0 end
    function o:remove(n)
        assert(n==1,'only one exact copy may be debited')
        self.count=self.count-n;removals=removals+1
        if self.count==0 and selected==self then selected=nil end
    end
    function o:moveInto(destination)
        assert(destination==inventory)
        self.parentContainer=player;inventory[#inventory+1]=self
    end
    inventory[#inventory+1]=o
    return o
end
local Actor={getSelectedSpell=function()return selectedSpell end,
    getSelectedEnchantedItem=function()return selected end,
    inventory=function(a)assert(a==player);return inventory end}
local I={InventoryExtender={update=function()refreshes=refreshes+1 end}}
package.loaded['openmw.types']={Actor=Actor,
    Book={objectIsInstance=function(o)return o.book==true end,record=function(o)return records[o.recordId]end},
    Item={itemData=function(o)return o.data end},
    Player={objectIsInstance=function(a)return a.player==true end}}
package.loaded['openmw.self']={object=player}
package.loaded['openmw.interfaces']=I
package.loaded['openmw.ui']={showMessage=function(key)messages[#messages+1]=key end}
package.loaded['openmw.core']={magic={ENCHANTMENT_TYPE={CastOnce=0},enchantments={records=enchantments}},
    l10n=function()return function(key)return key end end,
    sendGlobalEvent=function(name,data)globalEvents[#globalEvents+1]={name=name,data=data}end}
package.loaded['openmw.world']={createObject=function(recordId,count)
    restores=restores+1
    local o=item(recordId,count,nil,nil)
    table.remove(inventory) -- createObject is initially outside inventory.
    o.parentContainer=nil
    return o
end}
local playerScript,globalScript,api
local function install()
    playerScript=dofile('scripts/Requiem/channel_scroll_player.lua')
    globalScript=dofile('scripts/Requiem/channel_scroll_global.lua')
    api=playerScript.interface
    assert(playerScript.interfaceName=='RequiemChannelScrolls')
end
local function dispatchGlobal(index)
    local e=table.remove(globalEvents,index or 1);assert(e,'missing global delivery')
    globalScript.eventHandlers[e.name](e.data);return e
end
local function dispatchPlayer(index)
    local e=table.remove(playerEvents,index or 1);assert(e,'missing player delivery')
    assert(e.actor==player)
    playerScript.eventHandlers[e.name](e.data);return e
end
local function drain()
    while #globalEvents>0 or #playerEvents>0 do
        while #globalEvents>0 do dispatchGlobal()end
        while #playerEvents>0 do dispatchPlayer()end
    end
    playerScript.engineHandlers.onUpdate()
end
local function count(recordId)
    local n=0
    for _,o in ipairs(inventory)do
        if o.recordId==(recordId or scrollId) and o.parentContainer==player then n=n+o.count end
    end
    return n
end
local function start(stack)
    selected=stack;selectedSpell=nil;held=true;releasedCurrent=true
    local selection=api.selected()
    local mapped=rules.byRecord(stack.recordId)
    assert(selection and selection.item==stack and selection.recordId==mapped.recordId and selection.spellId==mapped.spellId)
    local source=api.begin(stack,function()return held end,function()return releasedCurrent end)
    assert(source and source.kind=='scroll' and source.recordId==mapped.recordId)
    assert(api.isCurrentSource(source) and not api.isActiveSource(source) and not api.isPendingSource(source))
    assert(not pcall(function()source.token='forged'end),'public source must be immutable')
    return source
end
local function request(source,confirm)
    assert(api.requestActivation(source,function(ok)
        payments=payments+1
        if ok and confirm~=false then
            assert(api.isActiveSource(source))
            assert(api.confirmActivated(source))
        end
    end))
    assert(api.isPendingSource(source) and not api.isActiveSource(source))
    assert(not api.requestActivation(source,function()error('duplicate payment callback')end))
end
local function deepCopy(t)
    -- Save data contains engine objects as identities, not table copies.
    if type(t)~='table' or t.id then return t end
    local out={};for k,v in pairs(t)do out[k]=deepCopy(v)end;return out
end
local function reload()
    local ps=deepCopy(playerScript.engineHandlers.onSave())
    local gs=deepCopy(globalScript.engineHandlers.onSave())
    globalEvents,playerEvents={},{} -- queued cross-context events are not saved.
    install();globalScript.engineHandlers.onLoad(gs);playerScript.engineHandlers.onLoad(ps)
    return ps,gs
end
install()

-- Only the selected, configured CastOnce BOOK is eligible; learned spells
-- and another same-record inventory stack are deliberately insufficient.
local a=item(scrollId,2,{recordId='owner',factionId='guild',factionRank=3})
a.data.enchantmentCharge=7;a.data.soul='soul'
selected=a
assert(api.selected())
selectedSpell={id=spellId};assert(not api.selected());selectedSpell=nil
selected=nil;assert(not api.begin(a,function()return true end))
selected=a;assert(not api.begin(a,nil));assert(not api.begin(a,function()return false end))
local originalType=enchantments[def.enchantmentId].type
enchantments[def.enchantmentId].type=1;assert(not api.selected())
enchantments[def.enchantmentId].type=originalType
records[scrollId].isScroll=false;assert(not api.selected());records[scrollId].isScroll=true
records[scrollId].enchant='wrong';assert(not api.selected());records[scrollId].enchant=def.enchantmentId
cfg.enabled=false;assert(not api.selected());cfg.enabled=true
a.parentContainer=other;assert(not api.selected());a.parentContainer=player
a.book=false;assert(not api.selected());a.book=true

local before=count()
local source=start(a)
assert(not api.begin(a,function()return true end),'one internal cast owner')
assert(not api.isCurrentSource({kind='scroll',recordId=scrollId,token='forged'}))
assert(not api.isCurrentSource({kind='spell',recordId=scrollId,token=source.token}))
assert(not api.isCurrentSource({kind='scroll',recordId='other',token=source.token}))
assert(not api.requestActivation(source,nil))
held=false;assert(not api.isCurrentSource(source) and not api.requestActivation(source,function()end))
assert(api.cancel(source,'early-release'));assert(count()==before and removals==0 and #globalEvents==0)
assert(not api.cancel(source,'twice'))

-- Successful held activation pays exactly one stack member. Once confirmed,
-- release, duplicate payments, cancel and current load cannot refund it.
source=start(a);request(source)
local payRequest=dispatchGlobal()
assert(a.count==1 and count()==before-1 and removals==1)
globalScript.eventHandlers[payRequest.name](payRequest.data)
drain();assert(payments==1 and api.isActiveSource(source) and removals==1)
held=false;assert(not api.isActiveSource(source));api.finish(source,'release');drain()
assert(count()==before-1 and restores==0)
globalScript.eventHandlers.RequiemChannelScrollCancel(payRequest.data)
assert(restores==0)
globalScript.eventHandlers.RequiemChannelScrollPay(payRequest.data);drain()
assert(removals==1 and payments==1)

-- Consumption of the last copy clears selection and invalidates the handle,
-- while its authenticated paid source continues to authorize the provider.
source=start(a);request(source);dispatchGlobal();assert(not a:isValid() and selected==nil)
assert(api.isCurrentSource(source) and not api.isActiveSource(source));drain()
assert(api.isActiveSource(source));local spentCount=count()
local ps=reload();assert(ps.context.phase=='active');drain()
assert(not api.isCurrentSource(source) and count()==spentCount and restores==0)

-- A cancel can precede Pay or arrive before/after its acknowledgement. All
-- orderings return exactly one unactivated copy and never run its callback.
local b=item(scrollId,3,{recordId='other-owner',factionId='faction',factionRank=2})
b.data.enchantmentCharge=9;b.data.soul='filled-soul';b.data.condition=17
source=start(b);request(source);api.cancel(source,'before-global')
assert(#globalEvents==2);dispatchGlobal(2);dispatchGlobal();drain()
assert(b.count==3 and removals==2 and restores==0)

source=start(b);request(source);payRequest=dispatchGlobal();api.cancel(source,'before-ack')
drain();assert(b.count==2 and restores==1)
local restored=inventory[#inventory]
assert(restored.count==1 and restored.recordId==scrollId and restored.owner.recordId=='other-owner'
    and restored.owner.factionId=='faction' and restored.owner.factionRank==2
    and restored.data.enchantmentCharge==9 and restored.data.soul=='filled-soul' and restored.data.condition==17)
globalScript.eventHandlers.RequiemChannelScrollCancel(payRequest.data)
globalScript.eventHandlers.RequiemChannelScrollPay(payRequest.data);drain();assert(restores==1)

source=start(b);request(source,false);dispatchGlobal();drain();assert(api.isActiveSource(source))
local countBeforeRefund=count();api.cancel(source,'provider-failed');drain()
assert(count()==countBeforeRefund+1 and restores==2)

-- Holding stops, another stack is selected, or a spell is selected while the
-- GLOBAL answer is in flight: the paid receipt is canceled, never activated.
for _,interrupt in ipairs({'release','same-record-item','spell','disabled','callback-error'})do
    local c=item(scrollId,1)
    source=start(c)
    local calls=payments
    if interrupt=='callback-error' then
        assert(api.requestActivation(source,function(ok)assert(ok);error('provider failure')end))
    else request(source)end
    dispatchGlobal()
    if interrupt=='release' then held=false
    elseif interrupt=='same-record-item' then selected=b
    elseif interrupt=='spell' then selectedSpell={id='other'}
    elseif interrupt=='disabled' then cfg.enabled=false end
    local n=count();drain();assert(count()==n+1 and not api.isActiveSource(source))
    if interrupt~='callback-error' then assert(payments==calls)end
    held=true;selectedSpell=nil;cfg.enabled=true
end

-- Strict GLOBAL revalidation catches a stale exact selection/inventory/book
-- identity. Another item is never debited via an inventory find(recordId).
for _,interrupt in ipairs({'selection','spell','inventory','not-book','not-scroll','wrong-enchant','wrong-type','disabled'})do
    local c=item(scrollId,1)
    source=start(c);request(source)
    if interrupt=='selection' then selected=b
    elseif interrupt=='spell' then selectedSpell={id=spellId}
    elseif interrupt=='inventory' then c.parentContainer=other
    elseif interrupt=='not-book' then c.book=false
    elseif interrupt=='not-scroll' then records[scrollId].isScroll=false
    elseif interrupt=='wrong-enchant' then records[scrollId].enchant='other'
    elseif interrupt=='wrong-type' then enchantments[def.enchantmentId].type=1
    else cfg.enabled=false end
    local n=removals;dispatchGlobal();drain();assert(removals==n and c.count==1)
    selectedSpell=nil;c.parentContainer=player;c.book=true;records[scrollId].isScroll=true
    records[scrollId].enchant=def.enchantmentId;enchantments[def.enchantmentId].type=0;cfg.enabled=true
end
assert(#messages==8)

-- An engine refusal to remove its exact stack is a failed payment, never a
-- receipt that can authorize the provider or mint a refund.
local failed=item(scrollId,1)
function failed:remove()error('native inventory operation refused')end
source=start(failed);request(source)
local refusedRemovals,refusedRefunds=removals,restores
dispatchGlobal();drain()
assert(failed.count==1 and removals==refusedRemovals and restores==refusedRefunds
    and not api.isActiveSource(source) and messages[#messages]=='ChannelScrollUnavailableMessage')

-- Forged/ineligible global traffic and wrong source reuse cannot debit or
-- cancel a real pending receipt; accepted duplicates still pay only once.
local c=item(scrollId,1)
source=start(c);request(source);payRequest=dispatchGlobal()
local n=removals
globalScript.eventHandlers.RequiemChannelScrollPay({actor=other,token='1',item=c,recordId=scrollId,spellId=spellId})
globalScript.eventHandlers.RequiemChannelScrollPay({actor=player,token='invalid',item=c,recordId=scrollId,spellId=spellId})
globalScript.eventHandlers.RequiemChannelScrollPay({actor=player,token=1,item=c,recordId=scrollId,spellId=spellId})
globalScript.eventHandlers.RequiemChannelScrollPay({actor=player,token=source.token,item=b,recordId='other',spellId=spellId})
globalScript.eventHandlers.RequiemChannelScrollCancel({actor=player,token=source.token,item=b,recordId='other',spellId=spellId})
assert(removals==n)
drain();assert(api.isActiveSource(source));api.finish(source,'release');drain()

-- Current saves never resume holds. A paid-but-unconfirmed snapshot refunds
-- once even if the old acknowledgment/finalization was not in the save.
for _,phase in ipairs({'preparing','pay-queued','paid-before-ack','paid-before-confirm','active-before-finalize','active'})do
    c=item(scrollId,1)
    source=start(c)
    if phase~='preparing' then request(source,phase~='paid-before-confirm')end
    if phase~='preparing' and phase~='pay-queued' then dispatchGlobal()end
    if phase=='paid-before-confirm' or phase=='active-before-finalize' then
        while #playerEvents>0 do dispatchPlayer()end
    elseif phase=='active' then drain()end
    local countBefore=count()
    local snapshot=reload();drain()
    assert(not api.isCurrentSource(source) and not api.isActiveSource(source))
    local shouldRefund=phase=='paid-before-ack' or phase=='paid-before-confirm'
    assert(count()==countBefore+(shouldRefund and 1 or 0),phase..' wrong save payment result')
    local stable=count();reload();drain();assert(count()==stable,'reloading recovered state duplicates refund')
    assert(not snapshot.context or snapshot.context.token==source.token)
end

-- Inactivation behaves identically: paid/pending receipts refund; an active
-- effect has already consumed its copy and cannot turn into a free recast.
for _,phase in ipairs({'preparing','pending','paid','active'})do
    c=item(scrollId,1);source=start(c)
    if phase~='preparing' then request(source,phase=='active')end
    if phase=='paid' or phase=='active' then dispatchGlobal();drain()end
    local n=count();playerScript.engineHandlers.onInactive();drain()
    assert(not api.isCurrentSource(source))
    assert(count()==n+(phase=='paid' and 1 or 0),phase..' inactive count')
end
assert(refreshes>0 and removals>0 and restores>0)
report('PASS: exact selected BOOK, immutable authenticated source, one paid copy/hold, last-copy auto-clear, strict GLOBAL revalidation/refused removal, cancel-before/after/late/duplicate receipts, public owner/item-data refund, failed provider, held/selection interruption, current save/load/inactive and coalesced public IE update; no native cast or Magicka API')

-- Every approved item uses its own configured enchantment/spell and the same
-- authoritative payment/refund contract. Exact mappings remain mandatory
-- even when another approved scroll exists in the same inventory.
local definitions=rules.recordDefinitions()
assert(#definitions==217)
for _,definition in ipairs(definitions)do
    if definition.castType == 'channel' then
    local recordId=definition.recordId
    local stack=item(recordId,2,{recordId='water-owner',factionId='water-faction',factionRank=4})
    stack.data.enchantmentCharge=11;stack.data.soul='water-soul'
    local before=count(recordId)
    local otherDefinition
    for _, candidate in ipairs(definitions) do
        if candidate.spellId ~= definition.spellId then otherDefinition=candidate;break end
    end
    assert(otherDefinition)
    source=start(stack)
    assert(not api.isCurrentSource({kind='scroll',recordId=otherDefinition.recordId,token=source.token}))
    api.cancel(source,'early-release');drain();assert(count(recordId)==before)
    source=start(stack);request(source)
    local queued=globalEvents[1]
    assert(queued.data.recordId==recordId and queued.data.spellId==definition.spellId)
    payRequest=dispatchGlobal()
    local paidRemovals=removals
    globalScript.eventHandlers.RequiemChannelScrollPay({actor=player,token=source.token,item=stack,
        recordId=recordId,spellId=otherDefinition.spellId})
    globalScript.eventHandlers.RequiemChannelScrollCancel({actor=player,token=source.token,item=stack,
        recordId=recordId,spellId=otherDefinition.spellId})
    -- Deliver the genuine success before the rejected duplicate. Neither a
    -- mismapped duplicate nor an approved different spell can refund/debit it.
    drain();assert(api.isActiveSource(source) and removals==paidRemovals and count(recordId)==before-1)
    held=false;api.finish(source,'release');drain();held=true
    source=start(stack);request(source);dispatchGlobal()
    assert(not stack:isValid() and selected==nil and api.isCurrentSource(source))
    drain();assert(api.isActiveSource(source) and count(recordId)==before-2)
    local spent=count(recordId);local saved=reload();drain()
    assert(saved.context.recordId==recordId and saved.context.phase=='active'
        and count(recordId)==spent and not api.isActiveSource(source))

    local refundStack=item(recordId,1,{recordId='water-owner',factionId='water-faction',factionRank=4})
    refundStack.data.enchantmentCharge=11;refundStack.data.soul='water-soul'
    source=start(refundStack);request(source,false);dispatchGlobal();drain()
    local afterDebit=count(recordId)
    api.cancel(source,'provider-environment-failed');drain()
    local copy=inventory[#inventory]
    assert(count(recordId)==afterDebit+1 and copy.recordId==recordId and copy.count==1
        and copy.owner.recordId=='water-owner' and copy.owner.factionId=='water-faction'
        and copy.owner.factionRank==4 and copy.data.enchantmentCharge==11 and copy.data.soul=='water-soul')

    local rejected=item(recordId,1)
    source=start(rejected);request(source)
    globalEvents[1].data.spellId=otherDefinition.spellId
    local removalBefore=removals;drain()
    assert(rejected.count==1 and removals==removalBefore and not api.isActiveSource(source),
        'a real selected scroll cannot pay for another approved spell')
    end
end

for _,definition in ipairs({cfg.waterWalking,cfg.waterBreathing})do
    local recordId=definition.recordId
    for _,phase in ipairs({'preparing','pay-queued','paid-before-ack','paid-before-confirm','active-before-finalize','active'})do
        local copy=item(recordId,1)
        source=start(copy)
        if phase~='preparing' then request(source,phase~='paid-before-confirm')end
        if phase~='preparing' and phase~='pay-queued' then dispatchGlobal()end
        if phase=='paid-before-confirm' or phase=='active-before-finalize' then
            while #playerEvents>0 do dispatchPlayer()end
        elseif phase=='active' then drain()end
        local before=count(recordId)
        reload();drain()
        local refundExpected=phase=='paid-before-ack' or phase=='paid-before-confirm'
        assert(count(recordId)==before+(refundExpected and 1 or 0),recordId..' '..phase..' save result')
        assert(not api.isCurrentSource(source))
        local stable=count(recordId);reload();drain();assert(count(recordId)==stable)
    end
end
report('PASS: canonical and original held BOOK/enchantment/spell mappings, no cross-mapped activation or duplicate receipt debit, per-kind last copy, original owner/item-data provider-failure refund and current held-scroll save phases without refill or resumed hold')

-- Release scrolls own the prepared selection across button-up and the queued
-- payment. A real dispatch spends the receipt once, independently of success
-- of its eventual gameplay payload; pending cancellation remains refundable.
local function startReleased(stack)
    local source=start(stack)
    assert(api.isReleaseSource(source))
    assert(not api.requestActivation(source,function()error('unlatched payment')end))
    held=false
    assert(api.isReleaseSource(source) and not api.isCurrentSource(source),
        'button-up must preserve eligible prepared selection without yet authorizing payment')
    assert(api.latchRelease(source) and api.isCurrentSource(source))
    assert(not api.latchRelease(source) and not api.isReleaseSource(source))
    return source
end
local function requestReleased(source,releaseSpell,consume)
    assert(api.requestActivation(source,function(ok)
        payments=payments+1
        assert(ok and api.isCurrentSource(source) and api.isActiveSource(source))
        assert(not api.confirmActivated(source),'release sources cannot use held-channel finalization')
        if consume then
            assert(api.consumeRelease(source,releaseSpell))
            assert(not api.consumeRelease(source,releaseSpell),'only one dispatch attempt may consume the receipt')
        end
    end))
    assert(api.isPendingSource(source))
    assert(not api.latchRelease(source))
end
local function claimed(source,releaseSpell,actorOverride)
    assert(globalScript.interfaceName=='RequiemScrollPayments')
    return globalScript.interface.claimRelease(actorOverride or player,source,releaseSpell)
end

-- A held source cannot latch/consume/claim a release even when it is paid.
local heldCopy=item(scrollId,1)
source=start(heldCopy)
assert(not api.isReleaseSource(source) and not api.latchRelease(source))
request(source,false);dispatchGlobal();drain()
assert(not api.consumeRelease(source,spellId) and not claimed(source,spellId))
api.cancel(source,'channel-provider-failed');drain()

local releaseDefinitions={}
for _,definition in ipairs(definitions)do
    if definition.castType=='release' then releaseDefinitions[#releaseDefinitions+1]=definition end
end
assert(#releaseDefinitions==188) --76 canonical +112 approved original releases.
for _,definition in ipairs(releaseDefinitions)do
    assert(definition.castType=='release')
    local recordId,releaseSpell=definition.recordId,definition.spellId
    local otherRelease=definition.spellId==cfg.burden.spellId and cfg.jump or cfg.burden
    local stack=item(recordId,2,{recordId='release-owner',factionId='release-faction',factionRank=5})
    stack.data.enchantmentCharge=13;stack.data.soul='release-soul'
    selected=stack;selectedSpell=nil;held=true
    assert(not api.begin(stack,function()return held end),'release source needs a post-release ownership callback')

    -- Selection, spell ownership, feature state and both callbacks must agree.
    source=start(stack);held=false
    selected=nil;assert(not api.isReleaseSource(source) and not api.latchRelease(source));selected=stack
    selectedSpell={id=releaseSpell};assert(not api.isReleaseSource(source));selectedSpell=nil
    cfg.enabled=false;assert(not api.latchRelease(source));cfg.enabled=true
    releasedCurrent=false;assert(not api.latchRelease(source));releasedCurrent=true
    assert(api.isReleaseSource(source) and api.latchRelease(source))
    local unspent=count(recordId)
    api.cancel(source,'early-prepared-cancel');drain();assert(count(recordId)==unspent)

    -- A genuine paid release ignores physical button-up but rejects any other
    -- configured spell, actor, token or record before finalization/dispatch.
    source=startReleased(stack)
    assert(not claimed(source,releaseSpell),'a queued/unpaid source cannot launch a GLOBAL payload')
    requestReleased(source,releaseSpell,false)
    payRequest=dispatchGlobal()
    while #playerEvents>0 do dispatchPlayer()end
    assert(api.isCurrentSource(source) and api.isActiveSource(source) and not held)
    assert(not api.consumeRelease(source,otherRelease.spellId))
    assert(not claimed(source,otherRelease.spellId))
    assert(not claimed(source,releaseSpell,other))
    assert(not claimed({kind='spell',token=source.token,recordId=recordId},releaseSpell))
    assert(not claimed({kind='scroll',token=source.token,recordId=otherRelease.recordId},releaseSpell))
    assert(not claimed({kind='scroll',token='invalid',recordId=recordId},releaseSpell))
    local sameSpell
    for _,candidate in ipairs(releaseDefinitions)do
        if candidate~=definition and candidate.spellId==releaseSpell then sameSpell=candidate;break end
    end
    if sameSpell then
        local mismapped={kind='scroll',token=source.token,recordId=sameSpell.recordId}
        assert(sameSpell.spellId==releaseSpell)
        assert(not api.isCurrentSource(mismapped) and not api.consumeRelease(mismapped,releaseSpell))
        assert(not claimed(mismapped,releaseSpell),'shared spell profiles cannot cross exact-record receipts')
        local sameSpellData={actor=player,token=source.token,item=stack,
            recordId=sameSpell.recordId,spellId=releaseSpell}
        local prior=count(recordId)
        globalScript.eventHandlers.RequiemChannelScrollPay(sameSpellData)
        globalScript.eventHandlers.RequiemChannelScrollCancel(sameSpellData)
        assert(count(recordId)==prior and api.isActiveSource(source))
    end
    local castType=definition.castType;definition.castType='channel'
    assert(not api.consumeRelease(source,releaseSpell) and not claimed(source,releaseSpell))
    definition.castType=castType
    assert(api.consumeRelease(source,releaseSpell))
    assert(not api.consumeRelease(source,releaseSpell))
    assert(claimed(source,releaseSpell), 'GLOBAL claim must accept a paid receipt before queued Finalize')
    assert(not claimed(source,releaseSpell))
    drain();api.finish(source,'dispatch-complete');drain()
    assert(count(recordId)==unspent-1)
    globalScript.eventHandlers.RequiemChannelScrollCancel(payRequest.data)
    assert(count(recordId)==unspent-1,'dispatched release is spent even if executor fails')

    -- Consuming the last copy clears native selection; Finalize may arrive
    -- before the global cast request without rejecting that first request.
    source=startReleased(stack);requestReleased(source,releaseSpell,true);payRequest=dispatchGlobal()
    assert(not stack:isValid() and selected==nil and api.isCurrentSource(source))
    drain();assert(api.isCurrentSource(source) and not api.isPendingSource(source))
    assert(claimed(source,releaseSpell),'GLOBAL claim must accept active receipt after Finalize')
    assert(not claimed(source,releaseSpell))
    local spent=count(recordId)
    local saved=reload();drain()
    assert(saved.context.castType=='release' and saved.context.released==true
        and saved.context.phase=='active' and count(recordId)==spent)
    assert(not claimed(source,releaseSpell),'saved dispatch claim must remain exactly once')
    assert(not api.consumeRelease(source,releaseSpell))

    -- Before dispatch, every queued cancellation ordering refunds one exact
    -- copy, with item properties preserved and no late callback execution.
    local refundCopy=item(recordId,1,{recordId='release-owner',factionId='release-faction',factionRank=5})
    refundCopy.data.enchantmentCharge=13;refundCopy.data.soul='release-soul'
    source=startReleased(refundCopy);requestReleased(source,releaseSpell,false)
    api.cancel(source,'before-global')
    dispatchGlobal(2);dispatchGlobal();drain()
    assert(refundCopy.count==1 and not claimed(source,releaseSpell))

    source=startReleased(refundCopy);requestReleased(source,releaseSpell,false);payRequest=dispatchGlobal()
    api.cancel(source,'before-ack');local refunded=count(recordId);drain()
    assert(count(recordId)==refunded+1 and not claimed(source,releaseSpell))
    local copy=inventory[#inventory]
    assert(copy.recordId==recordId and copy.owner.recordId=='release-owner'
        and copy.owner.factionId=='release-faction' and copy.owner.factionRank==5
        and copy.data.enchantmentCharge==13 and copy.data.soul=='release-soul')
    globalScript.eventHandlers.RequiemChannelScrollPay(payRequest.data)
    globalScript.eventHandlers.RequiemChannelScrollCancel(payRequest.data);drain()
    assert(count(recordId)==refunded+1)

    for _,interrupt in ipairs({'owner','selection','spell','disabled'})do
        local copy=item(recordId,1)
        source=startReleased(copy);requestReleased(source,releaseSpell,false);dispatchGlobal()
        if interrupt=='owner' then releasedCurrent=false
        elseif interrupt=='selection' then selected=heldCopy
        elseif interrupt=='spell' then selectedSpell={id=releaseSpell}
        else cfg.enabled=false end
        local before=count(recordId);drain()
        assert(count(recordId)==before+1 and not api.isCurrentSource(source))
        releasedCurrent=true;selectedSpell=nil;cfg.enabled=true
        assert(not claimed(source,releaseSpell))
    end

    local remainingCopy=item(recordId,2)
    source=startReleased(remainingCopy);requestReleased(source,releaseSpell,false);dispatchGlobal()
    assert(remainingCopy.count==1)
    selected=nil
    assert(not api.isCurrentSource(source),'deselecting a non-exhausted stack must cancel the pending release')
    local before=count(recordId);drain()
    assert(count(recordId)==before+1 and not claimed(source,releaseSpell))

    for _,phase in ipairs({'preparing','pay-queued','paid-before-ack','paid-before-consume',
        'active-before-finalize','active','active-claimed'})do
        local copy=item(recordId,1)
        if phase=='preparing' then source=start(copy)
        else
            source=startReleased(copy)
            requestReleased(source,releaseSpell,phase~='paid-before-consume')
        end
        if phase~='preparing' and phase~='pay-queued' then dispatchGlobal()end
        if phase=='paid-before-consume' or phase=='active-before-finalize' then
            while #playerEvents>0 do dispatchPlayer()end
        elseif phase=='active' or phase=='active-claimed' then drain()end
        if phase=='active-claimed' then assert(claimed(source,releaseSpell))end
        local before=count(recordId)
        local ps=reload();drain()
        assert(ps.context.castType=='release' and ps.context.released==(phase~='preparing'))
        local refundExpected=phase=='paid-before-ack' or phase=='paid-before-consume'
        assert(count(recordId)==before+(refundExpected and 1 or 0),recordId..' '..phase..' save result')
        assert(not api.isCurrentSource(source) and not api.isReleaseSource(source))
        if phase=='active-claimed' then assert(not claimed(source,releaseSpell))end
        local stable=count(recordId);reload();drain();assert(count(recordId)==stable)
    end
end
report('PASS: all217 canonical/original scroll identities, exact original-ID prepared payment/dispatch/refund/current-save, no cross-spell/channel or same-spell different-record consume, GLOBAL paid/active receipt claims/dedup, last copy and pending/late cancellation property refunds without resumed release or duplicated payload')
