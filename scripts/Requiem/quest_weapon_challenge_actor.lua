---@omw-context npc creature
-- Audit the existing final Combat result. Never replay a hit or write Health.
local self=require('openmw.self')
local types=require('openmw.types')
local core=require('openmw.core')
local I=require('openmw.interfaces')
local cfg=require('scripts.Requiem.balance_config').questWeaponChallenges
local Actor,Player,Weapon=types.Actor,types.Player,types.Weapon
local profileId,profile
if cfg.enabled then
    for id,p in pairs(cfg.profiles) do
        if tostring(self.recordId):lower()==p.targetRecordId then profileId,profile=id,p;break end
    end
end
if not profile then return {} end
local function initial()
    return {forkHits=0,violated=false,pending={},lastHealth=nil,reported=false,
        contactHealth=nil,contactDamage=0,contactUpdates=0}
end
local state=initial()
local retry=0
local function finite(value)
    value=tonumber(value)
    return value and value==value and value>-math.huge and value<math.huge and value or 0
end
local function health()return math.max(0,finite(Actor.stats.dynamic.health(self).current))end
local function sample()
    local current=health()
    local loss=state.lastHealth and math.max(0,state.lastHealth-current) or 0
    local expected=0
    for _,row in ipairs(state.pending)do expected=expected+row.damage end
    if loss>expected+cfg.healthTolerance then state.violated=true end
    local remaining=loss
    local pending={}
    for _,row in ipairs(state.pending)do
        local consumed=math.min(remaining,row.damage)
        remaining=remaining-consumed
        row.damage=row.damage-consumed;row.updates=row.updates-1
        if row.damage>cfg.healthTolerance and row.updates>0 then pending[#pending+1]=row end
    end
    state.pending=pending;state.lastHealth=current
    state.contactUpdates=state.contactUpdates+1
    if state.contactUpdates>=cfg.hitCommitUpdates then state.contactHealth=nil;state.contactDamage=0 end
    -- Native poison/DoT bypasses Combat. Its actual positive active magnitude
    -- is independently disallowed, even if healing masks the net Health loss.
    for _,spell in pairs(Actor.activeSpells(self))do
        for _,effect in pairs(spell.effects or {})do
            if cfg.nativeDamageEffects[tostring(effect.id):lower()]
                and finite(effect.magnitudeThisFrame)>0 then state.violated=true end
        end
    end
    return current
end
local function resolved(attack)
    if not profile or state.reported or type(attack)~='table' or attack.successful~=true then return end
    local damage=finite(attack.damage and attack.damage.health)
    local resourceDamage=math.max(damage,finite(attack.damage and attack.damage.fatigue),
        finite(attack.damage and attack.damage.magicka))
    local current=health()
    if resourceDamage<cfg.healthTolerance or current<=0 then return end
    if state.lastHealth==nil then state.lastHealth=current end
    if state.contactHealth~=current then state.contactHealth=current;state.contactDamage=0 end
    local remaining=math.max(0,current-state.contactDamage)
    if remaining<=0 then return end -- a prior queued lethal hit already owns death
    damage=math.min(damage,remaining)
    state.contactDamage=state.contactDamage+damage;state.contactUpdates=0
    local weapon=attack.weapon
    local allowed=Player.objectIsInstance(attack.attacker) and Weapon.objectIsInstance(weapon)
        and tostring(weapon.recordId):lower()==profile.weaponRecordId and not attack.ammo
        and attack.sourceType==I.Combat.ATTACK_SOURCE_TYPES.Melee
    if allowed then
        if damage>=cfg.healthTolerance then state.forkHits=state.forkHits+1 end
    else state.violated=true end
    if damage>=cfg.healthTolerance then
        state.pending[#state.pending+1]={damage=damage,updates=cfg.hitCommitUpdates}
    end
end
local function update(dt)
    if not profile or state.reported or core.isWorldPaused() then return end
    local current=sample()
    if current>0 then return end
    retry=retry-math.max(0,finite(dt))
    if retry>0 then return end
    retry=cfg.reportRetrySeconds
    core.sendGlobalEvent('RequiemQuestWeaponOutcome',{profileId=profileId,target=self.object,
        valid=not state.violated and state.forkHits>0,forkHits=state.forkHits})
end
return {interfaceName='RequiemQuestWeaponChallenge',interface={onResolvedDamage=resolved},
    engineHandlers={onInit=function()if profile then state.lastHealth=health() end end,
        onUpdate=update,
        onSave=function()return state end,
        onLoad=function(data)
            state=data or initial()
            retry=0
        end},
    eventHandlers={RequiemQuestWeaponAcknowledged=function(data)
        if profile and type(data)=='table' and data.profileId==profileId
            and type(data.stage)=='number' and data.stage>=profile.resultStage then state.reported=true end
    end}}
