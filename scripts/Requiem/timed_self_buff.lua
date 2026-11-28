-- Native ActiveSpells owns lifetime/save/dispel. Pure bonuses use existing resolvers.
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local duration=require('scripts.Requiem.alteration_perks')
local M={}
function M.config(id)
    local meta=catalog.get(id)
    if meta and meta.tags and meta.tags.pureBuff then return balance.magic.alteration.spells[id],meta end
end
function M.effectId(id,key)
    return id .. '_' .. key:lower()
end
local aliases
function M.effectAliases(key)
    if not aliases then
        aliases={}
        for _,meta in ipairs(catalog.implemented())do
            local cfg=M.config(meta.id)
            if cfg then for _,effectKey in ipairs(cfg.effectKeys)do
                aliases[effectKey]=aliases[effectKey] or {}
                table.insert(aliases[effectKey],M.effectId(meta.id,effectKey))
            end end
        end
    end
    return aliases[key] or {}
end
function M.preview(id,empowered,hasPerk)
    local cfg,meta=M.config(id)
    if not cfg then return nil end
    local stable=duration.multiplier(id,'timed',hasPerk)~=1
    return {duration=duration.duration(id,cfg.duration,hasPerk), values=cfg[empowered and 'empowered' or 'normal'],
        offset=(stable and #cfg.effectKeys*2 or 0)+(empowered and #cfg.effectKeys or 0), tag=meta.logTag}
end
function M.effects(id,range)
    local effects={}
    local cfg=M.config(id)
    for _,stable in ipairs({false,true})do for _,emp in ipairs({false,true})do
        local p=M.preview(id,emp,function()return stable end)
        for _,key in ipairs(cfg.effectKeys)do
            local magnitude=p.values[key]
            effects[#effects+1]={id=M.effectId(id,key),range=range,
                duration=p.duration,magnitudeMin=magnitude,magnitudeMax=magnitude}
        end
    end end
    return effects
end
function M.apply(actor,id,empowered,hasPerk)
    local active=require('openmw.types').Actor.activeSpells(actor)
    local cfg=M.config(id)
    local p=M.preview(id,empowered,hasPerk)
    local old
    local removeIds={}
    -- Compare this spell's source, never the aggregate bonuses from other items.
    for _,spell in pairs(active)do if spell.id==id then
        if spell.activeSpellId then removeIds[#removeIds+1]=spell.activeSpellId end
        for _,effect in pairs(spell.effects or {})do
            if effect.id==M.effectId(id,cfg.effectKeys[1])
                or effect.id==balance.pureBonuses.effects[cfg.effectKeys[1]].id then
                local value=tonumber(effect.magnitudeThisFrame) or tonumber(effect.maxMagnitude) or 0
                old=math.max(old or 0,value)
            end
        end
    end end
    local log=require('scripts.Requiem.debug_log')
    if old and old>p.values[cfg.effectKeys[1]] then
        log.print('[Requiem:'..p.tag..'] IGNORE | weaker recast')
        return true,'ignored'
    end
    local indices={}
    for i=1,#cfg.effectKeys do indices[i]=p.offset+i-1 end
    -- Different effect indices can merge even with stackable=false in OpenMW.
    -- Remove only this source and enqueue replacement in the same release;
    -- the shared resource resolver observes the net bonus on its next update.
    for _,activeId in ipairs(removeIds)do active:remove(activeId)end
    active:add({id=id,effects=indices,caster=actor,stackable=false,
        ignoreResistances=true,ignoreReflect=true,ignoreSpellAbsorption=true})
    if old then log.print('[Requiem:'..p.tag..'] REPLACE | old='..
        (old>cfg.normal[cfg.effectKeys[1]] and 'empowered' or 'normal')..' | new='..(empowered and 'empowered' or 'normal')) end
    log.print(string.format('[Requiem:%s] APPLY | empowered=%s | health=+%s | carry=+%s | h2h=+%s | duration=%s',
        p.tag,tostring(empowered),p.values.maxHealth,p.values.carryWeight,p.values.handToHandDamage,p.duration))
    return true,'applied'
end
local observed={}
function M.observe(actor)
    local log=require('scripts.Requiem.debug_log')
    if not log.enabled() then return end
    local current={}
    for _,spell in pairs(require('openmw.types').Actor.activeSpells(actor))do
        local cfg,meta=M.config(spell.id)
        if cfg then current[spell.id]=meta.logTag end
    end
    for id,tag in pairs(observed)do if not current[id]then log.print('[Requiem:'..tag..'] EXPIRE')end end
    observed=current
end
return M
