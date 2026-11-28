-- Offline identities only. Existing LOAD owners retain effects and balance.
local M={}
function M.plans()
    local balance=require('scripts.Requiem.balance_config')
    local catalog=require('scripts.Requiem.potion_catalog')
    local replacements=require('scripts.Requiem.potion_replacements')
    local scrolls=require('scripts.Requiem.channel_scroll_rules')
    local out={}
    if balance.alchemyMvp.enabled==true then
        for key in pairs(catalog.lines)do
            for _,tier in ipairs(catalog.tiers(key))do
                local id=catalog.recordId(key,tier)
                out[id]={kind='potion',role='catalog',targetId=id}
            end
        end
        if (balance.alchemyMvp.normalization or{}).enabled==true then
            for id in pairs(replacements.aliases)do
                if not out[id]then out[id]={kind='potion',role='alias',targetId=replacements.targetId(id)}end
            end
        end
    end
    local musk=balance.alchemyMvp.telvanniBugMusk
    if musk then out[musk.recordId]={kind='potion',role='special',targetId=musk.recordId}end
    local skooma=balance.alchemyMvp.skooma
    if skooma then out[skooma.recordId]={kind='potion',role='special',targetId=skooma.recordId}end
    for id in pairs(balance.alchemyMvp.uniquePotionOverrides)do
        out[id]={kind='potion',role='special',targetId=id}
    end
    if balance.channelScrolls.enabled==true then
        for _,def in ipairs(scrolls.recordDefinitions())do
            out[def.recordId]={kind='scroll',role='catalog',targetId=def.recordId}
        end
        for id in pairs(scrolls.nativeMovementEffects)do
            out[id]={kind='scroll',role='native',targetId=id}
        end
    end
    return out
end
return M
