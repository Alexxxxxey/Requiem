-- Actual PLAYER AttackTempo consumer with the real central config and handling
-- helper. Engine text-key playback/controls are modeled; native visuals remain
-- a gameplay check.
local report = print
local balance = require('scripts.Requiem.balance_config')
local handling = require('scripts.Requiem.melee_handling_rules')
local tempo = balance.combat.attackTempo
local cases = {
    { 'dagger1H', 1.30, 'shortBlade1H', 0 },
    { 'tanto1H', 1.25, 'shortBlade1H', 0 },
    { 'shortsword1H', 1.15, 'shortBlade1H', 0 },
    { 'wakizashi1H', 1.20, 'shortBlade1H', 0 },
    { 'straightSword1H', 1.00, 'longBlade1H', 1 },
    { 'broadsword1H', .95, 'longBlade1H', 1 },
    { 'sabre1H', 1.05, 'longBlade1H', 1 },
    { 'katana1H', 1.10, 'longBlade1H', 1 },
    { 'club1H', .90, 'blunt1H', 3 },
    { 'mace1H', .80, 'blunt1H', 3 },
    { 'axe1H', .90, 'axe1H', 7 },
    { 'claymore2H', .75, 'longBlade2H', 2 },
    { 'daiKatana2H', .80, 'longBlade2H', 2 },
    { 'axe2H', .70, 'axe2H', 8 },
    { 'warhammer2H', .60, 'warhammer2H', 4 },
    { 'staff2H', .85, 'staff2H', 5 },
    { 'spear2H', .85, 'spear2H', 6 },
    { 'halberd2H', .80, 'spear2H', 6 },
    { 'longSpear2H', .80, 'spear2H', 6 },
}
local function near(a, b, label)
    assert(type(a) == 'number' and math.abs(a - b) < 1e-8,
        (label or '') .. ': ' .. tostring(a) .. ' ~= ' .. tostring(b))
end
local function item(case, suffix, nativeSpeed)
    local descriptor = assert(handling.get(case[1]))
    return {
        recordId = case[1] .. ':' .. (suffix or 'iron'), weapon = true,
        record = { type = case[4], speed = nativeSpeed or descriptor.nativeSpeed },
        stats = { handlingProfile = case[1], handlingSpeedRating = descriptor.speedRating,
            handlingTempoProfile = descriptor.tempoProfile, handlingNativeSpeed = descriptor.nativeSpeed,
            speedProfile = case[3] },
    }
end
local function expected(case, multiplier)
    local base = assert(tempo.profiles[case[3]])
    local factor = base.speedRating / case[2] / (multiplier or 1)
    return {
        normalWindup = base.normalWindupSeconds * factor,
        powerWindup = base.powerWindupSeconds * factor,
        normalStrike = base.normalStrikeSeconds * factor,
        normalRecovery = base.normalRecoverySeconds * factor,
        powerStrike = base.powerStrikeSeconds * factor,
        powerRecovery = base.powerRecoverySeconds * factor,
    }
