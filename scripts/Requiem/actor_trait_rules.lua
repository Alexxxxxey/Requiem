-- Pure declarative trait resolver shared by LOAD, local passives and combat.
-- Tags describe actors; only explicitly configured packages grant mechanics.
local balance = require('scripts.Requiem.balance_config')
local M = {}
local function lower(v) return string.lower(tostring(v or '')) end
local function copy(v)
    if type(v) ~= 'table' then return v end
    local out={};for k,x in pairs(v) do out[k]=copy(x) end;return out
end
local function sortedKeys(t)
    local out={};for k in pairs(t or {}) do out[#out+1]=k end
    table.sort(out);return out
end
local function merge(dst, src)
    for k,v in pairs(src or {}) do
        if v == false then dst[k]=nil
        elseif type(v)=='table' then
            if type(dst[k])~='table' then dst[k]={} end
            merge(dst[k],v)
        else dst[k]=v end
    end
end
local function tagSet(tags)
    local set={}
    for k,v in pairs(tags or {}) do
        local tag=type(k)=='number' and v or (v==true and k or nil)
        if tag then set[lower(tag)]=true end
    end
    return set
end
local function categoryMatches(def, tags, descriptor)
    if def.kind and lower(def.kind)~=lower((descriptor or {}).kind) then return false end
    if def.tag and not tags[lower(def.tag)] then return false end
    for _,tag in ipairs(def.allTags or {}) do if not tags[lower(tag)] then return false end end
    if def.anyTags then
        local found=false
        for _,tag in ipairs(def.anyTags) do if tags[lower(tag)] then found=true end end
        if not found then return false end
    end
    for _,tag in ipairs(def.excludeTags or {}) do if tags[lower(tag)] then return false end end
    return true
end
local function abilityId(key, magnitude)
    return 'req_trait_'..lower(key)..'_'..tostring(magnitude):gsub('%.','p'):gsub('%-','m')
end

-- A factory permits isolated contract tests without changing the live catalog.
function M.newResolver(cfg, animals)
    cfg,animals=cfg or {},animals or {}
    local api={}
    local function apply(out, package)
        if not package then return end
        out.managed=true
        merge(out.passives,package.passives)
        merge(out.attack,package.attack)
        for _,id in ipairs(package.nativeSpellRemovals or {}) do
            out.removalSet[lower(id)]=true
        end
    end
    local function applySpecies(out, key, visiting)
        local package=(cfg.speciesPackages or {})[key]
        if not package then return end
        assert(not visiting[key], 'Cyclic actor trait species inheritance: '..tostring(key))
        visiting[key]=true
        if package.inherits then applySpecies(out,package.inherits,visiting) end
        apply(out,package);visiting[key]=nil
    end
    function api.resolve(recordId,tags,descriptor)
        local id=lower(recordId)
        local out={recordId=id,managed=false,passives={},attack={},removalSet={}}
        if cfg.enabled==false then
            out.nativeSpellRemovals={};out.passiveAbilities={};out.removalSet=nil
            return out
        end
        if tags==nil and descriptor then
            local d=copy(descriptor);d.id=d.id or id
            tags=require('scripts.Requiem.actor_tag_rules').classify(d)
        end
        local set=tagSet(tags)
        -- Category order is explicit configuration order, never pairs() order.
        for _,package in ipairs(cfg.categoryPackages or {}) do
            if categoryMatches(package,set,descriptor) then apply(out,package) end
        end
        local source=animals.enabled~=false and (animals.sourceProfiles or {})[id] or nil
        if source then
            out.family=source.family
            out.species=(cfg.familySpecies or {})[source.family] or source.family
            out.variant=source.variant
            applySpecies(out,out.species,{})
            if source.variant then apply(out,(cfg.variantPackages or {})[source.variant]) end
        end
        apply(out,(cfg.individualPackages or {})[id])
        local onHit=out.attack.onHit
        if onHit then
            local proc=(cfg.onHitProcs or {})[onHit.procId]
            if proc then
                onHit.spellId=proc.spellId
            else
                error('Undefined actor trait on-hit proc: '..tostring(onHit.procId))
            end
        end
        out.passiveAbilities={}
        for _,key in ipairs(sortedKeys(out.passives)) do
            local magnitude=tonumber(out.passives[key]) or 0
            if magnitude>0 then
                assert((cfg.passiveEffects or {})[key], 'Unknown actor passive: '..tostring(key))
                out.passiveAbilities[#out.passiveAbilities+1]=abilityId(key,magnitude)
            end
        end
        out.nativeSpellRemovals=sortedKeys(out.removalSet);out.removalSet=nil
        return out
    end
    function api.passiveDefinitions()
        local definitions={}
        local function collect(package)
            for key,value in pairs((package or {}).passives or {}) do
                local magnitude=tonumber(value) or 0
                if magnitude>0 then
                    local effect=assert((cfg.passiveEffects or {})[key], 'Unknown actor passive: '..tostring(key))
                    local id=abilityId(key,magnitude)
                    definitions[id]={id=id,key=key,magnitude=magnitude,effect=copy(effect),nameKey=effect.nameKey}
                end
            end
        end
        for _,p in ipairs(cfg.categoryPackages or {}) do collect(p) end
        for _,key in ipairs({'speciesPackages','variantPackages','individualPackages'}) do
            for _,p in pairs(cfg[key] or {}) do collect(p) end
        end
        local list={};for _,id in ipairs(sortedKeys(definitions)) do list[#list+1]=definitions[id] end
        return list
    end
    return api
end
local resolver=M.newResolver(balance.actorTraits,((balance.creatures or {}).animalBalance))
M.resolve=resolver.resolve
M.passiveDefinitions=resolver.passiveDefinitions
function M.onHitProc(id) return (balance.actorTraits.onHitProcs or {})[id] end
function M.config() return balance.actorTraits or {} end
return M
