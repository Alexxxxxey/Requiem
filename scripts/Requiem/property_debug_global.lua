---@omw-context global
-- Temporary, read-only property survey for entered interiors (OpenMW 0.51).
local core=require('openmw.core')
local world=require('openmw.world')
local types=require('openmw.types')
local config=require('scripts.Requiem.balance_config').propertyDebug or {}
local rules=require('scripts.Requiem.property_debug_rules')
local catalog=require('scripts.Requiem.property_catalog')

local TAG='[Requiem:PropertyDebug]'
local lastCellId,pendingCell,pendingTime=nil,nil,0
local ITEM_TYPES={'Weapon','Armor','Clothing','Potion','Ingredient','Miscellaneous',
    'Book','Apparatus','Lockpick','Probe','Repair','Light'}

local function clean(value)
    return tostring(value==nil and '-' or value):gsub('[\r\n|]',' ')
end

local function say(part)
    print(TAG..' | '..part)
end

local function safe(fn)
    local ok,result=pcall(fn)
    return ok,result
end

local function player()
    local ok,value=safe(function() return world.players[1] end)
    return ok and value or nil
end

local function playerCell()
    local actor=player()
    if not actor then return nil end
    local ok,cell=safe(function() return actor.cell end)
    return ok and cell or nil
end

local function newCategory()
    return {total=0,totalUnits=0,owned=0,unowned=0,unreadable=0,
        unownedUnits=0,personalBeds=0,beds=0,furniture=0,disabled=0,
        ownerMap={},owners={},errors={},scanErrors={}}
end

