-- Actual projectile -> Ward -> supplementary Nightmare owner, real Combat's
-- successful resolved-damage tail, engine action queue, Sleep KO and caster XP.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local source=assert(read('tools/test_illusion_sleep_mass.lua'):match('^(.-)\nlocal f=fixture%(%)'))
local helpers=assert(loadstring(source..'\nreturn {fixture=fixture,state=state,count=count,asleep=asleep}'))()
local state,count=helpers.state,helpers.count
local function asleep(o)
    local ok,value=pcall(helpers.asleep,o);assert(ok,debug.traceback(tostring(value)));return value
end
local balance=require('scripts.Requiem.balance_config')
local id,sleep,courage='requiem_illusion_nightmare','requiem_illusion_sleep_target','requiem_illusion_courage_touch'
local function ownerState(o)return o.owner.engineHandlers.onSave().nightmare end
local combatSource=read('scripts/Requiem/combat.lua')
local bridge=assert(combatSource:match('(interface%.adjustDamageForDifficulty = function%(attack, defendant%).-\nend)'))
local construct=assert(loadstring('return function(interface,baseCombat,I,self)\n'..bridge..'\nend'))()
local function fixture(options)
    options=options or {};local f=helpers.fixture({kinds=options.kinds or {'npc'}})
    f.pain=false;f.healthQueue={};f.nightmareXp=0;f.hud={};f.kills={};f.packets={}
    f.I.RequiemActorPerks.isActive=function(perk)
        return perk=='requiem.illusion.pain_and_suffering' and f.pain
            or perk=='requiem.illusion.mind_manipulation' and f.mind
            or perk=='requiem.illusion.emotional_manipulation' and f.emotion
    end
    local send=f.caster.sendEvent
    f.caster.sendEvent=function(actor,event,data)
        if event=='RequiemTargetResourcesShow' then f.hud[#f.hud+1]=data;return end
        local before=f.rawXp;send(actor,event,data)
        if event=='RequiemIllusionEffectTimeXp' and data.spellId==id then
            f.nightmareXp=f.nightmareXp+f.rawXp-before
        end
    end
    for _,o in ipairs(f.owners)do
        o.player.sendEvent=f.caster.sendEvent
        o.core.sound={isSoundPlaying=function()return false end,stopSound3d=function(name,target)
            assert(name=='Health Damage' and target==o.victim)
        end}
        -- Delivery only reads the dynamically loaded core for sound. The mock
        -- checks the actual victim, even when several actor sandboxes exist.
        f.core.sound={isSoundPlaying=function()return false end,stopSound3d=function(name,target)
            assert(name=='Health Damage');local found=false
            for _,v in ipairs(f.owners)do found=found or v.victim==target end;assert(found)
        end}
        o.cast=function(power,sourceId,wardChecked,spellId,duration)
            o.owner.eventHandlers.RequiemIllusionControlHit({attacker=f.caster,spellId=spellId or sleep,
                sourceId=sourceId,power=power,durationSeconds=duration or 30,wardPower=100,
                wardChecked=wardChecked~=false})
        end
        local combat=o.interfaces.Combat
        combat.ATTACK_SOURCE_TYPES={Magic='magic',Melee='melee',Ranged='ranged',Unspecified='unspecified'}
        local tail={};construct(tail,{adjustDamageForDifficulty=function()end},o.interfaces,o.victim)
        o.tail=tail.adjustDamageForDifficulty;o.packetCount=0
        combat.onHit=function(attack)
            o.packetCount=o.packetCount+1;f.packets[#f.packets+1]={owner=o,attack=attack}
            if o.deliveryFault=='throw-before' then error('Combat cancelled before final tail')end
            if o.deliveryFault=='cancel' then attack.successful=false;attack.damage.health=0
            elseif o.deliveryFault=='zero' then attack.damage.health=0
            else attack.damage.health=attack.damage.health*(o.acceptedMultiplier or 1)end
            if o.deliveryFault~='absent-tail' then o.tail(attack,o.victim)end
            if o.deliveryFault=='throw-after' then error('late Combat failure')end
            if attack.successful then
                f.healthQueue[#f.healthQueue+1]={owner=o,attack=attack,amount=attack.damage.health}
            end
        end
    end
    f.commitHealth=function()
        local pending=f.healthQueue;f.healthQueue={}
        for _,row in ipairs(pending)do
            local o=row.owner;local before=o.victim.health.current
            o.victim.health.current=math.max(0,before-row.amount)
            if before>0 and o.victim.health.current<=0 then
                o.victim.dead=true;f.kills[#f.kills+1]=row.attack.attacker
            end
        end
    end
    local step=f.step
    f.step=function(dt)step(dt);if not f.deferHealth then f.commitHealth()end end
    f.launchNightmare=function(empowered,token)
        f.client.interface.release(id,empowered==true,token or 'nightmare-bank');f.drain()
        return 'mass-bolt-'..#f.launches
    end
    f.hit=function(bolt,o)
        f.global.eventHandlers.MagExp_ProjectileCollision({projectileId=bolt,hitObject=o.victim,hitPos=o.victim.position});f.drain()
    end
    f.startSleep=function(o,power,duration)
        o.cast(power or 120,'requiem:illusion:'..(900+o.victim.id:match('%d+$')),true,sleep,duration or 30)
        o.step(.01);f.drain();asleep(o)
    end
    if options.sleep~=false then for _,o in ipairs(f.owners)do f.startSleep(o)end end
    f.I.Crimes.commitCrime=function(player,data)
        assert(player==f.caster and data.type==3);local found
        for _,o in ipairs(f.owners)do if o.victim==data.victim then found=ownerState(o) or state(o)end end
        assert(found);f.crimes[#f.crimes+1]={victim=data.victim,sourceId=found.sourceId}
        return {wasCrimeSeen=true}
    end
    return f
end
local function apply(f,o,empowered)
    local before=f.finalCount();local bolt=f.launchNightmare(empowered);f.hit(bolt,o or f.owners[1])
    assert(f.finalCount()==before+1 and #f.commits==before+1 and #f.refunds==0 and f.castXp==0)
    return bolt
end
local function active(o)
    local n=assert(ownerState(o));assert(o.owner.interface.isNightmared() and n.sourceConfirmed
        and n.sleepSourceId==asleep(o).sourceId);return n
end

for _,kind in ipairs({'npc','creature'})do
    local f=fixture({kinds={kind}});local o=f.owners[1]
    f.pain=true;f.mind=true;f.emotion=true;f.caster.illusionBase=100
    o.victim.effects.resistmagicka=50;o.victim.effects.spellabsorption=50;o.victim.level.current=999
    local bolt=f.launchNightmare(true,'frozen-pain');f.pain=false;f.caster.illusionBase=0
    f.hit(bolt,o);local n=assert(ownerState(o));local sleepId=state(o).sourceId
    near(n.power,10);near(o.lastHit.power,20);near(o.lastHit.wardPower,112.5)
    assert(o.rolls==1 and f.wardCounts[o.victim.id]==1 and n.sleepSourceId==sleepId
        and n.nativeCaster==o.victim and o.lastAdd.caster==o.victim and o.lastAdd.ignoreReflect
        and o.lastAdd.ignoreResistances and o.lastAdd.ignoreSpellAbsorption and o.lastHit.token~=nil)
    assert(o.lastAdd.id==(kind=='npc' and balance.illusion.controls[id].humanoidPayloadId or balance.illusion.controls[id].creaturePayloadId)
        and o.victim.health.current==100 and f.nightmareXp==0 and o.packetCount==0)
    f.step(.1);active(o);near(f.nightmareXp,0);near(o.victim.health.current,100)
    f.step(.15);active(o);near(o.victim.health.current,97.5);near(f.nightmareXp,.025)
    assert(#f.packets==1 and f.packets[1].attack.attacker==nil and #f.hud==0 and #f.crimes==0)
    local saved=active(o);local remaining,accumulator,elapsed=saved.remaining,saved.accumulator,saved.elapsed
    local nativeAdds,packets,xp=o.adds,o.packetCount,f.nightmareXp
    f.reload();assert(o.adds==nativeAdds and o.packetCount==packets and f.nightmareXp==xp)
    -- Current restored native KO is reconciled by the first owner update.
    f.step(0);active(o);near(ownerState(o).remaining,remaining);near(ownerState(o).accumulator,accumulator)
    near(ownerState(o).elapsed,elapsed);near(f.nightmareXp,xp)
    o.paused=true;f.step(100);o.paused=false;near(f.nightmareXp,xp);assert(o.packetCount==packets)
    f.step(.25);near(o.victim.health.current,95);near(f.nightmareXp,.05);active(o)
    f.caster:sendEvent('RequiemIllusionEffectTimeXp',{spellId=id,target=o.victim,sourceId=saved.sourceId,totalSeconds=.5})
    near(f.nightmareXp,.05)
    local slots=f.xpReceiver.engineHandlers.onSave().latest
    assert(slots[o.victim.id..':control'] and slots[o.victim.id..':nightmare'])
    f.hit(bolt,o);assert(f.finalCount()==1 and o.adds==2 and o.rolls==1 and #f.refunds==0);f.close()
end
report('PASS: actual NPC+Creature projectile/Ward, frozen Pain20 and MR10 DPS once without level ceiling, exact confirmed Sleep/native KO binding, inert victim-caster Nightmare marker, real accepted Health ticks without core HUD events, separate cumulative XP, current-save/pause/duplicate ownership without replay')

for _,invalid in ipairs({'awake','native-ko-only','paralyze-only','unconfirmed-sleep','missing-sleep-marker','missing-sleep-lease'})do
    local f=fixture({sleep=false});local o=f.owners[1]
    if invalid=='native-ko-only' then o.knockout.begin('combat:foreign')
    elseif invalid=='paralyze-only' then o.victim.paralyze=1
    elseif invalid=='unconfirmed-sleep' then o.cast(120,'requiem:illusion:901',true,sleep)
    elseif invalid=='missing-sleep-marker' then f.startSleep(o);o.sources[state(o).activeSpellId]=nil
    elseif invalid=='missing-sleep-lease' then f.startSleep(o);o.knockout.finish('sleep:'..state(o).sourceId)end
    apply(f,o);assert(not ownerState(o) and o.packetCount==0 and f.nightmareXp==0
        and f.wardCounts[o.victim.id]==nil and f.results[#f.results].reason=='not-sleeping',invalid)
    f.close()
end
for _,race in ipairs({'during-ward-refresh','during-ward-wake','queued-refresh','queued-dispel'})do
    local f=fixture();local o=f.owners[1];local prior=asleep(o).sourceId
    if race:match('^during') then
        local send=o.victim.sendEvent
        o.victim.sendEvent=function(actor,event,data)
            if event=='RequiemIllusionControlHit' and data.spellId==id and data.wardChecked then
                if race=='during-ward-refresh' then o.cast(120,'requiem:illusion:990',true,sleep);o.step(0)
                else assert(o.owner.interface.onHostileHit({attacker=f.caster,successful=true,damage={health=0}}));o.flush()end
            end
            send(actor,event,data)
        end
    end
    apply(f,o)
    if race=='queued-refresh' then o.cast(120,'requiem:illusion:990',true,sleep)
    elseif race=='queued-dispel' then o.sources[state(o).activeSpellId]=nil end
    f.step(.25)
    assert(not ownerState(o) and o.packetCount==0 and f.nightmareXp==0 and f.finalCount()==1 and #f.refunds==0,race)
    for _,entry in pairs(o.sources)do if type(entry)=='table' and entry.id then
        assert(entry.id~=balance.illusion.controls[id].humanoidPayloadId,'orphaned Nightmare marker survived')
    end end
    if race:match('refresh') then f.step(0);assert(state(o).sourceId~=prior);asleep(o)end
    f.close()
end
for _,defense in ipairs({'mr','absorb'})do
    local f=fixture();local o=f.owners[1]
    o.victim.effects[defense=='mr' and 'resistmagicka' or 'spellabsorption']=100;o.roll=0
    apply(f,o);f.step(.5);assert(not ownerState(o) and o.packetCount==0 and f.nightmareXp==0
        and o.rolls==(defense=='absorb' and 1 or 0) and f.wardCounts[o.victim.id]==1);asleep(o);f.close()
end
report('PASS: actual Nightmare rejects awake/native KO/Paralyze/unconfirmed/missing marker or lease before Ward; bound Sleep refresh/wake during Ward and queued source confirmation cannot attach to a new Sleep, resists spend once without damage/XP')

for _,ending in ipairs({'hostile-zero','spoofed-nightmare','dispel-nightmare','dispel-sleep','refresh-sleep','death','inactive','expiry'})do
    local f=fixture();local o=f.owners[1];apply(f,o);f.step(.25);local n=active(o)
    local health,xp,packets=o.victim.health.current,f.nightmareXp,o.packetCount
    if ending=='hostile-zero' or ending=='spoofed-nightmare' then
        local attack={attacker=f.caster,successful=true,sourceType='magic',damage={health=0},
            spellId=id,nightmare=true,requiemNightmare=true,requiemSleepExempt=true,requiemResolvedElemental=true}
        o.tail(attack,o.victim);o.flush();assert(not state(o))
    elseif ending=='dispel-nightmare' then o.sources[n.activeSpellId]=nil;f.step(.1);asleep(o)
    elseif ending=='dispel-sleep' then o.sources[state(o).activeSpellId]=nil;f.step(.1)
    elseif ending=='refresh-sleep' then o.cast(120,'requiem:illusion:990',true,sleep);f.step(.1);f.step(0);asleep(o)
    elseif ending=='death' then o.victim.dead=true;f.step(.1)
    elseif ending=='inactive' then o.owner.engineHandlers.onInactive();o.flush()
    else
        -- Surviving full 15s deals 75 accepted damage and1.5 effect-time XP.
        for _=1,59 do f.step(.25)end
        near(o.victim.health.current,25);near(f.nightmareXp,1.5);asleep(o)
    end
    assert(not ownerState(o) and not o.owner.interface.isNightmared(),ending)
    if ending~='expiry' then near(o.victim.health.current,health);near(f.nightmareXp,xp);assert(o.packetCount==packets)end
    f.close()
end
local f=fixture();local o=f.owners[1];apply(f,o);f.step(.25);local old=active(o)
o.cast(1,'requiem:illusion:950',true,courage);f.step(.25)
assert(o.owner.interface.isEncouraged() and o.owner.interface.isNightmared() and o.owner.interface.isSleeping())
local slots=f.xpReceiver.engineHandlers.onSave().latest
assert(slots[o.victim.id..':courage'] and slots[o.victim.id..':nightmare'] and slots[o.victim.id..':control'])
local adds=o.adds;f.pain=true;apply(f,o);f.step(.25)
near(active(o).power,10);assert(not o.sources[old.activeSpellId] and o.adds==adds+1 and count(o)==3)
f.pain=false;local stronger=active(o);local currentAdds=o.adds;apply(f,o)
assert(ownerState(o).sourceId==stronger.sourceId and o.adds==currentAdds and f.results[#f.results].reason=='stronger-active')
f.reload();f.step(0);active(o);assert(o.adds==currentAdds and count(o)==3);f.close()
report('PASS: Nightmare damage leaves Sleep and Courage intact; ordinary/spoofed hostile contact wakes, own Dispel and exact Sleep source ending stop damage, full15s expiry, stronger replacement and three independent XP/owner slots persist through current save')

for _,fault in ipairs({'cancel','zero','absent-tail','throw-before','throw-after'})do
    f=fixture();o=f.owners[1];o.deliveryFault=fault;apply(f,o);f.step(.25)
    assert(not ownerState(o) and f.nightmareXp==0 and #f.hud==0 and o.packetCount==1,fault)
    local health=o.victim.health.current;f.step(1);assert(o.packetCount==1);near(o.victim.health.current,health)
    asleep(o);f.close()
end
f=fixture();o=f.owners[1];o.acceptedMultiplier=.5;apply(f,o);f.step(.25)
near(o.victim.health.current,99.375);near(f.nightmareXp,.0125);near(active(o).elapsed,.125);f.close()
-- Many ticks in one frame see cached Health. The owned ledger clamps the final
-- request and attributes the exact lethal table once, with no contact wake.
f=fixture();o=f.owners[1];o.victim.health.current=3;f.deferHealth=true;apply(f,o);f.step(1)
assert(not ownerState(o) and o.packetCount==3 and o.victim.health.current==3 and o.owner.interface.isSleeping())
near(f.nightmareXp,.06)
assert(f.packets[1].attack.attacker==nil and f.packets[2].attack.attacker==nil
    and f.packets[3].attack.attacker==f.caster);near(f.packets[3].attack.damage.health,.5)
f.commitHealth();assert(o.victim.health.current==0 and #f.kills==1 and f.kills[1]==f.caster)
f.step(1);assert(o.packetCount==3 and not state(o));near(f.nightmareXp,.06);f.close()
report('PASS: real Combat successful-tail receipt, canceled/zero/missing/error ticks stop without phantom XP/retry, reduced accepted damage earns proportional effect time, cached-health ledger caps partial lethal tick and original caster kill credit once without arbitrary Sleep exemption')

-- Sound/UI cleanup happens after the real accepted dispatch. A presentation
-- failure must stop future ticks while retaining that one accepted damage/XP.
f=fixture();o=f.owners[1]
f.core.sound.stopSound3d=function()error('sound cleanup unavailable after dispatch')end
apply(f,o);f.step(.25)
assert(not ownerState(o) and o.packetCount==1 and #f.hud==0)
near(o.victim.health.current,98.75);near(f.nightmareXp,.025);asleep(o)
f.step(1);assert(o.packetCount==1);near(f.nightmareXp,.025);f.close()
-- A native action not committed before save is engine work, not a license to
-- reissue Health damage. Current load preserves only the matching queued debt.
f=fixture();o=f.owners[1];o.victim.health.current=3;f.deferHealth=true
apply(f,o);f.step(.25);near(f.nightmareXp,.025);near(o.victim.health.current,3)
local ledger=o.owner.engineHandlers.onSave().nightmareHealthLedger
assert(ledger and ledger.base==3 and ledger.damage==1.25)
local packets=o.packetCount;f.reload();assert(o.packetCount==packets);near(f.nightmareXp,.025)
f.step(.75);assert(o.packetCount==3 and not ownerState(o) and o.owner.interface.isSleeping())
near(f.nightmareXp,.06);f.commitHealth()
assert(o.victim.health.current==0 and #f.kills==1 and f.kills[1]==f.caster);f.close()
-- Sleep's earlier deadline flushes only its remaining time. Nightmare's own
-- shorter deadline also flushes a partial final tick while keeping Sleep.
f=fixture({sleep=false});o=f.owners[1];f.startSleep(o,120,.61)
apply(f,o);f.step(.4);active(o);near(state(o).remaining,.2)
f.step(.2);assert(not ownerState(o) and not state(o));near(o.victim.health.current,97);near(f.nightmareXp,.06);f.close()
f=fixture();o=f.owners[1]
o.cast(5,'requiem:illusion:2000',false,id,.6);f.drain();f.step(.4);active(o)
f.step(.2);assert(not ownerState(o));asleep(o);near(o.victim.health.current,97);near(f.nightmareXp,.06);f.close()
for _,fps in ipairs({30,60,144})do
    f=fixture();o=f.owners[1];apply(f,o)
    for _=1,15*fps do f.step(1/fps)end
    assert(not o.owner.interface.isNightmared(),'native duration exceeded15s')
    f.step(1/fps) -- reconcile sub-epsilon floating remainder after native expiry
    assert(not ownerState(o));asleep(o);near(o.victim.health.current,25);near(f.nightmareXp,1.5);f.close()
end
-- A stronger expired/Dispelled owner must not block a weaker fresh cast;
-- current loading cancels an unsubmitted deferred replacement without replay.
f=fixture();o=f.owners[1];f.pain=true;apply(f,o);f.step(.25)
local stale=active(o);o.sources[stale.activeSpellId]=nil;f.pain=false;apply(f,o)
assert(ownerState(o).deferredAdd and ownerState(o).power==5)
f.step(balance.illusion.controlSourceGraceSeconds or balance.illusion.sourceGraceSeconds);f.step(0)
near(active(o).power,5);assert(not o.sources[stale.activeSpellId] and count(o)==2);f.close()
f=fixture();o=f.owners[1];apply(f,o);apply(f,o)
assert(ownerState(o).deferredAdd and not ownerState(o).nativeQueued)
local adds=o.adds;f.reload();f.step(.25)
assert(not ownerState(o) and count(o)==1 and o.adds==adds and o.packetCount==0 and f.nightmareXp==0)
asleep(o);f.close()
report('PASS: accepted post-dispatch sound failure credits once then stops; current-save queued-health debt prevents lethal overclaim; Sleep/own short deadlines and30/60/144FPS flush exact accepted time, stale stronger source retires and pending deferred load never replays')

f=fixture();o=f.owners[1];f.addWitness('nightmare-witness');apply(f,o);assert(#f.crimes==0)
f.step(.25);assert(#f.crimes==1 and f.crimes[1].sourceId==active(o).sourceId)
f.reload();f.step(0);f.step(.25);assert(#f.crimes==1);f.close()
f=fixture();o=f.owners[1];apply(f,o);f.step(1.1);assert(#f.crimes==0);f.close()
report('PASS: actual witnessed Nightmare confirmation belongs to its own source and current save cannot replay Assault; victim alone gives no testimony')

-- Exercise the real projectile, Ward receipt, Combat tail and save against a
-- bed episode with no magical control owner or negative Fatigue.
f=fixture({sleep=false});o=f.owners[1]
local bedEpisode
o.victim.recordId=balance.nightRest.resident
package.loaded['scripts.Requiem.night_rest_bed']={isResident=function()return true end}
package.loaded['scripts.Requiem.night_rest_actor']={
    source=function()return bedEpisode end,
    update=function()end, inactive=function()end,
    load=function(data)bedEpisode=data and data.episode end,
    save=function()return {episode=bedEpisode}end,
    wake=function()
        local woke=bedEpisode~=nil;bedEpisode=nil;return woke
    end,
}
f.reload()
bedEpisode='night-rest:teruise:1'
apply(f,o);f.step(.5)
assert(o.owner.interface.isNightmared() and ownerState(o).sleepSourceId==bedEpisode)
assert(o.owner.interface.isSleeping() and not state(o) and o.rawFatigue==100)
local beforeHealth=o.victim.health.current
assert(beforeHealth<100)
f.reload();f.step(0)
assert(o.owner.interface.isNightmared() and o.victim.health.current==beforeHealth)
assert(not o.owner.interface.onResolvedDamage({successful=false,attacker=f.caster,damage={health=1}}))
assert(o.owner.interface.onResolvedDamage({successful=true,attacker=f.caster,damage={health=0}}))
assert(not o.owner.interface.isSleeping() and not ownerState(o))
bedEpisode='night-rest:teruise:2'
f.step(.5);near(o.victim.health.current,beforeHealth)
apply(f,o);f.step(.25);assert(o.owner.interface.isNightmared())
bedEpisode=nil;beforeHealth=o.victim.health.current;f.step(1)
assert(not ownerState(o));near(o.victim.health.current,beforeHealth)
f.close()
report('PASS: natural bed source through Ward, damage and current save without KO; miss preserves sleep, accepted hit or morning ends the bound Nightmare before further damage')
