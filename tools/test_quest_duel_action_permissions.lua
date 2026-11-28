-- Actual casting/item/throw/aura consumers. The quest session authority is a
-- deterministic boundary here; its storage/token/state owner has separate tests.
local report=print
local function read(path)
    local file=assert(io.open(path));local value=file:read('*a');file:close();return value
end
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local forbidden,violations={},{}
local function actorObject(actor)return actor and (actor.object or actor)end
local duelRules={
    permission=function(actor,action)
        return not forbidden[actorObject(actor)] or action=='attack'
    end,
    reportViolation=function(actor,reason)
        violations[#violations+1]={actor=actorObject(actor),reason=reason}
    end,
}
package.loaded['scripts.Requiem.quest_duel_rules']=duelRules

-- Native Silence remains different from a quest's ban on every magical source.
local actor,other={},{}
local silence=0
package.loaded['openmw.types']={Actor={activeEffects=function()
    return {getEffect=function()return {magnitude=silence}end}
end}}
package.loaded['openmw.interfaces']={}
package.loaded['scripts.Requiem.casting_status_rules']=nil
local status=require('scripts.Requiem.casting_status_rules')
for _,source in ipairs({false,{kind='scroll'},{kind='enchantedItem'},{kind='staff'}})do
    assert(not status.blocksSpell(actor,source or nil))
end
silence=1
assert(status.blocksSpell(actor))
assert(not status.blocksSpell(actor,{kind='scroll'}))
assert(not status.blocksSpell(actor,{kind='enchantedItem'}))
silence=0;forbidden[actor]=true
for _,source in ipairs({false,{kind='scroll'},{kind='enchantedItem'},{kind='staff'}})do
    assert(status.blocksSpell(actor,source or nil))
end
assert(not status.blocksSpell(other) and #violations==0,'Previews must not end the duel')
assert(not status.magicAttempt(actor) and #violations==1 and violations[1].reason=='magic')
assert(status.magicAttempt(other) and #violations==1)
forbidden[actor]=nil
report('PASS duel action rules: all magic sources are forbidden only for participants; Silence item exceptions outside a duel and pure previews remain intact')

-- Actual Quick/Ready preparation and paid scroll owner: attempts are denied
-- before reservation, native fallback, item removal or a dispatch request.
local controllerPrefix=assert(read('tools/test_release_scroll_controller.lua'):match(
    '^(.-)\nlocal releaseDefinitions={}'))
local controller=assert(loadstring(controllerPrefix..[[
return {env=env,Actor=Actor,self=self,I=I,rules=rules,select=select,reset=reset,
    frame=frame,prepared=prepared,begin=begin,
    counters=function()return {removed=removals,dispatched=dispatches,native=native,
        costs=costCalls,pending=#globalEvents}end}
]]))()
local def
for _,candidate in ipairs(controller.rules.definitions())do
    if candidate.castType=='release' and not candidate.armorSpellId
        and candidate.school~='conjuration' and candidate.school~='destruction'
        and candidate.school~='restoration' and candidate.school~='illusion' then def=candidate;break end
end
assert(def)
controller.Actor.activeEffects=function()return {getEffect=function()return {magnitude=0}end}end
controller.select(def,3)
local before=controller.counters();local reports=#violations
forbidden[actorObject(controller.self)]=true
controller.env.beginPress();controller.env.beginReadyPress()
assert(not controller.env.pressKind and not controller.env.readyProfile)
assert(#violations==reports+2)
local after=controller.counters()
assert(after.removed==before.removed and after.dispatched==before.dispatched
    and after.native==before.native and after.costs==before.costs and after.pending==before.pending)
forbidden[actorObject(controller.self)]=nil
controller.select(def,3);controller.begin(false);controller.prepared(false)
assert(controller.env.readyPrepared,'Prepared owner should work normally outside a duel')
forbidden[actorObject(controller.self)]=true
controller.frame(.01)
assert(not controller.env.readyProfile and not controller.env.channelPreparation)
assert(controller.counters().removed==before.removed)
forbidden[actorObject(controller.self)]=nil;controller.reset()
report('PASS duel cast consumers: real Quick/Ready and paid-scroll preparation reject before payment; an already prepared item source is canceled on duel entry')

-- The same local/global throw admission rejects the quest participant; an
-- explicit G press reports the violation and creates no animation/projectile.
local throwPrefix=assert(read('tools/test_offhand_throw_preview.lua'):match(
    '^(.-)\nlocal f,request,right,count'))
local makeThrow=assert(loadstring(throwPrefix..'\nreturn fixture'))()
local throw=makeThrow()
forbidden[throw.actor]=true;reports=#violations
throw.press()
assert(not throw.player.interface.isBusy() and #throw.plays==0 and #throw:previews()==0)
assert(#violations==reports+1 and violations[#violations].reason=='throw')
assert(not require('scripts.Requiem.offhand_throw_rules').canThrow(throw.actor))
forbidden[throw.actor]=nil;throw.releaseInput();throw.press()
assert(throw.player.interface.isBusy())
forbidden[throw.actor]=true;throw.frame()
assert(not throw.player.interface.isBusy() and #throw:previews()==0)
forbidden[throw.actor]=nil
report('PASS duel throw consumers: local/GLOBAL admission shares the quest gate; G reports once, no launch or inventory spend, preexisting windup cancels')

-- Actual sustained stream scheduler, including its explicit staff exception to
-- native Silence. Quest restrictions cancel that exception before emission.
local providerTests=read('tools/test_illusion_silence_providers.lua')
local streamBody=assert(providerTests:match('local function streamFixture%(%)\n(.-)\nend\nfor _,spell'))
local function reloadStatus()
    package.loaded['scripts.Requiem.casting_status_rules']=nil
    return require('scripts.Requiem.casting_status_rules')
end
local makeStream=assert(loadstring('return function()\n'..streamBody..'\nend'))
setfenv(makeStream,setmetatable({balance=require('scripts.Requiem.balance_config'),
    reloadStatus=reloadStatus},{__index=_G}))
makeStream=makeStream()
for _,staff in ipairs({false,true})do
    local stream=makeStream()
    local owner=package.loaded['openmw.self']
    package.loaded['scripts.Requiem.elemental_projectile_aim'].resolveStaff=function()return {},{}end
    local source=staff and {kind='staff',recordId='test-staff',token='paid-staff'} or nil
    forbidden[owner]=true
    assert(not stream.module.start('requiem_icewind',false,source) and stream.sounds==0)
    forbidden[owner]=nil
    assert(stream.module.start('requiem_icewind',false,source))
    stream.module.update(.1,.1)
    local count=#stream.emissions;assert(count>0)
    forbidden[owner]=true;stream.module.update(1,1)
    assert(#stream.emissions==count and stream.stops==1 and stream.resets==1)
    assert(stream.fighting,'Ordinary sustained stream did not restore its Fighting lease')
    forbidden[owner]=nil;stream.module.update(1,1)
    assert(#stream.emissions==count,'Canceled stream resumed automatically after the duel')
end
report('PASS duel maintained streams: ordinary and paid-staff entry/active ticks share the ban; stop before emission, restore owned resources, never resume automatically')

-- The separate racial/perk action cannot bypass the ordinary spell controller.
local abilityBody=assert(read('scripts/Requiem/ability_system.lua'):match(
    '(local function activate%(def%).-)\nlocal function blockNativeCastForSelectedAbility'))
local abilityActor={}
local abilityChunk=assert(loadstring(abilityBody..'\nreturn activate'))
local raceChecks=0
setfenv(abilityChunk,setmetatable({self=abilityActor,cfg={},raceAllowed=function()
    raceChecks=raceChecks+1;return false
end},{__index=_G}))
local activate=abilityChunk()
forbidden[abilityActor]=true;reports=#violations
local allowed,reason=activate({id='test-ability'})
assert(not allowed and reason=='quest-duel' and #violations==reports+1 and raceChecks==0)
forbidden[abilityActor]=nil
allowed,reason=activate({id='test-ability'})
assert(not allowed and reason=='wrong-race' and raceChecks==1)
report('PASS duel ability action: separate activation reports the quest violation before race/perk/cooldown/effect processing; ordinary eligibility resumes outside the duel')
local toggleBody=assert(read('scripts/Requiem/ability_system.lua'):match(
    '(local function setToggleState%(id, active, silent%).-)\nlocal function onFrame'))
local toggleChunk=assert(loadstring(toggleBody..'\nreturn setToggleState'))
local toggles,modifications={},0
setfenv(toggleChunk,setmetatable({self=abilityActor,
    catalog={get=function(id)return {id=id,mode='toggleState'}end},
    raceAllowed=function()return true end,perkAllowed=function()return true end,
    number=function(value,default)return tonumber(value)or default end,
    toggles=toggles,modifyOwnedEffect=function()modifications=modifications+1;return true end,
},{__index=_G}))
local setToggle=toggleChunk()
forbidden[abilityActor]=true;reports=#violations
allowed,reason=setToggle('mystic_dodge',true,true)
assert(not allowed and reason=='quest-duel' and modifications==0 and #violations==reports+1)
assert(setToggle('mystic_dodge',false,true) and modifications==1 and not toggles.mystic_dodge)
assert(#violations==reports+1,'Disabling an ability must remain allowed')
forbidden[abilityActor]=nil
assert(setToggle('mystic_dodge',true,true) and modifications==2 and toggles.mystic_dodge)
report('PASS duel toggle API: direct Mystic Dodge activation is forbidden before mutation; disabling stays allowed and outside-duel activation remains unchanged')

-- Actual aura owner: suppress both equipped and spell cloaks, discard pending
-- drains and keep native elapsed time without stockpiling a post-duel burst.
local auraPrefix=assert(read('tools/test_equipment_cloak_aura.lua'):match(
    '^(.-)\n%-%- Registration includes creatures'))
local auraFixture=assert(loadstring(auraPrefix..[[
return {make=fixture,enemy=enemy,equip=equip,hits=equipmentHits,balance=balance}
]]))()
for _,role in ipairs({'player','npc','biped'})do
    local aura=auraFixture.make(role)
    local target=auraFixture.enemy(aura,'enemy',100)
    auraFixture.equip(aura)
    aura.update(.25)
    local hit=assert(auraFixture.hits(target)[1])
    local spell='requiem_flame_cloak'
    if not auraFixture.balance.destructionCloaks.spells[spell] then
        spell=next(auraFixture.balance.destructionCloaks.spells)
    end
    aura.active:add({id=spell})
    assert(aura.cloak.interface.applied(spell,false))
    local remaining=aura.cloak.engineHandlers.onSave().state.remaining
    local hits=#target.events;local scans=aura.counters.scans
    forbidden[aura.owner]=true;reports=#violations
    assert(not aura.accept(hit),'Queued drain healed during a duel')
    assert(not aura.cloak.interface.applied(spell,false),'New cloak started in a duel')
    aura.update(2)
    assert(#target.events==hits and aura.counters.scans==scans and #violations==reports)
    near(aura.cloak.engineHandlers.onSave().state.remaining,remaining-2)
    forbidden[aura.owner]=nil;aura.update(.25)
    assert(#target.events==hits+2,'Suppressed cloak time escaped as a burst')
    assert(not aura.accept(hit),'Old pre-duel health-transfer receipt replayed')
end
report('PASS duel auras: Player/NPC/biped spell and equipped sources emit no damage/target scans/transfer healing during a duel; native timer advances and no post-duel burst or stale heal occurs')
