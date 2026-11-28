-- Actual exact-copy payment, selector, directed transport, Ward and victim
-- ownership for all nine approved control scrolls. Engine APIs are modeled;
-- no native gameplay, AI animation or sound audibility is established here.
local report=print
local function read(p)local file=assert(io.open(p));local s=file:read('*a');file:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,debug.traceback(tostring(a)..' ~= '..tostring(b)))end
local balance=require('scripts.Requiem.balance_config')
local scrollRules=require('scripts.Requiem.channel_scroll_rules')
local source=assert(read('tools/test_illusion_control_integration.lua'):match('^(.-)\nlocal f=integrated%(%)'))
local old="package.loaded['scripts.Requiem.channel_scroll_rules']={byRecord=function()return nil end,\n        restorationDefinition=function()return nil end}"
local first,last=assert(source:find(old,1,true))
source=source:sub(1,first-1).."package.loaded['scripts.Requiem.channel_scroll_rules']=nil\n    require('scripts.Requiem.channel_scroll_rules')"..source:sub(last+1)
old="package.loaded['scripts.Requiem.projectile_delivery']={launch=function()error('Touch launched projectile')end,\n        collision=function()end,expired=function()end,update=function()end,reset=function()end}"
first,last=assert(source:find(old,1,true))
source=source:sub(1,first-1).."f.projectiles=dofile('scripts/Requiem/projectile_delivery.lua')\n    package.loaded['scripts.Requiem.projectile_delivery']=f.projectiles"..source:sub(last+1)
source=source:gsub("setfenv%(make,env%);local ward=make%(%)","setfenv(make,env);local ward=make();f.ward=ward",1)
local integrated=assert(loadstring(source..'\nreturn integrated'))()
local definitions={}
for _,def in ipairs(scrollRules.definitions())do
    if def.school=='illusion' and def.illusionKind~='invisibility' then definitions[#definitions+1]=def end
end
assert(#definitions==9)
local function nativeCount(f)
    local n=0;for _,entry in pairs(f.sources)do if type(entry)=='table' and entry.activeSpellId then n=n+1 end end;return n
end
local function owner(f,def)
    local slot=require('scripts.Requiem.illusion_control_rules').ownerSlot(balance.illusion.controls[def.spellId])
    return f.owner.engineHandlers.onSave()[slot=='control' and 'state' or slot]
end
local function fixture(def,options)
    package.loaded['scripts.Requiem.channel_scroll_rules']=scrollRules
    options=options or {};options.spellId=def.spellId;options.pose=true
    local f=integrated(options)
    f.types=package.loaded['openmw.types'];f.core=package.loaded['openmw.core']
    local Actor=f.types.Actor
    f.player.magicka.current=0;f.packages={{type='Travel'}};f.victim.fight.base=10
    f.playerInterfaces.RequiemActorPerks.isActive=function(id)
        return f.hasFamily and id==balance.illusion.controls[def.spellId].requiredEmpowerPerk
    end
    f.skillReads,f.magickaReads,f.removals,f.refundsPaid,f.noise=0,0,0,0,0
    f.types.NPC.stats.skills.illusion=function(actor)
        f.skillReads=f.skillReads+1
        return {base=actor.illusionBase or 0,modified=999}
    end
    local oldMagicka=Actor.stats.dynamic.magicka
    Actor.stats.dynamic.magicka=function(actor)
        if actor==f.player then f.magickaReads=f.magickaReads+1;error('scroll read Magicka')end
        return oldMagicka(actor)
    end
    Actor.inventory=function()return f.player end
    Actor.getSelectedSpell=function()return f.selectedSpell end
    Actor.getSelectedEnchantedItem=function()return f.selectedItem end
    f.types.Book={objectIsInstance=function(item)return item.book==true end,
        record=function(item)
            local entry=scrollRules.byRecord(item.recordId)
            return entry and {isScroll=true,enchant=entry.enchantmentId}
        end}
    f.types.Item={itemData=function(item)return item.itemData end}
    f.core.magic.ENCHANTMENT_TYPE={CastOnce=1};f.core.magic.enchantments={records={}}
    for _,entry in ipairs(scrollRules.definitions())do f.core.magic.enchantments.records[entry.enchantmentId]={type=1}end
    f.inventory={}
    local function item(id,count)
        local object={id='book'..tostring(#f.inventory+1),recordId=id,book=true,
            count=count or 1,parentContainer=f.player,owner={recordId='owner',factionId='guild',factionRank=2},
            itemData={condition=17,enchantmentCharge=0}}
        function object:isValid()return self.count>0 end
        function object:remove(n)
            assert(self==f.selectedItem and n==1);self.count=self.count-1;f.removals=f.removals+1
            if self.count==0 then f.selectedItem=nil end
        end
        function object:moveInto(container)assert(container==f.player);f.refundsPaid=f.refundsPaid+1 end
        f.inventory[#f.inventory+1]=object;return object
    end
    require('openmw.world').createObject=item
    f.newItem=item
    f.payer=dofile('scripts/Requiem/channel_scroll_global.lua');f.playerInterfaces.RequiemScrollPayments=f.payer.interface
    f.selector=dofile('scripts/Requiem/channel_scroll_player.lua');f.playerInterfaces.RequiemChannelScrolls=f.selector.interface
    f.playerInterfaces.RequiemSpellNoise={emitCast=function(_,empowered)assert(not empowered);f.noise=f.noise+1 end}
    local oldEffects=Actor.activeEffects
    Actor.activeEffects=function(actor)
        local effects=oldEffects(actor)
        effects.modify=function(_,delta,key)
            assert(actor==f.victim and delta==math.floor(delta));actor.effects[key]=(actor.effects[key] or 0)+delta
        end
        return effects
    end
    f.messages={}
    package.loaded['openmw.ui'].showMessage=function(key)f.messages[#f.messages+1]=key end
    f.playing={};f.audioStarts,f.audioStops=0,0
    f.core.sound={isSoundPlaying=function(id)return f.playing[id]==true end,
        playSound3d=function(id,actor,opts)assert(actor==f.victim and opts.loop);f.playing[id]=true;f.audioStarts=f.audioStarts+1 end,
        stopSound3d=function(id,actor)assert(actor==f.victim);f.playing[id]=false;f.audioStops=f.audioStops+1 end}
    f.launches={}
    f.playerInterfaces.MagExp={launchSpell=function(data)
        if f.launchFailure then return nil end
        f.launches[#f.launches+1]=data;return {id='scroll-bolt-'..#f.launches}
    end}
    local aim=package.loaded['scripts.Requiem.elemental_projectile_aim']
    aim.resolveBolt=function()if f.aimFailure then error('aim unavailable')end;return f.player.position,{x=0,y=1,z=0}end
    aim.resolveCentered=aim.resolveBolt
    local oldRay=package.loaded['openmw.nearby'].asyncCastRenderingRay
    package.loaded['openmw.nearby'].asyncCastRenderingRay=function(callback,...)
        if f.aimFailure then error('ray unavailable')end
        if f.immediateRay then callback({hitObject=f.victim,hitPos=f.victim.position}) else oldRay(callback,...)end
    end
    f.player.sendEvent=function(_,event,data)
        f.events[#f.events+1]={event=event,data=data}
        local handler=f.selector.eventHandlers[event] or f.client.eventHandlers[event] or f.xpReceiver.eventHandlers[event]
        assert(handler,'unexpected player event '..event);handler(data)
    end
    local drained=0
    f.drain=function()
        while drained<#f.globals do
            drained=drained+1;local event=f.globals[drained]
            if event.event=='RequiemIllusionControlWardCheck' then f.ward(event.data)
            else
                local handler=f.payer.eventHandlers[event.event] or f.global.eventHandlers[event.event]
                assert(handler,'unexpected global event '..event.event);handler(event.data)
            end
        end
    end
    f.paid=function(count)
        f.selectedSpell=nil;f.selectedItem=item(def.recordId,count)
        local held=true
        local castSource=assert(f.selector.interface.begin(f.selectedItem,function()return held end,function()return true end))
        held=false;assert(f.selector.interface.latchRelease(castSource))
        local paid=false;assert(f.selector.interface.requestActivation(castSource,function(ok)paid=ok end));f.drain()
        assert(paid and f.selector.interface.isActiveSource(castSource))
        return castSource
    end
    f.releaseScroll=function(castSource)
        local ok=f.client.interface.release(def.spellId,true,nil,castSource)
        f.drain();return ok
    end
    f.hit=function()
        if def.illusionTarget=='touch' then
            if not f.immediateRay then f.rays[#f.rays]({hitObject=f.victim,hitPos=f.victim.position})end
        else f.global.eventHandlers.MagExp_ProjectileCollision({projectileId='scroll-bolt-'..#f.launches,
            hitObject=f.victim,hitPos=f.victim.position})end
        f.drain()
    end
    f.finish=function(castSource)assert(f.selector.interface.finish(castSource));f.drain()end
    f.currentLoad=function()
        local savedOwner=f.owner.engineHandlers.onSave();local before=f.adds
        local savedPayer=f.payer.engineHandlers.onSave();local savedSelector=f.selector.engineHandlers.onSave()
        local savedGlobal=f.global.engineHandlers.onSave();local savedXp=f.xpReceiver.engineHandlers.onSave()
        f.payer.engineHandlers.onLoad(savedPayer);f.selector.engineHandlers.onLoad(savedSelector)
        f.global.engineHandlers.onLoad(savedGlobal);f.client.engineHandlers.onLoad()
        f.owner.engineHandlers.onLoad(savedOwner);f.xpReceiver.engineHandlers.onLoad(savedXp);f.drain()
        assert(f.adds==before and not f.selector.engineHandlers.onSave().context)
        return savedOwner
    end
    return f
end

for _,def in ipairs(definitions)do for _,family in ipairs({false,true})do
    for _,skill in ipairs({0,25,100,175})do
        local f=fixture(def);f.hasFamily=family;f.player.illusionBase=skill
        local castSource=f.paid(1)
        assert(f.selectedItem==nil and f.removals==1,'last exact copy must be consumed once')
        local rules=require('scripts.Requiem.illusion_control_rules')
        local preview=assert(rules.preview(f.player,def.spellId,true,family,castSource))
        assert(preview.xpPerSecond==0 and not preview.empoweredAvailable)
        local expected={courage={1,30},charm={20,60},calm={20,30},fear={20,30},
            frenzy={20,30},sound={50,20},blind={20,20},sleep={30,30},silence={1,5}}
        local values=assert(expected[def.illusionKind])
        local bonus=family and def.illusionKind~='blind' and 1.25 or 1
        local durationScales=def.illusionKind=='courage' or def.illusionKind=='silence'
        near(preview.power,values[1]*(durationScales and 1 or bonus))
        near(preview.durationSeconds,values[2]*(durationScales and bonus or 1))
        assert(f.releaseScroll(castSource));f.hasFamily=not family;f.player.illusionBase=777
        f.hit();assert(f.adds==1 and f.lastHit.fromScroll)
        local frozen=owner(f,def);assert(frozen and frozen.fromScroll)
        near(f.lastHit.power,preview.power);near(f.lastHit.durationSeconds,preview.durationSeconds)
        near(f.lastHit.wardPower,preview.wardPower)
        assert(not f.releaseScroll(castSource),'one receipt may not release twice')
        local adds,rolls=f.adds,f.rolls
        f.hit();f.owner.eventHandlers.RequiemIllusionControlHit(f.lastHit)
        assert(f.adds==adds and f.rolls==rolls)
        f.finish(castSource);f.step(.25);f.drain()
        assert(owner(f,def).fromScroll and owner(f,def).sourceConfirmed)
        f.currentLoad();f.step(.25);f.drain()
        assert(owner(f,def).fromScroll and f.adds==1 and f.rawXp==0 and #f.xp==0 and f.castXp==0)
        f.paused=true;f.step(99);f.paused=false
        assert(f.rawXp==0 and f.player.magicka.current==0 and f.magickaReads==0 and f.skillReads==0)
        f.owner.engineHandlers.onInactive();f.flush();f.commitFatigue();f.drain()
        assert(nativeCount(f)==0 and f.refundsPaid==0 and f.removals==1 and f.rawXp==0)
        if def.illusionKind=='charm' then near(f.victim.effects.charm,0)
        elseif def.illusionKind=='blind' then near(f.victim.effects[balance.illusion.blindPenalty.effectId],0)
        elseif def.illusionKind=='sound' then assert(f.audioStarts==1 and f.audioStops==1)
        elseif def.illusionKind=='sleep' then assert(f.rawFatigue>=0)end
        f.close()
    end
end end
report('PASS: all9 controls skill0/25/100/175 and family perks use virtual25, no empowered/cast/timed XP/Magicka/stat reads, final-copy payment, typed Ward flag, exact native cleanup and current-save without reapplication')

for _,def in ipairs(definitions)do
    -- Numeric fields have no scroll potency authority after the receipt claim.
    local f=fixture(def);f.hasFamily=true;local castSource=f.paid(1)
    assert(f.releaseScroll(castSource));f.hit()
    local cast
    for _,event in ipairs(f.globals)do if event.event=='RequiemTargetedSpellCast' then cast=event.data end end
    assert(cast);near(cast.illusionControlPower.xpPerSecond,0)
    local before=f.adds
    f.global.eventHandlers.RequiemTargetedSpellCast(cast);assert(f.adds==before)
    f.hit();f.finish(castSource);f.step(.1);f.drain();assert(f.rawXp==0)
    f.close()
end
-- Mutate the outgoing client event before GLOBAL; finite/infinite garbage is
-- replaced by central values, and the authenticated perk bit stays frozen.
for _,def in ipairs(definitions)do
    local f=fixture(def);f.hasFamily=true;local castSource=f.paid(1)
    local core=f.core;local oldSend=core.sendGlobalEvent
    core.sendGlobalEvent=function(name,data)
        if name=='RequiemTargetedSpellCast' then
            data.illusionControlPower={familyPerkAvailable=true,power=math.huge,durationSeconds=-900,wardPower=900000,xpPerSecond=999}
        end
        oldSend(name,data)
    end
    assert(f.releaseScroll(castSource));f.hit()
    local expected=require('scripts.Requiem.illusion_control_rules').preview(f.player,def.spellId,false,true,castSource)
    near(f.lastHit.power,expected.power);near(f.lastHit.durationSeconds,expected.durationSeconds);near(f.lastHit.wardPower,expected.wardPower)
    assert(owner(f,def).fromScroll);f.finish(castSource);f.owner.engineHandlers.onInactive();f.flush();f.commitFatigue();f.drain();f.close()
end
report('PASS: exact receipt GLOBAL dedup and reconstructed power/duration/Ward against spoofed numeric snapshots')

for _,def in ipairs(definitions)do
    local f=fixture(def);local bogus={kind='scroll',token='99',recordId=def.recordId}
    assert(not f.client.interface.release(def.spellId,true,nil,bogus))
    f.global.eventHandlers.RequiemTargetedSpellCast({actor=f.player,spellId=def.spellId,target=f.victim,
        castSource=bogus,illusionControlPower={power=10000,durationSeconds=1000,wardPower=0},token=1})
    assert(f.adds==0 and f.removals==0 and #f.launches==0)
    local castSource=f.paid(1);local wrong=definitions[def==definitions[1] and 2 or 1]
    assert(not f.client.interface.release(wrong.spellId,false,nil,castSource))
    f.aimFailure=true;assert(not f.releaseScroll(castSource));f.finish(castSource)
    assert(f.removals==1 and f.refundsPaid==1 and f.adds==0 and #f.launches==0)
    local refunded=f.inventory[#f.inventory]
    assert(refunded.owner.recordId=='owner' and refunded.owner.factionId=='guild' and refunded.itemData.condition==17)
    f.close()
end
report('PASS: forged/cross-mapped sources rejected, failed aim refunded exact paid copy with original ownership/data')

for _,def in ipairs(definitions)do for _,outcome in ipairs({'resist','absorb','invalid','miss','native-error'})do
    local f=fixture(def);local castSource=f.paid(1)
    if outcome=='resist' then f.victim.effects.resistmagicka=100
    elseif outcome=='absorb' then f.victim.effects.spellabsorption=100
    elseif outcome=='invalid' then f.victim.dead=true
    elseif outcome=='native-error' then f.addFault=true end
    assert(f.releaseScroll(castSource))
    if outcome=='miss' then
        if def.illusionTarget=='touch' then f.rays[#f.rays](nil)
        else f.global.eventHandlers.MagExp_ProjectileExpired({projectileId='scroll-bolt-'..#f.launches})end
        f.drain()
    else f.hit()end
    f.finish(castSource);f.step(.1);f.drain()
    assert(f.refundsPaid==0 and f.removals==1 and f.rawXp==0)
    if def.illusionKind~='courage' or outcome~='resist' and outcome~='absorb' then assert(not owner(f,def))end
    f.owner.engineHandlers.onInactive();f.flush();f.commitFatigue();f.drain();f.close()
end end
for _,def in ipairs(definitions)do if def.illusionTarget=='target' then
    local f=fixture(def);local castSource=f.paid(1);f.launchFailure=true
    assert(f.releaseScroll(castSource));f.finish(castSource);assert(f.refundsPaid==0 and f.removals==1 and f.adds==0);f.close()
end end
report('PASS: delivered resist/absorb/invalid/miss/native error and projectile launch failure stay spent with no XP')

local charm=balance.channelScrolls.illusionCharm
local sleep=balance.channelScrolls.illusionSleep
for _,def in ipairs({charm,sleep})do
    local f=fixture(def);f.packages={{type='Combat',target=f.player}}
    local castSource=f.paid(1);assert(f.releaseScroll(castSource));f.hit();f.finish(castSource)
    assert(not owner(f,def) and f.result().reason=='target-in-combat' and f.refundsPaid==0)
    f.close()
end
local f=fixture(balance.channelScrolls.illusionCharm);f.immediateRay=true
local castSource=f.paid(1);assert(f.releaseScroll(castSource));f.drain();assert(f.adds==1)
f.finish(castSource);f.step(.1);f.drain();assert(f.rawXp==0);f.close()
report('PASS: Charm/Sleep outside-Combat restrictions and synchronous Touch ray commitment retain common behavior')

for _,def in ipairs(definitions)do
    for _,kind in ipairs({'npc','creature'})do
        local f=fixture(def,{kind=kind});f.victim.effects.resistmagicka=50
        f.victim.effects.spellabsorption=50;f.victim.effects.reflect=100
        local castSource=f.paid(1);assert(f.releaseScroll(castSource));f.hit()
        if def.illusionKind=='charm' and kind=='creature' then
            assert(f.result().result=='INVALID_CATEGORY' and f.adds==0 and f.rolls==0)
        else
            local current=assert(owner(f,def))
            if def.illusionKind=='courage' then assert(f.rolls==0);near(current.durationSeconds,30)
            elseif def.illusionKind=='silence' then near(current.durationSeconds,2.5)
            elseif def.illusionKind=='charm' then near(current.power,10)
            elseif def.illusionKind=='sound' then near(current.power,25)
            elseif def.illusionKind=='blind' then near(current.power,10)
            elseif def.illusionKind=='sleep' then near(current.power,15)
            else near(current.power,10)end
            f.step(.1);f.drain();assert(owner(f,def).fromScroll and f.rawXp==0)
            assert(f.lastAdd.id==(kind=='npc' and balance.illusion.controls[def.spellId].humanoidPayloadId
                or balance.illusion.controls[def.spellId].creaturePayloadId))
            if def.illusionKind~='courage' then assert(f.rolls==1)end
        end
        f.finish(castSource);f.owner.engineHandlers.onInactive();f.flush();f.commitFatigue();f.drain();f.close()
    end
    for _,category in ipairs({'undead','daedra','construct'})do
        local f=fixture(def,{kind='creature',nativeType=category=='construct' and 'ordinary' or category,
            recordId=category=='construct' and 'centurion_sphere' or 'category_'..category})
        local castSource=f.paid(1);assert(f.releaseScroll(castSource));f.hit();f.finish(castSource)
        assert(f.result().result=='INVALID_CATEGORY' and f.adds==0 and f.rolls==0 and f.rawXp==0)
        f.close()
    end
end
report('PASS: actual NPC/Creature routing, MR50 once with one absorption roll, beneficial Courage exemption, Charm NPC-only and living-category exclusions precede defenses')

for _,def in ipairs(definitions)do
    local f=fixture(def);f.hasFamily=true
    local castSource=f.paid(1);assert(f.releaseScroll(castSource));f.hit();f.finish(castSource)
    f.step(.1);f.drain();f.currentLoad()
    for _=1,65 do f.step(1);f.drain()end
    assert(not owner(f,def) and nativeCount(f)==0 and f.rawXp==0 and #f.xp==0 and f.castXp==0)
    assert(f.removals==1 and f.refundsPaid==0 and f.player.magicka.current==0)
    f.close()
end
report('PASS: each confirmed current-save scroll expires at its frozen deadline without XP, replay, extra copy or payment refund')

-- A paid mental carrier receives the same flight ACK lifetime as a spell.
-- A hit after the ordinary two-second pending deadline still gives feedback.
for _,def in ipairs(definitions)do if def.illusionTarget=='target' then
    local f=fixture(def);f.victim.effects.spellabsorption=100
    local castSource=f.paid(1);assert(f.releaseScroll(castSource));f.finish(castSource)
    local delay=balance.magicCasting.targeted.resultTimeout+.1
    assert(delay<balance.magicCasting.projectiles.maxLifetime)
    f.client.engineHandlers.onUpdate(delay);f.hit()
    assert(f.result().reason=='absorbed' and #f.messages==1 and f.refundsPaid==0 and f.rawXp==0)
    f.close()
end end
report('PASS: paid mental projectile ACK preserves impact feedback beyond the ordinary result timeout without payment or XP')

for _,def in ipairs(definitions)do
    local f=fixture(def);local castSource=f.paid(1)
    assert(f.releaseScroll(castSource));f.hit();f.finish(castSource);f.step(.1);f.drain()
    balance.illusion.enabled=false;f.currentLoad();f.step(.1);f.drain()
    assert(not owner(f,def) and nativeCount(f)==0 and f.rawXp==0 and #f.xp==0)
    f.selectedSpell=nil;f.selectedItem=f.newItem(def.recordId,1)
    assert(not f.selector.interface.selected())
    assert(not f.selector.interface.begin(f.selectedItem,function()return true end,function()return true end))
    balance.illusion.enabled=true;f.close()
    f=fixture(def);castSource=f.paid(1)
    balance.illusion.enabled=false;assert(not f.releaseScroll(castSource));f.finish(castSource)
    assert(f.adds==0 and f.removals==1 and f.refundsPaid==1 and f.rawXp==0)
    balance.illusion.enabled=true;f.close()
end
report('PASS: disabled Illusion rejects new/paid undispatched control scrolls, refunds exact paid source, and cleans all9 current saved active owners without XP or native replay')
