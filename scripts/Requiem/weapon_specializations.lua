-- Morrowind Requiem v0.67
-- Canonical melee weapon specialization profiles.
--
-- Weapon.TYPE decides handedness/family.  Requiem adds a stable specialization
-- id and one armor-penetrating direction, with explicit record exceptions.
-- Perks/effects grant AP; the weapon profile only decides whether that AP is
-- allowed to apply to the current Chop/Slash/Thrust attack.

local types = require('openmw.types')
local Weapon = types.Weapon

local M = {}

local byWeaponType = {
    [Weapon.TYPE.ShortBladeOneHand] = {
        id = 'shortblade_1h', name = 'ShortBlade1H', skill = 'onehanded', penetratingAttack = 'thrust',
    },
    [Weapon.TYPE.LongBladeOneHand] = {
        id = 'sword_1h', name = 'Sword1H', skill = 'onehanded', penetratingAttack = 'thrust',
    },
    [Weapon.TYPE.LongBladeTwoHand] = {
        id = 'greatsword_2h', name = 'Greatsword2H', skill = 'twohanded', penetratingAttack = 'thrust',
    },
    [Weapon.TYPE.AxeOneHand] = {
        id = 'waraxe_1h', name = 'WarAxe1H', skill = 'onehanded', penetratingAttack = 'chop',
    },
    [Weapon.TYPE.AxeTwoHand] = {
        id = 'battleaxe_2h', name = 'Battleaxe2H', skill = 'twohanded', penetratingAttack = 'chop',
    },
    [Weapon.TYPE.BluntOneHand] = {
        id = 'mace_1h', name = 'Mace1H', skill = 'onehanded', penetratingAttack = 'chop',
    },
    [Weapon.TYPE.BluntTwoClose] = {
        id = 'warhammer_2h', name = 'Warhammer2H', skill = 'twohanded', penetratingAttack = 'chop',
    },
    [Weapon.TYPE.BluntTwoWide] = {
        id = 'staff_2h', name = 'Staff2H', skill = 'twohanded', penetratingAttack = 'chop',
    },
    [Weapon.TYPE.SpearTwoWide] = {
        id = 'spear_2h', name = 'Spear2H', skill = 'twohanded', penetratingAttack = 'thrust',
    },
}

local byId = {}
for weaponType, def in pairs(byWeaponType) do
    def.weaponType = weaponType
    byId[def.id] = def
end

function M.forWeaponType(weaponType)
    return byWeaponType[weaponType]
end

local recordDirections, overrideTypes
local function loadRecordDirections()
    if recordDirections then return end
    recordDirections, overrideTypes = {}, {}
    local config = require('scripts.Requiem.balance_config').enchantingMvp.reviewedUniqueMelee
    for _, profile in ipairs(config.profiles) do
        local direction = profile.penetratingAttack
        if direction then
            assert(direction == 'chop' or direction == 'slash' or direction == 'thrust',
                'Invalid unique weapon penetrating direction')
            recordDirections[string.lower(profile.recordId)] = {
                weaponType = profile.sourceWeaponType, direction = direction,
            }
            overrideTypes[profile.sourceWeaponType] = true
        end
    end
end

function M.penetratingAttack(record, item)
    local family = record and byWeaponType[record.type]
    if not family then return nil end
    loadRecordDirections()
    if not overrideTypes[record.type] then return family.penetratingAttack end
    local id = string.lower(tostring(record.id or ''))
    local override = recordDirections[id]
    if not override and id:match('^generated:') then
        -- Only registered poison/temper origins inherit physical identity.
        -- Names, shared ENCH and museum suffixes do not enroll other weapons.
        local original = require('scripts.Requiem.smithing_upgrade_cache')
            .originalRecordId(item or record)
        override = original and recordDirections[string.lower(original)]
    end
    if override and override.weaponType == record.type then return override.direction end
    return family.penetratingAttack
end

function M.byId(id)
    return byId[id]
end

function M.all()
    local out = {}
    for id, def in pairs(byId) do out[id] = def end
    return out
end

function M.attackKey(attackType, combatInterface)
    if not combatInterface or not combatInterface.ATTACK_TYPES then return nil end
    local T = combatInterface.ATTACK_TYPES
    if attackType == T.Chop then return 'chop' end
    if attackType == T.Slash then return 'slash' end
    if attackType == T.Thrust then return 'thrust' end
    return nil
end

return M
