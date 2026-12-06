-- Pure rules shared by contact detection, authority and tests.
local catalog=require('scripts.Requiem.mining_catalog')
local M={}
function M.material(id) return catalog.veins[tostring(id or ''):lower()] end
function M.pickaxe(id) return catalog.pickaxes[tostring(id or ''):lower()]==true end
function M.hitKey(group,key)
    group=tostring(group or ''):lower()
    key=tostring(key or ''):lower()
    return group:match('^weapon')~=nil
        and (key=='chop hit' or key=='slash hit' or key=='thrust hit')
end
function M.available(core,cfg)
    if cfg.enabled~=true then return false end
    -- SimplyMining is replaced, not silently disabled or uninstalled.
    for _,name in ipairs(core.contentFiles.list) do
        name=name:lower()
        if name=='simplymining.omwscripts' or name=='simplymining.omwaddon' then return false end
    end
    return true
end
function M.advance(hits,cfg)
    local nextHits=math.min(cfg.hitsToExhaust,hits+1)
    local count=nextHits>hits and nextHits%cfg.hitsPerYield==0 and cfg.orePerYield or 0
    return nextHits,count,nextHits>=cfg.hitsToExhaust
end
function M.gemQuality(ordinaryId,flawlessId,cfg,random)
    if random()*100 < cfg.bonuses.flawlessPercent then return flawlessId end
    return ordinaryId
end
function M.bonus(material,cfg,random)
    local bonus=cfg.bonuses
    local row=bonus and bonus.enabled and bonus.byMaterial[material]
    if not row or not row.items or #row.items==0 then return end
    if random()>=row.chance then return end
    local total=0
    for _,item in ipairs(row.items) do total=total+item.weight end
    local pick=random()*total
    for _,item in ipairs(row.items) do
        pick=pick-item.weight
        if pick<0 then
            return M.gemQuality(item.id,item.flawlessId,cfg,random),item.count
        end
    end
end
return M
