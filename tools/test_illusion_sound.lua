-- Actual ranged/Ward/victim/XP ownership with queued native lifetime sources.
-- Audio models the public record-ID API, not native sample audibility.
local report=print
local function read(p)local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,debug.traceback(tostring(a)..' ~= '..tostring(b)))end
local source=assert(read('tools/test_illusion_calm_target.lua'):match('^(.-)\nlocal f=ranged%(%)'))
source=source:gsub("assert%(def.kind=='calm' and def.breakOnDamage and def.delivery=='projectile'%)",
    "assert(def.kind=='sound' and def.delivery=='projectile')",1)
source=source:gsub("'requiem_illusion_calm_target'","'requiem_illusion_sound_target'",1)
local make=assert(loadstring(source..'\nreturn {fixture=fixture,ranged=ranged,reload=reload,count=count}'))()
local balance=require('scripts.Requiem.balance_config')
local id='requiem_illusion_sound_target'
local def=assert(balance.illusion.controls[id])
local alias=balance.illusion.soundLoop.soundId
local function state(f)return f.owner.engineHandlers.onSave().sound end
local function audio(f)
    local core=package.loaded['openmw.core']
    f.audioStarts={};f.audioStops={};f.playing={["magic sound"]=true}
    core.sound={
        isSoundPlaying=function(sound,actor)assert(actor==f.victim);return f.playing[sound]==true end,
        playSound3d=function(sound,actor,options)
            assert(sound==alias and actor==f.victim and options.loop)
            near(options.volume,balance.illusion.soundLoop.volume);near(options.pitch,balance.illusion.soundLoop.pitch)
            f.playing[sound]=true;f.audioStarts[#f.audioStarts+1]={sound=sound,options=options}
            if f.audioFault then error('audio failed after queued play')end
        end,
        stopSound3d=function(sound,actor)
            assert(sound==alias and actor==f.victim,'foreign/native sound must survive cleanup')
            f.audioStops[#f.audioStops+1]=sound
            if f.audioStopFault then error('temporary audio stop failure')end
            f.playing[sound]=false
        end,
    }
end
local function fixture(options)
    options=options or {};options.spellId=id
    local f=(options.ranged and make.ranged or make.fixture)(options)
    f.core=package.loaded['openmw.core'];f.types=package.loaded['openmw.types']
    audio(f)
    f.cast=function(power,serial,spell,duration)
        f.owner.eventHandlers.RequiemIllusionControlHit({attacker=f.player,spellId=spell or id,
            sourceId='requiem:illusion:'..tostring(serial or 1),power=power or 50,
            durationSeconds=duration or 20,wardPower=35,token=7,wardChecked=true})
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
assert(rules.ownerSlot(def)=='sound' and rules.isCrimeControl(def))
for _,skill in ipairs({0,25,50,100,175})do
    f.player.illusionBase=skill
    near(rules.preview(f.player,id,true,false).power,50)
    local power=50*(1+math.min(skill,100)/100)
    near(rules.preview(f.player,id,false,true).power,power)
    near(rules.preview(f.player,id,true,true).power,power*2)
    near(rules.preview(f.player,id,true,true).durationSeconds,20)
end
f.close()
-- A returned Mirror source can affect another eligible actor without paying
-- the original player XP or submitting the same witnessed crime again.
f=fixture();f.victim.effects.resistmagicka=50
f.owner.eventHandlers.RequiemIllusionControlHit({attacker=f.player,spellId=id,
    sourceId='requiem:illusion:1:ward-return',power=50,durationSeconds=20,
    wardPower=35,reflected=true,crimeEligible=true,wardChecked=true})
f.step(.1);near(f.owner.interface.getSoundPenalty(),25)
assert(#f.xp==0 and #f.audioStarts==1 and state(f).reflected and state(f).crimeSubmitted)
f.close()
for _,kind in ipairs({'npc','creature'})do for _,empowered in ipairs({false,true})do
    f=fixture({ranged=true,kind=kind});f.hasAcoustic=true;f.player.illusionBase=100
    f.victim.level.current=999;f.victim.effects.resistmagicka=50
    f.victim.effects.spellabsorption=50;f.victim.effects.reflect=100
    local packages=f.packages;local bolt=f.launch(empowered,'paid-sound')
    assert(f.adds==0 and f.rawXp==0 and #f.commits==1 and #f.refunds==0)
    f.hasAcoustic=false;f.player.illusionBase=0;f.impact(bolt)
    local penalty=empowered and 100 or 50
    near(state(f).power,penalty);near(f.lastHit.power,penalty*2)
    near(state(f).remaining,20);near(f.lastHit.durationSeconds,20)
    near(f.lastHit.wardPower,empowered and 52.5 or 35)
    assert(f.adds==1 and f.rolls==1 and f.lastAdd.caster==f.victim
        and f.lastAdd.ignoreResistances and f.lastAdd.ignoreSpellAbsorption and f.lastAdd.ignoreReflect)
    assert(f.lastAdd.id==(kind=='npc' and def.humanoidPayloadId or def.creaturePayloadId))
    near(f.owner.interface.getSoundPenalty(),0)
    assert(f.rawXp==0 and f.castXp==0 and #f.audioStarts==0)
    f.impact(bolt);f.owner.eventHandlers.RequiemIllusionControlHit(f.lastHit)
    assert(f.adds==1 and f.rolls==1 and #f.commits==1)
    f.step(.25);near(f.rawXp,.025);near(f.owner.interface.getSoundPenalty(),penalty)
    near(f.owner.interface.getActiveStatuses()[1].power,penalty)
    near(f.types.Actor.activeEffects(f.victim):getEffect('sound').magnitude,0)
    assert(#f.audioStarts==1 and f.playing[alias] and not f.cancelled
        and not f.owner.interface.isControlled() and not f.calmed and f.packages==packages
        and f.aiStarts==0 and #f.aiRemoves==0)
    f.step(.25);assert(#f.audioStarts==1);near(f.rawXp,.05)
    local saved=f.owner.engineHandlers.onSave();local xpSave=f.xpReceiver.engineHandlers.onSave()
    make.reload(f);f.xpReceiver.engineHandlers.onLoad(xpSave)
    near(state(f).remaining,saved.sound.remaining);near(f.rawXp,.05)
    assert(f.adds==1 and #f.audioStarts==1)
    f.paused=true;f.step(100);near(f.rawXp,.05);assert(#f.audioStarts==1);f.paused=false
    f.playing[alias]=false;make.reload(f)
    assert(f.adds==1 and #f.audioStarts==1)
    f.step(.25);near(f.rawXp,.075);assert(#f.audioStarts==2)
    f.victim.health.current=99
    f.owner.interface.onHostileHit({successful=true,attacker=f.player,damage={health=0}})
    f.step(.25);near(f.owner.interface.getSoundPenalty(),penalty);near(f.rawXp,.1)
    f.sources:remove(state(f).activeSpellId);f.flush();f.owner.engineHandlers.onUpdate(.1)
    assert(not state(f) and not f.playing[alias] and f.playing['magic sound'])
    near(f.owner.interface.getSoundPenalty(),0);near(f.rawXp,.1)
    f.player:sendEvent('RequiemIllusionEffectTimeXp',{sourceId=saved.sound.sourceId,
        spellId=id,target=f.victim,totalSeconds=1});near(f.rawXp,.1)
    assert(f.xpReceiver.engineHandlers.onSave().latest[f.victim.id..':sound'])
    f.close()
end end
report('PASS: frozen Acoustic power, aimed collision/Ward/absorption/MR once, level999, inert source, original-alias audio, independent AI, current-save/Dispel/XP')

for _,case in ipairs({{resistance=100,reason='resisted'},{absorption=100,reason='absorbed'}})do
    f=fixture({ranged=true});f.victim.effects.resistmagicka=case.resistance
    f.victim.effects.spellabsorption=case.absorption;f.impact(f.launch(false))
    assert(f.result().reason==case.reason and f.adds==0 and f.rawXp==0 and #f.audioStarts==0);f.close()
end
for _,options in ipairs({{kind='player'},{dead=true},{kind='creature',nativeType='undead'},
        {kind='creature',nativeType='daedra'},{kind='creature',recordId='centurion_sphere'}})do
    f=fixture(options);if options.dead then f.victim.dead=true end
    f.cast();assert(not state(f) and f.adds==0 and f.rolls==0 and #f.audioStarts==0);f.close()
end
-- Priority compares resolved complete magnitude, never time left or raw power.
f=fixture();f.victim.effects.resistmagicka=50;f.cast(51);f.step(19)
near(state(f).power,25.5);near(state(f).remaining,1)
f.cast(50,2);assert(f.result().reason=='stronger-active');near(state(f).remaining,1)
f.cast(51,3);f.step(.1);near(state(f).remaining,19.9);near(state(f).power,25.5)
assert(make.count(f)==1 and #f.audioStarts==2)
f.victim.effects.resistmagicka=0;f.victim.effects.weaknesstomagicka=200
f.cast(50,4);f.step(.1);near(state(f).power,150);near(state(f).remaining,19.9)
f.close()
-- Foreign lifetime and audio sources, Courage and Silence survive Sound cleanup.
f=fixture();f.sources.foreign={id='foreign',activeSpellId='foreign',caster=f.player,effects={{durationLeft=60}}}
f.cast();f.step(.1);f.cast(1,2,'requiem_illusion_courage_touch');f.step(.1)
f.cast(1,3,'requiem_illusion_silence_target',5);f.step(.1)
assert(f.owner.interface.isEncouraged() and state(f) and f.owner.engineHandlers.onSave().silence)
f.sources:remove(state(f).activeSpellId);f.flush();f.step(.1)
assert(not state(f) and f.owner.interface.isEncouraged() and f.owner.engineHandlers.onSave().silence)
assert(f.sources.foreign and f.playing['magic sound'] and not f.playing[alias]);f.close()
-- Existing Fear-created Combat retains the ANY Combat crime exemption.
f=fixture();table.remove(f.packages,4)
f.owner.eventHandlers.RequiemIllusionControlHit({attacker=f.player,spellId='requiem_illusion_fear_target',
    sourceId='requiem:illusion:1',power=40,durationSeconds=30,wardPower=35,token=7,wardChecked=true})
f.step(.1);assert(f.owner.interface.isFeared() and f.aiStarts==1)
f.cast(50,2);assert(state(f).crimeEligible==false);f.step(.1)
assert(f.owner.interface.isFeared() and state(f));f.close()
for _,fps in ipairs({30,60,144})do
    f=fixture({ranged=true});f.victim.effects.resistmagicka=50;f.impact(f.launch(false))
    for _=1,21*fps do f.step(1/fps)end
    near(f.rawXp,2);assert(not state(f) and make.count(f)==0 and not f.playing[alias]
        and #f.audioStarts==1 and f.playing['magic sound']);f.close()
end
for _,ending in ipairs({'death','inactive','disabled','queued-fail','queued-refresh-load','audio-fail','invalid-load'})do
    f=fixture()
    if ending=='queued-fail' then f.addFault=true end
    if ending=='audio-fail' then f.audioFault=true end
    f.cast()
    if ending=='death' then f.victim.dead=true
    elseif ending=='inactive' then f.owner.engineHandlers.onInactive()
    elseif ending=='disabled' then balance.illusion.enabled=false
    elseif ending=='queued-refresh-load' then f.cast(100,2);make.reload(f)
    elseif ending=='invalid-load' then
        local saved=f.owner.engineHandlers.onSave();saved.sound.power=-1
        f.playing[alias]=true;f.owner.engineHandlers.onLoad(saved)
    end
    f.step(.1);f.step(.1);balance.illusion.enabled=true
    assert(not state(f) and make.count(f)==0 and not f.playing[alias]
        and f.playing['magic sound'] and #f.xp==0,ending);f.close()
end
-- Audio stop failures retain a cleanup attempt without replaying mechanics.
f=fixture();f.cast();f.step(.1);f.audioStopFault=true
f.owner.engineHandlers.onInactive();f.flush();assert(not state(f) and f.playing[alias])
f.audioStopFault=false;f.step(.1);assert(not f.playing[alias] and make.count(f)==0);f.close()
report('PASS: categories/MR100, decimal strongest refresh, fixed duration under Weakness, independent/foreign sources, 30/60/144FPS expiry, queued/audio failures and orphan load cleanup')

local crimeSource=assert(read('tools/test_illusion_fear_target_crime.lua'):match('^(.-)\nlocal f=fixture%(%);local bolt='))
crimeSource=crimeSource:gsub('requiem_illusion_fear_target','requiem_illusion_sound_target')
crimeSource=crimeSource:gsub("assert%(def.kind=='fear' and def.delivery=='projectile' and not def.breakOnDamage%)",
    "assert(def.kind=='sound' and def.delivery=='projectile')",1)
local crimeFixture=assert(loadstring(crimeSource..'\nreturn fixture'))()
for _,mode in ipairs({'victim-only','witness','concealed','combat'})do
    local c=crimeFixture();audio(c)
    if mode~='victim-only' then local witness=c.addActor('witness');if mode=='concealed' then witness.invisible=true end end
    if mode=='combat' then c.packages={{type='Combat',target=c.player}} end
    c.impact(c.launch('sound-crime'));c.tick(.01)
    assert(c.owner.engineHandlers.onSave().sound and c.aiStarts==0 and not c.calmed)
    c.tick(1.1);assert(#c.crimes==(mode=='witness' and 1 or 0),'Sound crime policy '..mode)
    c.close()
end
report('PASS: actual confirmed Sound/witness/Crimes path, victim-only and concealed exclusions, ANY Combat exemption, no Combat seed or observer suppression')
