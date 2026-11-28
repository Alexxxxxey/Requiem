-- Pure, developer-only property heuristics. Never used for crime or AI.
local M={}

local upper='АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ'
local lower='абвгдеёжзийклмнопрстуфхцчшщъыьэюя'

local function fold(value)
    local s=tostring(value or ''):lower()
    -- LuaJIT string.lower is ASCII-only on some platforms; fold Russian names too.
    for i=1,#upper,2 do s=s:gsub(upper:sub(i,i+1),lower:sub(i,i+1)) end
    return s
end

local function normalize(value)
    return fold(value):gsub('[%p%c%s_]+',' '):gsub('^%s+',''):gsub('%s+$','')
end

local function utf8Length(value)
    local _,n=tostring(value):gsub('[^\128-\191]','')
    return n
end

local function utf8Prefix(value,characters)
    local seen=0
    for i=1,#value do
        local byte=value:byte(i)
        if byte<128 or byte>191 then
            seen=seen+1
            if seen>characters then return value:sub(1,i-1) end
        end
    end
    return value
end

local function tokenSet(value)
    local result={}
    for token in normalize(value):gmatch('%S+') do result[token]=true end
    return result
end

local function containsAny(value,tokens)
    local s=fold(value)
    for _,token in ipairs(tokens or {}) do
        if s:find(fold(token),1,true) then return true,token end
    end
    return false,nil
end

local function containsWord(value,tokens)
    local words=tokenSet(value)
    for _,token in ipairs(tokens or {}) do
        if words[normalize(token)] then return true,token end
    end
    return false,nil
end

function M.nameMatch(cellName,npcName,recordId,cfg)
    local cell=normalize(cellName)
    if cell=='' then return 'NONE','empty-cell-name' end
    local candidates={{'displayName',normalize(npcName)},{'recordId',normalize(recordId)}}
    for _,candidate in ipairs(candidates) do
        if candidate[2]~='' and cell:find(candidate[2],1,true) then
            return 'FULL',candidate[1]
        end
    end
    local words=tokenSet(cell)
    local ignored={}
    for _,token in ipairs(cfg.nameMatchIgnoredTokens or {}) do ignored[normalize(token)]=true end
    local minimum=math.max(1,tonumber(cfg.minPartialNameTokenCharacters) or 1)
    local suffix=math.max(0,tonumber(cfg.maxPartialNameSuffixCharacters) or 0)
    for _,candidate in ipairs(candidates) do
        for token in candidate[2]:gmatch('%S+') do
            local length=utf8Length(token)
            if length>=minimum and not ignored[token] then
                if words[token] then return 'PARTIAL',candidate[1]..':'..token end
                local stem=utf8Prefix(token,math.max(minimum,length-suffix))
                for cellWord in pairs(words) do
                    if math.abs(utf8Length(cellWord)-length)<=suffix
                        and cellWord:sub(1,#stem)==stem then
                        return 'PARTIAL',candidate[1]..':stem:'..stem
                    end
                end
            end
        end
    end
    return 'NONE','no-name-token'
end

function M.furnitureKind(recordId,displayName,model,cfg)
    local source=table.concat({tostring(recordId or ''),tostring(displayName or ''),
        tostring(model or '')},' ')
    local bed,token=containsWord(source,cfg.bedTokens)
    if bed then return 'bed',token end
    local furniture,other=containsWord(source,cfg.furnitureTokens)
    if furniture then return 'furniture',other end
    return nil,nil
end

function M.npcRole(services,classId,cfg)
    local list={}
    for key,offered in pairs(services or {}) do
        if offered==true then list[#list+1]=tostring(key) end
    end
    table.sort(list)
    local innkeeper=containsAny(classId,cfg.innkeeperClassTokens)
    if innkeeper then return 'innkeeper',list end
    if services and (services.Barter or services.Weapon or services.Armor
        or services.Clothing or services.Potions or services.Misc) then
        return 'merchant',list
    end
    if #list>0 then return 'service-provider',list end
    return 'no-service',list
end

function M.hypothesis(report,cfg)
    local categories=report.categories or {}
    local personal,faction,personalBeds,unreadable=0,0,0,0
    for _,category in pairs(categories) do
        unreadable=unreadable+(category.unreadable or 0)
        personalBeds=personalBeds+(category.personalBeds or 0)
        for _,owner in ipairs(category.owners or {}) do
            if owner.recordId then personal=personal+owner.count end
            if owner.factionId then faction=faction+owner.count end
        end
    end
    local serviceNpcs,fullMatches=0,0
    for _,npc in ipairs(report.npcs or {}) do
        if npc.enabled~=false then
            if #(npc.services or {})>0 then serviceNpcs=serviceNpcs+1 end
            if npc.match=='FULL' then fullMatches=fullMatches+1 end
        end
    end
    local hospitality,hospitalityToken=containsAny(report.cellName,cfg.hospitalityCellTokens)
    local factionName,factionToken=containsAny(report.cellName,cfg.factionCellTokens)
    local evidence={
        'serviceNPC='..serviceNpcs,'fullNameMatch='..fullMatches,
        'personalOwned='..personal,'personalBeds='..personalBeds,
        'factionOwned='..faction,'ownershipUnreadable='..unreadable,
        'scanErrors='..#(report.scanErrors or {}),
    }
    if hospitality then evidence[#evidence+1]='hospitalityNameToken='..tostring(hospitalityToken) end
    if factionName then evidence[#evidence+1]='factionNameToken='..tostring(factionToken) end
    local value='UNKNOWN'
    if (faction>0 or factionName) and not (personalBeds>0 and serviceNpcs>0) then
        value='FACTION'
    elseif serviceNpcs>0 and personalBeds>0 and not hospitality then
        value='MIXED'
    elseif serviceNpcs>0 or hospitality then
        value='PUBLIC_BUSINESS'
    elseif fullMatches>0 or personalBeds>0 or personal>0 then
        value='PRIVATE'
    end
    local confidence=(unreadable>0 or #(report.scanErrors or {})>0) and 'LOW_INCOMPLETE' or 'PROVISIONAL'
    return value,evidence,confidence
end

return M
