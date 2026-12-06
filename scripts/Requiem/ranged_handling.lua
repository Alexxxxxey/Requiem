---@omw-context local
-- Morrowind Requiem v0.96z43
-- Actor animation handling: ranged phases, independent NPC weapon phases and
-- physical slow for NPC/creature melee (player input remains in attack_tempo).
-- Damage lives in combat.lua; this adapter never dispatches an extra hit.
-- Actor-local Marksman perks additionally accelerate the specific bow-draw and
-- crossbow-reload phases without changing damage or Fatigue costs. NPCs have
-- no Marksman perks by default; future NPC profiles use the same interface.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')

local balance = require('scripts.Requiem.balance_config')
local pure = require('scripts.Requiem.pure_bonuses')

local Actor = types.Actor
local Player = types.Player
local Weapon = types.Weapon
local cfg = (balance.combat or {}).rangedHandling or {}
local marksmanCfg = ((balance.perks or {}).marksman or {})
local npcAttack
local swimMelee = self.type == types.NPC and require('scripts.Requiem.swim_melee').new()
local npcKeyReader
local function npcKeyTime(group, key)
    if not npcKeyReader then
        npcKeyReader = require('scripts.Requiem.attack_animation_keys')(
            require('openmw.animation'), nil, types.NPC, self)
    end
    return npcKeyReader(group, key)
end
local function clearNpcKeys()
    npcKeyReader = nil
end
if self.type==types.NPC and ((balance.combat.meleeContact or {}).npc or {}).enabled==true then
    npcAttack=require('scripts.Requiem.npc_melee_attack')
end

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function lower(v)
    return string.lower(tostring(v or ''))
end

local function optionValue(options, camelName, lowerName, fallback)
    if type(options) ~= 'table' then return fallback end
    local value = options[camelName]
    if value == nil and lowerName then value = options[lowerName] end
    if value == nil then return fallback end
    return value
end

