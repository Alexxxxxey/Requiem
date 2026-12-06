-- Model the equipment returned by OpenMW after choosing either item for the head.
local slots = {Helmet=0, LeftGauntlet=1, RightGauntlet=2}
local actor = {equipment={}}
local wrap = {recordId='req_ash_road_headwrap', nativeArmor=true, weight=2}
local helm = {recordId='iron_helmet', nativeArmor=true, weight=5}
local left = {recordId='common_glove_left_01'}
local right = {recordId='common_glove_right_01'}
local types = {
    Actor={EQUIPMENT_SLOT=slots, getEquipment=function(a) return a.equipment end},
    Armor={objectIsInstance=function(item) return item.nativeArmor == true end},
    NPC={}, Player={},
}
package.loaded['openmw.types'] = types
package.loaded['openmw.interfaces'] = {}
package.loaded['scripts.Requiem.skill_model'] = {}
package.loaded['scripts.Requiem.equipment_stats'] = {getLogicalWeight=function(item) return item.weight end}
local weight = require('scripts.Requiem.armor_weight')
local mage = require('scripts.Requiem.mage_armor_state')
local picked, rolls = nil, 0
local context = {interface={},baseCombat={pickRandomArmor=function(a)
    assert(a == actor)
    rolls = rolls + 1
    return picked
end}}
local file = assert(io.open('scripts/Requiem/combat.lua'))
local source = file:read('*a')
file:close()
local hook = assert(source:match('(interface%.pickRandomArmor = function%b().-\nend)'))
local chunk = assert(loadstring(hook))
setfenv(chunk,setmetatable(context,{__index=_G}))
chunk()

actor.equipment[slots.LeftGauntlet] = left
actor.equipment[slots.RightGauntlet] = right
for _, item in ipairs({wrap,helm,wrap}) do
    actor.equipment[slots.Helmet] = item
    assert(mage.armored(actor) == (item == helm))
    assert(weight.getEquippedRawWeight(actor) == (item == helm and 5 or 0))
    picked = item
    assert(context.interface.pickRandomArmor(actor) == (item == helm and helm or nil))
end
assert(rolls == 3)
print('PASS: headwear with both gloves preserves unarmored status and zero worn armor weight; ordinary helmet and native hit roll preserved')
