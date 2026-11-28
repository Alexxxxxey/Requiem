-- Actual staff metadata: two ordinary shared roots, two script caches each, repeated initialization.
local function clone(value,seen)
    if type(value)~='table'then return value end
    seen=seen or {};if seen[value]then return seen[value]end
    local out={};seen[value]=out
    for k,v in pairs(value)do out[clone(k,seen)]=clone(v,seen)end
    return out
end
local function equalGraph(a,b,path,forward,reverse)
    path=path or 'root';forward=forward or {};reverse=reverse or {}
    assert(type(a)==type(b),path..' type')
    if type(a)~='table'then assert(a==b,path..' value');return end
    if forward[a]then assert(forward[a]==b and reverse[b]==a,path..' alias');return end
    assert(reverse[b]==nil,path..' unexpected alias')
    forward[a]=b;reverse[b]=a
    for k,v in pairs(a)do equalGraph(v,b[k],path..'.'..tostring(k),forward,reverse)end
    for k in pairs(b)do assert(a[k]~=nil,path..'.'..tostring(k)..' added')end
end
local function loadActual(path,requireFn)
    local env=setmetatable({require=requireFn},{__index=_G})
    local chunk=assert(loadfile(path));setfenv(chunk,env);return chunk()
end
local function owner()
    local cache={}
    local function nativeRequire(name)
        -- Each baseline root uses canonical construction without a runtime data provider.
        if name=='openmw.interfaces'then return {} end
        if cache[name]then return cache[name]end
        assert(name=='scripts.Requiem.gem_powder_catalog' or name=='scripts.Requiem.balance_config_damage_numbers'
            or name=='scripts.Requiem.unique_melee_enchantments' or name=='scripts.Requiem.melee_on_strike_sources'
            or name=='scripts.Requiem.projectile_enchantments',
            'unexpected canonical config dependency '..name)
        cache[name]=loadActual(name:gsub('%.','/')..'.lua',nativeRequire)
        return cache[name]
    end
    return {cfg=loadActual('scripts/Requiem/balance_config.lua',nativeRequire)}
end
local function sandbox(shared,label)
    local cache={}
    local crafted={key='crafted:fixture',recordId='fixture',enchantmentId='fixture-ench',spellId='requiem_icewind',
        kind='channel',owner=label}
    local types={Weapon={objectIsInstance=function(item)return item.weapon==true end,
        record=function(item)return item.record end}}
    local interfaces={RequiemEnchanting={getCraftedStaffProfile=function(id)
        if id==crafted.recordId then return crafted end
    end}}
    local nativeRequests=0
    local function sandboxRequire(name)
        if name=='scripts.Requiem.balance_config'then return shared.cfg end
        if cache[name]then return cache[name]end
        local value
        if name=='scripts.Requiem.spell_catalog' or name=='scripts.Requiem.staff_profiles'
            or name=='scripts.Requiem.staff_enchanting'then
            value=loadActual(name:gsub('%.','/')..'.lua',sandboxRequire)
        elseif name=='scripts.Requiem.crafting_recipe_catalog'then value=require(name)
        elseif name=='scripts.Requiem.smithing_upgrade_cache'then
            value={originalRecordId=function(item)return item.originalRecordId or item.recordId end}
        elseif name=='openmw.types'then nativeRequests=nativeRequests+1;value=types
        elseif name=='openmw.interfaces'then nativeRequests=nativeRequests+1;value=interfaces
        elseif name=='openmw.core'then
            nativeRequests=nativeRequests+1;value={l10n=function()return function(key)return key end end}
        else error('unexpected sandbox import '..name)end
        cache[name]=value;return value
    end
    return {get=sandboxRequire,crafted=crafted,cache=cache,
        nativeRequests=function()return nativeRequests end,
        reinitialize=function()
            cache['scripts.Requiem.staff_profiles']=nil
            cache['scripts.Requiem.spell_catalog']=nil
            return sandboxRequire('scripts.Requiem.staff_profiles')
        end}
end
local fields={'effectNameKey','school','markerTemplate','releaseSound'}
local owners={owner(),owner()}
assert(owners[1].cfg~=owners[2].cfg and owners[1].cfg.staffTest~=owners[2].cfg.staffTest)
local before={clone(owners[1].cfg),clone(owners[2].cfg)}
local contexts={{},{}}
local baseline={{},{}}
local frozen={}
local additions={}
local baselineProfiles={}
for ownerId=1,2 do
    for sandboxId=1,2 do
        contexts[ownerId][sandboxId]=sandbox(owners[ownerId],ownerId..':'..sandboxId)
        local privateOwner=owner()
        baseline[ownerId][sandboxId]=sandbox(privateOwner,'private:'..ownerId..':'..sandboxId)
        baselineProfiles[ownerId..':'..sandboxId]=baseline[ownerId][sandboxId].get('scripts.Requiem.staff_profiles')
    end
