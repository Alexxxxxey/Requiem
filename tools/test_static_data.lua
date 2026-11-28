-- Real canonical builders under independent per-script require caches. The
-- interface proxy models OpenMW's read-only export; getter results stay plain.
local prefix='scripts.Requiem.'
local function readonly(value)
    local proxy=newproxy(true)
    getmetatable(proxy).__index=value
    getmetatable(proxy).__newindex=function() error('read-only interface') end
    return proxy
end
local function container(kind)
    return {kind=kind,interfaces={},interfaceReads=0}
end
local function sandbox(owner,interfacesAvailable)
    local loaded,loading,counts={},{},{}
    local env=setmetatable({},{__index=_G})
    env._G=env
    env.print=function() error('static data initialization must not emit diagnostics') end
    env.require=function(name)
        if loaded[name]~=nil then return loaded[name] end
        assert(not loading[name],'recursive initialization: '..name)
        if name=='openmw.interfaces' then
            owner.interfaceReads=owner.interfaceReads+1
            if interfacesAvailable==false then error('interfaces unavailable in LOAD') end
            return readonly(owner.interfaces)
        end
        assert(not name:match('^openmw%.'),'unexpected native dependency '..name)
        loading[name]=true
        counts[name]=(counts[name] or 0)+1
        local chunk=assert(loadfile(name:gsub('%.','/')..'.lua'))
        setfenv(chunk,env)
        local value=chunk(name)
        loaded[name]=value
        loading[name]=nil
        return value
    end
    return {require=env.require,loaded=loaded,counts=counts}
end
local function rawCount(value)
    local count=0
    for _ in next,value do count=count+1 end
    return count
end
local function equal(a,b,seen,reverse)
    assert(type(a)==type(b),'configuration value type changed')
    if type(a)~='table' then assert(a==b,'configuration scalar changed');return end
    seen,reverse=seen or {},reverse or {}
    if seen[a] then assert(seen[a]==b,'configuration alias changed');return end
    assert(not reverse[b],'distinct canonical tables were merged')
    seen[a],reverse[b]=b,a
    assert(getmetatable(a)==getmetatable(b) and rawCount(a)==rawCount(b))
    for key,value in next,a do
        assert(rawget(b,key)~=nil,'missing ordinary key '..tostring(key))
        equal(value,rawget(b,key),seen,reverse)
    end
end
local function publish(owner,global)
    assert(owner.interfaces.RequiemStaticData==nil,'publish only after canonical construction')
    local scope=sandbox(owner)
    local provider=scope.require(prefix..(global and 'static_data_global' or 'static_data'))
    assert(provider.interfaceName=='RequiemStaticData' and rawCount(provider)==2)
    assert(provider.interface.version==1 and rawCount(provider.interface)==5)
    for _,name in ipairs({'getBalance','getDamageNumbers','getEquipmentDatabase','getEquipmentMetadata'}) do
        assert(type(provider.interface[name])=='function',name)
    end
    assert(not provider.engineHandlers and not provider.eventHandlers,
        'static owner must have no saved state or lifecycle/update callbacks')
    owner.interfaces.RequiemStaticData=readonly(provider.interface)
    return scope,provider
end

-- Non-provider contexts still construct the same canonical config and section.
local canonicalScope=sandbox(container('LOAD'),false)
local canonical=canonicalScope.require(prefix..'balance_config')
assert(rawCount(canonical)==80 and rawCount(canonical.damageNumbers)==17)
assert(canonical.damageNumbers==canonicalScope.require(prefix..'balance_config_damage_numbers'))
assert(getmetatable(canonical)==nil and getmetatable(canonical.damageNumbers)==nil)

local owners={container('PLAYER'),container('NPC'),container('GLOBAL')}
local configurations,sections,providers={},{},{}
for index,owner in ipairs(owners) do
    local scope,provider=publish(owner,owner.kind=='GLOBAL')
    providers[index]=scope
    assert(scope.counts[prefix..'balance_config']==1
        and scope.counts[prefix..'balance_config_damage_numbers']==1)
    assert(scope.require(prefix..'static_data')==provider,
        'GLOBAL wrapper and actor entry must use one implementation')
    assert(scope.require(prefix..'static_data')==provider)
    local first,second=sandbox(owner),sandbox(owner)
    local section=first.require(prefix..'balance_config_damage_numbers')
    assert(first.loaded[prefix..'balance_config']==nil,
        'section consumers must not construct or import a complete private config')
    local config=first.require(prefix..'balance_config')
    assert(config==second.require(prefix..'balance_config')
        and section==second.require(prefix..'balance_config_damage_numbers'))
    assert(config==provider.interface.getBalance()
        and section==provider.interface.getDamageNumbers()
        and rawget(config,'damageNumbers')==section)
    assert(type(config)=='table' and getmetatable(config)==nil
        and type(section)=='table' and getmetatable(section)==nil)
    assert(rawCount(config)==80 and rawCount(section)==17)
    local iterated=0
    for key,value in pairs(config) do
        iterated=iterated+1;assert(rawget(config,key)==value)
    end
    assert(iterated==80)
    for _,consumer in ipairs({first,second}) do
        assert(consumer.loaded[prefix..'gem_powder_catalog']==nil,
            'consumer rebuilt the canonical config behind the getter')
    end
    equal(canonical,config)
    configurations[index],sections[index]=config,section
end
for i=1,#owners do
    for j=i+1,#owners do
        assert(configurations[i]~=configurations[j] and sections[i]~=sections[j],
            'static data crossed actor/GLOBAL container boundaries')
    end
end
local original=sections[1].minHealthGain
sections[1].minHealthGain=original+1
assert(owners[1].interfaces.RequiemStaticData.getBalance().damageNumbers.minHealthGain==original+1)
assert(sections[2].minHealthGain==original and sections[3].minHealthGain==original)
sections[1].minHealthGain=original

for _,kind in ipairs({'LOAD','MENU','item'}) do
    local standalone=sandbox(container(kind),kind~='LOAD')
    local config=standalone.require(prefix..'balance_config')
    assert(config~=configurations[1]
        and config.damageNumbers==standalone.require(prefix..'balance_config_damage_numbers'))
    assert(standalone.counts[prefix..'gem_powder_catalog']==1)
    equal(canonical,config)
end

-- A fresh current-version container initialization owns new data and needs no
-- save snapshot, migration or retained reference to its previous provider.
local actor=owners[2]
local previous=configurations[2]
actor.interfaces={}
local reinitialized=publish(actor)
local after=sandbox(actor).require(prefix..'balance_config')
assert(after~=previous and reinitialized.counts[prefix..'balance_config']==1)
assert(after.damageNumbers~=sections[2])
equal(canonical,after)

-- Both entries precede all consumers, with distinct valid GLOBAL/local paths.
local file=assert(io.open('Requiem.omwscripts','r'))
local registrations={}
for line in file:lines() do
    line=line:gsub('#.*',''):match('^%s*(.-)%s*$')
    if line~='' then registrations[#registrations+1]=line end
end
file:close()
assert(registrations[1]=='GLOBAL: scripts/Requiem/static_data_global.lua')
assert(registrations[2]=='PLAYER, NPC, CREATURE: scripts/Requiem/static_data.lua')
print('PASS: static owner publication, independent caches, plain80-key config/17-field identity, actor/GLOBAL isolation, canonical non-provider contexts and current reinitialization')