local function addError(category,recordId,error)
    category.unreadable=category.unreadable+1
    if #category.errors<(tonumber(config.maxReadErrorExamples) or 0) then
        category.errors[#category.errors+1]='record='..clean(recordId)..' error='..clean(error)
    end
end

local function ownerOf(object)
    local ok,owner=safe(function() return object.owner end)
    if not ok then return nil,'owner-proxy: '..tostring(owner) end
    if owner==nil then return nil,'owner-proxy missing' end
    local okId,id=safe(function() return owner.recordId end)
    local okFaction,faction=safe(function() return owner.factionId end)
    local okRank,rank=safe(function() return owner.factionRank end)
    if not okId or not okFaction or not okRank then
        return nil,'owner-field-read-failed recordId='..tostring(okId)
            ..' factionId='..tostring(okFaction)..' factionRank='..tostring(okRank)
    end
    if id=='' then id=nil end
    if faction=='' then faction=nil end
    return {recordId=id,factionId=faction,factionRank=rank},nil
end

local function objectId(object)
    local ok,id=safe(function() return object.recordId end)
    return ok and tostring(id or '?') or '?'
end

local function addObject(category,object,subtype)
    local id=objectId(object)
    local okCount,count=safe(function() return object.count end)
    local units=okCount and math.max(1,math.floor(tonumber(count) or 1)) or 1
    category.total=category.total+1
    category.totalUnits=category.totalUnits+units
    if subtype=='bed' then category.beds=category.beds+1
    elseif subtype=='furniture' then category.furniture=category.furniture+1 end
    local okEnabled,enabled=safe(function() return object.enabled end)
    if okEnabled and enabled==false then category.disabled=category.disabled+1 end
    local owner,error=ownerOf(object)
    if error then addError(category,id,error);return end
    if not owner.recordId and not owner.factionId then
        category.unowned=category.unowned+1
        category.unownedUnits=category.unownedUnits+units
        return
    end
    category.owned=category.owned+1
    if subtype=='bed' and owner.recordId then
        category.personalBeds=category.personalBeds+1
    end
    local key=tostring(owner.recordId or '')..'\0'..tostring(owner.factionId or '')
        ..'\0'..tostring(owner.factionRank or '')
    local group=category.ownerMap[key]
    if not group then
        group={recordId=owner.recordId,factionId=owner.factionId,
            factionRank=owner.factionRank,count=0,units=0,examples={}}
        category.ownerMap[key]=group
        category.owners[#category.owners+1]=group
    end
    group.count=group.count+1
    group.units=group.units+units
    if #group.examples<(tonumber(config.maxExamplesPerOwner) or 0) then
        group.examples[#group.examples+1]=id
    end
end

local function getAll(cell,typeName,report)
    local kind=types[typeName]
    if not kind then
        report.scanErrors[#report.scanErrors+1]=typeName..': type unavailable'
        return nil
    end
    local ok,objects=safe(function() return cell:getAll(kind) end)
    if not ok or not objects then
        report.scanErrors[#report.scanErrors+1]=typeName..': '..clean(objects)
        return nil
    end
    return objects
end

local function scanObjects(cell,typeName,category,report,filter)
    local objects=getAll(cell,typeName,report)
    if not objects then category.scanErrors[#category.scanErrors+1]=typeName;return end
    local ok,err=pcall(function()
        for _,object in pairs(objects) do
            if filter then
                local subtype=filter(object,typeName)
                if subtype then addObject(category,object,subtype) end
            else
                addObject(category,object,nil)
            end
        end
    end)
    if not ok then
        category.scanErrors[#category.scanErrors+1]=typeName
        report.scanErrors[#report.scanErrors+1]=typeName..': iteration '..clean(err)
    end
end

local function furniture(object,typeName)
    local recordType=types[typeName]
    local ok,record=safe(function() return recordType.record(object) end)
    local name,model=nil,nil
    if ok and record then
        local okName,value=safe(function() return record.name end)
        if okName then name=value end
        local okModel,path=safe(function() return record.model end)
        if okModel then model=path end
    end
    return rules.furnitureKind(objectId(object),name,model,config)
end

local function scanNpcs(cell,report)
    local objects=getAll(cell,'NPC',report)
    if not objects then return end
    local ok,err=pcall(function()
        for _,npc in pairs(objects) do
            local id=objectId(npc)
            local okRecord,record=safe(function() return types.NPC.record(npc) end)
            local name,class,services='?','?',{}
            if okRecord and record then
                local okName,value=safe(function() return record.name end)
                if okName then name=tostring(value or '') end
                local okClass,valueClass=safe(function() return record.class end)
                if okClass then class=tostring(valueClass or '') end
                local okServices,valueServices=safe(function() return record.servicesOffered end)
                if okServices and valueServices then services=valueServices end
            else
                report.scanErrors[#report.scanErrors+1]='NPC record unreadable: '..id..' '..clean(record)
            end
            local okRole,roleData=safe(function()
                local r,l=rules.npcRole(services,class,config)
                return {r,l}
            end)
            local role,list
            if okRole then role,list=roleData[1],roleData[2]
            else
                report.scanErrors[#report.scanErrors+1]='NPC services unreadable: '..id..' '..clean(roleData)
                role,list='unknown',{}
            end
            local displayMatch,displaySource=rules.nameMatch(report.displayName~='' and report.displayName or report.cellName,name,nil,config)
            local recordMatch,recordSource=rules.nameMatch(report.cellName,nil,id,config)
            local match,source=displayMatch,displaySource
            local priority={NONE=0,PARTIAL=1,FULL=2}
            if priority[recordMatch]>priority[displayMatch] then
                match,source=recordMatch,recordSource
            end
            local okEnabled,enabled=safe(function() return npc.enabled end)
            report.npcs[#report.npcs+1]={recordId=id,name=name,class=class,
                services=list,role=role,match=match,matchSource=source,
                displayNameMatch=displayMatch,recordIdMatch=recordMatch,
                enabled=not okEnabled or enabled~=false}
        end
    end)
    if not ok then report.scanErrors[#report.scanErrors+1]='NPC iteration: '..clean(err) end
    table.sort(report.npcs,function(a,b) return a.recordId<b.recordId end)
end

local function snapshot(cell)
    local report={cellName=tostring(cell.name or ''),cellId=tostring(cell.id or ''),
        displayName=tostring(cell.displayName or ''),npcs={},scanErrors={},
        categories={doors=newCategory(),containers=newCategory(),
            beds_furniture=newCategory(),loose_items=newCategory()}}
    scanNpcs(cell,report)
    scanObjects(cell,'Door',report.categories.doors,report)
    scanObjects(cell,'Container',report.categories.containers,report)
    scanObjects(cell,'Activator',report.categories.beds_furniture,report,furniture)
    scanObjects(cell,'Static',report.categories.beds_furniture,report,furniture)
    for _,typeName in ipairs(ITEM_TYPES) do
        scanObjects(cell,typeName,report.categories.loose_items,report)
    end
    return report
end

local function writeCategory(name,category)
    table.sort(category.owners,function(a,b)
        return (a.recordId or '')..(a.factionId or '')<(b.recordId or '')..(b.factionId or '')
    end)
    say('OWNERSHIP | category='..name..' | refs='..category.total
        ..' | units='..category.totalUnits..' | owned='..category.owned
        ..' | unowned='..category.unowned..' | unownedUnits='..category.unownedUnits
        ..' | unreadable='..category.unreadable..' | disabled='..category.disabled
        ..' | scanComplete='..tostring(#category.scanErrors==0)
        ..(name=='beds_furniture' and (' | beds='..category.beds
            ..' | furniture='..category.furniture) or ''))
    for _,owner in ipairs(category.owners) do
        say('OWNER | category='..name..' | owner.recordId='..clean(owner.recordId)
            ..' | owner.factionId='..clean(owner.factionId)
            ..' | owner.factionRank='..clean(owner.factionRank)
            ..' | refs='..owner.count..' | units='..owner.units
            ..' | examples='..clean(table.concat(owner.examples,',')))
    end
    for _,error in ipairs(category.errors) do
        say('OWNERSHIP_READ_ERROR | category='..name..' | '..error)
    end
end

local function writeReport(report,reason)
    say('BEGIN | reason='..reason..' | cell='..clean(report.cellName)
        ..' | displayName='..clean(report.displayName)..' | cellId='..clean(report.cellId)
        ..' | apiRevision='..clean(core.API_REVISION))
    local entry=catalog.lookup(report.cellId)
    say('CATALOG | kind='..clean(entry.kind)..' | access='..clean(entry.access)
        ..' | proposedAccess='..clean(entry.proposedAccess)..' | reviewStatus='..clean(entry.reviewStatus)
        ..' | owners='..clean(table.concat(entry.ownerNpcIds,','))..' | faction='..clean(entry.factionId)
        ..' | notes='..clean(entry.notes)..' | diagnostic-only=true')
    for _,npc in ipairs(report.npcs) do
        say('NPC | recordId='..clean(npc.recordId)..' | name='..clean(npc.name)
            ..' | class='..clean(npc.class)..' | services='..clean(table.concat(npc.services,','))
            ..' | role='..clean(npc.role)..' | enabled='..tostring(npc.enabled)
            ..' | nameMatch='..npc.match..' | displayNameMatch='..npc.displayNameMatch
            ..' | recordIdMatch='..npc.recordIdMatch
            ..' | matchSource='..clean(npc.matchSource))
    end
    for _,name in ipairs({'doors','containers','beds_furniture','loose_items'}) do
        writeCategory(name,report.categories[name])
    end
    for _,error in ipairs(report.scanErrors) do say('SCAN_ERROR | '..clean(error)) end
    say('LIMITATION | furniture=HEURISTIC_BY_ACTIVATOR_STATIC_ID_NAME_MODEL'
        ..' | static-decor-ownership-may-be-unavailable | not-a-crime-or-trespass-verdict')
    say('LIMITATION | scope=placed-cell-references-only'
        ..' | container-inventories-and-NPC-inventories-not-scanned')
    say('LIMITATION | nameMatch=ASCII_CYRILLIC_CASEFOLD_AND_TOKENS'
        ..' | other-locales-not-fully-casefolded | no-NPC-Schedule-internal-state-read')
    local value,evidence,confidence=rules.hypothesis(report,config)
    say('HYPOTHESIS | result='..value..' | confidence='..confidence
        ..' | evidence='..clean(table.concat(evidence,','))
        ..' | preliminary-only=true')
    say('END | cell='..clean(report.cellName))
end

local function reportNow(reason)
    if config.enabled~=true then return end
    local cell=playerCell()
    if not cell then say('SKIP | reason=no-player-cell');return end
    if cell.isExterior then say('SKIP | reason=exterior | cell='..clean(cell.name));return end
    local ok,result=safe(function() return snapshot(cell) end)
    if ok then
        local logged,err=safe(function() writeReport(result,reason) end)
        if not logged then say('REPORT_ERROR | cell='..clean(cell.name)..' | error='..clean(err)) end
    else say('REPORT_ERROR | cell='..clean(cell.name)..' | error='..clean(result)) end
end

local function onUpdate(dt)
    if config.enabled~=true then return end
    local cell=playerCell()
    local id=cell and tostring(cell.id or cell.name or '') or nil
    if id~=lastCellId then
        lastCellId=id
        pendingCell=cell and not cell.isExterior and id or nil
        pendingTime=0
    end
    if pendingCell and id==pendingCell then
        pendingTime=pendingTime+math.max(0,tonumber(dt) or 0)
        if pendingTime>=(tonumber(config.entryDelaySeconds) or 0) then
            pendingCell=nil
            reportNow('ENTER')
        end
    end
end

local function onCommand()
    pendingCell=nil
    local cell=playerCell()
    lastCellId=cell and tostring(cell.id or cell.name or '') or nil
    reportNow('COMMAND')
end

local function reset()
    lastCellId,pendingCell,pendingTime=nil,nil,0
end

return {engineHandlers={onUpdate=onUpdate,onInit=reset,onLoad=reset},
    eventHandlers={RequiemPropertyDebugReport=onCommand}}
