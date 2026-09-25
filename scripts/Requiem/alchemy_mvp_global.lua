---@omw-context global
-- Morrowind Requiem v0.96z80zq ALCHEMY GLOBAL AUTHORITY
-- FinalTier = min(IngredientCap, PerkCap, MortarCap, RetortCap, AlembicCap, CalcinatorCap).

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local data = require('scripts.Requiem.alchemy_mvp_data')
local effectCatalog = require('scripts.Requiem.alchemy_mvp_effects')
local potionCatalog = require('scripts.Requiem.potion_catalog')
local quality = require('scripts.Requiem.alchemy_quality')

local Actor = types.Actor
local Player = types.Player
local NPC = types.NPC
local Apparatus = types.Apparatus
local cfg = balance.alchemyMvp or {}
local TAG = '[Requiem:AlchemyMVP] '
local L = core.l10n('Requiem')
local playerCanBrew = false
local playerPotionPerkCap = cfg.defaultPerkCap or 'bargain'
local playerPoisonPerkCap = cfg.defaultPerkCap or 'bargain'
local generatedPotionCache = {}
local CACHE_SCHEMA = 1
local tierNameKeys = { bargain='AlchemyMvpTierBargain', cheap='AlchemyMvpTierCheap', standard='AlchemyMvpTierStandard', quality='AlchemyMvpTierQuality', exclusive='AlchemyMvpTierExclusive' }

local function lower(v) return string.lower(tostring(v or '')) end
local function skillValue(actor)
    local ok, stat = pcall(NPC.stats.skills.alchemy, actor)
    if not ok or not stat then return 0 end
    return math.max(0, tonumber(stat.modified) or tonumber(stat.base) or 0)
end
local function unlocked(slot, skill)
    local req = tonumber((cfg.slotSkillRequirements or {})[tonumber(slot) or 1]) or 0
    return skill >= req, req
end

local function effectName(effectKey)
    local def=effectCatalog.get(effectKey)
    local rec=def and core.magic.effects.records[def.magicEffectId] or nil
    if rec and rec.name and rec.name~='' then return rec.name end
    return tostring(effectKey)
end

