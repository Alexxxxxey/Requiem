-- Shared numerical interpretation of the approved melee handling profiles.
-- Construction/damage identity and skill/perk classification are independent.
local balance=require('scripts.Requiem.balance_config')
local M={}
function M.get(profileId)
    local combat=balance.combat or {}
    local cfg=combat.meleeHandling
    if not cfg or cfg.enabled~=true then return nil end
    local profile=cfg.profiles[profileId]
    if not profile then return nil end
    local tempo=assert(combat.attackTempo.profiles[profile.tempoProfile],profileId)
    local rating=assert(tonumber(profile.speedRating),profileId)
    local baseRating=assert(tonumber(tempo.speedRating),profile.tempoProfile)
    local nativeBase=assert(tonumber(cfg.nativeBaseSpeedByTempo[profile.tempoProfile]),profile.tempoProfile)
    assert(rating>0 and baseRating>0 and nativeBase>0,profileId)
    return {profileId=profileId,speedRating=rating,reach=assert(tonumber(profile.reach),profileId),
        tempoProfile=profile.tempoProfile,nativeSpeed=nativeBase*rating/baseRating}
end

-- One phase profile interpretation for player input and native NPC playback.
-- Native WEAP Speed already contains the subtype ratio: callers normalizing
-- a phase to seconds must not multiply that native speed in again.
function M.tempoProfile(profileId)
    local target=M.get(profileId)
    if not target then return nil end
    local base=balance.combat.attackTempo.profiles[target.tempoProfile]
    local profile={}
    for key,value in pairs(base) do
        profile[key]=type(value)=='number' and key:match('Seconds$')
            and value*base.speedRating/target.speedRating or value
    end
    profile.speedRating=target.speedRating
    return profile
end
return M
