-- Bipolar's paid-contact adapter into the real asynchronous Illusion owner.
-- Payment/source integration is covered by the shared melee transaction model;
-- only its exact weapon-authentication boundary is replaced here.
local report=print
local function read(path)local file=assert(io.open(path));local text=file:read('*a');file:close();return text end
local source=read('tools/test_illusion_control_actor.lua')
local fixture=assert(loadstring(assert(source:match('^(.-)\nlocal f=fixture%(%)'))..'\nreturn fixture'))()
local profile=assert(require('scripts.Requiem.unique_melee_enchantments').byKey.bipolar)
assert(profile.trigger=='on_strike' and profile.cost==10 and profile.charge==1000 and #profile.effects==0)
assert(profile.mentalSequence.power==30 and profile.mentalSequence.fearDurationSeconds==15
    and profile.mentalSequence.courageDurationSeconds==15)
local balance=require('scripts.Requiem.balance_config')
local fear,courage='requiem_illusion_fear_touch','requiem_illusion_courage_touch'
local fearDef,courageDef=balance.illusion.controls[fear],balance.illusion.controls[courage]
local oldBows=package.loaded['scripts.Requiem.bow_enchantments']
local sourceBoundary={}
package.loaded['scripts.Requiem.bow_enchantments']=sourceBoundary
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function setup(options)
    local f=fixture(options)
    f.interfaces.Combat.ATTACK_SOURCE_TYPES.Melee='melee'
    f.weapon={id='bipolar-instance',recordId=profile.recordId,isValid=function()return true end}
    local rec={id=profile.recordId,enchant=profile.enchantmentId}
    local logical={id=profile.enchantmentId,cost=profile.cost,charge=profile.charge,effects={}}
    f.authCalls=0
    sourceBoundary.meleeSource=function(weapon)
        f.authCalls=f.authCalls+1
        if weapon==f.weapon and not f.rejectSource then return rec,logical,f.sourceProfile or profile end
    end
    f.attack={attacker=f.player,weapon=f.weapon,successful=true,sourceType='melee',
        requiemMeleeEnchantment=true,power=100000,durationSeconds=900}
    f.contact=function(id,attack)return f.owner.interface.onWeaponContact(attack or f.attack,id or 'contact:1')end
    return f
end
local function count(f)
    local n=0;for _,entry in pairs(f.sources)do
        if type(entry)=='table' and entry.activeSpellId then n=n+1 end
    end;return n
end
local function noSpellSideEffects(f)
    assert(#f.xp==0,'weapon mental effects trained the Illusion school')
    for _,event in ipairs(f.globals)do
        assert(event.event~='RequiemIllusionControlWardCheck','weapon mental effect requested Ward/Mirror')
        assert(event.event~='RequiemIllusionCrimeConfirmed','weapon mental effect added a spell crime')
    end
end
local function reload(f)
    local saved=f.owner.engineHandlers.onSave()
    local adds,xp=f.adds,#f.xp
    f.owner=dofile('scripts/Requiem/illusion_control_actor.lua')
    f.interfaces.RequiemIllusionControl=f.owner.interface
    f.owner.engineHandlers.onLoad(saved)
    assert(f.adds==adds and #f.xp==xp,'current load replayed native effects or XP')
    return saved
end
local function foreignSources(f)
    f.sources.foreignFear={id=fearDef.humanoidPayloadId,activeSpellId='foreignFear',caster=f.player,
        effects={{durationLeft=200}},fear=1000}
    f.sources.foreignRally={id=courageDef.humanoidPayloadId,activeSpellId='foreignRally',caster=f.player,
        effects={{durationLeft=200}},fear=-50}
    f.victim.flee.modifier=950
end
-- Fear and Courage are queued on this victim in order, with fixed weapon
-- parameters. Only Fear rolls absorption and applies aggregate MR once.
for _,kind in ipairs({'npc','creature'})do
    local f=setup({kind=kind})
    f.victim.effects.resistmagicka=50;f.victim.effects.spellabsorption=50
    f.victim.effects.reflect=100
    assert(f.contact('ordered') and f.authCalls==1)
    assert(f.adds==2 and f.rolls==1 and #f.queue==2)
    assert(f.queue[1].add.id==(kind=='npc' and fearDef.humanoidPayloadId or fearDef.creaturePayloadId))
    assert(f.queue[2].add.id==(kind=='npc' and courageDef.humanoidPayloadId or courageDef.creaturePayloadId))
    for _,entry in ipairs(f.queue)do
        assert(entry.add.ignoreResistances and entry.add.ignoreSpellAbsorption and entry.add.ignoreReflect)
    end
    local pending=f.owner.engineHandlers.onSave()
    assert(pending.state.sourceId=='requiem:weapon-mental:player:ordered:fear'
        and pending.courage.sourceId=='requiem:weapon-mental:player:ordered:courage')
    near(pending.state.power,15);near(pending.state.remaining,15)
    near(pending.courage.durationSeconds,15)
    assert(pending.state.fromWeapon and pending.courage.fromWeapon and pending.state.crimeEligible==false)
    assert(f.owner.interface.isFeared() and not f.owner.interface.isEncouraged(),
        'queued Courage cured Fear before native confirmation')
    f.owner.engineHandlers.onUpdate(.1)
    assert(f.owner.interface.isFeared() and not f.owner.interface.isEncouraged())
    f.contact('ordered');assert(f.adds==2 and f.rolls==1,'duplicate contact replayed its sequence')
    f.step(.1)
    assert(f.owner.interface.isEncouraged() and not f.owner.interface.isFeared() and count(f)==1)
    assert(f.victim.flee.modifier==-2000 and f.player.flee.modifier==0,
        'both fixed effects must belong to the struck victim')
    local adds,rolls=f.adds,f.rolls
    f.cast(100000,'later-fear',true,fear)
    assert(f.result().reason=='courage-protected' and f.adds==adds and f.rolls==rolls)
    f.step(2);noSpellSideEffects(f);f.close()
end
-- The beneficial second stage is independent of Fear's level/MR/absorption
-- result; it receives neither hostile defenses nor a second random roll.
for _,mode in ipairs({'high-level','resistance','absorption'})do
    local f=setup()
    if mode=='high-level' then f.victim.level.current=31
    elseif mode=='resistance' then f.victim.effects.resistmagicka=100
    else f.victim.effects.spellabsorption=100 end
    f.contact(mode)
    assert(f.adds==1 and f.lastAdd.id==courageDef.humanoidPayloadId)
    assert(f.rolls==(mode=='absorption' and 1 or 0))
    assert(not f.owner.engineHandlers.onSave().state)
    local expectedMagicka=mode=='absorption'
        and math.min(100,80+profile.cost*balance.spellAbsorptionReturn.magickaPerCost) or 80
    near(f.victim.magicka.current,expectedMagicka);near(f.player.magicka.current,80)
    f.contact(mode)
    assert(f.adds==1 and f.rolls==(mode=='absorption' and 1 or 0))
    near(f.victim.magicka.current,expectedMagicka)
    f.step(.1);assert(f.owner.interface.isEncouraged() and not f.owner.interface.isFeared())
    near(f.victim.magicka.current,expectedMagicka)
    if mode=='absorption' then
        -- Spending one point exposes a replay even when the initial credit was
        -- capped. Neither loading nor duplicate Fear/Courage may restore it.
        f.victim.magicka.current=expectedMagicka-1
        reload(f);f.contact(mode);f.step(.1)
        near(f.victim.magicka.current,expectedMagicka-1)
        assert(f.adds==1 and f.rolls==1)
    end
    noSpellSideEffects(f);f.close()
end
-- Both queued and confirmed current-save states preserve their exact source,
-- lifetime and weapon provenance, without replaying the contact on load.
for _,confirmed in ipairs({false,true})do
    local f=setup();f.contact('saved')
    if confirmed then f.step(2)end
    local before=f.owner.engineHandlers.onSave()
    local saved=reload(f)
    assert(saved.courage.fromWeapon and saved.courage.remaining==before.courage.remaining)
    if not confirmed then assert(saved.state.fromWeapon and saved.state.power==30)end
    local adds,rolls=f.adds,f.rolls
    f.contact('saved');assert(f.adds==adds and f.rolls==rolls)
    f.step(.1);assert(f.owner.interface.isEncouraged() and not f.owner.interface.isFeared())
    noSpellSideEffects(f)
    f.step(16);assert(not f.owner.interface.isEncouraged() and count(f)==0)
    noSpellSideEffects(f);f.close()
end
-- Courage preserves stronger non-Fear control, and never weakens a longer
-- existing Courage. Neither case may consume or clear the foreign owner.
for _,spell in ipairs({'requiem_illusion_calm_touch','requiem_illusion_frenzy_target'})do
    local f=setup();f.cast(100,'strong-control',true,spell);f.step(.1)
    local owner=f.owner.engineHandlers.onSave().state
    local native,adds=owner.activeSpellId,f.adds
    f.contact('weaker-fear');assert(f.adds==adds+1)
    f.step(.1)
    assert(f.owner.engineHandlers.onSave().state.activeSpellId==native and f.sources[native])
    assert(f.owner.interface.isEncouraged() and f.owner.interface.isControlled());f.close()
end
-- Replacing an older queued control uses the existing cleanup queue. That
-- asynchronous retirement must still submit Fear before its paired Rally,
-- including a current save taken while both weapon stages are deferred.
for _,spell in ipairs({'requiem_illusion_calm_touch',fear,'requiem_illusion_frenzy_target'})do
    for _,phase in ipairs({'active','queued','queued-load'})do
        local f=setup();f.cast(10,'old-control',true,spell)
        if phase=='active' then f.step(.1)end
        local submitted={}
        local add=f.sources.add
        f.sources.add=function(self,params)
            submitted[#submitted+1]=params.id
            return add(self,params)
        end
        f.contact('replacement-'..phase)
        local pending=f.owner.engineHandlers.onSave()
        assert(pending.state and pending.state.kind=='fear' and pending.state.fromWeapon
            and pending.courage and pending.courage.fromWeapon)
        if phase=='queued-load' then
            assert(pending.state.deferredAdd and pending.courage.deferredAdd)
            reload(f)
        end
        f.step(.1);f.step(.1);f.step(.1)
        assert(#submitted==2 and submitted[1]==fearDef.humanoidPayloadId
            and submitted[2]==courageDef.humanoidPayloadId,
            spell..' '..phase..' reordered or lost the immediate Fear/Courage sequence')
        assert(f.owner.interface.isEncouraged() and not f.owner.interface.isControlled() and count(f)==1)
        for _,event in ipairs(f.events)do
            if event.event=='RequiemIllusionEffectTimeXp' then
                assert(not event.data.sourceId:match('^requiem:weapon%-mental:'),
                    'replaced weapon sequence emitted spell XP')
            end
        end
        f.close()
    end
end
do
    local f=setup();f.cast(1,'long-courage',true,courage,60);f.step(.1)
    local native=f.owner.engineHandlers.onSave().courage.activeSpellId
    local adds,rolls=f.adds,f.rolls
    f.contact('protected')
    assert(f.adds==adds and f.rolls==rolls and f.sources[native])
    assert(f.owner.engineHandlers.onSave().courage.durationSeconds==60);f.close()
end
-- Failed/missing Rally cannot cure Fear. A queued orphan add is retired using
-- exact ownership; equal-payload foreign native sources remain untouched.
for _,mode in ipairs({'add-failure','missing-native'})do
    local f=setup();foreignSources(f)
    if mode=='add-failure' then
        local add=f.sources.add
        f.sources.add=function(self,params)
            f.addFault=params.id==courageDef.humanoidPayloadId
            local ok,err=pcall(add,self,params);f.addFault=false
            if not ok then error(err)end
        end
    end
    f.contact(mode)
    if mode=='missing-native' then
        local queue={}
        for _,entry in ipairs(f.queue)do
            if not entry.add or entry.add.id~=courageDef.humanoidPayloadId then queue[#queue+1]=entry end
        end
        f.queue=queue
    end
    f.step(.6);f.step(.1)
    assert(f.owner.interface.isFeared() and not f.owner.interface.isEncouraged())
    assert(f.sources.foreignFear and f.sources.foreignRally and count(f)==3)
    assert(f.victim.flee.modifier==1950,'Rally failure changed a foreign native modifier')
    noSpellSideEffects(f);f.close()
end
do
    local f=setup();foreignSources(f);f.contact('foreign-safety');f.step(.1)
    assert(f.sources.foreignFear and f.sources.foreignRally and f.victim.flee.modifier==-1050)
    f.step(16)
    assert(f.sources.foreignFear and f.sources.foreignRally and count(f)==2 and f.victim.flee.modifier==950)
    noSpellSideEffects(f);f.close()
end
-- The adapter reauthenticates exact paid melee contacts and still delegates
-- native living-target eligibility to the existing Illusion owner.
for _,mode in ipairs({'failed','unpaid','ranged','foreign','no-sequence','no-contact','invalid-attacker'})do
    local f=setup();local id='invalid'
    if mode=='failed' then f.attack.successful=false
    elseif mode=='unpaid' then f.attack.requiemMeleeEnchantment=false
    elseif mode=='ranged' then f.attack.sourceType='ranged'
    elseif mode=='foreign' then f.rejectSource=true
    elseif mode=='no-sequence' then f.sourceProfile={}
    elseif mode=='no-contact' then id=''
    else f.player.isValid=function()return false end end
    assert(f.owner.interface.onWeaponContact(f.attack,id)==false)
    assert(f.adds==0 and f.rolls==0);noSpellSideEffects(f);f.close()
end
do
    local f=setup({kind='creature',nativeType='undead'});f.victim.effects.spellabsorption=100
    f.contact('undead');assert(f.adds==0 and f.rolls==0);noSpellSideEffects(f);f.close()
end
package.loaded['scripts.Requiem.bow_enchantments']=oldBows
report('PASS: Bipolar actual Illusion owner queues victim Fear then Courage; fixed30/15s, one defense/no Ward, native confirmation/immunity, zero spell XP/crime, current-save dedup, stronger controls and exact foreign/failure cleanup')
