-- Existing ward framework's shared start snapshot and UI preview arithmetic.
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.reflectChannel
local M={}
function M.isBlockingProvider(value)
    local profiles=(balance.blockingWards or {}).profiles or {}
    return type(value)=='string' and type(profiles[value])=='table' and type(profiles[value].ward)=='table'
end
function M.provider(value)
    if M.isBlockingProvider(value) then return value end
    for _,key in ipairs({'chrysamere','bitterMercy'})do
        local item=balance.staffTest[key]
        if item and (value==key or value==item.spellId) then return key end
    end
    if value=='hasedoki' or value==balance.staffTest.hasedoki.spellId then return 'hasedoki' end
    if value=='ward' or value=='requiem_arcane_ward_1' then return 'ward' end
    if value=='ward2' or value=='requiem_arcane_ward_2' then return 'ward2' end
    return 'reflect'
end
function M.definition(provider)
    provider=M.provider(provider)
    if M.isBlockingProvider(provider) then return balance.blockingWards.profiles[provider].ward end
    if provider=='hasedoki' then return balance.staffTest.hasedoki.ward end
    if provider=='chrysamere' or provider=='bitterMercy' then return balance.staffTest[provider].ward end
    return provider=='ward' and cfg.wardSpell or provider=='ward2' and cfg.wardSpell2 or cfg
end
function M.snapshot(provider,skill,perk,empowered)
    -- Artifact power is fixed: no skill/perk, empowerment or Magicka refund scaling.
    local source=M.provider(provider)
    if M.isBlockingProvider(source) or source=='hasedoki' or source=='chrysamere' or source=='bitterMercy' then skill=0;perk=false;empowered=false end
    local d=M.definition(provider);local p=cfg.improvedWards
    local t=math.max(0,math.min(1,(skill-p.minSkill)/(p.maxSkill-p.minSkill)))
    local power=perk and p.powerMin+(p.powerMax-p.powerMin)*t or 0
    local upkeep=perk and p.upkeepMin+(p.upkeepMax-p.upkeepMin)*t or 0
    return {skill=skill,empowered=empowered==true,
        maxPower=(d.maxPower or cfg.wardPower.maxPower)*(1+power)*(empowered and cfg.empoweredPowerMultiplier or 1),
        refundFraction=perk and p.refundMin+(p.refundMax-p.refundMin)*t or 0,
        upkeep=d.magickaPerSecond*(1-upkeep)*(empowered and cfg.empoweredUpkeepMultiplier or 1),
        physicalDR=math.min(cfg.physicalDRCap,empowered and d.empoweredPhysicalDamageReductionPercent or d.physicalDamageReductionPercent)}
end
function M.reflectsProjectiles(provider)
    return M.provider(provider)=='reflect' or M.definition(provider).reflectsProjectiles==true
end
return M
