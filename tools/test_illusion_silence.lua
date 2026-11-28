-- Actual projectile/Ward/victim/current-save/XP modules; queued native Silence
-- sources are modeled through the public activeEffects aggregate and iteration.
local report=print
local function read(p)local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,debug.traceback(tostring(a)..' ~= '..tostring(b)))end
local source=assert(read('tools/test_illusion_calm_target.lua'):match('^(.-)\nlocal f=ranged%(%)'))
source=source:gsub("assert%(def.kind=='calm' and def.breakOnDamage and def.delivery=='projectile'%)",
    "assert(def.kind=='silence' and def.delivery=='projectile')",1)
source=source:gsub("'requiem_illusion_calm_target'","'requiem_illusion_silence_target'",1)
local make=assert(loadstring(source..'\nreturn {fixture=fixture,ranged=ranged,reload=reload,count=count}'))()
local balance=require('scripts.Requiem.balance_config')
local id='requiem_illusion_silence_target'
local def=assert(balance.illusion.controls[id])
local function state(f)return f.owner.engineHandlers.onSave().silence end
local function fixture(options)
    options=options or {};options.spellId=id
    package.loaded['scripts.Requiem.casting_status_rules']=nil
    local f=(options.ranged and make.ranged or make.fixture)(options)
    f.types=package.loaded['openmw.types'];f.core=package.loaded['openmw.core']
    local oldEffects=f.types.Actor.activeEffects
    f.types.Actor.activeEffects=function(actor)
        local result=oldEffects(actor);local get=result.getEffect
        result.getEffect=function(_,key)
            local effect=get(result,key)
            if key=='silence' and actor==f.victim then
                for _,entry in pairs(f.sources)do
                    if type(entry)=='table' and entry.effects and entry.effects[1].durationLeft>0
                        and (entry.id==def.humanoidPayloadId or entry.id==def.creaturePayloadId
                            or entry.nativeSilence)then effect.magnitude=effect.magnitude+1 end
                end
            end
            return effect
        end
        return result
    end
    f.cast=function(duration,serial,spell)
        f.owner.eventHandlers.RequiemIllusionControlHit({attacker=f.player,spellId=spell or id,
            sourceId='requiem:illusion:'..tostring(serial or 1),power=1,
            durationSeconds=duration or 5,wardPower=75,token=7,wardChecked=true})
    end
    if options.ranged then
        f.playerInterfaces.RequiemActorPerks=nil
        f.playerInterfaces.RequiemPerks={isActive=function(perk)
            return f.hasAcoustic and perk=='requiem.illusion.acoustic_manipulation'
        end}
    end
    return f
end
local f=fixture({ranged=true})
local rules=require('scripts.Requiem.illusion_control_rules')
assert(rules.ownerSlot(def)=='silence' and rules.isCrimeControl(def))
for _,skill in ipairs({0,25,50,100,175})do
    f.player.illusionBase=skill
    near(rules.preview(f.player,id,true,false).durationSeconds,5)
    local duration=5*(1+math.min(skill,100)/100)
    near(rules.preview(f.player,id,false,true).durationSeconds,duration)
    near(rules.preview(f.player,id,true,true).durationSeconds,duration*2)
    near(rules.preview(f.player,id,true,true).power,1)
