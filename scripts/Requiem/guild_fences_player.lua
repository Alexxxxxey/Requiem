---@omw-context player
-- Native dialogue owns the referral journal. Its exact fence response opens
-- the existing Barter route; no NPC service/appearance overrides are needed.
local core=require('openmw.core')
local types=require('openmw.types')
local self=require('openmw.self')
local I=require('openmw.interfaces')
local rules=require('scripts.Requiem.guild_fence_rules')
local cfg=require('scripts.Requiem.balance_config').economy.guildFences
local function language()
    if core.contentFiles.has('Requiem_RU.omwaddon')then return 'ru' end
    if core.contentFiles.has('Requiem_EN.omwaddon')then return 'en' end
    return 'ru' -- the base addon uses the same authored text as RU
end
local function known()
    if cfg.enabled then types.Player.addTopic(self,cfg.topic[language()])end
end
return {engineHandlers={onInit=known,onLoad=known},eventHandlers={
    DialogueResponse=function(e)
        if type(e)~='table' or e.type~='topic' or not I.UI or I.UI.getMode()~='Dialogue'then return end
        local p=rules.profile(e.actor)
        if p and e.actor:isValid() and not types.Actor.isDead(e.actor)
            and tostring(e.infoId):lower()==rules.tradeInfoId(p)
            and rules.authorized(self,e.actor)then
            I.UI.addMode('Barter',{target=e.actor})
        end
    end,
}}
