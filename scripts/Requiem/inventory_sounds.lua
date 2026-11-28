---@omw-context player
-- OpenMW 0.51 inventory sound records, resolved after a transfer by base ID.
-- A whole-stack move can invalidate the source instance before the reply.
local types = require('openmw.types')
local ambient = require('openmw.ambient')
local weapon = types.Weapon.TYPE
local weapons = {
    [weapon.ShortBladeOneHand]='Weapon Shortblade',
    [weapon.LongBladeOneHand]='Weapon Longblade', [weapon.LongBladeTwoHand]='Weapon Longblade',
    [weapon.SpearTwoWide]='Weapon Spear', [weapon.MarksmanBow]='Weapon Bow',
    [weapon.MarksmanCrossbow]='Weapon Crossbow', [weapon.Arrow]='Ammo', [weapon.Bolt]='Ammo',
}
local armorSounds = {lightarmor='Armor Light', mediumarmor='Armor Medium', heavyarmor='Armor Heavy'}
local common = {'Potion','Book','Ingredient','Apparatus','Lockpick','Probe','Repair'}
local gold = {gold_001=true,gold_005=true,gold_010=true,gold_025=true,gold_100=true}

local function family(id)
    if gold[id] then return 'Gold' end
    local record = types.Weapon.records[id]
    if record then return weapons[record.type] or 'Weapon Blunt' end
    record = types.Armor.records[id]
    if record then return armorSounds[require('scripts.Requiem.armor_class').nativeSoundClass(record)] end
    record = types.Clothing.records[id]
    if record then return record.type==types.Clothing.TYPE.Ring and 'Ring' or 'Clothes' end
    for _,kind in ipairs(common) do
        if types[kind].records[id] then return kind end
    end
    return 'Misc'
end

local function play(recordId, placing)
    if recordId then
        ambient.playSound('Item '..family(recordId)..(placing and ' Down' or ' Up'), {scale=false})
    end
end
return {play=play}
