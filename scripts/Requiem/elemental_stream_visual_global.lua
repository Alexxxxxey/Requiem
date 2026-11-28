---@omw-context global
-- One visual owner for Requiem-owned elemental and Sun projectiles. VFX are
-- presentation only: no SFP projectile and no native active spell is launched.
local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local cfg = require('scripts.Requiem.balance_config').destructionStreams
local bolts = require('scripts.Requiem.balance_config').destructionProjectiles
local adept = require('scripts.Requiem.balance_config').destructionAdept
local expert = require('scripts.Requiem.balance_config').destructionExpert
local master = require('scripts.Requiem.balance_config').masterDestruction
local sun = require('scripts.Requiem.balance_config').restorationSun
if not cfg.ownedDelivery.enabled then return {} end

local active = {}
local models = {}
local warned = {}

local function visualRecord(id)
    if type(id) ~= 'string' or id == '' then return nil end
    local key = id:lower()
    return (types.Static and types.Static.records and (types.Static.records[key] or types.Static.records[id]))
        or (types.Weapon and types.Weapon.records and (types.Weapon.records[key] or types.Weapon.records[id]))
end

local function spellDefinition(spellId)
    local weapon=require('scripts.Requiem.bow_enchantments').weaponDefinition(spellId)
    if weapon then return weapon,true end
    for publicId, def in pairs(cfg.spells) do
        if spellId == publicId..'_segment' or spellId == publicId..'_empowered_segment' then
            return def
        end
    end
    for publicId,def in pairs(bolts.spells) do
        if spellId==publicId..'_bolt' or spellId==publicId..'_empowered_bolt' then
            return def,true
        end
    end
    for publicId,def in pairs(adept.spells) do
        if spellId==publicId..'_bolt' or spellId==publicId..'_empowered_bolt' then
            return def,true
        end
    end
    for publicId,def in pairs(sun.spells) do
        if spellId==publicId..'_bolt' or spellId==publicId..'_empowered_bolt' then
            return def,true
        end
    end
    if spellId=='requiem_firenova_nova' or spellId=='requiem_firenova_empowered_nova' then
        return expert.firenova,true
    end
    if spellId=='requiem_fire_storm_nova' then return master.fireStorm,true end
end

local function visualModels(spellId)
    local def,isBolt = spellDefinition(spellId)
    if not def then return nil end
    if models[spellId] then return models[spellId] end
    local effect = core.magic.effects.records[def.effect]
    local element=def.element or def.damageType
    local proper = element:sub(1, 1):upper()..element:sub(2)
    local bolt = visualRecord(def.boltStaticId) or visualRecord(effect and effect.bolt)
        or visualRecord('VFX_'..proper..'Bolt')
    local hit = visualRecord(def.hitStaticId) or visualRecord(effect and (effect.hitStatic or effect.hitVfx))
        or visualRecord('VFX_'..proper..'Hit')
    local areaIds={fire='VFX_DestructArea',frost='VFX_FrostArea',shock='VFX_LightningArea'}
    local area = visualRecord(def.areaStaticId) or visualRecord(effect and effect.areaStatic)
        or visualRecord(areaIds[def.element])
    local boltModel = bolt and bolt.model or false
    if def.element == 'fire' and cfg.experimentalFireVfx then
        boltModel = cfg.fireBoltModel
    end
    if isBolt and def.boltModel then boltModel = def.boltModel end
    local found = {bolt=boltModel,hit=hit and hit.model or false,
        area=area and area.model or false,beam=def.beamModel,
        particle=effect and effect.particle or '',element=def.element,
        preserveTextures=def.preserveVfxTextures,preserveHitTextures=def.preserveHitTextures,
        scale=def.visualScale or (isBolt and bolts.visualScale) or cfg.ownedDelivery.visualScale}
    models[spellId] = found
    if not found.bolt and not def.hitscan and not warned[def.effect] then
        warned[def.effect] = true
        print('[Requiem:ElementalStream] BOLT_VFX_UNAVAILABLE | effect='..def.effect)
    elseif def.boltStaticId and not warned[def.effect] then
        warned[def.effect] = true
        print('[Requiem:ElementalStream] BOLT_MODEL | effect='..def.effect
            ..' | static='..def.boltStaticId..' | model='..tostring(found.bolt))
    end
    return found
end

local function remove(id)
    if not active[id] then return end
    pcall(world.vfx.remove, id)
    active[id] = nil
end

local function stop(id)
    if type(id) ~= 'string' or not active[id] then return end
    local entry = active[id]
    local earliest = entry.started + (tonumber(cfg.ownedDelivery.minimumBoltVisibilitySeconds) or 0)
    if core.getSimulationTime() < earliest then
        entry.retireAt = earliest
    else
        remove(id)
    end