local function equippedWeapon()
    local okItem, item = pcall(Actor.getEquipment, self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not okItem or not item then return nil end
    local okWeapon, isWeapon = pcall(Weapon.objectIsInstance, item)
    if not okWeapon or not isWeapon then return nil end
    local okRecord, record = pcall(Weapon.record, item)
    if not okRecord or not record then return nil end
    return item, record
end

local function handlingMultiplier(item, record)
    local kind
    if record.type == Weapon.TYPE.MarksmanCrossbow then kind = 'crossbow'
    elseif record.type == Weapon.TYPE.MarksmanThrown then kind = 'thrown'
    else kind = 'bow' end
    -- Only genuine bow/crossbow SHOOT phases need equipment classification.
    local rangedClass = kind == 'thrown' and 'thrown'
        or (select(1, require('scripts.Requiem.marksman_weapon_class').classify(item or record)) or 'heavy')
    local byKind = (cfg.animationSpeedMultiplier or {})[kind] or {}
    local multiplier = math.max(0.05, number(byKind[rangedClass], byKind.default or 1.0))
    return multiplier, rangedClass, kind
end

local function marksmanStatus()
    local actorMarksman = I.RequiemMarksmanActor
    if not actorMarksman or type(actorMarksman.getStatus) ~= 'function' then return nil end
    local ok, value = pcall(actorMarksman.getStatus)
    if not ok or type(value) ~= 'table' then return nil end
    return value
end

local function perkPhaseMultiplier(kind, startKey, stopKey)
    local status = marksmanStatus()
    if not status then return 1.0, 'none' end

    if kind == 'bow' and status.quickShot == true then
        -- Quick Shot affects the actual draw only. Release/follow-through keeps
        -- the weapon-class handling speed so damage timing remains predictable.
        if startKey:find('shoot start', 1, true) and stopKey:find('shoot max attack', 1, true) then
            local mult = math.max(0.05, number((marksmanCfg.quickShot or {}).bowDrawSpeedMultiplier, 1.50))
            return mult, 'QuickShot'
        end
    elseif kind == 'crossbow' and status.rapidReload == true then
        -- OpenMW crossbow reload lives in the SHOOT follow animation segment.
        if startKey:find('shoot follow', 1, true) or stopKey:find('shoot follow', 1, true) then
            local mult = math.max(0.05, number((marksmanCfg.rapidReload or {}).crossbowReloadSpeedMultiplier, 1.50))
            return mult, 'RapidReload'
        end
    end

    return 1.0, 'none'
end

local smallAnimalDurations={}
local function smallAnimalAttackMultiplier(group)
    local small=(balance.creatures or {}).smallAnimals
    if not small or small.enabled~=true or self.type~=types.Creature then return 1 end
    local profileName=(small.profilesByRecordId or {})[lower(self.recordId)]
    local profile=profileName and (small.profiles or {})[profileName]
    local interval=profile and profile.attacksEnabled==true and tonumber(profile.attackIntervalSeconds)
    if not interval or interval<=0 then return 1 end
    local duration=smallAnimalDurations[group]
    if not duration then
        -- Query only when the native controller actually starts this attack:
        -- skeletons are not ready at script load, and replacers own these keys.
        local animation=require('openmw.animation')
        if not animation.getTextKeyTime then return 1 end
        local ok,first,last=pcall(function()
            return animation.getTextKeyTime(self,group..': start'),
                animation.getTextKeyTime(self,group..': stop')
        end)
        if not ok or type(first)~='number' or type(last)~='number'
            or first<0 or last<=first then return 1 end
        duration=last-first
        smallAnimalDurations[group]=duration
    end
    -- This calibrates the whole native animation, not AiCombat's separate
    -- readiness/random cooldown. Actual hit intervals remain approximate.
    return duration/interval
end

local function npcMeleePhaseSpeed(group, options, item, record, startKey, stopKey, multiplier)
    local tempo=(balance.combat or {}).attackTempo or {}
    local npc=tempo.npc
    if self.type~=types.NPC or tempo.enabled==false or not npc or npc.enabled~=true
        or options.skip then return false end
    local direction=startKey:match('^(%a+) ')
    if direction~='chop' and direction~='slash' and direction~='thrust' then return false end
    local phase
    if startKey==direction..' start' and stopKey==direction..' max attack' then phase='windup'
    elseif startKey==direction..' max attack' and stopKey==direction..' hit' then phase='strike'
    else
        local first=startKey:match('^(.-) follow start$')
        if first and stopKey==first..' follow stop' and
            (first==direction or first==direction..' small' or first==direction..' medium'
                or first==direction..' large') then phase='recovery' end
    end
    if not phase then return false end

    -- Query the installed clip lazily. Missing keys keep the native route;
    -- no invented animation lengths and no extra controller or saved clock.
    local first, last=npcKeyTime(group,startKey),npcKeyTime(group,stopKey)
    if not first or not last or last<=first then return false end
    local stats=require('scripts.Requiem.equipment_stats').getWeaponStats(item)
    local profile=stats and stats.handlingProfile
        and require('scripts.Requiem.melee_handling_rules').tempoProfile(stats.handlingProfile)
    if not profile then
        local families={
            ShortBladeOneHand='shortBlade1H', LongBladeOneHand='longBlade1H', LongBladeTwoHand='longBlade2H',
            AxeOneHand='axe1H', AxeTwoHand='axe2H', BluntOneHand='blunt1H',
            BluntTwoClose='warhammer2H', BluntTwoWide='staff2H', SpearTwoWide='spear2H',
        }
        local name=stats and stats.speedProfile
        if not name then
            for kind,family in pairs(families) do if Weapon.TYPE[kind]==record.type then name=family;break end end
        end
        profile=name and tempo.profiles[name]
    end
    local state=npcAttack and npcAttack.getMeleeStrikeState()
    local field=state and state.mode=='POWER' and (npc.powerPhaseFields or {})[phase]
        or (npc.phaseFields or {})[phase]
    local target=profile and number(profile[field],0)*number((npc.phaseMultipliers or {})[phase],1)
    if not target or target<=0 then return false end
    local startPoint=math.max(0,math.min(1,number(optionValue(options,'startPoint','startpoint',0),0)))
    local remaining=(last-first)*(1-startPoint)
    if remaining<=0 then return false end
    -- Haste/slow compose once. The incoming speed contains native weapon
    -- Speed, already replaced by the common profile's exact phase duration.
    options.speed=remaining/target*multiplier
    if cfg.debugLogging==true and requiemDebugEnabled() then print(string.format(
        '[Requiem:NpcMeleeTempo] actor=%s phase=%s group=%s target=%.3f speed=%.3f',
        tostring(self),phase,group,target/multiplier,options.speed)) end
    return true
end

local function modifyAnimation(groupName, options)
    if cfg.enabled == false or type(options) ~= 'table' then return end
    if options.requiemStaffCast == true then
        if npcAttack then npcAttack.cancel() end
        return
    end

    local item, record = equippedWeapon()
    local startKey = lower(optionValue(options, 'startKey', 'startkey', ''))
    local stopKey = lower(optionValue(options, 'stopKey', 'stopkey', ''))
    local nativeFirst, waterAttack = startKey, false
    if swimMelee then
        startKey, stopKey, waterAttack = swimMelee.apply(groupName, options, startKey, stopKey, Actor.isSwimming(self))
    end
    if npcAttack then
        if npcAttack.play(groupName,options,item,record,startKey,stopKey,nativeFirst,waterAttack,npcKeyTime) then return end
        startKey=lower(optionValue(options,'startKey','startkey',''))
        stopKey=lower(optionValue(options,'stopKey','stopkey',''))
    end
    if not record then
        -- Unarmed NPCs and creature attack1/2/3 use native physical attacks.
        -- Never slow locomotion, hit reactions, death or spellcast animations.
        if self.type==Player then return end
        local group=lower(groupName):gsub('^swim','')
        local physical=group:match('^attack[123]$')
            or (group=='handtohand' and (startKey:find('attack',1,true)
                or stopKey:find('attack',1,true) or startKey:find(' hit',1,true)
                or stopKey:find(' hit',1,true) or startKey:find('follow start',1,true)
                or stopKey:find('follow stop',1,true)))
        if physical then
            local slowMultiplier=(pure.get(self, 'attackSlowMultiplier') or {}).attackSlowMultiplier or 1
            local creatureProfile = types.Creature and self.type==types.Creature
                and ((balance.creatures or {}).byRecordId or {})[lower(self.recordId)]
            local creatureMultiplier = creatureProfile and creatureProfile.attackSpeedMultiplier or 1
            local smallAnimalMultiplier=group:match('^attack[123]$')
                and smallAnimalAttackMultiplier(lower(groupName)) or 1
            options.speed=math.max(0.05,number(options.speed,1)*creatureMultiplier*smallAnimalMultiplier*slowMultiplier)
        end
        return
    end
    if lower(groupName) == 'bowandarrow' and record.type == Weapon.TYPE.MarksmanBow
        and startKey == 'equip start' and stopKey == 'equip stop' then
        if not options.skip then options.speed = number(options.speed, 1) * cfg.bowEquipSpeedMultiplier end
        return
    end
    local isRanged = record.type == Weapon.TYPE.MarksmanBow
        or record.type == Weapon.TYPE.MarksmanCrossbow
        or record.type == Weapon.TYPE.MarksmanThrown
    if isRanged then
        if not startKey:find('shoot', 1, true) and not stopKey:find('shoot', 1, true) then return end
    else
        if self.type == Player then return end
        local meleePhase = lower(groupName):gsub('^swim',''):match('^attack[123]$')
            or startKey:find('attack', 1, true) or stopKey:find('attack', 1, true)
            or startKey:find(' hit', 1, true) or stopKey:find(' hit', 1, true)
            or startKey:find('follow start', 1, true) or stopKey:find('follow stop', 1, true)
        if not meleePhase then return end
    end
    local bonuses=pure.get(self, 'attackSpeedPercent', 'attackSlowMultiplier', 'bowDrawSpeedPercent') or {}
    local slowMultiplier=bonuses.attackSlowMultiplier or 1
    local weaponSpeedPercent = math.max(0.0, number(bonuses.attackSpeedPercent, 0.0))
    if record.type == Weapon.TYPE.ShortBladeOneHand then
        weaponSpeedPercent = weaponSpeedPercent
            + math.max(0.0, number(pure.effectMagnitude(self, 'shortBladeAttackSpeed'), 0.0))
    end
    local racialMultiplier = math.max(0.05,
        1.0 + weaponSpeedPercent / 100.0)
        * slowMultiplier

    if not isRanged then
        -- Player melee timing is owned by attack_tempo.lua. Normalize supported
        -- NPC sections without the player-input state machine; other native
        -- actor sections retain their existing bonus/slow multiplier.
        if npcMeleePhaseSpeed(groupName,options,item,record,startKey,stopKey,racialMultiplier) then return end
        if math.abs(racialMultiplier - 1.0) <= 0.0001 then return end
        options.speed = math.max(0.05, number(options.speed, 1.0) * racialMultiplier)
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:RangedHandling] actor=%s | melee racial weapon speed | %s | group=%s | %s -> %s | racial x%.3f',
                tostring(self), tostring(record.name or record.id or '?'), tostring(groupName),
                tostring(startKey), tostring(stopKey), racialMultiplier
            )) end
        end
        return
    end

    local classMultiplier, rangedClass, kind = handlingMultiplier(item, record)
    local perkMultiplier, perkReason = perkPhaseMultiplier(kind, startKey, stopKey)
    local drawMultiplier = 1.0
    if kind=='bow' and startKey:find('shoot start',1,true) and stopKey:find('shoot max attack',1,true) then
        drawMultiplier=math.max(0.05,1.0+math.max(0.0,number(bonuses.bowDrawSpeedPercent,0))/100.0)
    end
    local multiplier = classMultiplier * perkMultiplier * racialMultiplier * drawMultiplier
    options.speed = math.max(0.05, number(options.speed, 1.0) * multiplier)

    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:RangedHandling] actor=%s | %s %s | %s | group=%s | %s -> %s | class x%.3f perk x%.3f (%s) racial x%.3f draw x%.3f => playback x%.3f',
            tostring(self), tostring(rangedClass), tostring(kind), tostring(record.name or record.id or '?'),
            tostring(groupName), tostring(startKey), tostring(stopKey), classMultiplier,
            perkMultiplier, tostring(perkReason), racialMultiplier, drawMultiplier, multiplier
        )) end
    end
end

if I.AnimationController and I.AnimationController.addPlayBlendedAnimationHandler then
    I.AnimationController.addPlayBlendedAnimationHandler(modifyAnimation)
end

if npcAttack then
    npcAttack.resume=modifyAnimation
    I.AnimationController.addAnimationEndedHandler(function(group,info) npcAttack.ended(group,info,npcKeyTime) end)
    I.AnimationController.addTextKeyHandler('',npcAttack.hit)
    return {interfaceName='RequiemNpcMelee',interface={version=1,getMeleeStrikeState=npcAttack.getMeleeStrikeState},
        engineHandlers={onUpdate=npcAttack.update,onSave=npcAttack.save,
            onLoad=function(data) clearNpcKeys(); swimMelee.reset(); npcAttack.load(data) end,
            onInactive=function() clearNpcKeys(); swimMelee.reset(); npcAttack.cancel() end}}
end
if swimMelee then return {engineHandlers={onLoad=clearNpcKeys,onInactive=clearNpcKeys}} end
return {}