end
local moduleInstances={}
-- Different first-sandbox order for each owner must not change resulting metadata.
for _,order in ipairs({{1,1},{2,2},{1,2},{2,1}})do
    local ownerId,sandboxId=order[1],order[2]
    local ctx=contexts[ownerId][sandboxId]
    local api=ctx.get('scripts.Requiem.staff_profiles')
    moduleInstances[ownerId..':'..sandboxId]=api
    assert(ctx.nativeRequests()==0,'metadata init must not depend on runtime native APIs')
    local raw=owners[ownerId].cfg
    assert(api.all()[1]==raw.staffTest and #api.all()==59)
    assert(api.all()[1].roster==raw.staffTest.roster)
    for i,profile in ipairs(raw.staffTest.roster)do
        assert(api.all()[i+7]==profile,'raw roster alias lost')
    end
    for i,key in ipairs({'stream','healing','magnus','hasedoki','demonLongbow','shadowBow'})do
        assert(api.all()[i+1]==raw.staffTest[key],'base alias lost')
    end
    assert(api.all()[40]==raw.staffTest.devilLongbow and api.all()[41]==raw.staffTest.fiendLongbow,
        'reviewed bow aliases lost')
    assert(api.all()[42]==raw.staffTest.scourge,'hybrid Scourge appended alias lost')
    assert(api.all()[43]==raw.staffTest.chrysamere,'held Chrysamere appended alias lost')
    for i,profile in ipairs(raw.staffTest.boundWeaponItems)do
        assert(api.all()[43+i]==profile,'bound family appended alias lost')
    end
    assert(api.all()[56]==raw.staffTest.waterSpear,'held Water Spear appended alias lost')
    assert(api.all()[57]==raw.staffTest.bitterMercy,'hybrid Mercy appended alias lost')
    assert(api.all()[58]==raw.staffTest.fleshChannel,'Bonewalker staff appended alias lost')
    assert(api.all()[59]==raw.staffTest.luckyBreak,'Haakon staff appended alias lost')
    equalGraph(api.all(),baselineProfiles[ownerId..':'..sandboxId].all(),'complete public graph')
    if not frozen[ownerId]then
        additions[ownerId]=0
        local stripped=clone(raw)
        local catalog=ctx.get('scripts.Requiem.spell_catalog')
        for i,profile in ipairs(raw.staffTest.roster)do
            local original=before[ownerId].staffTest.roster[i]
            local meta=catalog.get(profile.spellId)
            local cast=raw.magicCasting.spells[profile.spellId]
            local expected={
                effectNameKey=original.effectNameKey or assert(meta and meta.nameKey,profile.spellId),
                school=original.school or (meta and meta.school),
                markerTemplate=original.markerTemplate or (cast and cast.vfxEffectId)
                    or (meta and meta.effectId) or 'firedamage',
            }
            expected.releaseSound=original.releaseSound or (expected.school..' hit')
            for _,field in ipairs(fields)do
                assert(type(profile[field])=='string' and profile[field]==expected[field],
                    profile.key..'.'..field..' context-dependent/default conflict')
                if original[field]==nil then additions[ownerId]=additions[ownerId]+1 end
                stripped.staffTest.roster[i][field]=original[field]
            end
        end
        assert(additions[ownerId]==124,'enrichment footprint changed')
        equalGraph(stripped,before[ownerId],'only four approved string defaults changed')
        frozen[ownerId]=clone(raw)
    else equalGraph(raw,frozen[ownerId],'second sandbox idempotence')end
end
-- Both common roots produce identical complete structures while remaining separate owners.
equalGraph(owners[1].cfg,owners[2].cfg,'independent owner parity')
for ownerId=1,2 do
    local first=moduleInstances[ownerId..':1']
    local second=moduleInstances[ownerId..':2']
    assert(first~=second and first.all()~=second.all(),'module-local registry accidentally shared')
    for i,p in ipairs(first.all())do assert(p==second.all()[i],'same-owner canonical profile identity differs')end
end
local methods={byRecord='recordId',byKey='key',bySpell='spellId',byEnchantment='enchantmentId',byBoundMarker='boundMarkerSpellId'}
local function index(api,profile,crafted)
    if profile==nil then return 'nil'end
    if profile==crafted then return 'crafted'end
    for i,p in ipairs(api.all())do if p==profile then return i end end
    error('lookup returned unknown identity')
end
local function held(profile,id,origin)
    return {weapon=true,recordId=id or profile.recordId or 'unlisted',
        originalRecordId=origin,
        record={enchant=profile.enchantmentId},isValid=function()return true end}
end
for ownerId=1,2 do
    for sandboxId=1,2 do
        local ctx=contexts[ownerId][sandboxId]
        local expected=baseline[ownerId][sandboxId]
        local baselineApi=baselineProfiles[ownerId..':'..sandboxId]
        for round=1,2 do
            local api=ctx.reinitialize()
            equalGraph(api.all(),baselineApi.all(),'reinitialized complete public graph')
            for i,profile in ipairs(api.all())do
                local private=baselineApi.all()[i]
                for method,field in pairs(methods)do
                    for _,id in ipairs({profile[field] or 'unknown','unknown','crafted:fixture','fixture',''})do
                        assert(index(api,api[method](id),ctx.crafted)==
                            index(baselineApi,baselineApi[method](id),expected.crafted),
                            'lookup parity '..method)
                    end
                    assert(index(api,api[method](nil),ctx.crafted)==index(baselineApi,baselineApi[method](nil),expected.crafted))
                end
                equalGraph(api.descriptionParams(profile),baselineApi.descriptionParams(private),'description parity')
                assert(api.hasSpell(profile,profile.spellId)==baselineApi.hasSpell(private,private.spellId))
                assert(not api.hasSpell(profile,'unknown'))
                for _,spellId in ipairs(profile.extraSpellIds or {})do
                    assert(api.hasSpell(profile,spellId)==baselineApi.hasSpell(private,spellId))
                end
                if profile.enchantmentId then
                    assert(index(api,api.forItem(held(profile)),ctx.crafted)==
                        index(baselineApi,baselineApi.forItem(held(private)),expected.crafted))
                    assert(index(api,api.forItem(held(profile,'wrong-record')),ctx.crafted)==
                        index(baselineApi,baselineApi.forItem(held(private,'wrong-record')),expected.crafted))
                end
                if profile.boundMarkerSpellId then
                    assert(profile.allowRegisteredTransforms,'bound source lost registered-transform support')
                    assert(api.forItem(held(profile))==profile)
                    for _,kind in ipairs({'poison','temper'})do
                        local derived=held(profile,'registered-'..kind..'-'..profile.key,profile.recordId)
                        assert(api.forItem(derived)==profile,'registered bound source not identified')
                        derived.record={enchant='foreign-enchantment'}
                        assert(api.forItem(derived)==nil,'origin alone conferred bound activation')
                    end
                    assert(api.forItem(held(profile,'foreign-'..profile.key))==nil,
                        'foreign item sharing ENCH conferred bound activation')
                    assert(api.forItem(held(profile,'foreign-'..profile.key,'another-original'))==nil,
                        'unrelated registered origin conferred bound activation')
                end
            end
            assert(api.byKey('crafted:fixture')==ctx.crafted and api.byRecord('fixture')==ctx.crafted,
                'crafted runtime profile escaped context-local interface')
            assert(api.all()[1].roster==owners[ownerId].cfg.staffTest.roster)
            for i,profile in ipairs(owners[ownerId].cfg.staffTest.roster)do assert(api.all()[i+7]==profile)end
            -- Actual enchanting consumer copies the public template before writing generated gameplay identity.
            local staffs=ctx.get('scripts.Requiem.staff_enchanting')
            local baseId=next(staffs.bases)
            local generated=assert(staffs.profile({effectKey='staff_requiem_fireball',baseId=baseId,
                recordId='generated-'..ownerId..'-'..sandboxId,enchantmentId='generated-ench',charge=100}))
            assert(generated~=api.byKey('fireball') and generated.roster==api.all()[1].roster)
            assert(generated.maxCharge==100 and generated.enchantmentId=='generated-ench')
            generated.releaseSound='context-owned presentation';generated.maxCharge=1
            assert(api.byKey('fireball').releaseSound~='context-owned presentation')
            equalGraph(owners[ownerId].cfg,frozen[ownerId],'reinitialization/consumer APIs are read-only')
        end
    end
end
print('PASS: actual unchanged staff_profiles; 2 owners x 2 sandboxes x 2 reloads; full recursive structure/alias parity, all APIs,124 deterministic initial string additions then zero changes, actual crafted-template copies and interface state remain context-local')