end

local function move(data)
    if type(data) ~= 'table' or type(data.id) ~= 'string'
        or not data.id:find('^requiem_stream_bolt_') or not data.position then return end
    local visual = visualModels(data.spellId)
    if not visual or not visual.bolt then return end
    local previous = active[data.id]
    local started = previous and previous.started or core.getSimulationTime()
    remove(data.id)
    local options={loop=true,vfxId=data.id,scale=visual.scale,useAmbientLight=true}
    if not visual.preserveTextures then options.particleTextureOverride=tostring(visual.particle) end
    local ok, err = pcall(world.vfx.spawn, visual.bolt, data.position,options)
    if ok then
        active[data.id] = {started=started,last=core.getSimulationTime()}
    elseif not warned[data.spellId] then
        warned[data.spellId] = true
        print('[Requiem:ElementalStream] BOLT_VFX_FAILED | spell='..tostring(data.spellId)
            ..' | '..tostring(err))
    end
end

local function impact(data)
    if type(data) ~= 'table' or not data.position then return end
    local visual = visualModels(data.spellId)
    if visual and visual.hit then
        local options={loop=false,scale=data.scale or 1}
        if not visual.preserveHitTextures then options.particleTextureOverride=tostring(visual.particle) end
        pcall(world.vfx.spawn, visual.hit, data.position,options)
    end
end

local function collision(data)
    if type(data) ~= 'table' or not data.position then return end
    local visual = visualModels(data.spellId)
    if visual and visual.area then
        pcall(world.vfx.spawn,visual.area,data.position,
            {loop=false,scale=(data.scale or 1)*((spellDefinition(data.spellId) or {}).collisionVisualScaleMultiplier
                or bolts.areaCollisionVisualScaleMultiplier),
                useAmbientLight=true})
    end
end

local function nova(data)
    if type(data)~='table' or not data.position then return end
    local visual=visualModels(data.spellId)
    if not visual or not visual.area then return end
    local def=spellDefinition(data.spellId)
    local options={loop=false,scale=def.visualScale,useAmbientLight=true}
    pcall(world.vfx.spawn,visual.area,data.position,options)
end

local beams={}
local function beamStop(data)
    local token=type(data)=='table' and data.token
    local beam=token and beams[token]
    if not beam then return end
    for _,id in ipairs(beam.ids) do remove(id) end
    beams[token]=nil
end

local function beamUpdate(data)
    if type(data)~='table' or not data.token or not data.origin or not data.endpoint then return end
    local def=spellDefinition(data.spellId)
    local visual=visualModels(data.spellId)
    if not def or not visual or not visual.beam then return end
    local now=core.getSimulationTime()
    local beam=beams[data.token]
    if beam and now-beam.last<(def.beamVisualInterval or expert.channels.beamVisualInterval) then return end
    if beam then beamStop({token=data.token}) end
    beam={ids={},last=now}
    beams[data.token]=beam
    local length=(data.endpoint-data.origin):length()
    if length<1 then return end
    local points=def.beamPoints or expert.channels.beamPoints
    for index=1,points do
        local id='requiem_lightning_ray_'..tostring(data.token)..'_'..index
        local fraction=(index-1)/(points-1)
        local position=data.origin+(data.endpoint-data.origin)*fraction
        local options={loop=true,vfxId=id,scale=def.beamScale or expert.channels.beamScale,
            useAmbientLight=true}
        options.particleTextureOverride=tostring(visual.particle)
        local ok=pcall(world.vfx.spawn,visual.beam,position,options)
        if ok then
            active[id]={started=now,last=now,beam=true}
            beam.ids[#beam.ids+1]=id
        end
    end
end

local function clear()
    for id in pairs(active) do remove(id) end
    beams={}
end

return {eventHandlers={
    RequiemElementalStreamVisualMove=move,
    RequiemElementalStreamVisualStop=stop,
    RequiemElementalStreamVisualImpact=impact,
    RequiemElementalStreamVisualCollision=collision,
    RequiemElementalNovaVisual=nova,
    RequiemElementalBeamUpdate=beamUpdate,
    RequiemElementalBeamStop=beamStop,
},engineHandlers={
    onUpdate=function()
        if core.isWorldPaused() then return end
        local now=core.getSimulationTime()
        for token,beam in pairs(beams) do
            if now-beam.last>expert.channels.beamVisualInterval*4 then beamStop({token=token}) end
        end
        for id, entry in pairs(active) do
            if (entry.retireAt and now >= entry.retireAt)
                or (not entry.beam and now-entry.last > cfg.ownedDelivery.visualUpdateInterval*4) then remove(id) end
        end
    end,
    onLoad=clear,
}}
