-- MWE's school filter considers every presented effect. The Requiem bridge
-- must expose only the Destruction selector without changing gameplay data.
local balance=require('scripts.Requiem.balance_config')
local ids={'requiem_fire_cloak','requiem_frost_cloak','requiem_lightning_cloak'}
local records,overrides={},{}
for _,id in ipairs(ids) do
    records[id]={effects={
        {id=id..'_selector',effect={school='destruction'}},
        {id=balance.destructionCloaks.spells[id].defensiveEffect,
            effect={school='restoration'}},
    }}
end
local file=assert(io.open('scripts/Requiem/magic_window_extender_integration.lua'))
local source=file:read('*a')
file:close()
local definition=assert(source:match(
    '(local function registerCloakSchoolOverrides%b().-)\nlocal function install'))
local chunk=assert(loadstring(definition..'\nreturn registerCloakSchoolOverrides'))
setfenv(chunk,setmetatable({
    balance=balance,core={magic={spells={records=records}}},
    requiemDebugEnabled=function()return false end,
},{__index=_G}))
local register=chunk()
local magicWindow={Spells={registerSpell=function(def)
    assert(not overrides[def.id])
    overrides[def.id]=def
end}}
assert(register(magicWindow)==3)
for _,id in ipairs(ids) do
    local gameplay=records[id].effects
    local presented=assert(overrides[id]).effects
    assert(#gameplay==2 and gameplay[2].effect.school=='restoration')
    assert(#presented==1 and presented[1]==gameplay[1])
    local function includedInSchool(effects,school)
        for _,effect in ipairs(effects) do
            if effect.effect.school==school then return true end
        end
        return false
    end
    assert(includedInSchool(presented,'destruction'))
    assert(not includedInSchool(presented,'restoration'))
end
print('PASS MWE Cloak spell overrides expose only Destruction while native Resist stays intact')
