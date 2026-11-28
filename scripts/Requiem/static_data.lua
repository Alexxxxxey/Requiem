-- Static configuration and equipment inputs shared inside one script
-- container. Register before consumers; construction finishes before OpenMW
-- publishes the interface. Resolver caches and actor state stay with consumers.
local balance = require('scripts.Requiem.balance_config')
local database, metadata

local function getEquipmentDatabase()
    if not database then database = require('scripts.Requiem.equipment_database') end
    return database
end

local function getEquipmentMetadata()
    if not metadata then
        metadata = {
            database = getEquipmentDatabase(),
            catalog = require('scripts.Requiem.equipment_catalog'),
            staticClassification = require('scripts.Requiem.equipment_static_classification'),
            supportManifest = require('scripts.Requiem.equipment_set_manifest'),
            physicalMaterial = require('scripts.Requiem.equipment_physical_material'),
            armorBalance = require('scripts.Requiem.equipment_armor_balance'),
            armorEconomyBalance = require('scripts.Requiem.equipment_armor_economy_balance'),
            weaponBladeBalance = require('scripts.Requiem.equipment_weapon_blade_balance'),
            weaponProfileBalance = require('scripts.Requiem.equipment_weapon_profile_balance'),
            weaponEconomyBalance = require('scripts.Requiem.equipment_weapon_economy_balance'),
            weaponUniqueBalance = require('scripts.Requiem.equipment_weapon_unique_balance'),
            weaponHandling = require('scripts.Requiem.equipment_weapon_handling'),
            reqtificator = require('scripts.Requiem.reqtificator_generated'),
        }
    end
    return metadata
end

return {
    interfaceName = 'RequiemStaticData',
    interface = {
        version = 1,
        getBalance = function() return balance end,
        getDamageNumbers = function() return balance.damageNumbers end,
        getEquipmentDatabase = getEquipmentDatabase,
        getEquipmentMetadata = getEquipmentMetadata,
    },
}
