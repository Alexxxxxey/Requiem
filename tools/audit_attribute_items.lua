-- Read-only offline LOAD replay. The Python driver supplies winning records.
local inputPath,outputPath=arg[1],arg[2]
local data=dofile(inputPath)
local b=require('scripts.Requiem.balance_config')
local function copy(v)
    if type(v)~='table'then return v end
    local out={};for k,x in pairs(v)do out[k]=copy(x)end;return out
end
local nativePairs=pairs
function pairs(t)
    local mt=getmetatable(t)
    return nativePairs(mt and mt.auditRows or t)
end
local function store(initial,placeholder)
    local rows=copy(initial or {})
    local proxy=setmetatable({},{auditRows=rows,__index=function(_,id)
        id=tostring(id):lower()
        if not rows[id] and placeholder then rows[id]={id=id,name=id}end
        return rows[id]
    end,__newindex=function(_,id,draft)
        id=id:lower()
        local out=copy(draft.template or {})
        for k,v in pairs(draft)do if k~='template'then out[k]=copy(v)end end
        out.id=id;rows[id]=out
    end})
    return proxy,rows
end
local logs={}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return true end,print=function(...)
    local out={};for i=1,select('#',...)do out[i]=tostring(select(i,...))end
    logs[#logs+1]=table.concat(out,' ')
end}
package.loaded['openmw.core']={l10n=function()return function(key)return key end end}
local content={RANGE={Self=0,Touch=1,Target=2},magicEffects={records=store({},true)}}
for _,group in ipairs({'enchantments','potions','books','spells','ingredients'})do
    local records,rows=store(data[group])
    content[group]={records=records,auditRows=rows,TYPE={CastOnce=0,CastOnStrike=1,CastOnUse=2,
        ConstantEffect=3,Spell=0,Ability=1}}
end
package.loaded['openmw.content']=content
-- These inert lifetime carriers are registered by the main LOAD entry before
-- the scroll loader. Model their declared interface, not a native stat effect.
for _,def in ipairs(require('scripts.Requiem.channel_scroll_rules').recordDefinitions())do
    if def.lifetimeEffectId then content.magicEffects.records[def.lifetimeEffectId]={
        hasDuration=true,hasMagnitude=true,hasAttribute=false,hasSkill=false}end
end
-- Actual passive compiler, including alias validation and attribute identity.
local f=assert(io.open('scripts/Requiem/content.lua'));local source=f:read('*a');f:close()
local body=assert(source:match('(local function registerWornItemPassives%b().-)\nlocal function registerSanguineArtifacts'))
local compiler=assert(loadstring(body..'\nreturn registerWornItemPassives'))
setfenv(compiler,setmetatable({content=content,pureEffects=b.pureBonuses.effects},{__index=_G}))
local register=compiler()
for _,family in ipairs({'sanguineArtifacts','glovePassives','shoePassives','beltPassives','robePassives',
    'amuletPassives','ringPassives','shieldPassives','bootPassives','greavesPassives',
    'gauntletPassives','helmetPassives','cuirassPassives'})do
    register(b.enchantingMvp[family])
end
-- Contact profiles are the exact native effect lists copied by the existing
-- melee compiler. Costs/charge do not affect this attribute-only audit.
for _,family in ipairs({'remainingMeleeOnStrike','elementalMelee','standardMelee','constantMelee','reviewedUniqueMelee','projectileEnchantments'})do
    for _,profile in ipairs(b.enchantingMvp[family].profiles or {})do
        local effects={}
        for _,effect in ipairs(profile.effects or {})do
            local e=copy(effect)
            if e.key then e.id=assert(b.pureBonuses.effects[e.key]).id end
            effects[#effects+1]=e
        end
        content.enchantments.records[profile.enchantmentId]={effects=effects}
    end
end
for _,group in ipairs({b.enchantingMvp.weaponOnStrike,b.enchantingMvp.bowOnStrike})do
    for _,profile in pairs(group)do
        if type(profile)=='table' and profile.enchantmentId then
            content.enchantments.records[profile.enchantmentId]={effects={}} -- owned selectors, no raw attributes
        end
    end
end
local stealth=assert(source:match('(local function registerMuffleSpellAndTenPaceEnchant%b().-)\nlocal function '))
local compile=assert(loadstring(stealth..'\nreturn registerMuffleSpellAndTenPaceEnchant'))
setfenv(compile,setmetatable({content=content,balance=b,pureEffects=b.pureBonuses.effects},{__index=_G}))
compile()()
-- LOAD entry points in actual registered order. Record stores model native
-- template inheritance; source files, game records and the running game stay untouched.
for _,name in ipairs({'channel_scroll_content','potion_catalog_content','alcohol_content','pure_bonus_migration','staff_test_content'})do
    dofile('scripts/Requiem/'..name..'.lua').engineHandlers.onContentFilesLoaded()
end
local registrations={}
for i,name in ipairs(data.contentFiles)do registrations[name:lower()]=i end
local sunsDusk=registrations['requiemsunsdusk.omwscripts']~=nil
local externalPrerequisites={}
if sunsDusk then
    package.path='optional/requiem_suns_dusk/?.lua;'..package.path
    package.loaded['openmw.core'].contentFiles={has=function(name)return registrations[name:lower()]~=nil end,
        indexOf=function(name)return registrations[name:lower()]end}
    -- Sun's Dusk creates some reviewed spell/template identities in its own
    -- LOAD script. Their original payload is irrelevant to the companion's
    -- unconditional effects={} replacement. Do not execute external code or
    -- misrepresent these prerequisites as an engine/version compatibility test.
    for _,kind in ipairs({'spells','potions'})do
        for _,id in ipairs(require('scripts.RequiemSunsDusk.records')[kind])do
            if not content[kind].records[id] then
                externalPrerequisites[#externalPrerequisites+1]={kind=kind,id=id}
                content[kind].records[id]={name=id,effects={}}
            end
        end
    end
    dofile('optional/requiem_suns_dusk/scripts/RequiemSunsDusk/content.lua').engineHandlers.onContentFilesLoaded()
end
local function encode(v)
    local t=type(v)
    if t=='nil'then return 'null' elseif t=='boolean' or t=='number'then return tostring(v)
    elseif t=='string'then return '"'..v:gsub('[%z\1-\31\\"]',function(c)
        local e={['"']='\\"',['\\']='\\\\',['\n']='\\n',['\r']='\\r',['\t']='\\t'}
        return e[c] or string.format('\\u%04x',string.byte(c))end)..'"'end
    local n,array=0,true
    for k in pairs(v)do n=n+1;if type(k)~='number'then array=false end end
    if array then for i=1,n do if v[i]==nil then array=false end end end
    local rows={}
    if array then for _,x in ipairs(v)do rows[#rows+1]=encode(x)end;return '['..table.concat(rows,',')..']'end
    local keys={};for k in pairs(v)do keys[#keys+1]=k end;table.sort(keys)
    for _,k in ipairs(keys)do rows[#rows+1]=encode(k)..':'..encode(v[k])end
    return '{'..table.concat(rows,',')..'}'
end
local out={logs=logs,museumAliases=require('scripts.Requiem.museum_pickup_profiles').items,
    sunsDuskPatchApplied=sunsDusk,externalPrerequisites=externalPrerequisites}
for _,group in ipairs({'enchantments','potions','books','spells'})do out[group]=content[group].auditRows end
local file=assert(io.open(outputPath,'w'));file:write(encode(out));file:close()
