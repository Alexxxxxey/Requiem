-- Original BOOK identities reuse real scroll authority; engine inventory/events
-- are mocked. This is a focused current-version model, not native gameplay.
local report = print
local balance = require('scripts.Requiem.balance_config')
local rules = require('scripts.Requiem.channel_scroll_rules')
local replacements = require('scripts.Requiem.scroll_replacements')
local profiles = require('scripts.Requiem.spell_cast_profiles')
local knock = require('scripts.Requiem.knock')
local cfg = balance.channelScrolls
cfg.originalReplacements = cfg.originalReplacements or {enabled=true}
assert(cfg.originalReplacements.enabled == true and #replacements.entries == 127)
assert(#rules.definitions() == 90 and #rules.recordDefinitions() == 217
    and #rules.declaredDefinitions() == 217)
local ids, enchants, markers, armor, lifetimes = {}, {}, {}, {}, {}
local override = {recordId=true,templateBookId=true,enchantmentId=true,markerEffectId=true,
    armorSpellId=true,lifetimeSpellId=true}
for _, def in ipairs(rules.recordDefinitions()) do
    assert(rules.byRecord(def.recordId) == def, 'runtime/list identity must be stable')
    assert(not ids[def.recordId] and not enchants[def.enchantmentId] and not markers[def.markerEffectId])
    ids[def.recordId], enchants[def.enchantmentId], markers[def.markerEffectId] = true, true, true
    if def.armorSpellId then assert(not armor[def.armorSpellId]);armor[def.armorSpellId]=true end
    if def.lifetimeSpellId then assert(not lifetimes[def.lifetimeSpellId]);lifetimes[def.lifetimeSpellId]=true end
    if def.originalRecordId then
        local target = assert(cfg[def.replacementKey])
        assert(def.recordId == def.originalRecordId and def.templateBookId == def.recordId
            and def.replacementRecordId == target.recordId and def.recordId ~= target.recordId)
        for key, value in pairs(target) do
            if not override[key] then assert(def[key] == value, def.recordId..' lost '..key) end
        end
        assert(profiles.get(def.spellId) and rules.bySpell(def.spellId).originalRecordId == nil)
        local source = {kind='scroll',recordId=def.recordId,token='1'}
        for _, actual in ipairs({0,25,100,175}) do
            assert(rules.skillValue(def.spellId,source,function()error('read actual '..actual)end)==25)
        end
        assert(not pcall(rules.skillValue,cfg.jump.spellId..'_fake',source,function()error('read')end))
        if def.school == 'illusion' then
            assert(rules.illusionDefinition(def.spellId,source,def.illusionTarget))
            assert(not rules.illusionDefinition(def.spellId,
                {kind='scroll',recordId=def.recordId:upper()},def.illusionTarget))
            if def.lifetimeSpellId then assert(def.lifetimeSpellId == def.recordId..'_lifetime') end
        elseif def.school == 'restoration' then
            assert(rules.restorationDefinition(def.spellId,source,def.restorationTarget))
        end
        assert(rules.descriptionParams(def).skill == 25)
    end
end
for _, id in ipairs({'sc_divineintervention','sc_almsiviintervention','sc_mark','sc_leaguestep'}) do
    assert(not rules.byRecord(id) and not rules.declaredByRecord(id),'retained teleport aliased')
end
assert(rules.byRecord('sc_icarianflight').originalRecordId == nil,
    'existing Icarian override must not be duplicated')

-- Ondusi is the Apprentice source. Its cap cannot be promoted by source
-- metadata or empowerment; paid target behavior has its own executor model.
local ondusi = assert(rules.byRecord('sc_ondusisunhinging'))
local ondusiSource = {kind='scroll',recordId=ondusi.recordId,knockMaxTier=5}
assert(ondusi.replacementKey == 'knockApprentice' and ondusi.spellId == 'requiem_alt_knock_1'
    and ondusi.knockMaxTier == 2 and knock.maxTier(ondusi.spellId,false,ondusiSource) == 2
    and knock.maxTier(ondusi.spellId,true,ondusiSource) == 2)
assert(cfg.knockAdept == nil and not rules.byRecord('requiem_scroll_knock_adept')
    and not rules.declaredByRecord('requiem_scroll_knock_adept'))
for _, key in ipairs(cfg.catalog) do assert(key ~= 'knockAdept') end
assert(rules.bySpell('requiem_alt_knock_2') == cfg.knockExpert,
    'removing the Adept scroll must preserve Expert and ordinary Knock II')
local adeptSource = {kind='scroll',recordId='requiem_scroll_knock_adept'}
assert(knock.maxTier('requiem_alt_knock_2',false,adeptSource) == nil)
assert(not pcall(rules.skillValue,'requiem_alt_knock_2',adeptSource,function()error('removed source skill read')end))

-- Feature-off numeric/cleanup metadata never grants new original casting.
local blind = assert(rules.byRecord('sc_elevramssty'))
local source = {kind='scroll',recordId=blind.recordId}
cfg.originalReplacements.enabled=false
assert(#rules.recordDefinitions()==90 and #rules.declaredDefinitions()==217 and not rules.byRecord(blind.recordId))
assert(not rules.illusionDefinition(blind.spellId,source,blind.illusionTarget))
assert(rules.illusionDefinition(blind.spellId,source,blind.illusionTarget,true))
assert(rules.skillValue(blind.spellId,source,function()error('disabled skill read')end)==25)
cfg.originalReplacements.enabled=true;balance.illusion.enabled=false
assert(not rules.byRecord(blind.recordId) and rules.illusionDefinition(blind.spellId,source,nil,true))
assert(rules.skillValue(blind.spellId,source)==25)
balance.illusion.enabled=true;cfg.enabled=false
assert(#rules.recordDefinitions()==0 and #rules.definitions()==0 and #rules.declaredDefinitions()==217)
assert(rules.illusionDefinition(blind.spellId,source,nil,true) and rules.skillValue(blind.spellId,source)==25)
cfg.enabled=true
-- A filtered canonical catalog excludes its aliases, including cleanup lookup.
local position
for index,key in ipairs(cfg.catalog) do if key=='mageArmor2' then position=index;break end end
assert(position);table.remove(cfg.catalog,position)
assert(not rules.byRecord('sc_secondbarrier') and not rules.declaredByRecord('sc_secondbarrier'))
table.insert(cfg.catalog,position,'mageArmor2')
local rating=cfg.mageArmor2.armorRating
local cachedArmor=assert(rules.byRecord('sc_secondbarrier'))
cachedArmor.castType='channel'
assert(rules.byRecord(cachedArmor.recordId)==cachedArmor
    and rules.byRecord(cachedArmor.recordId).castType=='channel')
cachedArmor.castType='release'
cfg.mageArmor2.armorRating=55
assert(rules.byRecord('sc_secondbarrier').armorRating==55
    and rules.byRecord('sc_secondbarrier')~=cachedArmor)
cfg.mageArmor2.armorRating=rating
local originalTarget=cfg.mageArmor2
local replacementTarget={}
for key,value in pairs(originalTarget)do replacementTarget[key]=value end
cachedArmor=rules.byRecord('sc_secondbarrier');cfg.mageArmor2=replacementTarget
assert(rules.byRecord('sc_secondbarrier')~=cachedArmor)
cfg.mageArmor2=originalTarget

-- Exercise the actual PLAYER/GLOBAL receipt owners for original-ID BOOKs.
local globalEvents, playerEvents, inventory = {}, {}, {}
local selected, selectedSpell, held = nil, nil, true
local removals, refunds, nextItem = 0, 0, 0
local player = {id='player',isValid=function()return true end}
function player:sendEvent(name,data)playerEvents[#playerEvents+1]={name=name,data=data}end
local records, nativeEnchants = {}, {}
for _,def in ipairs(rules.recordDefinitions()) do
    records[def.recordId]={isScroll=true,enchant=def.enchantmentId}
    nativeEnchants[def.enchantmentId]={type=0}
end
local function item(id,count,insert)
    nextItem=nextItem+1
    local object={id='copy'..nextItem,recordId=id,count=count or 1,parentContainer=player,
        owner={recordId='owner',factionId='guild',factionRank=2},data={condition=17,soul='soul'}}
    function object:isValid()return self.count>0 end
    function object:remove(n)
        assert(n==1 and selected==self);self.count=self.count-n;removals=removals+1
        if self.count==0 then selected=nil end
    end
    function object:moveInto(destination)assert(destination==inventory);self.parentContainer=player;inventory[#inventory+1]=self end
    if insert~=false then inventory[#inventory+1]=object end
    return object
end
local Actor={getSelectedSpell=function()return selectedSpell end,
    getSelectedEnchantedItem=function()return selected end,inventory=function()return inventory end}
package.loaded['openmw.types']={Actor=Actor,
    Book={objectIsInstance=function(o)return records[o.recordId]~=nil end,
        record=function(o)return records[o.recordId]end},
    Item={itemData=function(o)return o.data end},Player={objectIsInstance=function(o)return o==player end}}
package.loaded['openmw.self']={object=player}
package.loaded['openmw.interfaces']={InventoryExtender={update=function()end}}
package.loaded['openmw.ui']={showMessage=function()end}
package.loaded['openmw.core']={magic={ENCHANTMENT_TYPE={CastOnce=0},enchantments={records=nativeEnchants}},
    l10n=function()return function(key)return key end end,
    sendGlobalEvent=function(name,data)globalEvents[#globalEvents+1]={name=name,data=data}end}
package.loaded['openmw.world']={createObject=function(id,count)
    refunds=refunds+count;local object=item(id,count,false);object.parentContainer=nil;return object end}
local localScript=dofile('scripts/Requiem/channel_scroll_player.lua')
local globalScript=dofile('scripts/Requiem/channel_scroll_global.lua')
local api,payments=localScript.interface,globalScript.interface
local function deliverGlobal()
    local event=assert(table.remove(globalEvents,1));assert(globalScript.eventHandlers[event.name])(event.data);return event
end
local function drain()
    while #globalEvents>0 or #playerEvents>0 do
        while #globalEvents>0 do deliverGlobal()end
        while #playerEvents>0 do
            local event=table.remove(playerEvents,1);assert(localScript.eventHandlers[event.name])(event.data)
        end
    end
end
local function count(id)
    local total=0;for _,object in ipairs(inventory)do if object.recordId==id then total=total+object.count end end
    return total
end
local original=assert(rules.byRecord('sc_healing'))
local first=item(original.recordId,3);local other=item(original.recordId,2)
local canonical=item(original.replacementRecordId,2)
local function begin(stack)
    selected=stack;selectedSpell=nil;held=true
    local selection=assert(api.selected());assert(selection.recordId==stack.recordId)
    local cast=assert(api.begin(stack,function()return held end,function()return true end))
    assert(cast.recordId==stack.recordId and rules.skillValue(selection.spellId,cast)==25)
    return cast
end
-- Cancel before dispatch leaves original and canonical stacks untouched.
local cast=begin(first)
assert(api.cancel(cast,'early') and removals==0 and count(original.recordId)==5 and canonical.count==2)
-- A paid cancel returns exactly the same original ID and ownership, never the target BOOK.
cast=begin(first);assert(api.latchRelease(cast))
assert(api.requestActivation(cast,function(ok)assert(ok)end))
local paid=deliverGlobal();assert(first.count==2 and other.count==2 and canonical.count==2)
assert(api.cancel(cast,'before-ack'));drain()
local returned=inventory[#inventory]
assert(refunds==1 and returned.recordId==original.recordId and returned.owner.recordId=='owner'
    and returned.owner.factionId=='guild' and returned.owner.factionRank==2
    and returned.data.condition==17 and returned.data.soul=='soul' and count(original.recordId)==5)
globalScript.eventHandlers[paid.name](paid.data);drain();assert(removals==1 and refunds==1)
-- Accepted release consumes one exact old-ID copy; a canonical ID cannot reuse its token.
cast=begin(first);assert(api.latchRelease(cast))
assert(api.requestActivation(cast,function(ok)
    assert(ok and api.consumeRelease(cast,original.spellId))
end));paid=deliverGlobal();drain()
assert(removals==2 and first.count==1 and other.count==2 and canonical.count==2)
local forged={kind='scroll',recordId=original.replacementRecordId,token=cast.token}
assert(not api.consumeRelease(forged,original.spellId) and not payments.claimRelease(player,forged,original.spellId))
assert(payments.claimRelease(player,cast,original.spellId) and not payments.claimRelease(player,cast,original.spellId))
api.finish(cast,'dispatched');drain()
globalScript.eventHandlers.RequiemChannelScrollCancel(paid.data)
globalScript.eventHandlers[paid.name](paid.data);drain();assert(removals==2 and refunds==1)
-- Terminal receipt survives a current load without refund or duplicate release.
local saved=globalScript.engineHandlers.onSave();globalScript.engineHandlers.onLoad(saved)
assert(not payments.claimRelease(player,cast,original.spellId) and refunds==1)
-- Held native-original detection/Alteration uses the same one-copy authority.
local channel=assert(rules.byRecord('sc_daynarsairybubble'))
local stack=item(channel.recordId,1);cast=begin(stack)
assert(api.requestActivation(cast,function(ok)assert(ok and api.confirmActivated(cast))end));drain()
assert(stack.count==0 and api.isActiveSource(cast) and cast.recordId==channel.recordId)
assert(not payments.claimRelease(player,cast,channel.spellId))
held=false;api.finish(cast,'release');drain();assert(refunds==1 and canonical.count==2)
-- Without the LOAD selector override, an old native enchantment is rejected.
stack=item(original.recordId,1);selected=stack
records[original.recordId].enchant='old_native_enchant'
nativeEnchants.old_native_enchant={type=0}
assert(not api.selected() and not api.begin(stack,function()return true end,function()return true end))
report('PASS: exact127 original aliases /217 identities, Ondusi Apprentice Knock I cap2, removed Adept authority, school25, feature-off cleanup, catalog gating, real receipt payment/cancel/save authority')
