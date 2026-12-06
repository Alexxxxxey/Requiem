-- Execute the actual shared Guard owner and actual player perk hooks.
-- OpenMW object/stat/animation boundaries are fixtures; native contact and
-- animation playback still require an in-game check.
local report = print
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.combat.guard
cfg.debugLogging = false
cfg.npcAi.debugLogging = false
cfg.visualFeedback.enabled = false

local function near(actual, expected, label)
    assert(type(actual) == 'number' and math.abs(actual - expected) < 1e-7,
        (label or 'value') .. ': ' .. tostring(actual) .. ' ~= ' .. tostring(expected))
end
local function read(path)
    local file = assert(io.open(path)); local source = file:read('*a'); file:close(); return source
end
local function between(source, first, last)
    local start = assert(source:find(first, 1, true), first)
    return source:sub(start, assert(source:find(last, start + #first, true), last) - 1)
end
local perkSource = read('scripts/Requiem/perk_framework_integration.lua')
local perkCode = between(perkSource, 'local function guardAbsorptionMultiplier(toolKind)',
    'local function shieldWeightMultiplier()')
    .. between(perkSource, 'local function guardFatigueMultiplier()', '-- Explicit-effect API.')
    .. [[
return {
    guardAbsorptionMultiplier = guardAbsorptionMultiplier,
    guardPerfectWindowMultiplier = guardPerfectWindowMultiplier,
    guardPerfectAbsorption = guardPerfectAbsorption,
    guardPerfectFatigueCostMultiplier = guardPerfectFatigueCostMultiplier,
    guardPerfectAttackerFatiguePerIncomingRaw = guardPerfectAttackerFatiguePerIncomingRaw,
    guardContactFatigueRefundFraction = guardContactFatigueRefundFraction,
    guardFatigueMultiplier = guardFatigueMultiplier,
}
]]

local function fixture(kind)
    local f = {held=true, plays={}, events={}, xp={}, skill=0, blockBonus=0, perks={block={}},sparks=0,sounds=0}
    local Player, NPC, Creature = {}, {}, {}
    local Actor = {STANCE={Weapon=1, Spell=2}, EQUIPMENT_SLOT={CarriedRight=1, CarriedLeft=2}}
    local W = {ShortBladeOneHand=0, LongBladeOneHand=1, LongBladeTwoHand=2,
        BluntOneHand=3, BluntTwoClose=4, BluntTwoWide=5, SpearTwoWide=6,
        AxeOneHand=7, AxeTwoHand=8, MarksmanBow=9, MarksmanCrossbow=10, MarksmanThrown=11}
    local vectorMeta = {__sub=function(a, b) return {x=a.x-b.x, y=a.y-b.y, z=a.z-b.z} end}
    local function actor(role, id)
        local a = {id=id, recordId=id, actor=true, kind=role,
            type=role=='player' and Player or role=='npc' and NPC or Creature,
            record={isBiped=role~='animal'}, equipment={}, controls={use=0},
            ATTACK_TYPE={NoAttack=0}, health={current=1000, base=1000, modifier=0},
            fatigue={current=100, base=100, modifier=0},
            position=setmetatable({x=0, y=10, z=0}, vectorMeta)}
        a.object = a
        a.rotation = {inverse=function() return setmetatable({}, {__mul=function(_, v) return v end}) end}
        function a:isValid() return true end
        function a:sendEvent(name, data) f.events[#f.events+1] = {actor=self, name=name, data=data} end
        return a
    end
    local self = actor(kind, 'defender')
    self.position.y = 0
    local attacker = actor('npc', 'attacker')
    Player.objectIsInstance = function(a) return a and a.type==Player end
    Player.isCharGenFinished = function() return true end
    NPC.objectIsInstance = function(a) return a and (a.type==NPC or a.type==Player) end
    NPC.stats = {skills={block=function(a)
        assert(a.type~=Creature, 'Creature read unsupported NPC Block stat')
        return {modified=f.skill}
    end}}
    Creature.objectIsInstance = function(a) return a and a.type==Creature end
    Creature.record = function(a) return a.record end
    Actor.objectIsInstance = function(a) return a and a.actor==true end
    Actor.getEquipment = function(a, slot) return slot and a.equipment[slot] or a.equipment end
    Actor.getStance = function() return Actor.STANCE.Weapon end
    Actor.canMove = function() return true end
    Actor.isOnGround = function() return not f.airborne end
    Actor.isSwimming = function() return false end
    Actor.isDead = function(a) return a.health.current<=0 end
    Actor.stats = {dynamic={health=function(a) return a.health end,
        fatigue=function(a) return a.fatigue end}, attributes={}}
    local Weapon = {TYPE=W, objectIsInstance=function(a) return a and a.kind=='weapon' end,
        record=function(a) return a.record end}
    local Armor = {TYPE={Shield=8}, objectIsInstance=function(a) return a and a.kind=='shield' end,
        record=function(a) return a.record end}
    local I = {UI={getMode=function() return nil end},
        RequiemSprintInput={isGuardPressed=function() return f.held end},
        Combat={ATTACK_SOURCE_TYPES={Melee=1, Ranged=2, Magic=3}},
        AI={isFleeing=function() return false end, getTargets=function() return {attacker} end},
        SkillProgression={SKILL_USE_TYPES={Block_Success=1}, skillUsed=function(skill, data)
            assert(skill=='block'); f.xp[#f.xp+1]=data
        end}}
    local textKey
    I.AnimationController = {addTextKeyHandler=function(_, callback) textKey=callback end,
        playBlendedAnimation=function(name, options) f.plays[#f.plays+1]={name=name, options=options} end}
    local perkChunk = assert(loadstring(perkCode))
    setfenv(perkChunk, setmetatable({cfg=balance.perks, balance=balance, active=f.perks,
        number=function(value, fallback) return tonumber(value) or fallback end,
        getBaseSkill=function(skill) assert(skill=='block'); return f.skill end}, {__index=_G}))
    f.actualPerks = perkChunk()
    if kind=='player' then I.RequiemPerks=f.actualPerks end
    package.loaded['openmw.self'] = self
    package.loaded['openmw.camera'] = {MODE={ThirdPerson=2},getMode=function()return 2 end,
        getYaw=function()return 0 end,getExtraYaw=function()return 0 end}
    package.loaded['openmw.types'] = {Actor=Actor, Player=Player, NPC=NPC, Creature=Creature,
        Weapon=Weapon, Armor=Armor}
    package.loaded['openmw.interfaces'] = I
    package.loaded['openmw.core'] = {isWorldPaused=function() return false end,
        sound={playSoundFile3d=function()f.sounds=f.sounds+1 end}}
    package.loaded['openmw.nearby'] = {actors={}}
    package.loaded['openmw.input'] = {getBooleanActionValue=function() return f.held end}
    package.loaded['openmw.animation'] = {BONE_GROUP={LeftArm=1, RightArm=2, Torso=3, LowerBody=4},
        PRIORITY={Block=1}, BLEND_MASK={LeftArm=1, RightArm=2, Torso=4},
        hasGroup=function() return true end, hasAnimation=function() return true end,
        hasBone=function()return true end,addVfx=function()f.sparks=f.sparks+1 end}
    package.loaded['scripts.Requiem.debug_log'] = {enabled=function() return false end, print=function() end}
    package.loaded['scripts.Requiem.native_knockout'] = {isActive=function() return false end}
    package.loaded['scripts.Requiem.derived_attributes'] = {}
    package.loaded['scripts.Requiem.pure_bonuses'] = {get=function() return {} end,
        effectMagnitude=function(_, effect) assert(effect=='block'); return f.blockBonus end}
    package.loaded['scripts.Requiem.ward_actor_rules'] = nil
    package.loaded['scripts.Requiem.guard'] = nil
    package.loaded['scripts.Requiem.gameplay_input'] = nil
    package.loaded['scripts.Requiem.chargen_progress'] = nil
    f.guard = require('scripts.Requiem.guard')
    f.textKey = textKey
    f.api, f.self, f.attacker, f.I = f.guard.interface, self, attacker, I
    f.fatigue, f.W, f.actor = self.fatigue, W, actor
    function f.weapon(id, weaponType, weight)
        return {id=id, kind='weapon', record={type=weaponType, weight=weight or 12, health=100}}
    end
    function f.shield(id)
        return {id=id, kind='shield', record={type=8, weight=10, health=100}}
    end
    function f.attack(health, fatigue)
        return {successful=true, sourceType=1, attacker=attacker,
            damage={health=health or 100, fatigue=fatigue or 0}}
    end
    function f.ready(ordinary)
        assert(f.api.raiseGuard() and f.api.getState()=='RAISING')
        textKey(f.plays[#f.plays].name, 'stop')
        assert(f.api.isReady() and f.api.getPerfectWindowRemaining()>0)
        if ordinary then f.guard.engineHandlers.onUpdate(.2) end
        assert(f.api.isReady())
        assert((f.api.getPerfectWindowRemaining()==0)==(ordinary==true))
    end
    return f
end

-- A crouch change during a lift must not change its READY event owner.
-- On release, the same held pose can return directly to either low stance.
for _, startSneaking in ipairs({true, false}) do
    local f = fixture('player')
    f.self.controls.sneak = startSneaking
    local lift = startSneaking and 'requiemguardunarmedcrouch' or 'requiemguardunarmed'
    assert(f.api.raiseGuard() and f.plays[#f.plays].name == lift)
    f.self.controls.sneak = not startSneaking
    f.guard.engineHandlers.onUpdate(.01)
    f.textKey(lift, 'stop')
    assert(f.api.isReady())
    f.api.lowerGuard()
    local lower = startSneaking and 'requiemguardunarmedlower' or 'requiemguardunarmedcrouchlower'
    assert(f.plays[#f.plays].name == lower)
end

do
    local f = fixture('player')
    f.self.controls.sneak = true
    f.airborne = true
    assert(f.api.raiseGuard() and f.plays[#f.plays].name == 'requiemguardunarmed')
    f.airborne = false
    f.api.lowerGuard()
    assert(f.plays[#f.plays].name == 'requiemguardunarmedcrouchlower')
end

for _, gait in ipairs({'walkforwardhh', 'runrighthh', 'turnlefthh', 'requiemjogbackhh',
                      'requiemgroundrunbacklefthh', 'requiemsprintforwarddresshh'}) do
    local f = fixture('player')
    local current = gait
    package.loaded['openmw.animation'].getActiveGroup = function(_, lane)
        return lane == 4 and current or 'requiemguardunarmedstride'
    end
    f.ready(false)
    assert(f.plays[1].name == 'requiemguardunarmedstride')
    current = 'idlehh'
    f.api.lowerGuard()
    assert(f.plays[#f.plays].name == 'requiemguardunarmedlower')
end

near(cfg.absorption.handtohand.base, 1)
near(cfg.absorption.handtohand.cap, 1)

-- Shared receiver symmetry, including mixed Health/Fatigue packets. READY
-- outside Perfect fully blocks an eligible fist even at a low fatigue ratio.
for _,defender in ipairs({'player', 'npc', 'creature'}) do
    for _,attacker in ipairs({'player', 'npc', 'creature'}) do
        for _,ordinary in ipairs({true, false}) do
            local f = fixture(defender)
            f.ready(ordinary)
            local attack = f.attack(20, 10)
            attack.attacker = f.actor(attacker, 'other-attacker')
            f.fatigue.current = 20
            local result = assert(f.api.applyToAttack(attack), defender..' / '..attacker)
            assert(result.outcome==(ordinary and 'BLOCK' or 'PERFECT') and not result.guardBreak)
            near(result.absorption, 1); near(attack.damage.health, 0); near(attack.damage.fatigue, 0)
            near(result.defenderFatigueCost, ordinary and 13 or 9.75)
            near(f.fatigue.current, 20-result.defenderFatigueCost)
            near(result.durabilityLoss, 0)
            assert(#f.events==1 and f.events[1].actor==attack.attacker)
            assert(#f.xp==(defender=='player' and 1 or 0))
            local paid, eventCount = f.fatigue.current, #f.events
            assert(f.api.applyToAttack(attack)==result, 'same packet lost its original result')
            near(f.fatigue.current, paid); assert(#f.events==eventCount, 'same packet paid twice')
        end
    end
end

-- Existing player perk code: absorption upgrades target weapon/shield only;
-- cost/refund and Masterful remain useful to hands without a 75% downgrade.
for _,ordinary in ipairs({true, false}) do
    local f = fixture('player')
    f.skill=100
    f.perks.block={improvedBlocking=true, strongGrip=true, experiencedBlocking=true, masterfulParry=true}
    f.blockBonus=50
    near(f.actualPerks.guardAbsorptionMultiplier('handtohand'), 1)
    f.ready(ordinary); f.fatigue.current=100
    local attack=f.attack()
    local result=assert(f.api.applyToAttack(attack))
    near(result.absorption, 1); near(attack.damage.health, 0)
    near(result.defenderFatigueCost, ordinary and 19.125 or 14.025)
    near(f.fatigue.current, 100-result.defenderFatigueCost)
end

-- No timing, perk or actor role may turn hands into an armed/projectile guard.
for _,defender in ipairs({'player', 'npc', 'creature'}) do
    for _,ordinary in ipairs({true, false}) do
        for _,reason in ipairs({'armed', 'ranged', 'magic', 'animal', 'behind', 'side', 'failed', 'zero'}) do
            local f=fixture(defender)
            f.perks.block.masterfulParry=true
            f.ready(ordinary); f.fatigue.current=100
            local attack=f.attack()
            if reason=='armed' then attack.weapon=f.weapon('enemy-sword', f.W.LongBladeOneHand)
            elseif reason=='ranged' then attack.sourceType=2
            elseif reason=='magic' then attack.sourceType=3
            elseif reason=='animal' then attack.attacker=f.actor('animal', 'rat')
            elseif reason=='behind' then attack.attacker.position.y=-10
            elseif reason=='side' then attack.attacker.position.x=10; attack.attacker.position.y=1
            elseif reason=='failed' then attack.successful=false
            elseif reason=='zero' then attack.damage.health=0 end
            local health, fatigue=attack.damage.health, attack.damage.fatigue
            assert(f.api.applyToAttack(attack)==nil, defender..' hands accepted '..reason)
            near(attack.damage.health, health); near(attack.damage.fatigue, fatigue)
            near(f.fatigue.current, 100); assert(#f.events==0 and #f.xp==0)
        end
    end
end

-- Full blocking still needs payment. Insufficient Perfect falls through to
-- the same ordinary overload/GuardBreak owner, leaving damage and recovery.
for _,kind in ipairs({'player', 'npc', 'creature'}) do
    for _,ordinary in ipairs({true, false}) do
        local f=fixture(kind)
        f.ready(ordinary); f.fatigue.current=10
        local attack=f.attack()
        local result=assert(f.api.applyToAttack(attack))
        assert(result.outcome=='BLOCK' and result.guardBreak)
        near(result.absorption, .35+.65*10/34)
        near(attack.damage.health, 100*(1-result.absorption))
        near(result.defenderFatigueCost, 10); near(f.fatigue.current, 0)
        assert(f.api.getState()=='IDLE' and not f.api.raiseGuard())
        f.fatigue.current=100
        f.guard.engineHandlers.onUpdate(.74)
        assert(not f.api.raiseGuard(), 'GuardBreak recovery ended early')
        f.guard.engineHandlers.onUpdate(.02)
        assert(f.api.getState()=='RAISING' or f.api.raiseGuard(), 'GuardBreak recovery never ended')
    end
end

-- Unrelated ordinary/Perfect weapon and shield absorption stays unchanged.
for _,tool in ipairs({'weapon', 'shield'}) do
    for _,ordinary in ipairs({true, false}) do
        local f=fixture('player')
        if tool=='weapon' then f.self.equipment[1]=f.weapon('sword', f.W.LongBladeOneHand)
        else f.self.equipment[2]=f.shield('shield') end
        f.ready(ordinary); f.fatigue.current=100
        local attack=f.attack()
        attack.weapon=f.weapon('enemy-sword', f.W.LongBladeOneHand)
        local result=assert(f.api.applyToAttack(attack))
        near(result.absorption, ordinary and (tool=='weapon' and .15 or .35) or .75)
        assert(not result.guardBreak)
    end
end
-- Contact sound/recoil remain; sparks are deferred for every tool. Holding
-- until exhaustion lowers the stance without inventing an impact.
cfg.visualFeedback.enabled=true
for _,tool in ipairs({'handtohand','weapon','shield'})do
    for _,ordinary in ipairs({true,false})do
        local f=fixture('player')
        if tool=='weapon' then f.self.equipment[1]=f.weapon('sword',f.W.LongBladeOneHand)
        elseif tool=='shield' then f.self.equipment[2]=f.shield('shield')end
        f.ready(ordinary);f.fatigue.current=100
        assert(f.api.applyToAttack(f.attack()))
        assert(f.sparks==0,tool..' contact sparks')
        assert(f.sounds==1,tool..' contact sound lost')
    end
    local f=fixture('player')
    if tool=='weapon' then f.self.equipment[1]=f.weapon('sword',f.W.LongBladeOneHand)
    elseif tool=='shield' then f.self.equipment[2]=f.shield('shield')end
    f.ready(true);f.fatigue.current=.01
    local plays=#f.plays
    f.guard.engineHandlers.onUpdate(1)
    assert(f.api.getState()=='IDLE' and f.fatigue.current==0)
    assert(f.sparks==0,tool..' hold exhaustion faked sparks')
    for i=plays+1,#f.plays do
        assert(f.plays[i].name:match('^requiemguard.*lower$'),tool..' hold exhaustion faked a hit reaction')
    end
    f=fixture('player')
    if tool=='weapon' then f.self.equipment[1]=f.weapon('sword',f.W.LongBladeOneHand)
    elseif tool=='shield' then f.self.equipment[2]=f.shield('shield')end
    f.ready(true);f.fatigue.current=5
    local result=assert(f.api.applyToAttack(f.attack()))
    assert(result.guardBreak and f.sparks==0,tool..' real breaking contact feedback lost')
end
cfg.visualFeedback.enabled=false
report('PASS full unarmed Guard: actual Player/NPC/biped owner/perks, ordinary/Perfect full absorption, strict sources and resource/GuardBreak/weapon/shield controls; all tools have sound without sparks, hold exhaustion never fakes contact or shield hit reaction. Native presentation remains untested.')