end
local function controller(equipped, bonuses)
    bonuses = bonuses or {}
    local f = { equipped = equipped, held = false, paused = false, hooks = {}, perkCalls = {}, statsReads = 0,
        textKeys = {}, animationEnded = {} }
    local actor = { ATTACK_TYPE = { NoAttack = 0, Any = 1 },
        controls = { use = 0, run = false, movement = 0, sideMovement = 0 } }
    f.actor = actor
    local Actor = { EQUIPMENT_SLOT = { CarriedRight = 1 },
        getEquipment = function(value, slot)
            assert(value == actor and slot == 1); return f.equipped
        end,
        canMove = function() return true end, isSwimming = function() return f.swimming == true end,
        STANCE = {Weapon=1}, getStance = function() return 1 end,
        isOnGround = function() return not f.airborne end,
        activeEffects = function() return {getEffect=function(_,id)
            assert(id=='levitate');return {magnitude=f.levitating and 1 or 0}
        end} end,
        stats = { dynamic = { fatigue = function() return { current = 100 } end } },
    }
    local Weapon = { TYPE = { ShortBladeOneHand = 0, LongBladeOneHand = 1, LongBladeTwoHand = 2,
        BluntOneHand = 3, BluntTwoClose = 4, BluntTwoWide = 5, SpearTwoWide = 6,
        AxeOneHand = 7, AxeTwoHand = 8, MarksmanBow = 9, MarksmanCrossbow = 10 },
        objectIsInstance = function(value) return value and value.weapon == true end,
        record = function(value) return assert(value.record) end }
    local keyTimes = { ['chop start'] = 0, ['chop max attack'] = 1, ['chop hit'] = 1.25,
        ['chop follow start'] = 1.25, ['chop follow stop'] = 1.85 }
    f.keyTimes = keyTimes
    local interfaces = {
        AnimationController = {
            addPlayBlendedAnimationHandler = function(h) f.hooks[#f.hooks + 1] = h end,
            addTextKeyHandler = function(group, h) assert(group == ''); f.textKeys[#f.textKeys + 1] = h end,
            addAnimationEndedHandler = function(h) f.animationEnded[#f.animationEnded + 1] = h end,
        },
        RequiemPerks = {
            weaponAttackSpeedMultiplier = function(subtype)
                f.perkCalls[#f.perkCalls + 1] = subtype or false
                return bonuses.perk or 1
            end,
            canSprintPowerAttack = function() return bonuses.charge == true end,
        },
        RequiemMovement = { isWeaponTransferActive=function() return f.transferring end, isDodging = function() return f.dodging end, isSprinting = function() return bonuses.sprint == true end },
        RequiemAttackStamina = { canAffordPowerAttack = function() return bonuses.stamina ~= false end },
    }
    local modules = {
        ['openmw.camera'] = {MODE={FirstPerson=1}, getMode=function()return f.firstPerson and 1 or 2 end},
        ['scripts.Requiem.attack_animation_keys'] = require('scripts.Requiem.attack_animation_keys'),
        ['openmw.animation'] = { hasAnimation=function()return true end, isPlaying=function() return true end, cancel=function(_,g) f.cancelled=g end, getTextKeyTime = function(value, key)
            f.markerReads=(f.markerReads or 0)+1;assert(value == actor); return assert(keyTimes[key:match(': (.*)$')], key)
        end },
        ['openmw.core'] = { isWorldPaused = function() return f.paused end },
        ['openmw.interfaces'] = interfaces,
        ['openmw.input'] = { getBooleanActionValue = function(action) assert(action == 'Use'); return f.held end },
        ['openmw.self'] = actor, ['openmw.types'] = { Actor = Actor, Weapon = Weapon,
            NPC={record=function()return actor end, isWerewolf=function()return f.werewolf or false end} },
        ['scripts.Requiem.balance_config'] = balance,
        ['scripts.Requiem.melee_handling_rules'] = handling,
        ['scripts.Requiem.physical_attack_gate'] = require('scripts.Requiem.physical_attack_gate'),
        ['scripts.Requiem.swim_melee'] = require('scripts.Requiem.swim_melee'),
        ['scripts.Requiem.bow_enchantments'] = { ownsPhysicalContact = function() return false end },
        ['scripts.Requiem.pure_bonuses'] = { get = function(value)
            assert(value == actor)
            return { attackSpeedPercent = bonuses.haste or 0, attackSlowMultiplier = bonuses.slow or 1 }
        end, effectMagnitude = function(value, key)
            assert(value == actor and key == 'shortBladeAttackSpeed')
            return bonuses.shortBladeHaste or 0
        end },
        ['scripts.Requiem.equipment_stats'] = { getWeaponStats = function(value)
            f.statsReads = f.statsReads + 1
            return value.stats
        end },
        ['scripts.Requiem.weapon_specializations'] = { forWeaponType = function(t)
            return { id = t == 0 and 'shortblade_1h' or 'type:' .. t }
        end },
        ['scripts.Requiem.debug_log'] = { print = function() end, enabled = function() return false end },
    }
    local chunk = assert(loadfile('scripts/Requiem/attack_tempo.lua'))
    setfenv(chunk, setmetatable({ require = function(name) return assert(modules[name], name) end }, { __index = _G }))
    f.consumer = chunk()
    f.modules = modules
    f.api = f.consumer.interface
    assert(f.consumer.interfaceName == 'RequiemAttackTempo' and #f.hooks == 1)
    assert(next(f.consumer.engineHandlers.onSave())==nil and not f.consumer.eventHandlers,
        'handling introduced a second owner or saved timing state')
    function f:update(dt) self.consumer.engineHandlers.onUpdate(dt) end
    function f:frame() self.consumer.engineHandlers.onFrame(0) end
    function f:press(dt)
        self.held = true; self.actor.controls.use = 1; self:update(dt)
    end
    function f:normal(dt)
        self:press(dt); self.held = false; self.actor.controls.use = 0; self:update(0)
        assert(self.api.getCurrentMeleeMode() == 'NORMAL')
    end
    function f:power(dt)
        self:press(dt)
        assert(self.actor.controls.use == 0 and self.api.getCurrentMeleeMode() == 'POWER')
        self:update(0)
    end
    function f:play(first, last, extra)
        local options = { startKey = first, stopKey = last, speed = 1.7 }
        for key, value in pairs(extra or {}) do options[key] = value end
        self.hooks[1]('weapononehand', options)
        return options
    end
    function f:reset() self.actor.controls.use = 0; self.held = false; self.consumer.engineHandlers.onLoad() end
    return f
end

local configured = 0
do
    local bonuses = {}
    local f = controller(item(cases[5]), bonuses)
    f:press(.01)
    f:frame()
    assert(f.api.getPowerMovementLockState(true) == nil)
    assert(f.statsReads == 1 and #f.perkCalls == 1, 'held swing repeated equipment/haste work')
    f:play('start', 'stop')
    assert(f.statsReads == 1 and #f.perkCalls == 1, 'unrelated pose resolved an attack phase')
    bonuses.haste = 30
    f.equipped = item(cases[1])
    near(f.api.getPowerMovementLockState().thresholdSeconds, expected(cases[1], 1.3).powerWindup)
    f:update(.01)
    assert(f.statsReads == 3 and #f.perkCalls == 3 and f.perkCalls[3] == 'shortblade_1h',
        'timing must see weapon and effect changes on the next query')
end
for _ in pairs(balance.combat.meleeHandling.profiles) do configured = configured + 1 end
assert(configured == 19 and #cases == 19)
for _, case in ipairs(cases) do
    local configuredProfile = assert(handling.get(case[1]))
    near(configuredProfile.speedRating, case[2], case[1] .. ' approved rating')
    assert(configuredProfile.tempoProfile == case[3])
    -- Existing material, enchantment and normalized native speed differences do
    -- not multiply the PLAYER's explicit phase targets a second time.
    for _, material in ipairs({ { 'iron', .2 }, { 'daedric', 4 }, { 'enchanted', 1.9 } }) do
        for _, bonuses in ipairs({ {}, { haste = 10 }, { haste = 10, perk = 1.2, slow = .75 },
            { haste = 20, shortBladeHaste = 10, perk = 1.2, slow = .75 } }) do
            local haste = (bonuses.haste or 0) + (case[4] == 0 and (bonuses.shortBladeHaste or 0) or 0)
            local multiplier = (bonuses.perk or 1) * (1 + haste / 100) * (bonuses.slow or 1)
            local e = expected(case, multiplier)
            local f = controller(item(case, material[1], material[2]), bonuses)
            near(f.api.getCurrentNormalWindupSeconds(), e.normalWindup, case[1] .. ' Normal windup')
            near(f.api.getCurrentPowerThresholdSeconds(), e.powerWindup, case[1] .. ' Power windup')
            near(f:play('chop start', 'chop max attack').speed, 1 / e.powerWindup, case[1] .. ' visual windup')
            f:normal((e.normalWindup + e.powerWindup) / 2)
            near(f:play('chop max attack', 'chop hit', { startPoint = .25 }).speed,
                .25 * .75 / e.normalStrike, case[1] .. ' Normal strike')
            near(f:play('chop follow start', 'chop follow stop').speed,
                .6 / e.normalRecovery, case[1] .. ' Normal recovery')
            near(f.api.getPowerMovementLockState().postReleaseRemainingSeconds, 0)
            f:reset()
            f:power(e.powerWindup + 1e-6)
            near(f:play('chop max attack', 'chop hit').speed, .25 / e.powerStrike, case[1] .. ' Power strike')
            near(f.api.getPowerMovementLockState().postReleaseRemainingSeconds,
                e.powerStrike + e.powerRecovery, case[1] .. ' mechanical Power recovery')
            near(f:play('chop follow start', 'chop follow stop').speed,
                tempo.powerRecoveryNativeVisualPlaybackSpeed, case[1] .. ' native Power follow')
            assert(f.api.isPowerMovementLocked())
        end
    end
end
report('PASS: real AttackTempo derives all six phases for 19 managed subtypes; material/enchantment/native speed invariance, +10%, perk and slow composition once, native Power visual follow preserved')

-- Replay the real tempo handler across two complete normal attacks.
do
    local f=controller(item(cases[7]))
    local e=expected(cases[7])
    local function normalSwing()
        f:play('chop start','chop max attack')
        f:normal((e.normalWindup+e.powerWindup)/2)
        f:play('chop max attack','chop hit')
        f:play('chop follow start','chop follow stop')
    end
    normalSwing()
    local coldReads=f.markerReads
    normalSwing()
    assert(coldReads>0 and f.markerReads==coldReads)
    f.consumer.engineHandlers.onLoad()
    normalSwing()
    assert(f.markerReads==2*coldReads,'reload kept stale attack keys')
    report(('PASS two native tempo cycles: %d cold marker lookups, 0 on repeat'):format(coldReads))
end

-- Source-specific haste stays with the released attack subtype through a swap.
for _, pair in ipairs({ {cases[1], cases[7], 1.1}, {cases[7], cases[1], 1} }) do
    local f=controller(item(pair[1]), {shortBladeHaste=10})
    local e=expected(pair[1], pair[3])
    f:normal((e.normalWindup + e.powerWindup) / 2)
    f.equipped=item(pair[2])
    near(f:play('chop max attack','chop hit').speed,.25/e.normalStrike)
    near(f:play('chop follow start','chop follow stop').speed,.6/e.normalRecovery)
end
report('PASS: Short Blade-only haste covers all six phases and preserves released source through weapon swaps')

-- Managed names which coincide with legacy families cannot change external
-- records. All nine families, explicit coarse metadata and unarmed keep their
-- existing cadence; unknown construction metadata falls back normally.
local legacy = { [0] = 'shortBlade1H', [1] = 'longBlade1H', [2] = 'longBlade2H',
    [3] = 'blunt1H', [4] = 'warhammer2H', [5] = 'staff2H', [6] = 'spear2H', [7] = 'axe1H', [8] = 'axe2H' }
for weaponType, family in pairs(legacy) do
    for _, unknown in ipairs({ false, 'unsupported-external-subtype' }) do
        local external = { weapon = true, record = { type = weaponType, speed = .37 },
            stats = { handlingProfile = unknown or nil, speedProfile = family } }
        local f = controller(external)
        local base = tempo.profiles[family]
        near(f.api.getCurrentNormalWindupSeconds(), base.normalWindupSeconds)
        near(f.api.getCurrentPowerThresholdSeconds(), base.powerWindupSeconds)
        f:normal((base.normalWindupSeconds + base.powerWindupSeconds) / 2)
        near(f:play('chop max attack', 'chop hit').speed, .25 / base.normalStrikeSeconds)
        near(f:play('chop follow start', 'chop follow stop').speed, .6 / base.normalRecoverySeconds)
    end
end
-- Observe the release passed by the real AttackTempo hook to the visual owner.
-- Hand-to-hand has no weapon record or owned weapon-contact snapshot.
for _,case in ipairs({{'NORMAL',false,true}, {'POWER',true,true}, {'NORMAL',true,false}}) do
    local f=controller(nil,{stamina=case[3]})
    local held=case[2] and f.api.getCurrentPowerThresholdSeconds()+.01 or f.api.getCurrentNormalWindupSeconds()+.01
    if case[1]=='POWER' then f:power(held) else f:normal(held) end
    local observed
    f.modules['openmw.interfaces'].AnimationController.playBlendedAnimation=function() end
    f.modules['scripts.Requiem.ground_chop_animation']={new=function()
        return {apply=function(group,_,_,mode) assert(group=='handtohand');observed=mode end}
    end}
    f.hooks[1]('handtohand',{startKey='chop max attack',stopKey='chop hit',speed=1})
    assert(observed==case[1], 'wrong punch presented for admitted release')
end
report('PASS AttackTempo supplies Normal, Power and stamina-denied Normal to the fist animation owner')

-- Exercise the committed direction and real Normal/Power admission at release.
for _,case in ipairs({{1,0,true,true},{1,0,false,true},{.7,.7,false,true},
                      {-1,0,false,true},{0,0,false,true},{1,0,false,false}}) do
    local f=controller(item(cases[5]),{stamina=case[4]})
    f.actor.controls.movement,f.actor.controls.sideMovement=case[1],case[2]
    f.actor.controls.run=case[3]
    local held=f.api.getCurrentPowerThresholdSeconds()+.01
    if case[4] then f:power(held) else f:normal(held) end
    local forward
    f.modules['openmw.interfaces'].AnimationController.playBlendedAnimation=function() end
    f.modules['scripts.Requiem.ground_chop_animation']={new=function()
        return {apply=function(_,_,_,_,eligible) forward=eligible end}
    end}
    f:play('chop max attack','chop hit')
    assert(forward==(case[4] and case[1]==1 and case[2]==0))
end
report('PASS forward lunge admission: walk, run, diagonal, backward, standing and denied Power')

local coarse = controller({ weapon = true, record = { type = 0, speed = 1 }, stats = { speedProfile = 'staff2H' } })
near(coarse.api.getCurrentPowerThresholdSeconds(), tempo.profiles.staff2H.powerWindupSeconds)
local unarmed = controller(nil, { haste = 10, slow = .75 })
near(unarmed.api.getCurrentPowerThresholdSeconds(), tempo.profiles.handToHand.powerWindupSeconds / .75)
for _, rangedType in ipairs({ 9, 10 }) do
    local ranged = controller({ weapon = true, record = { type = rangedType, speed = 3 }, stats = {} })
    near(ranged:play('chop start', 'chop max attack').speed, 1.7)
end
local cosmetic = controller(item(cases[1]))
near(cosmetic:play('chop start', 'chop max attack', { requiemStaffCast = true }).speed, 1.7)
report('PASS: unmanaged nine-family/coarse/unarmed fallback and ranged/staff animation ownership retained')

-- An early physical release waits for the managed minimum. Reaching the full
-- Power threshold still auto-releases once and blocks repeats for the complete
-- mechanical recovery, even though native follow has already finished.
local chosen = cases[2] -- Tanto differs from its original ShortBlade cadence.
local e = expected(chosen)
local early = controller(item(chosen))
early:press(e.normalWindup / 2)
early.held = false; early.actor.controls.use = 0; early:frame()
assert(early.actor.controls.use == 1)
early:update(e.normalWindup / 2 + 1e-6); early:frame()
assert(early.actor.controls.use == 0)
early:update(0); assert(early.api.getCurrentMeleeMode() == 'NORMAL')
local auto = controller(item(chosen))
auto:power(e.powerWindup + 1e-6)
auto.actor.controls.use = 1; auto:frame(); assert(auto.actor.controls.use == 0)
auto.held = false; auto:frame() -- release the physical latch
auto.actor.controls.use = 1; auto:frame(); assert(auto.actor.controls.use == 0)
auto:update(e.powerStrike + e.powerRecovery + 1e-6)
auto.actor.controls.use = 1; auto:frame(); assert(auto.actor.controls.use == 1)
local sprint = controller(item(chosen), { sprint = true })
sprint.actor.controls.movement = 1
sprint:press(e.normalWindup + 1e-6)
assert(sprint.actor.controls.use == 0 and sprint.api.getCurrentMeleeMode() == 'NORMAL',
    'managed rating bypassed the existing no-Charge Sprint gate')

local swimmer = controller(item(chosen), {charge=true})
swimmer.swimming = true
swimmer:press(e.normalWindup / 2)
local wetWindup = swimmer:play('chop start', 'chop max attack')
assert(wetWindup.blendMask == 0 and wetWindup.startKey == 'chop start')
swimmer:update(e.powerWindup)
assert(swimmer.actor.controls.use == 0 and not swimmer.api.isPowerCommitmentActive())
swimmer.actor.controls.use=1; swimmer:frame(); assert(swimmer.actor.controls.use==0)
swimmer.swimming=false; swimmer:update(0)
swimmer.keyTimes['thrust max attack'],swimmer.keyTimes['thrust hit']=2,2.25
swimmer.keyTimes['thrust medium follow start'],swimmer.keyTimes['thrust medium follow stop']=3,3.6
local wetStrike=swimmer:play('chop max attack','chop hit')
assert(wetStrike.stopKey=='thrust hit' and swimmer.api.getMeleeStrikeState().mode=='NORMAL')
assert(swimmer:play('chop large follow start','chop large follow stop').startKey=='thrust medium follow start')
swimmer:reset(); swimmer:power(e.powerWindup+1e-6)
assert(swimmer:play('chop start','chop max attack').blendMask==nil)

local shore = controller(item(chosen))
shore:press(e.normalWindup/4)
shore:play('slash start','slash max attack')
shore.swimming=true; shore:update(e.normalWindup/4)
shore.swimming=false; shore:update(e.normalWindup)
shore:update(0)
local shoreStrike=shore:play('slash max attack','slash hit')
assert(shoreStrike.stopKey=='thrust hit' and shore.api.getMeleeStrikeState().mode=='NORMAL')

-- Release snapshots select one subtype for the remaining animation phases.
local snapshot = controller(item(cases[7]))
local saved = expected(cases[7])
snapshot:normal((saved.normalWindup + saved.powerWindup) / 2)
snapshot.equipped = item(cases[15])
near(snapshot:play('chop max attack', 'chop hit').speed, .25 / saved.normalStrike)
near(snapshot:play('chop follow start', 'chop follow stop').speed, .6 / saved.normalRecovery)
local moving = controller(item(cases[15]))
local heavy = expected(cases[15])
moving.actor.controls.movement = 1
moving:power(heavy.powerWindup + 1e-6)
moving:play('chop follow start', 'chop follow stop')
assert(moving.api.getPowerMovementLockState().phase == 'RECOVERY_STAND')
moving:update(.6 + 1e-6)
assert(not moving.api.isPowerMovementLocked() and moving.api.isPowerCommitmentActive(),
    'moving Power lost the separate native-visual locomotion release')
moving:reset()
assert(moving.api.getCurrentMeleeMode() == nil and not moving.api.isPowerCommitmentActive())
near(moving.api.getPowerMovementLockState().postReleaseRemainingSeconds, 0)
near(moving.api.getCurrentPowerThresholdSeconds(), heavy.powerWindup)
report('PASS: managed minimum release, one Power auto-release/latch, mechanical input lock, Sprint gate, release snapshot, moving visual recovery and current-load reset')

-- A held press cannot buy or release an attack while the equip clip owns
-- the weapon, even if a run lasts longer than the full Power windup.
for _,running in ipairs({false,true}) do
    local f=controller(item(chosen))
    local controls=f.actor.controls
    controls.run=running
    controls.movement=running and 1 or 0
    f.transferring=true
    f:press(e.powerWindup+1); f:frame()
    assert(f:play('chop start','chop max attack').skip)
    f.transferring=false
    f:press(e.powerWindup+1); f:frame()
    assert(controls.use==0 and not f.api.getCurrentMeleeMode())
    assert(not f.api.isPowerCommitmentActive() and not f.api.getPowerMovementLockState().runBurstActive)
    assert(controls.run==running and controls.movement==(running and 1 or 0))
    f.held=false; f:frame()
    assert(not f:play('chop start','chop max attack').skip)
    f:power(e.powerWindup+1e-6)
end
report('PASS: draw consumes held attack through release, preserves run and allows the next Power')

local jumper=controller(item(chosen))
jumper.airborne=true;jumper:press(.2);jumper:frame()
assert(jumper.actor.controls.use==0 and jumper:play('chop start','chop max attack').skip)
local airSave=jumper.consumer.engineHandlers.onSave()
assert(airSave.airUseLatch and airSave.deniedGroup=='weapononehand')
jumper.consumer.engineHandlers.onLoad(airSave)
jumper.airborne=false;jumper:press(.2)
assert(jumper.actor.controls.use==0,'a held airborne press crossed the landing')
jumper.held=false;jumper:frame();jumper:press(.15)
assert(not jumper:play('chop start','chop max attack').skip)
jumper.airborne=true;jumper:frame()
assert(jumper.cancelled=='weapononehand' and jumper:play('chop max attack','chop hit').skip)
jumper.held=false;jumper:frame();jumper.levitating=true
assert(not jumper:play('chop start','chop max attack').skip,'magical flight incorrectly treated as a jump')
report('PASS: airborne input, landing latch, interrupted windup and levitation')

local dodger=controller(item(chosen))
dodger:press(.08)
assert(not dodger:play('chop start','chop max attack').skip)
dodger.dodging=true
dodger.api.onPhysicalDodgeStarted()
assert(dodger.cancelled=='weapononehand' and dodger.actor.controls.use==0)
for _,key in ipairs({'chop','slash','thrust','shoot','throw'}) do
    assert(dodger:play(key..' start',key..' max attack').skip)
    assert(dodger:play(key..' max attack',key..' hit').skip)
end
local dodgeSave=dodger.consumer.engineHandlers.onSave()
dodger.consumer.engineHandlers.onLoad(dodgeSave)
dodger.dodging=false
dodger:press(.1)
assert(dodger.actor.controls.use==0 and dodger:play('chop start','chop max attack').skip)
dodger.held=false;dodger:frame()
assert(dodger:play('chop max attack','chop hit').skip,'late release from interrupted windup')
dodger:press(.1)
assert(not dodger:play('chop start','chop max attack').skip,'first fresh press after Dodge')
report('PASS: Dodge interrupts physical attacks on entry and consumes held input through exit/load')
return { controller = controller, item = item, cases = cases, expected = expected }
