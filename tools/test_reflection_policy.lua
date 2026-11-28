-- The actual LOAD content must never register a native Reflect ability.
local balance=require('scripts.Requiem.balance_config')
local template={name='Fortify Magicka'}
local content={magicEffects={records={fortifymagicka=template,reflect={name='Native Reflect'}}},
    spells={records={},TYPE={Spell='Spell',Ability='Ability'}},RANGE={Self='Self',Target='Target'}}
package.loaded['openmw.content']=content
package.loaded['openmw.core']={l10n=function()return function(key)return key end end}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
dofile('scripts/Requiem/reflect_channel_content.lua').engineHandlers.onContentFilesLoaded()
assert(not content.spells.records[balance.reflectChannel.guardSpellId],
    'Requiem must not register the former native Reflect guard')
for id,record in pairs(content.spells.records) do
    for _,effect in ipairs(record.effects) do
        assert(effect.id~='reflect','native Reflect effect in '..id)
    end
end
assert(content.magicEffects.records[balance.reflectChannel.reflectEffectId].template==template)
package.loaded['openmw.content']=nil
content.magicEffects.records={
    resistfrost={},weaknesstofrost={},requiem_spell_absorption={},reflect={}}
content.spells.records={}
package.loaded['openmw.content']=content
local fixture=dofile('scripts/Requiem/icewind_test_content.lua')
fixture.engineHandlers.onContentFilesLoaded()
for id,record in pairs(content.spells.records) do
    for _,effect in ipairs(record.effects) do
        assert(effect.id~='reflect','native Reflect test effect in '..id)
    end
end
assert(not content.spells.records.requiem_icewind_test_reflect100)
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local global=read('scripts/Requiem/reflect_channel_global.lua')
local player=read('scripts/Requiem/reflect_channel_player.lua')
assert(not global:find('probeNativeReflections',1,true))
assert(not global:find('installVanillaProjectileHook',1,true))
assert(not player:find('ensureGuard()',1,true))
print('PASS Requiem Ward/Mirror and Icewind test content do not register/use native Reflect')
