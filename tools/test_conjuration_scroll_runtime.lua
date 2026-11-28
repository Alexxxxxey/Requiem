-- Actual creature-summon executor and exact-copy PLAYER/GLOBAL scroll authority.
-- OpenMW objects, native status effects and creature delivery are modeled.
local report = print
local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.spell_catalog')
local rules = require('scripts.Requiem.channel_scroll_rules')
local durations = require('scripts.Requiem.conjuration_duration')
local status = require('scripts.Requiem.conjuration_status')
local function near(a,b) assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b)) end
local Player = {objectIsInstance=function(o)return o.player == true end}
local actor = {id='player',recordId='player',player=true,isValid=function()return true end}
local self = {object=actor,id=actor.id,recordId=actor.recordId,type=Player}
local selectedItem, selectedSpell
local skill, skillReads, limit = 100, 0, 3
local perks = {}
local queue, events, inventory = {}, {}, {}
local active, adds, removes, spent, refunds = {}, 0, 0, 0, 0
local spellRecords, enchantRecords = {}, {}
local failSpawn = false
local Actor = {
    objectIsInstance=function(o)return o==self or o==actor end,
    activeEffects=function()return {getEffect=function(_,id)
        return {magnitude=self.effects and self.effects[id] or 0}
    end}end,
    getSelectedSpell=function()return selectedSpell end,
    getSelectedEnchantedItem=function()return selectedItem end,
    inventory=function()return actor end,
    stats={dynamic={magicka=function()error('summon scroll must not read Magicka')end}},
}
local activeMethods = {
    add=function(_,opts)
        assert(opts.stackable == true and spellRecords[opts.id], 'missing native status record')
        adds=adds+1
        local id='native-status:'..adds
        active[id]={id=opts.id,activeSpellId=id,name=opts.name}
    end,
    remove=function(_,id) removes=removes+1;active[id]=nil end,
}
Actor.activeSpells=function()return setmetatable(active,{__index=activeMethods})end
local Book = {
    objectIsInstance=function(o)return o.book == true end,
    record=function(o)
        local def=rules.byRecord(o.recordId)
        return def and {isScroll=true,enchant=def.enchantmentId}
    end,
}
local types = {Actor=Actor,Player=Player,Book=Book,
    Item={itemData=function(o)return o.data end},
    NPC={stats={skills={conjuration=function()skillReads=skillReads+1;return {base=skill}end}}},
}
local I = {
    RequiemPerks={isActive=function(id)return perks[id] == true end,
        getConjurationSummonLimit=function()return limit end},
    SkillProgression={skillUsed=function()error('summon executor must not grant scroll XP')end},
}
local core = {
    l10n=function()return function(k)return k end end,
    magic={spells={records=spellRecords},enchantments={records=enchantRecords},ENCHANTMENT_TYPE={CastOnce=1}},
    sendGlobalEvent=function(name,data)
        if failSpawn and name=='RequiemConjurationSpawn' then error('GLOBAL dispatch failed') end
        events[#events+1]={name=name,data=data}
        queue[#queue+1]={name=name,data=data}
    end,
}
function actor:sendEvent(name,data)queue[#queue+1]={player=true,name=name,data=data}end
local function item(recordId,count)
    local o={id='book:'..(#inventory+1),recordId=recordId,count=count or 1,book=true,
        parentContainer=actor,owner={recordId='owner',factionId='faction',factionRank=2},
        data={condition=30,enchantmentCharge=0}}
    function o:isValid()return self.count>0 end
    function o:remove(n)
        assert(self==selectedItem and n==1,'must debit exact selected stack')
        self.count=self.count-1;spent=spent+1
        if self.count==0 then selectedItem=nil end
    end
    function o:moveInto(container)assert(container==actor);refunds=refunds+1 end
    inventory[#inventory+1]=o
    return o
end
package.loaded['openmw.core']=core
package.loaded['openmw.self']=self
package.loaded['openmw.types']=types
package.loaded['openmw.interfaces']=I
package.loaded['openmw.ui']={showMessage=function()end}
package.loaded['openmw.world']={createObject=function(id,n)return item(id,n)end}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local selector=assert(loadfile('scripts/Requiem/channel_scroll_player.lua'))()
local payments=assert(loadfile('scripts/Requiem/channel_scroll_global.lua'))()
I.RequiemChannelScrolls=selector.interface
local summons=assert(loadfile('scripts/Requiem/conjuration.lua'))()
I.RequiemConjuration=summons.interface
local function drain()
    while #queue>0 do
        local e=table.remove(queue,1)
        local handlers=e.player and selector.eventHandlers or payments.eventHandlers
        if handlers[e.name] then handlers[e.name](e.data) end
    end
end
local function eventCount(name)
    local count=0;for _,e in ipairs(events)do if e.name==name then count=count+1 end end
    return count
end
local function lastEvent(name)
    for i=#events,1,-1 do if events[i].name==name then return events[i].data end end
end
local summonDefs={}
for _,def in ipairs(rules.definitions())do
    enchantRecords[def.enchantmentId]={type=1}
    local meta=catalog.get(def.spellId)
    if meta and catalog.hasTag(meta,'summon') then summonDefs[#summonDefs+1]=def end
end
assert(#summonDefs==18,'all eighteen implemented creature summons need scroll sources')
for _,meta in ipairs(catalog.forSchool('conjuration',true))do
    spellRecords[meta.id]={id=meta.id,name=meta.id}
    if catalog.hasTag(meta,'summon')then
        for _,d in ipairs(status.possibleDurations(meta))do
            spellRecords[status.recordId(meta.id,d)]={id=status.recordId(meta.id,d),name=meta.id}
        end
    end
end
local function copy(t)
    local out={};for k,v in pairs(t)do out[k]=type(v)=='table' and copy(v) or v end;return out
end
local function setPerks(all)
    perks={}
    if all then
        for _,id in ipairs({'stabilized_binding','ritualism','necromancy','dark_infusion',
            'elemental_binding','oblivion_knowledge','oblivion_dominion','novice','apprentice','adept','expert','master'})do
            perks['requiem.conjuration.'..id]=true
        end
    end
end
local function acquire(def,count)
    local book=item(def.recordId,count)
    selectedItem=book;selectedSpell=nil
    local source=assert(selector.interface.begin(book,function()return true end,function()return true end))
    assert(selector.interface.latchRelease(source))
    assert(selector.interface.requestActivation(source,function(ok)assert(ok)end))
    drain()
    assert(selector.interface.isActiveSource(source))
    return source,book
end
local function finish(source)
    selector.interface.finish(source,'test-finish');drain()
end
local cfg=balance.magic.conjuration
-- Every summon, at widely different real skills, uses virtual skill 25 for
-- Stabilized Binding while retaining qualitative and flat undead bonuses.
limit=100
for _,def in ipairs(summonDefs)do
    local meta=assert(catalog.get(def.spellId))
    for _,all in ipairs({false,true})do
        setPerks(all)
        for _,actual in ipairs({0,25,100,175})do
            summons.engineHandlers.onInit();active={};skill=actual;skillReads=0
            local source=acquire(def,3)
            local beforeSpent,beforeRefunds,beforeSpawn=spent,refunds,eventCount('RequiemConjurationSpawn')
            local ok,instance=summons.interface.castDirect(def.spellId,{castSource=source,
                source='quick',empowered=true,durationMultiplier=99,
                spawnX=10,spawnY=20,spawnZ=30,spawnRange=2250,extendedBinding=true})
            assert(ok and instance)
            local state=summons.interface.getActiveSummons()[1]
            local expected=cfg.spells[meta.id].duration
            if all and catalog.hasTag(meta,'daedra')then expected=expected*durations.stabilizedMultiplier(meta.rank,25) end
            if all and catalog.hasTag(meta,'undead')then expected=expected*balance.perks.conjuration.ritualism.undeadDurationMultiplier end
            near(state.duration,expected)
            assert(not state.empowered and skillReads==0,'scroll must ignore actual school skill and empowerment')
            local spawn=lastEvent('RequiemConjurationSpawn')
            assert(spawn.instanceId==instance and spawn.spellId==meta.id and spawn.caster==self)
            assert(spawn.spawnX==10 and spawn.spawnY==20 and spawn.spawnZ==30 and spawn.spawnRange==2250 and spawn.extendedBinding)
            assert(spawn.variantTier==(all and catalog.hasTag(meta,'daedra') and 'superior' or nil))
            assert(spawn.darkInfusion==(all and catalog.hasTag(meta,'undead') or false))
            assert(eventCount('RequiemConjurationSpawn')==beforeSpawn+1 and spent==beforeSpent)
            assert(summons.interface.castDirect(meta.id,{castSource=source})==false,'receipt cannot dispatch twice')
            finish(source)
            assert(refunds==beforeRefunds,'dispatched copy stays spent')
            summons.engineHandlers.onUpdate(.05)
            assert(summons.interface.getActiveSummons()[1].statusActiveSpellId,'native status must reconcile')
        end
    end
end
local scamp=assert(rules.bySpell('requiem_conj_summon_scamp'))
local function reject(edit)
    summons.engineHandlers.onInit();active={};setPerks(true)
    local source=acquire(scamp)
    local candidate={kind=source.kind,recordId=source.recordId,token=source.token}
    local context={castSource=candidate}
    local restore=edit(candidate,context)
    local beforeSpawn,beforeAdds,beforeRefunds=eventCount('RequiemConjurationSpawn'),adds,refunds
    assert(summons.interface.castDirect(context.spellId or scamp.spellId,context)==false)
    assert(eventCount('RequiemConjurationSpawn')==beforeSpawn and adds==beforeAdds and #summons.interface.getActiveSummons()==0)
    if restore then restore() end
    finish(source)
    assert(refunds==beforeRefunds+1,'pre-dispatch rejection must refund exact paid copy')
end
reject(function(s)s.kind='spell'end)
reject(function(s)s.token='forged'end)
reject(function(s)s.recordId='unknown'end)
reject(function(s,c)c.spellId='requiem_conj_summon_dremora'end)
reject(function(s,c)c.spellId='requiem_conj_banish_daedra'end)
reject(function(s,c)c.spellId='requiem_conj_summon_dremora_lord'end)
reject(function()local old=I.RequiemChannelScrolls;I.RequiemChannelScrolls=nil;return function()I.RequiemChannelScrolls=old end end)
reject(function()local old=selector.interface.isActiveSource;selector.interface.isActiveSource=nil;return function()selector.interface.isActiveSource=old end end)
reject(function()local old=selector.interface.consumeRelease;selector.interface.consumeRelease=nil;return function()selector.interface.consumeRelease=old end end)
reject(function()local old=selector.interface.isActiveSource;selector.interface.isActiveSource=function()error('authority unavailable')end;return function()selector.interface.isActiveSource=old end end)
reject(function()local old=selector.interface.consumeRelease;selector.interface.consumeRelease=function()return false end;return function()selector.interface.consumeRelease=old end end)
reject(function()self.type=types.NPC;return function()self.type=Player end end)
-- Later GLOBAL delivery failure occurs after receipt commitment, never a free retry.
summons.engineHandlers.onInit();active={}
local source=acquire(scamp)
local beforeRefunds=refunds
failSpawn=true
local ok=pcall(summons.interface.castDirect,scamp.spellId,{castSource=source})
failSpawn=false
assert(not ok)
finish(source);assert(refunds==beforeRefunds)
-- Existing cap/status/lifetime authority applies equally to ordinary and scroll summons.
summons.engineHandlers.onInit();active={};setPerks(false);limit=1
assert(summons.interface.castDirect(scamp.spellId,{source='ordinary'}))
local oldest=summons.interface.getActiveSummons()[1].instanceId
source=acquire(scamp)
assert(summons.interface.castDirect(scamp.spellId,{castSource=source}))
finish(source)
assert(#summons.interface.getActiveSummons()==1)
assert(lastEvent('RequiemConjurationDespawn').instanceId==oldest)
summons.engineHandlers.onUpdate(.05)
local entry=summons.interface.getActiveSummons()[1]
assert(entry.statusActiveSpellId)
summons.engineHandlers.onUpdate(17)
local remaining=summons.interface.getActiveSummons()[1].remaining
local saved=copy(summons.engineHandlers.onSave())
local beforeSpawn,beforeAdds=eventCount('RequiemConjurationSpawn'),adds
summons=assert(loadfile('scripts/Requiem/conjuration.lua'))()
I.RequiemConjuration=summons.interface
summons.engineHandlers.onLoad(saved)
near(summons.interface.getActiveSummons()[1].remaining,remaining)
assert(eventCount('RequiemConjurationSpawn')==beforeSpawn and adds==beforeAdds,'load must not resummon/reapply/pay')
summons.engineHandlers.onUpdate(.05)
assert(summons.interface.getActiveSummons()[1].statusActiveSpellId==entry.statusActiveSpellId)
summons.engineHandlers.onUpdate(remaining)
assert(#summons.interface.getActiveSummons()==0 and active[entry.statusActiveSpellId]==nil)
-- Sequence resumes after load, without reusing the GLOBAL instance key.
source=acquire(scamp)
assert(summons.interface.castDirect(scamp.spellId,{castSource=source}))
assert(summons.interface.getActiveSummons()[1].instanceId~=entry.instanceId)
finish(source)
local gone=summons.interface.getActiveSummons()[1].instanceId
summons.eventHandlers.RequiemConjurationSummonGone({instanceId=gone,reason='dead'})
assert(#summons.interface.getActiveSummons()==0)
-- Ordinary player and NPC retain actual-skill, empowerment and native-marker rules.
setPerks(true);skill=100;skillReads=0;limit=3;summons.engineHandlers.onInit();active={}
assert(summons.interface.castDirect(scamp.spellId,{empowered=true,durationMultiplier=2}))
near(summons.interface.getActiveSummons()[1].duration,cfg.spells[scamp.spellId].duration*durations.stabilizedMultiplier('novice',100)*2)
assert(summons.interface.getActiveSummons()[1].empowered and skillReads==1)
self.type=types.NPC;summons.engineHandlers.onInit();active={};skillReads=0
assert(summons.interface.castDirect(scamp.spellId,{empowered=true,durationMultiplier=2}))
assert(skillReads==1)
self.type=Player;summons.engineHandlers.onInit();active={}
active['ordinary-native']={id=scamp.spellId,activeSpellId='ordinary-native'}
summons.engineHandlers.onUpdate(.05)
assert(#summons.interface.getActiveSummons()==1)
local ordinarySaved=copy(summons.engineHandlers.onSave())
beforeSpawn=eventCount('RequiemConjurationSpawn')
summons=assert(loadfile('scripts/Requiem/conjuration.lua'))()
summons.engineHandlers.onLoad(ordinarySaved);summons.engineHandlers.onUpdate(.05)
assert(eventCount('RequiemConjurationSpawn')==beforeSpawn,'saved native marker must not summon twice')
report('PASS: all 18 paid creature scrolls, virtual skill/perks/authority/refunds/cap/status/expiry/current-save and ordinary player/NPC summon regression')

-- Ritual's one reserved undead slot composes with every ordinary perk limit.
local skeleton
for _,def in ipairs(summonDefs)do
    local meta=catalog.get(def.spellId)
    if catalog.hasTag(meta,'undead') and meta.rank=='novice' then skeleton=def;break end
end
assert(skeleton,'novice undead scroll fixture')
for base=1,3 do
    setPerks(false);limit=base;summons.engineHandlers.onInit();active={}
    self.effects={ [balance.pureBonuses.effects.undeadSummonSlots.id]=1,
        [balance.pureBonuses.effects.summonDuration.id]=25 }
    for n=1,base do assert(summons.interface.castDirect(skeleton.spellId,{})) end
    source=acquire(skeleton);assert(summons.interface.castDirect(skeleton.spellId,{castSource=source}));finish(source)
    assert(#summons.interface.getActiveSummons()==base+1)
    near(summons.interface.getActiveSummons()[1].duration,cfg.spells[skeleton.spellId].duration*1.25)
    for n=1,base+1 do assert(summons.interface.castDirect(scamp.spellId,{})) end
    local undead,ordinary=0,0
    for _,s in ipairs(summons.interface.getActiveSummons())do
        if catalog.hasTag(s.spellId,'undead')then undead=undead+1 else ordinary=ordinary+1 end
    end
    assert(ordinary==base and undead==1,'new non-undead must replace oldest non-undead, preserving reserved slot')
    local state=copy(summons.engineHandlers.onSave());local count=eventCount('RequiemConjurationSpawn')
    summons.engineHandlers.onLoad(state)
    assert(#summons.interface.getActiveSummons()==base+1 and eventCount('RequiemConjurationSpawn')==count)
    self.effects={};summons.engineHandlers.onUpdate(.05)
    assert(#summons.interface.getActiveSummons()==base,'removal releases the extra capacity without resummoning')
end
report('PASS: Ritual ordinary limits1/2/3 plus reserved undead, mixed eviction, spell/scroll duration25, source removal and current save')
