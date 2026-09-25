---@omw-context player
-- v0.96z81fq detection family startup fixture.
print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core=require('openmw.core')
local self=require('openmw.self')
local types=require('openmw.types')
local balance=require('scripts.Requiem.balance_config')
local Actor=types.Actor
local life=balance.detectLife or {}
local obj=balance.detectObjects or {}
local test=obj.channelTestBootstrap or {}
local TAG='[Requiem:DetectStarter]'

local function add(spells,id)
    if id and core.magic.spells.records[id] and not spells[id] then pcall(spells.add,spells,id) end
end
local function setup()
    if test.enabled~=true then return end
    local spells=Actor.spells(self); if not spells then return end
    local defs={life,obj.key or {},obj.enchantment or {},obj.container or {}}
    if test.grantSpells~=false then for _,d in ipairs(defs) do add(spells,d.spellId) end end
    if test.grantAbilities~=false then for _,d in ipairs(defs) do add(spells,d.abilitySpellId) end end
    local selectId=tostring(test.autoSelectSpellId or life.spellId or 'requiem_detect_life_spell')
    local rec=core.magic.spells.records[selectId]; if rec then pcall(Actor.setSelectedSpell,self,rec) end
    if test.restoreMagicka==true then local st=Actor.stats.dynamic.magicka(self); if st then st.current=math.max(0,(tonumber(st.base) or 0)+(tonumber(st.modifier) or 0)) end end
    if requiemDebugEnabled() then print(TAG..' READY | granted 4 maintained spells + 4 toggle abilities | selected='..selectId) end
end
return {engineHandlers={onInit=setup,onLoad=setup}}