end
f.close()
for _,kind in ipairs({'npc','creature'})do for _,empowered in ipairs({false,true})do
    f=fixture({ranged=true,kind=kind});f.hasAcoustic=true;f.player.illusionBase=100
    f.victim.level.current=999;f.victim.effects.resistmagicka=50
    f.victim.effects.spellabsorption=50;f.victim.effects.reflect=100
    local packages=f.packages;local bolt=f.launch(empowered,'paid-silence')
    assert(f.adds==0 and f.rawXp==0 and #f.commits==1 and #f.refunds==0)
    f.hasAcoustic=false;f.player.illusionBase=0;f.impact(bolt)
    local duration=empowered and 10 or 5
    near(state(f).durationSeconds,duration);near(f.lastHit.durationSeconds,duration*2)
    near(f.lastHit.wardPower,empowered and 112.5 or 75)
    assert(f.adds==1 and f.rolls==1 and f.lastAdd.caster==f.victim
        and f.lastAdd.ignoreResistances and f.lastAdd.ignoreSpellAbsorption and f.lastAdd.ignoreReflect
        and f.lastAdd.id==(kind=='npc' and def.humanoidPayloadId or def.creaturePayloadId))
    assert(not f.owner.interface.isSilenced() and f.rawXp==0 and f.castXp==0)
    f.impact(bolt);f.owner.eventHandlers.RequiemIllusionControlHit(f.lastHit)
    assert(f.adds==1 and f.rolls==1 and #f.commits==1)
    f.step(.25);near(f.rawXp,.025)
    assert(f.owner.interface.isSilenced() and not f.owner.interface.isControlled() and f.cancelled
        and not f.calmed and f.packages==packages and f.aiStarts==0 and #f.aiRemoves==0)
    local saved=f.owner.engineHandlers.onSave();local xpSave=f.xpReceiver.engineHandlers.onSave()
    make.reload(f);f.xpReceiver.engineHandlers.onLoad(xpSave)
    near(state(f).remaining,saved.silence.remaining);assert(f.adds==1)
    f.paused=true;f.step(100);near(f.rawXp,.025);f.paused=false
    f.victim.health.current=99
    f.owner.interface.onHostileHit({successful=true,attacker=f.player,damage={health=0}})
    f.step(.25);assert(f.owner.interface.isSilenced());near(f.rawXp,.05)
    f.sources:remove(state(f).activeSpellId);f.flush();f.owner.engineHandlers.onUpdate(.1)
    assert(not state(f) and not f.owner.interface.isSilenced());near(f.rawXp,.05)
    f.player:sendEvent('RequiemIllusionEffectTimeXp',{sourceId=saved.silence.sourceId,
        spellId=id,target=f.victim,totalSeconds=.5});near(f.rawXp,.05)
    assert(f.xpReceiver.engineHandlers.onSave().latest[f.victim.id..':silence'])
    f.close()
end end
report('PASS: frozen Acoustic duration, actual ranged launch/collision/Ward/absorption/MR once, level999, native binary source, independent attack/AI, Dispel/current-save/XP')
for _,case in ipairs({{resistance=100,reason='resisted'},{absorption=100,reason='absorbed'}})do
    f=fixture({ranged=true});f.victim.effects.resistmagicka=case.resistance
    f.victim.effects.spellabsorption=case.absorption;f.impact(f.launch(false))
    assert(f.result().reason==case.reason and f.result().result=='SPENT' and f.adds==0 and f.rawXp==0)
    f.close()
end
for _,options in ipairs({{kind='player'},{dead=true},{kind='creature',nativeType='undead'},
        {kind='creature',nativeType='daedra'},{kind='creature',recordId='centurion_sphere'}})do
    f=fixture(options);if options.dead then f.victim.dead=true end
    f.cast();assert(not state(f) and f.adds==0 and f.rolls==0);f.close()
end
-- Compare complete resolved duration, never its remainder or unclamped weakness.
f=fixture();f.victim.effects.weaknesstomagicka=100;f.cast(20);f.step(1)
near(state(f).durationSeconds,20);f.cast(10,2);f.step(.1)
assert(state(f).sourceId=='requiem:illusion:2');near(state(f).durationSeconds,20)
f.victim.effects.weaknesstomagicka=0;f.cast(5,3)
assert(f.result().reason=='stronger-active' and state(f).sourceId=='requiem:illusion:2')
f.cast(20,4);f.step(.1);near(state(f).remaining,19.9);assert(make.count(f)==1)
f.close()
-- Exact foreign source and independent Courage remain after Silence ends.
f=fixture();f.sources.foreign={id='foreign-silence',activeSpellId='foreign',caster=f.player,
    effects={{durationLeft=60}},nativeSilence=true}
f.cast();f.step(.1);f.cast(1,2,'requiem_illusion_courage_touch');f.step(.1)
assert(f.owner.interface.isEncouraged() and f.owner.interface.isSilenced())
f.owner.engineHandlers.onInactive();f.flush()
assert(f.sources.foreign and make.count(f)==1 and f.owner.interface.isSilenced());f.close()
-- Silence on an existing Fear-created Combat target retains ANY Combat crime exemption.
f=fixture();table.remove(f.packages,4)
f.owner.eventHandlers.RequiemIllusionControlHit({attacker=f.player,spellId='requiem_illusion_fear_target',
    sourceId='requiem:illusion:1',power=40,durationSeconds=30,wardPower=35,token=7,wardChecked=true})
f.step(.1);assert(f.owner.interface.isFeared() and f.aiStarts==1)
f.cast(5,2);assert(state(f).crimeEligible==false)
f.step(.1);assert(f.owner.interface.isFeared() and f.owner.interface.isSilenced());f.close()
-- Source lifetime expires at the already resisted time, not the20s payload cap.
for _,fps in ipairs({30,60,144})do
    f=fixture({ranged=true});f.victim.effects.resistmagicka=50;f.impact(f.launch(false))
    for _=1,3*fps do f.step(1/fps)end
    near(f.rawXp,.25);assert(not state(f) and not f.owner.interface.isSilenced() and make.count(f)==0);f.close()
end
for _,ending in ipairs({'death','inactive','disabled','queued-fail','queued-refresh-load'})do
    f=fixture()
    if ending=='queued-fail' then f.addFault=true end
    f.cast()
    if ending=='death' then f.victim.dead=true
    elseif ending=='inactive' then f.owner.engineHandlers.onInactive()
    elseif ending=='disabled' then balance.illusion.enabled=false
    elseif ending=='queued-refresh-load' then f.cast(10,2);make.reload(f)end
    f.step(.1);f.step(.1);balance.illusion.enabled=true
    assert(not state(f) and make.count(f)==0 and not f.owner.interface.isSilenced() and #f.xp==0);f.close()
end
report('PASS: MR100/absorption/category rejection, post-MR capped duration refresh, foreign source/Courage/Fear overlap, Combat crime exemption,30/60/144FPS expiry and queued failures/current-load cleanup')

-- Reuse the actual established action-time witness/Crimes transport with the
-- new spell definition. Silence does not startCombat or suppress observers.
local crimeSource=assert(read('tools/test_illusion_fear_target_crime.lua'):match('^(.-)\nlocal f=fixture%(%);local bolt='))
crimeSource=crimeSource:gsub("requiem_illusion_fear_target","requiem_illusion_silence_target")
crimeSource=crimeSource:gsub("assert%(def.kind=='fear' and def.delivery=='projectile' and not def.breakOnDamage%)",
    "assert(def.kind=='silence' and def.delivery=='projectile')",1)
local crimeFixture=assert(loadstring(crimeSource..'\nreturn fixture'))()
for _,mode in ipairs({'victim-only','witness','concealed','combat'})do
    local c=crimeFixture()
    if mode~='victim-only' then
        local witness=c.addActor('witness')
        if mode=='concealed' then witness.invisible=true end
    end
    if mode=='combat' then c.packages={{type='Combat',target=c.player}} end
    c.impact(c.launch('silence-crime'));c.tick(.01)
    assert(c.owner.engineHandlers.onSave().silence and c.aiStarts==0 and not c.calmed)
    c.tick(1.1)
    assert(#c.crimes==(mode=='witness' and 1 or 0),'Silence crime policy '..mode)
    c.close()
end
report('PASS: actual Silence collision/confirmedsource/witness/Crimes path, victim-only and concealed exclusions, ANY Combat exemption, no Combat seed or observer suppression')