local function ingredientGroups(ingredientIds,skill)
    local groups={}
    for _,recordId in ipairs(ingredientIds or {}) do
        local row=data.get(recordId)
        for _,e in ipairs(row and row.effects or {}) do
            local def=effectCatalog.get(e.key)
            if def and def.supported==true and unlocked(e.slot,skill) then
                local group=groups[e.key]
                if not group then group={key=e.key,entries={}}; groups[e.key]=group end
                group.entries[#group.entries+1]={recordId=recordId,effect=e}
            end
        end
    end
    local out={}
    for key,group in pairs(groups) do
        if #group.entries>=2 then
            table.sort(group.entries,function(a,b)
                local ap,bp=tonumber(a.effect.potency) or 1,tonumber(b.effect.potency) or 1
                if ap~=bp then return ap>bp end
                return tostring(a.recordId)<tostring(b.recordId)
            end)
            group.a=tonumber(group.entries[1].effect.potency) or 1
            group.b=tonumber(group.entries[2].effect.potency) or 1
            group.ingredientTier=data.qualityForPotencies(group.a,group.b)
            out[#out+1]=group
        end
    end
    table.sort(out,function(a,b) return tostring(a.key)<tostring(b.key) end)
    return out
end

local function overallIngredientTier(groups)
    local index=nil
    for _,group in ipairs(groups or {}) do
        local idx=quality.index(group.ingredientTier)
        index=index and math.min(index,idx) or idx
    end
    return quality.key(index or quality.index('bargain'))
end

local function copyPotionEffect(effect)
    local row={
        id=effect.id, range=effect.range, area=tonumber(effect.area) or 0,
        duration=tonumber(effect.duration) or 0,
        magnitudeMin=tonumber(effect.magnitudeMin) or 0,
        magnitudeMax=tonumber(effect.magnitudeMax) or 0,
    }
    if effect.affectedSkill then row.affectedSkill=effect.affectedSkill end
    if effect.affectedAttribute then row.affectedAttribute=effect.affectedAttribute end
    return row
end

local function potionForGroups(groups,tierKey)
    if #groups==1 then
        local id=potionCatalog.recordId(groups[1].key,tierKey)
        if id and types.Potion.records[id] then return id end
        return nil,'potion_record_missing:'..tostring(id)
    end
    local keys={}
    for _,group in ipairs(groups) do keys[#keys+1]=group.key end
    table.sort(keys)
    local signature=tostring(tierKey)..'|'..table.concat(keys,',')
    local cached=generatedPotionCache[signature]
    if cached and types.Potion.records[cached] then return cached end
    local firstId=potionCatalog.recordId(keys[1],tierKey)
    local template=firstId and types.Potion.records[firstId] or nil
    if not template then return nil,'potion_template_missing:'..tostring(firstId) end
    local effects={}
    local names={}
    for _,key in ipairs(keys) do
        local sourceId=potionCatalog.recordId(key,tierKey)
        local source=sourceId and types.Potion.records[sourceId] or nil
        local effect=source and source.effects and source.effects[1] or nil
        if not effect then return nil,'potion_effect_missing:'..tostring(sourceId) end
        effects[#effects+1]=copyPotionEffect(effect)
        names[#names+1]=effectName(key)
    end
    local name=L('AlchemyMvpPotionMultiName',{quality=L(tierNameKeys[tierKey] or tierKey),effects=table.concat(names,' + ')})
    local okDraft,draft=pcall(types.Potion.createRecordDraft,{template=template,name=name,effects=effects,isAutocalc=false})
    if not okDraft or not draft then return nil,'potion_draft_failed:'..tostring(draft) end
    local okRecord,record=pcall(world.createRecord,draft)
    if not okRecord or not record then return nil,'potion_record_create_failed:'..tostring(record) end
    generatedPotionCache[signature]=record.id
    return record.id
end

local function copyCache(src)
    local out={}
    if type(src)~='table' then return out end
    for signature,id in pairs(src) do
        if type(signature)=='string' and type(id)=='string' then out[signature]=id end
    end
    return out
end
local function removeOne(inv, recordId)
    local okList, list = pcall(inv.findAll, inv, recordId)
    if not okList or not list then return false end
    for _, obj in ipairs(list) do
        if (tonumber(obj.count) or 0) > 0 then return pcall(obj.remove, obj, 1) end
    end
    return false
end
local function refund(inv, recordId)
    local ok, obj = pcall(world.createObject, recordId, 1)
    if ok and obj then pcall(obj.moveInto, obj, inv) end
end
local function fail(actor, token, reason)
    if actor then actor:sendEvent('RequiemAlchemyMvpCraftResult', { token=token, ok=false, reason=tostring(reason or 'unknown') }) end
end
local function apparatusInfo(recordId)
    local id = lower(recordId)
    if id == '' then return nil, quality.apparatusCap('', nil) end
    local ok, rec = pcall(Apparatus.record, id)
    if not ok then rec = nil end
    return rec, quality.apparatusCap(id, rec and rec.quality or nil)
end

local function apparatusKind(id)
    id=lower(id)
    for _,kind in ipairs({'mortar','retort','alembic','calcinator'}) do
        if string.find(id,'_'..kind..'_',1,true) then return kind end
    end
    return nil
end

local function validObject(object)
    if not object then return false end
    local ok, valid = pcall(object.isValid, object)
    return ok and valid == true
end

local function isPlayerOwnedRecord(actor, ownerRecordId)
    local id=lower(ownerRecordId)
    local actorId=lower(actor and actor.recordId or 'player')
    return id~='' and (id=='player' or id==actorId)
end

local function factionOwnershipDeniesUse(actor, owner)
    local factionId=owner and owner.factionId
    if not factionId or factionId=='' then return false end
    local okRank, rank=pcall(NPC.getFactionRank,actor,factionId)
    if not okRank or (tonumber(rank) or 0)<=0 then return true end
    local okExpelled, expelled=pcall(NPC.isExpelled,actor,factionId)
    if okExpelled and expelled==true then return true end
    local required=tonumber(owner.factionRank)
    if required==nil then return false end
    return math.max(0,(tonumber(rank) or 0)-1)<required
end

local function worldToolAllowed(actor, object, expectedId, kind)
    if not validObject(object) then return false end
    local okApp,isApp=pcall(Apparatus.objectIsInstance,object)
    if not okApp or isApp~=true then return false end
    local id=lower(object.recordId)
    if id~=lower(expectedId) or apparatusKind(id)~=kind then return false end
    local okDistance,distance=pcall(function() return (object.position-actor.position):length() end)
    if not okDistance or distance>(tonumber(cfg.worldLaboratoryRadius) or 240.0) then return false end
    local okOwner,owner=pcall(function() return object.owner end)
    if okOwner and owner then
        if owner.recordId and owner.recordId~='' and not isPlayerOwnedRecord(actor,owner.recordId) then return false end
        if factionOwnershipDeniesUse(actor,owner) then return false end
    end
    return true
end

local function resolveTool(actor,inv,kind,id,worldObject,required)
    id=lower(id)
    if id=='' then
        if required then return nil,nil,nil,'missing_'..kind end
        return '',nil,quality.apparatusCap('',nil),nil
    end
    if apparatusKind(id)~=kind then return nil,nil,nil,'wrong_'..kind end
    local rec,cap=apparatusInfo(id)
    if not rec then return nil,nil,nil,'missing_record_'..kind end
    local count=0; pcall(function() count=tonumber(inv:countOf(id)) or 0 end)
    if count>0 then return id,rec,cap,nil end
    if worldToolAllowed(actor,worldObject,id,kind) then return id,rec,cap,nil end
    return nil,nil,nil,'unavailable_'..kind
end

local function bestOwnedApparatus(inv, kind)
    local bestId, bestRec, bestQuality = '', nil, -math.huge
    for id, rec in pairs(Apparatus.records) do
        local rid = lower((rec and rec.id) or id)
        if string.find(rid, '_' .. tostring(kind) .. '_', 1, true) then
            local count = 0
            pcall(function() count = tonumber(inv:countOf(rid)) or 0 end)
            if count > 0 then
                local q = tonumber(rec and rec.quality) or 0
                if q > bestQuality then
                    bestId, bestRec, bestQuality = rid, rec, q
                end
            end
        end
    end
    if not bestRec then
        return '', nil, quality.apparatusCap('', nil)
    end
    return bestId, bestRec, quality.apparatusCap(bestId, bestRec.quality)
end
local function onPerkCapChanged(dataIn)
    local actor = dataIn and dataIn.actor
    if not actor or not Player.objectIsInstance(actor) then return end
    playerCanBrew = dataIn.canBrew == true
    playerPotionPerkCap = quality.key(quality.index(dataIn.potionTierKey or dataIn.tierKey or cfg.defaultPerkCap or 'bargain'))
    playerPoisonPerkCap = quality.key(quality.index(dataIn.poisonTierKey or cfg.defaultPerkCap or 'bargain'))
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sPERK CAPS | brew=%s | potionRank=%s cap=%s | poisonRank=%s cap=%s', TAG, tostring(playerCanBrew), tostring(dataIn.potionRank or dataIn.rank or 0), playerPotionPerkCap, tostring(dataIn.poisonRank or 0), playerPoisonPerkCap)) end
    end
end
local function onCraft(dataIn)
    local actor=dataIn and dataIn.actor
    local token=tonumber(dataIn and dataIn.token) or 0
    if not actor or not Player.objectIsInstance(actor) then return fail(actor,token,'not_player') end
    if cfg.enabled~=true then return fail(actor,token,'disabled') end
    if playerCanBrew~=true then return fail(actor,token,'alchemy_fundamentals_required') end

    local ingredientIds={}
    local seen={}
    for _,raw in ipairs(type(dataIn.ingredients)=='table' and dataIn.ingredients or {}) do
        local id=lower(raw)
        if id~='' and not seen[id] then seen[id]=true; ingredientIds[#ingredientIds+1]=id end
    end
    if #ingredientIds<2 or #ingredientIds>4 then return fail(actor,token,'invalid_ingredients') end
    for _,id in ipairs(ingredientIds) do if not data.get(id) then return fail(actor,token,'unsupported_ingredient:'..id) end end

    local inv=Actor.inventory(actor)
    if not inv then return fail(actor,token,'inventory_missing') end
    for _,id in ipairs(ingredientIds) do
        if (tonumber(inv:countOf(id)) or 0)<1 then return fail(actor,token,'ingredients_missing') end
    end

    local apparatusId=lower(dataIn.apparatusId)
    local toolIds=type(dataIn.toolIds)=='table' and dataIn.toolIds or {}
    local worldTools=type(dataIn.worldTools)=='table' and dataIn.worldTools or {}
    if apparatusId=='' then return fail(actor,token,'apparatus_missing') end

    local mortarId,_,mortarTier,mortarErr=resolveTool(actor,inv,'mortar',apparatusId,worldTools.mortar,true)
    if not mortarId then return fail(actor,token,mortarErr or 'mortar_required') end
    local retortId,_,retortTier,retortErr=resolveTool(actor,inv,'retort',toolIds.retort,worldTools.retort,false)
    if retortErr then return fail(actor,token,retortErr) end
    local alembicId,_,alembicTier,alembicErr=resolveTool(actor,inv,'alembic',toolIds.alembic,worldTools.alembic,false)
    if alembicErr then return fail(actor,token,alembicErr) end
    local calcinatorId,_,calcinatorTier,calcinatorErr=resolveTool(actor,inv,'calcinator',toolIds.calcinator,worldTools.calcinator,false)
    if calcinatorErr then return fail(actor,token,calcinatorErr) end

    local skill=skillValue(actor)
    local groups=ingredientGroups(ingredientIds,skill)
    if #groups==0 then return fail(actor,token,'no_common_effect') end
    local ingredientTier=overallIngredientTier(groups)
    -- Current craftable lines are beneficial potions. Harmful weapon-poison
    -- effects remain intentionally unsupported until the dedicated poison-on-hit
    -- gameplay pass, but their independent cap is already published/stored.
    local perkTier=quality.key(quality.index(playerPotionPerkCap))
    local tierKey=quality.finalTier(ingredientTier,perkTier,mortarTier,retortTier,alembicTier,calcinatorTier)
    local potionId,potionErr=potionForGroups(groups,tierKey)
    if not potionId then return fail(actor,token,potionErr or 'potion_record_missing') end

    local consumed={}
    for _,id in ipairs(ingredientIds) do
        if not removeOne(inv,id) then
            for _,refundId in ipairs(consumed) do refund(inv,refundId) end
            return fail(actor,token,'consume_failed:'..id)
        end
        consumed[#consumed+1]=id
    end
    local okCreate,potion=pcall(world.createObject,potionId,1)
    if not okCreate or not potion then
        for _,refundId in ipairs(consumed) do refund(inv,refundId) end
        return fail(actor,token,'potion_create_failed')
    end
    local okMove=pcall(potion.moveInto,potion,inv)
    if not okMove then
        pcall(potion.remove,potion)
        for _,refundId in ipairs(consumed) do refund(inv,refundId) end
        return fail(actor,token,'potion_move_failed')
    end

    local effectKeys={}
    local discovery={}
    for _,group in ipairs(groups) do
        effectKeys[#effectKeys+1]=group.key
        for _,entry in ipairs(group.entries) do
            discovery[#discovery+1]={recordId=entry.recordId,slot=entry.effect.slot,effectKey=group.key}
        end
    end
    if cfg.debugLogging~=false then
        if requiemDebugEnabled() then print(string.format('%sCRAFT MULTI | ingredients=%s | effects=%s | caps ingredient=%s perk=%s mortar=%s retort=%s alembic=%s calcinator=%s -> final=%s | potion=%s',
            TAG,table.concat(ingredientIds,','),table.concat(effectKeys,','),ingredientTier,perkTier,mortarTier,retortTier,alembicTier,calcinatorTier,tierKey,potionId)) end
    end
    actor:sendEvent('RequiemAlchemyMvpCraftResult',{
        token=token,ok=true,tierKey=tierKey,potionId=potionId,effectKeys=effectKeys,discovery=discovery,
        ingredientTier=ingredientTier,perkTier=perkTier,mortarTier=mortarTier,retortTier=retortTier,alembicTier=alembicTier,calcinatorTier=calcinatorTier,
    })
end

local function registerApparatusOverride()
    if cfg.enabled ~= true or cfg.replaceNativeAlchemyUse ~= true then return end
    if not I.ItemUsage or type(I.ItemUsage.addHandlerForType) ~= 'function' then
        if requiemDebugEnabled() then print(TAG .. 'WARNING | ItemUsage unavailable; native Alchemy use not overridden') end
        return
    end
    I.ItemUsage.addHandlerForType(Apparatus, function(apparatus, actor)
        if actor and Player.objectIsInstance(actor) then
            -- Any alchemical apparatus used from inventory opens Requiem's
            -- laboratory. Mortars are still treated as the preferred mortar;
            -- other apparatus simply act as an entry point and the lab resolves
            -- the best complete tool set as usual.
            local recordId = lower(apparatus.recordId)
            actor:sendEvent('RequiemAlchemyMvpOpen', { apparatusId = recordId, source = 'inventory-apparatus' })
            return false
        end
    end)
    if requiemDebugEnabled() then print(TAG .. 'APPARATUS USE OVERRIDE READY | any apparatus opens Requiem Alchemy | all apparatus quality caps active') end
end

local function onSave() return {schema=CACHE_SCHEMA,potionCache=copyCache(generatedPotionCache)} end
local function onLoad(dataIn)
    generatedPotionCache={}
    if type(dataIn)=='table' and tonumber(dataIn.schema)==CACHE_SCHEMA then generatedPotionCache=copyCache(dataIn.potionCache) end
end

if cfg.debugLogging~=false then if requiemDebugEnabled() then print(TAG..'READY | v0.96z80zs | 2-4 ingredients + automatic multi-effect potions + hidden-effect discovery') end end
registerApparatusOverride()
return {
    engineHandlers={onSave=onSave,onLoad=onLoad},
    eventHandlers={RequiemAlchemyMvpCraft=onCraft,RequiemAlchemyPerkCapChanged=onPerkCapChanged},
}
