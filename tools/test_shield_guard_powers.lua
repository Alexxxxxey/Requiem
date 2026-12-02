-- Actual Guard state machine, fixed held healing and authenticated block contacts.
local report=print
local balance=require('scripts.Requiem.balance_config')
balance.combat.guard.debugLogging=false
balance.combat.guard.npcAi.debugLogging=false
balance.combat.guard.visualFeedback.enabled=false
balance.blockingWards=balance.blockingWards or {enabled=true,profiles={}}
balance.blockingWards.profiles.guardFixtureShield={sourceType='shield',recordId='fixture_shield',enchantmentId='fixture_en',ward={}}
balance.blockingWards.profiles.guardFixtureRing={sourceType='ring',recordId='fixture_ring',enchantmentId='fixture_en',ward={}}
local function fixture(kind)
    local f={paused=false,held=false,menu=nil,movable=true,dead=false,chargen=true,
        stance=1,knockout=false,fleeing=false,missingAnimation=false,plays={},biped=kind=='creature'}
    local Actor={STANCE={Weapon=1,Spell=2},EQUIPMENT_SLOT={CarriedRight=1,CarriedLeft=2}}
    local Player,NPC,Creature={},{},{}
    local W={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,BluntOneHand=3,
        BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
        MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11}
    local Weapon={TYPE=W,objectIsInstance=function(o)return o and o.kind=='weapon'end,record=function(o)return o.record end}
    local Armor={TYPE={Shield=8},objectIsInstance=function(o)return o and o.kind=='shield'end,record=function(o)return o.record end}
    local fatigue={current=100,base=100,modifier=0}
    local health={current=100,base=1000,modifier=100}
    local events={}
    local self={id='actor',kind=kind,recordId=kind,type=kind=='npc' and NPC or kind=='creature' and Creature or Player,
        equipment={},ATTACK_TYPE={NoAttack=0},controls={use=0},isValid=function()return true end}
    self.object=self
    self.cell={isInSameSpace=function(_,o)return o.sameSpace~=false end}
    self.position=setmetatable({x=0,y=0,z=0},{__sub=function(a,b)return{x=a.x-b.x,y=a.y-b.y,z=a.z-b.z}end})
    self.rotation={inverse=function()return setmetatable({},{__mul=function(_,v)return v end})end}
    function self:sendEvent()end
    function Actor.getEquipment(_,slot) return slot and self.equipment[slot] or self.equipment end
    function Actor.objectIsInstance(o)return o==self or (o and o.kind=='actor') end
    function Actor.getStance()return f.stance end
    function Actor.canMove()return f.movable end
    function Actor.isDead(o)return o==self and f.dead or (o and o.dead==true) end
    Actor.stats={dynamic={fatigue=function()return fatigue end,health=function(o)return o==self and health or o.health end},attributes={}}
    function Player.isCharGenFinished()return f.chargen end
    function Player.objectIsInstance(o)return o==self and kind=='player' end
    function NPC.objectIsInstance(o)return o==self and kind~='creature' end
    NPC.stats={skills={block=function()assert(kind~='creature','Creature read unsupported NPC Block stat');return {modified=0}end}}
    function Creature.objectIsInstance(o)return o==self and kind=='creature' end
    function Creature.record(o)return {id=o.recordId,isBiped=f.biped,canUseWeapons=true}end
    local I={UI={getMode=function()return f.menu end},
        RequiemSprintInput={isGuardPressed=function()return f.held end},
        Combat={ATTACK_SOURCE_TYPES={Melee=1,Ranged=2,Magic=3,Unspecified=4}},
        AI={isFleeing=function()return f.fleeing end}}
    local textKey
    I.AnimationController={addTextKeyHandler=function(_,fn)textKey=fn end,
        playBlendedAnimation=function(name,options)f.plays[#f.plays+1]={name=name,options=options}end}
    local enchantments={fixture_en={type=3}}
    for _,profile in pairs(balance.blockingItems.profiles)do enchantments[profile.enchantmentId]={type=3}end
    package.loaded['openmw.core']={isWorldPaused=function()return f.paused end,
        magic={ENCHANTMENT_TYPE={ConstantEffect=3},enchantments={records=enchantments}}}
    package.loaded['openmw.self']=self
    package.loaded['openmw.camera']={MODE={ThirdPerson=2},getMode=function()return 2 end,
        getYaw=function()return 0 end,getExtraYaw=function()return 0 end}
    package.loaded['openmw.types']={Actor=Actor,Player=Player,NPC=NPC,Creature=Creature,Weapon=Weapon,Armor=Armor}
    package.loaded['openmw.interfaces']=I
    package.loaded['openmw.nearby']={actors={}}
    package.loaded['openmw.input']={getBooleanActionValue=function()return f.held end}
    package.loaded['openmw.animation']={BONE_GROUP={LeftArm=1,RightArm=2,Torso=3},PRIORITY={Block=1},
        BLEND_MASK={LeftArm=1,RightArm=2,Torso=4},hasGroup=function()return not f.missingAnimation end,hasAnimation=function()return true end}
    package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
    package.loaded['scripts.Requiem.native_knockout']={isActive=function()return f.knockout end,
        virtualCurrent=function()return fatigue.current end,
        setVirtualCurrent=function(value)fatigue.current=value;return true end}
    package.loaded['scripts.Requiem.derived_attributes']={}
    package.loaded['scripts.Requiem.pure_bonuses']={get=function()return f.bonuses or {healthRegenerationPercent=-100}end}
    f.upgradeOrigins={};f.upgradeLookups=0
    package.loaded['scripts.Requiem.smithing_upgrade_cache']={originalRecordId=function(item)
        f.upgradeLookups=f.upgradeLookups+1
        if f.failOrigin then error('fixture origin unavailable')end
        return f.upgradeOrigins[item.recordId] or item.recordId
    end}
    package.loaded['scripts.Requiem.guard']=nil
    package.loaded['scripts.Requiem.gameplay_input']=nil
    package.loaded['scripts.Requiem.chargen_progress']=nil
    package.loaded['scripts.Requiem.ward_actor_rules']=nil
    local guard=require('scripts.Requiem.guard')
    f.guard=guard;f.api=guard.interface;f.self=self;f.fatigue=fatigue;f.health=health;f.events=events;f.Actor=Actor;f.I=I;f.W=W
    f.attacker={id='enemy',kind='actor',position={x=0,y=10,z=0},health={current=100,base=100}}
    function f.attacker:isValid()return self.valid~=false end
    function f.attacker:sendEvent(name,data)events[#events+1]={name=name,data=data};if f.onEvent then f.onEvent(name,data) end end
    I.AI.getTargets=function()return {f.attacker}end
    function f.weapon(id,weaponType)
        return {id=id,kind='weapon',record={type=weaponType,health=100,weight=10}}
    end
    function f.shield(id,enchant) return {id=id,recordId=id,count=1,kind='shield',parentContainer=self,
        isValid=function(o)return o.valid~=false end,record={type=8,health=100,weight=10,enchant=enchant}} end
    function f.advance(dt)
        if kind=='npc' and f.api.isReady() then
            guard.eventHandlers[require('scripts.Requiem.guard_common').threatEvent]({attacker=f.attacker,sourceType=1,maxDistance=100})
        end
        guard.engineHandlers.onUpdate(dt)
    end
    function f.streamEvents()local a={} for _,e in ipairs(events)do if e.name=='RequiemElementalStreamHit' then a[#a+1]=e.data end end return a end
    function f.attack(damage,sourceType) return {successful=true,sourceType=sourceType or 1,attacker=f.attacker,weapon=f.weapon('enemy-sword',W.LongBladeOneHand),damage={health=damage or 10,fatigue=0}} end
    function f.ready()
        f.held=true
        assert(f.api.raiseGuard())
        assert(f.api.getState()=='RAISING' and not f.api.isWardReady())
        local group=f.plays[#f.plays].name
        textKey('wrong-group','stop');assert(f.api.getState()=='RAISING')
        textKey(group,'stop');assert(f.api.isReady())
        return group
    end
    return f
end
local function close(actual,expected,label)
    assert(math.abs(actual-expected)<0.000001,(label or 'value')..': '..tostring(actual)..' ~= '..tostring(expected))
end
local function equipped(kind,profile)
    local f=fixture(kind)
    local p=balance.blockingItems.profiles[profile]
    f.self.equipment[1]=f.weapon('sword',f.W.LongBladeOneHand)
    f.self.equipment[2]=f.shield(p.recordId,p.enchantmentId)
    return f
end
local function tempered(f,profile,origin)
    local p=balance.blockingItems.profiles[profile]
    local item=f.shield('Generated:tempered:'..profile,p.enchantmentId)
    f.self.equipment[2]=item
    if origin~=false then f.upgradeOrigins[item.recordId]=origin or p.recordId end
    return item
end
for _,kind in ipairs({'player','npc','creature'})do
    local f=equipped(kind,'eleidon')
    f.ready();f.advance(0.1)
    assert(f.upgradeLookups==0,'direct original source read smithing cache')
    f=equipped(kind,'eleidon');tempered(f,'eleidon');f.ready();f.advance(0.2)
    close(f.health.current,101,kind..' registered tempered Eleidon')
    assert(f.upgradeLookups>0,'tempered source did not resolve registered original')
    f=equipped(kind,'bloodFeast');tempered(f,'bloodFeast');f.ready()
    assert(f.api.applyToAttack(f.attack()))
    local hit=assert(f.streamEvents()[1],kind..' registered tempered Blood Feast')
    assert(f.api.acceptHealthTransfer({victim=f.attacker,hitId=hit.hitId,spellId=hit.spellId,amount=5}),
        'tempered exact source rejected its authenticated receipt')
end
-- The authored museum shield is another explicit source of the same fixed
-- power. Its registered temper origin is allowed; borrowed private ENCH is not.
local eleidon=balance.blockingItems.profiles.eleidon
assert(eleidon.recordIds[1]==eleidon.recordId
    and eleidon.recordIds[2]=='towershield_eleidon_unique_x')
for _,kind in ipairs({'player','npc','creature'})do
    for _,generated in ipairs({false,true})do
        local f=equipped(kind,'eleidon')
        if generated then tempered(f,'eleidon',eleidon.recordIds[2])
        else f.self.equipment[2].recordId=eleidon.recordIds[2] end
        f.ready();f.advance(0.2);close(f.health.current,101,kind..' museum Eleidon fixed heal')
        if not generated then assert(f.upgradeLookups==0,'direct museum source read smithing ledger')end
        local attack=f.api.applyToAttack(f.attack())
        assert(attack and not attack.guardBreak,'museum power displaced ordinary physical block')
        local before=f.health.current
        f.self.equipment[2]=nil;f.advance(0.2)
        close(f.health.current,before,'museum unequip kept healing')
        f.self.equipment[2]=f.shield(eleidon.recordIds[2],eleidon.enchantmentId)
        f.api.lowerGuard();f.ready();f.advance(0.2)
        close(f.health.current,before+1,'museum replacement did not use live instance')
        local saved=f.guard.engineHandlers.onSave()
        f.guard.engineHandlers.onLoad(saved);before=f.health.current;f.advance(0.2)
        close(f.health.current,before,'current load restored active museum Guard')
    end
end
for _,mutate in ipairs({
    function(f)f.self.equipment[2].record.enchant='fixture_en'end,
    function(f)f.self.equipment[2].recordId='towershield_eleidon_unique_x_forged'end,
    function(f)f.self.equipment[2].parentContainer=f.attacker end,
    function(f)f.self.equipment[2].record.type=7 end,
})do
    local f=equipped('player','eleidon');f.self.equipment[2].recordId=eleidon.recordIds[2]
    f.ready();mutate(f);f.advance(0.2);close(f.health.current,100,'invalid museum healer accepted')
end
for _,origin in ipairs({false,'wrong_original'})do
    local f=equipped('player','eleidon');tempered(f,'eleidon',origin);f.ready();f.advance(0.2)
    close(f.health.current,100,'unregistered/wrong-origin tempered healer')
    f=equipped('player','bloodFeast');tempered(f,'bloodFeast',origin);f.ready();f.api.applyToAttack(f.attack())
    assert(#f.streamEvents()==0,'unregistered/wrong-origin tempered contact')
end
for _,profile in ipairs({'eleidon','bloodFeast'})do
    local f=equipped('player',profile);local item=tempered(f,profile)
    item.record.enchant='fixture_en';f.ready();f.advance(0.2)
    f.api.applyToAttack(f.attack())
    close(f.health.current,100,'registered variant with wrong private enchantment')
    assert(#f.streamEvents()==0,'wrong private enchantment triggered contact')
end
-- One fixed rate for Player, NPC and native biped creatures; changing maximum
-- Health or equipping a regeneration penalty cannot scale this source.
for _,kind in ipairs({'player','npc','creature'}) do
    local f=equipped(kind,'eleidon')
    f.held=true;f.advance(0.1);close(f.health.current,100,'raising cannot heal')
    if f.api.getState()=='RAISING' then f.api.lowerGuard()end
    f.ready();f.advance(0.1);close(f.health.current,100.5,kind..' held heal')
    f.health.base=20000;f.health.modifier=4000
    for _=1,10 do f.advance(0.1)end
    close(f.health.current,105.5,kind..' fixed 5/s')
    f.health.current=23999;f.advance(0.5);close(f.health.current,24000,'maximum clamp')
    f.health.current=24001;f.advance(0.1);close(f.health.current,24001,'overmaximum preserved')
    f.health.current=0;f.advance(0.1);close(f.health.current,0,'no revival')
    f.health.current=100
    f.api.lowerGuard();f.advance(0.1);close(f.health.current,100,'lowered cannot heal')
end
for _,change in ipairs({{'held',false},{'paused',true},{'menu','Inventory'},
    {'movable',false},{'dead',true},{'chargen',false},{'stance',2},{'knockout',true}})do
    local f=equipped('player','eleidon');f.ready();f[change[1]]=change[2]
    f.advance(0.1);close(f.health.current,100,change[1]..' heals')
end
for _,mutate in ipairs({
    function(f)f.fatigue.current=0 end,
    function(f)f.fatigue.current=0.00001 end,
    function(f)f.self.equipment[2]=f.shield('unrelated','requiem_shield_eleidon_en')end,
    function(f)f.self.equipment[2].record.enchant='fixture_en'end,
    function(f)f.self.equipment[2].record.type=7 end,
    function(f)f.self.equipment[2].parentContainer=f.attacker end,
    function(f)f.self.equipment[2].count=0 end,
    function(f)f.self.equipment[2].valid=false end,
    function(f)f.self.equipment[1]=f.weapon('greatsword',f.W.LongBladeTwoHand)end,
})do
    local f=equipped('player','eleidon');f.ready();mutate(f)
    f.advance(0.1);close(f.health.current,100,'invalid healing source')
end
-- Goblin's smaller fixed healing uses the exact same live Guard owner as
-- Eleidon; neither maximum Health nor its regeneration penalty scales it.
for _,kind in ipairs({'player','npc','creature'})do
    local f=equipped(kind,'goblin');f.ready();f.advance(0.1)
    close(f.health.current,100.1,kind..' Goblin held 1/s')
    assert(f.upgradeLookups==0,'direct Goblin source read smithing cache')
    f.health.base=20000;f.health.modifier=4000
    for _=1,10 do f.advance(0.1)end
    close(f.health.current,101.1,kind..' Goblin fixed rate')
    f.health.current=23999.9;f.advance(0.5);close(f.health.current,24000,'Goblin maximum clamp')
    f.health.current=24001;f.advance(0.1);close(f.health.current,24001,'Goblin overmaximum preserved')
    f.health.current=0;f.advance(0.1);close(f.health.current,0,'Goblin no revival')
    f.health.current=100;f.api.lowerGuard();f.advance(0.1)
    close(f.health.current,100,'Goblin lowered cannot heal')
end
-- Compare identical Guard holds against an ordinary shield of the same weight:
-- Darksun adds exactly its configured 5FP/s AFTER existing costs/compensation,
-- rather than replacing the cost, altering natural regeneration or scaling.
local function heldPowerPair(kind,profile,ready)
    local ordinary=equipped(kind,profile)
    local f=equipped(kind,profile)
    ordinary.self.equipment[2].recordId='ordinary_fixture'
    if ready~=false then f.ready();ordinary.ready()end
    return f,ordinary
end
for _,kind in ipairs({'player','npc','creature'})do
    local f,ordinary=heldPowerPair(kind,'darksun')
    f.fatigue.current=50;ordinary.fatigue.current=50
    f.advance(0.1);ordinary.advance(0.1)
    close(f.fatigue.current-ordinary.fatigue.current,0.5,kind..' Darksun fixed 5/s')
    assert(f.upgradeLookups==0,'direct Darksun source read smithing cache')
    close(f.health.current,ordinary.health.current,'Darksun cannot heal Health')
    f.fatigue.base=20000;ordinary.fatigue.base=20000
    f.fatigue.current=2000;ordinary.fatigue.current=2000
    for _=1,10 do f.advance(0.1);ordinary.advance(0.1)end
    close(f.fatigue.current-ordinary.fatigue.current,5,kind..' Darksun does not scale with maximum')
    f.bonuses={fatigueRegenerationPercent=1000};ordinary.bonuses=f.bonuses
    f.fatigue.current=2000;ordinary.fatigue.current=2000
    f.advance(0.1);ordinary.advance(0.1)
    close(f.fatigue.current-ordinary.fatigue.current,0.5,kind..' Darksun does not scale with regeneration')
    f.bonuses=nil;ordinary.bonuses=nil
    f.fatigue.base=100;f.fatigue.modifier=20;f.fatigue.current=119.999
    f.advance(0.1);close(f.fatigue.current,120,kind..' Darksun maximum clamp')
    f.fatigue.current=121;ordinary.fatigue.base=100;ordinary.fatigue.modifier=20;ordinary.fatigue.current=121
    f.advance(0.1);ordinary.advance(0.1)
    close(f.fatigue.current,ordinary.fatigue.current,kind..' Darksun overmaximum stays subject to normal cost')
    for _,current in ipairs({0,-10,0.00001})do
        f=equipped(kind,'darksun');f.ready();f.fatigue.current=current;f.advance(0.1)
        assert(not f.api.isReady(),'Darksun revived a depleted Guard')
        assert(f.fatigue.current<=0,'Darksun restored depleted/negative Fatigue')
    end
    f,ordinary=heldPowerPair(kind,'darksun',false)
    f.held=true;ordinary.held=true
    assert(f.api.raiseGuard() and ordinary.api.raiseGuard())
    f.advance(0.1);ordinary.advance(0.1)
    close(f.fatigue.current,ordinary.fatigue.current,kind..' Darksun raising cannot restore')
    f,ordinary=heldPowerPair(kind,'darksun')
    f.api.lowerGuard();ordinary.api.lowerGuard()
    f.advance(0.1);ordinary.advance(0.1)
    close(f.fatigue.current,ordinary.fatigue.current,kind..' Darksun lowered cannot restore')
    f,ordinary=heldPowerPair(kind,'darksun')
    tempered(f,'darksun');f.api.lowerGuard();f.ready()
    f.fatigue.current=50;ordinary.fatigue.current=50
    f.advance(0.1);ordinary.advance(0.1)
    close(f.fatigue.current-ordinary.fatigue.current,0.5,kind..' registered tempered Darksun')
    assert(f.upgradeLookups>0,'tempered Darksun source did not authenticate registered origin')
    f=equipped(kind,'darksun');f.self.equipment[2].recordId='ordinary_shield'
    f.failOrigin=true;f.ready();f.advance(0.1)
    assert(f.upgradeLookups==0,kind..' ordinary shield copied Smithing origins during held Guard')
end
for _,profile in ipairs({'goblin','darksun'})do
    for _,change in ipairs({{'held',false},{'paused',true},{'menu','Inventory'},
        {'movable',false},{'dead',true},{'chargen',false},{'stance',2},{'knockout',true}})do
        local f,ordinary=heldPowerPair('player',profile)
        f[change[1]]=change[2];ordinary[change[1]]=change[2]
        f.advance(0.1);ordinary.advance(0.1)
        close(f.health.current,ordinary.health.current,profile..' invalid state Health '..change[1])
        close(f.fatigue.current,ordinary.fatigue.current,profile..' invalid state Fatigue '..change[1])
    end
    for _,kind in ipairs({'npc','creature'})do
        for _,change in ipairs({{'paused',true},{'movable',false},{'dead',true},{'stance',2},{'knockout',true}})do
            local f,ordinary=heldPowerPair(kind,profile)
            f[change[1]]=change[2];ordinary[change[1]]=change[2]
            f.advance(0.1);ordinary.advance(0.1)
            close(f.health.current,ordinary.health.current,kind..' '..profile..' invalid state Health '..change[1])
            close(f.fatigue.current,ordinary.fatigue.current,kind..' '..profile..' invalid state Fatigue '..change[1])
        end
    end
    local creature,ordinaryCreature=heldPowerPair('creature',profile)
    creature.biped=false;ordinaryCreature.biped=false
    creature.advance(0.1);ordinaryCreature.advance(0.1)
    close(creature.health.current,ordinaryCreature.health.current,profile..' no nonbiped healing')
    close(creature.fatigue.current,ordinaryCreature.fatigue.current,profile..' no nonbiped Fatigue restoration')
    for _,mutate in ipairs({
        function(f)f.health.current=0 end,
        function(f)f.fatigue.current=0 end,
        function(f)f.self.equipment[2].recordId='foreign_copied_enchant'end,
        function(f)f.self.equipment[2].recordId='Generated:foreign_copied_enchant';f.failOrigin=true end,
        function(f)f.self.equipment[2].record.enchant='fixture_en'end,
        function(f)f.self.equipment[2].record.type=7 end,
        function(f)f.self.equipment[2].parentContainer=f.attacker end,
        function(f)f.self.equipment[2].count=0 end,
        function(f)f.self.equipment[2].valid=false end,
        function(f)f.self.equipment[1]=f.weapon('greatsword',f.W.LongBladeTwoHand)end,
    })do
        local f,ordinary=heldPowerPair('player',profile)
        mutate(f);mutate(ordinary);f.advance(0.1);ordinary.advance(0.1)
        close(f.health.current,ordinary.health.current,profile..' invalid source Health')
        close(f.fatigue.current,ordinary.fatigue.current,profile..' invalid source Fatigue')
    end
end
-- Real paid normal/perfect melee contacts dispatch exactly one shared victim
-- payload, without dealing magical damage or crediting Health inside Guard.
for _,kind in ipairs({'player','npc','creature'})do
    for _,perfect in ipairs({false,true})do
        local f=equipped(kind,'bloodFeast');f.ready()
        if not perfect then f.advance(0.4)end
        local attack=f.attack()
        local outcome=assert(f.api.applyToAttack(attack))
        assert(outcome.outcome==(perfect and 'PERFECT' or 'BLOCK'))
        assert(not outcome.guardBreak and outcome.defenderFatigueCost>0)
        local hits=f.streamEvents();assert(#hits==1)
        local hit=hits[1]
        assert(hit.spellId==balance.blockingItems.profiles.bloodFeast.hitSpellId
            and hit.attacker==f.self and hit.damage==5 and hit.resourceDamage==0
            and hit.absorptionMagicka==0 and hit.hitPos==f.attacker.position)
        close(f.health.current,100,'Guard itself healed health')
        assert(f.api.applyToAttack(attack)==outcome and #f.streamEvents()==1,'repeat contact')
        local receipt={hitId=hit.hitId,spellId=hit.spellId,victim=f.attacker,amount=5}
        assert(f.api.acceptHealthTransfer(receipt) and not f.api.acceptHealthTransfer(receipt),'claim replay')
    end
end
for _,mutate in ipairs({
    function(f,a)a.successful=false end,
    function(f,a)a.damage.health=0 end,
    function(f,a)a.sourceType=2 end,
    function(f,a)a.sourceType=3 end,
    function(f,a)a.sourceType=4 end,
    function(f)f.attacker.position.y=-10 end,
    function(f)f.attacker.sameSpace=false end,
    function(f)f.attacker.dead=true end,
    function(f)f.fatigue.current=0.001 end,
    function(f)f.held=false end,
    function(f)f.paused=true end,
    function(f)f.menu='Inventory' end,
    function(f)f.self.equipment[2].record.enchant='fixture_en'end,
    function(f)f.self.equipment[1]=f.weapon('greatsword',f.W.LongBladeTwoHand)end,
})do
    local f=equipped('player','bloodFeast');f.ready();f.advance(0.4)
    local attack=f.attack();mutate(f,attack);f.api.applyToAttack(attack)
    assert(#f.streamEvents()==0,'non qualifying contact emitted')
end
local function pending()
    local f=equipped('player','bloodFeast');f.ready();f.api.applyToAttack(f.attack())
    local hit=assert(f.streamEvents()[1])
    return f,{hitId=hit.hitId,spellId=hit.spellId,victim=f.attacker,amount=5}
end
for _,mutate in ipairs({
    function(f,r)r.hitId=r.hitId..'forged'end,
    function(f,r)r.spellId='wrong'end,
    function(f,r)r.victim=f.self end,
    function(f,r)r.amount=0 end,
    function(f,r)r.amount=math.huge end,
    function(f,r)r.amount=0/0 end,
    function(f,r)r.reflected=true end,
    function(f)f.dead=true end,
    function(f)f.health.current=0 end,
    function(f)f.attacker.sameSpace=false end,
    function(f)f.attacker.valid=false end,
    function(f)f.self.equipment[2]=f.shield('replacement','requiem_shield_bloodfeast_en')end,
    function(f)f.self.equipment[2]=f.shield('blood_feast_shield','requiem_shield_bloodfeast_en')end,
    function(f)f.guard.engineHandlers.onLoad()end,
    function(f)f.guard.engineHandlers.onInactive()end,
    function(f)f.advance(balance.blockingItems.receiptTtl+0.1)end,
})do
    local f,r=pending();mutate(f,r);assert(not f.api.acceptHealthTransfer(r),'invalid transfer claim')
end
local f,r=pending();f.api.lowerGuard();f.attacker.dead=true;r.amount=7.5
assert(f.api.acceptHealthTransfer(r),'resolved Weakness/lethal credit after lowering lost')
f,r=pending();local source=f.self.equipment[2]
f.self.equipment[2]=nil;f.advance(0.01);f.self.equipment[2]=source
assert(not f.api.acceptHealthTransfer(r),'reequipping revived a retired source receipt')
f,r=pending();f.dead=true;f.advance(0.01);f.dead=false
assert(not f.api.acceptHealthTransfer(r),'reviving revived a retired Health receipt')
f,r=pending();f.attacker.sameSpace=false;f.advance(0.01);f.attacker.sameSpace=true
assert(not f.api.acceptHealthTransfer(r),'returning from another space revived a retired receipt')
f=equipped('player','bloodFeast');f.ready();f.advance(0.4)
f.I.RequiemPerks={guardContactFatigueRefundFraction=function()return 1 end}
local refunded=f.api.applyToAttack(f.attack())
assert(refunded.fatigueRefund>0 and refunded.defenderFatigueCost<0.000001 and #f.streamEvents()==1,
    'actual paid contact lost when its separate perk refunded Fatigue')
-- Sending cannot race ahead of the claim registration.
f=equipped('player','bloodFeast');f.ready();local synchronous=false
f.onEvent=function(name,data)
    if name=='RequiemElementalStreamHit' then
        synchronous=f.api.acceptHealthTransfer({victim=f.attacker,hitId=data.hitId,spellId=data.spellId,amount=2.5})
    end
end
f.api.applyToAttack(f.attack());assert(synchronous)
-- Pending receipts remain bounded, and consumed/expired entries cannot grant a
-- second credit even while the same item remains equipped.
f=equipped('player','bloodFeast');f.ready();local first,last
for index=1,balance.blockingItems.recentReceiptLimit+1 do
    f.fatigue.current=100
    f.api.applyToAttack(f.attack(1))
    local hit=f.streamEvents()[index];assert(hit)
    local r={victim=f.attacker,hitId=hit.hitId,spellId=hit.spellId,amount=1}
    first=first or r;last=r
end
assert(not f.api.acceptHealthTransfer(first) and f.api.acceptHealthTransfer(last),'unbounded receipts')
local old,r=pending()
local saved=old.guard.engineHandlers.onSave()
local reloaded=equipped('player','bloodFeast')
reloaded.guard.engineHandlers.onLoad(saved)
assert(not reloaded.api.acceptHealthTransfer(r),'reload restored an in-flight credit')
reloaded.ready();reloaded.api.applyToAttack(reloaded.attack())
local newHit=assert(reloaded.streamEvents()[1])
assert(newHit.hitId~=r.hitId,'current-save reload reused a victim-deduplicated hit ID')
local newSaved=reloaded.guard.engineHandlers.onSave()
assert(newSaved.blockingItemSequence==saved.blockingItemSequence+1)
-- Invalid payloads cannot roll the local counter back or poison its next ID.
for _,value in ipairs({-1,0.5,math.huge,'invalid'})do
    reloaded.guard.engineHandlers.onLoad({blockingItemSequence=value})
    assert(reloaded.guard.engineHandlers.onSave().blockingItemSequence==newSaved.blockingItemSequence)
end
reloaded.guard.engineHandlers.onLoad({blockingItemSequence=0/0})
assert(reloaded.guard.engineHandlers.onSave().blockingItemSequence==newSaved.blockingItemSequence)
report('actual Guard Eleidon/Goblin flat held healing and Darksun fixed Fatigue after costs, Player/NPC/biped gates/caps; contacts, exact receipts, expiry and replay checks passed')
