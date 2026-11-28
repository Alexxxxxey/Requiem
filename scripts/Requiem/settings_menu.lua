---@omw-context menu
-- Morrowind Requiem user-facing settings.
-- Balance numbers deliberately do NOT live here. Only controls/convenience
-- settings that a player must be able to change are exposed.

local core = require('openmw.core')
local input = require('openmw.input')
local I = require('openmw.interfaces')
local common = require('scripts.Requiem.guard_common')

if not I.Settings then
    return
end

local l10n = core.l10n(common.l10n)
local compactBindings = require('scripts.Requiem.settings_binding')
local bindingHandlers = compactBindings.register(I.Settings)

input.registerAction {
    key = common.markFavoriteActionKey,
    type = input.ACTION_TYPE.Boolean,
    l10n = common.l10n,
    name = 'SettingsMarkFavoriteName',
    description = 'SettingsMarkFavoriteDescription',
    defaultValue = false,
}

-- The compact binding renderer edits the same physical assignment in
-- this section. Seed only our own key. Escape clears it with a device-less
-- record, which must stay cleared after a restart.
local bindings = require('openmw.storage').playerSection('OMWInputBindings')
if bindings:get(common.markFavoriteBindingSettingKey) == nil then
    bindings:set(common.markFavoriteBindingSettingKey, {
        type='action', key=common.markFavoriteActionKey, device='keyboard', button=input.KEY.F,
    })
end

input.registerAction {
    key = common.perkMenuActionKey,
    type = input.ACTION_TYPE.Boolean,
    l10n = common.l10n,
    name = l10n('SettingsPerkMenuActionName'),
    description = l10n('SettingsPerkMenuActionDescription'),
    defaultValue = false,
}

input.registerAction {
    key = common.guardActionKey,
    type = input.ACTION_TYPE.Boolean,
    l10n = common.l10n,
    name = l10n('SettingsGuardActionName'),
    description = l10n('SettingsGuardActionDescription'),
    defaultValue = false,
}

input.registerAction {
    key = common.sprintActionKey,
    type = input.ACTION_TYPE.Boolean,
    l10n = common.l10n,
    name = l10n('SettingsSprintActionName'),
    description = l10n('SettingsSprintActionDescription'),
    defaultValue = false,
}

input.registerAction {
    key = common.dodgeActionKey,
    type = input.ACTION_TYPE.Boolean,
    l10n = common.l10n,
    name = l10n('SettingsDodgeActionName'),
    description = l10n('SettingsDodgeActionDescription'),
    defaultValue = false,
}

input.registerAction {
    key = common.abilityActionKey,
    type = input.ACTION_TYPE.Boolean,
    l10n = common.l10n,
    name = l10n('SettingsAbilityActionName'),
    description = l10n('SettingsAbilityActionDescription'),
    defaultValue = false,
}

input.registerAction {
    key = common.quickCastActionKey,
    type = input.ACTION_TYPE.Boolean,
    l10n = common.l10n,
    name = l10n('SettingsQuickCastActionName'),
    description = l10n('SettingsQuickCastActionDescription'),
    defaultValue = false,
}

input.registerAction {
    key = common.smithingActionKey,
    type = input.ACTION_TYPE.Boolean,
    l10n = common.l10n,
    name = l10n('SettingsSmithingActionName'),
    description = l10n('SettingsSmithingActionDescription'),
    defaultValue = false,
}

input.registerAction {
    key = common.enchantingActionKey,
    type = input.ACTION_TYPE.Boolean,
    l10n = common.l10n,
    name = l10n('SettingsEnchantingActionName'),
    description = l10n('SettingsEnchantingActionDescription'),
    defaultValue = false,
}

input.registerAction {
    key = common.cookingActionKey,
    type = input.ACTION_TYPE.Boolean,
    l10n = common.l10n,
    name = l10n('SettingsCookingActionName'),
    description = l10n('SettingsCookingActionDescription'),
    defaultValue = false,
}

input.registerAction {
    key = common.staffCastActionKey,
    type = input.ACTION_TYPE.Boolean,
    l10n = common.l10n,
    name = l10n('SettingsStaffCastName'),
    description = l10n('SettingsStaffCastDescription'),
    defaultValue = false,
}

input.registerAction {
    key = common.offhandThrowActionKey,
    type = input.ACTION_TYPE.Boolean,
    l10n = common.l10n,
    name = l10n('SettingsOffhandThrowTestName'),
    description = l10n('SettingsOffhandThrowTestDescription'),
    defaultValue = false,
}

input.registerAction {
    key = common.meleeContactMarkActionKey,
    type = input.ACTION_TYPE.Boolean,
    l10n = common.l10n,
    name = l10n('SettingsMeleeContactMarkName'),
    description = l10n('SettingsMeleeContactMarkDescription'),
    defaultValue = false,
}

I.Settings.registerPage({
    key = common.settingsPageKey,
    l10n = common.l10n,
    name = l10n('SettingsPageName'),
    description = l10n('SettingsPageDescription'),
})


I.Settings.registerGroup({
    key = common.uiSettingsGroupKey,
    page = common.settingsPageKey,
    order = 0,
    l10n = common.l10n,
    name = l10n('SettingsUiGroupName'),
    description = l10n('SettingsUiGroupDescription'),
    permanentStorage = true,
    settings = {
        {
            key = common.uiStyleSettingKey,
            renderer = 'select',
            name = l10n('SettingsUiStyleName'),
            description = l10n('SettingsUiStyleDescription'),
            default = common.uiStyleStandardValue,
            argument = {
                l10n = common.l10n,
                items = {
                    common.uiStyleStandardValue,
                    common.uiStyleReimaginedValue,
                },
            },
        },
        {
            key = common.markFavoriteBindingSettingKey,
            renderer = compactBindings.rendererKey,
            name = l10n('SettingsMarkFavoriteName'),
            description = l10n('SettingsMarkFavoriteDescription'),
            default = common.markFavoriteBindingSettingKey,
            argument = {type='action', key=common.markFavoriteActionKey},
        },
        {
            key = common.perkMenuBindingSettingKey,
            renderer = compactBindings.rendererKey,
            name = l10n('SettingsPerkMenuKeyName'),
            description = l10n('SettingsPerkMenuKeyDescription'),
            default = common.perkMenuBindingSettingKey,
            argument = {
                type = 'action',
                key = common.perkMenuActionKey,
            },
        },
    },
})

I.Settings.registerGroup({
    key = common.settingsGroupKey,
    page = common.settingsPageKey,
    order = 1,
    l10n = common.l10n,
    name = l10n('SettingsGuardGroupName'),
    description = l10n('SettingsGuardGroupDescription'),
    permanentStorage = true,
    settings = {
        {
            key = common.guardBindingSettingKey,
            renderer = compactBindings.rendererKey,
            name = l10n('SettingsGuardKeyName'),
            description = l10n('SettingsGuardKeyDescription'),
            default = common.guardBindingSettingKey,
            argument = {
                type = 'action',
                key = common.guardActionKey,
            },
        },
    },
})
I.Settings.registerGroup({
    key = common.movementSettingsGroupKey,
    page = common.settingsPageKey,
    order = 2,
    l10n = common.l10n,
    name = l10n('SettingsMovementGroupName'),
    description = l10n('SettingsMovementGroupDescription'),
    permanentStorage = true,
    settings = {
        {
            key = common.sprintBindingSettingKey,
            renderer = compactBindings.rendererKey,
            name = l10n('SettingsSprintKeyName'),
            description = l10n('SettingsSprintKeyDescription'),
            -- OpenMW inputBinding has no physical default binding for mod actions.
            -- Keep this unique storage key; the Run-action fallback below preserves
            -- the traditional Left Shift behavior until the player binds Sprint.
            default = common.sprintBindingSettingKey,
            argument = {
                type = 'action',
                key = common.sprintActionKey,
            },
        },
        {
            key = common.sprintRunFallbackSettingKey,
            renderer = 'checkbox',
            name = l10n('SettingsSprintRunFallbackName'),
            description = l10n('SettingsSprintRunFallbackDescription'),
            default = true,
        },
        {
            key = common.dodgeBindingSettingKey,
            renderer = compactBindings.rendererKey,
            name = l10n('SettingsDodgeKeyName'),
            description = l10n('SettingsDodgeKeyDescription'),
            default = common.dodgeBindingSettingKey,
            argument = {
                type = 'action',
                key = common.dodgeActionKey,
            },
        },
        {
            key = common.dodgeSprintFallbackSettingKey,
            renderer = 'checkbox',
            name = l10n('SettingsDodgeSprintFallbackName'),
            description = l10n('SettingsDodgeSprintFallbackDescription'),
            default = true,
        },
    },
})


I.Settings.registerGroup({
    key = common.abilitiesSettingsGroupKey,
    page = common.settingsPageKey,
    order = 3,
    l10n = common.l10n,
    name = l10n('SettingsAbilitiesGroupName'),
    description = l10n('SettingsAbilitiesGroupDescription'),
    permanentStorage = true,
    settings = {
        {
            key = common.abilityBindingSettingKey,
            renderer = compactBindings.rendererKey,
            name = l10n('SettingsAbilityKeyName'),
            description = l10n('SettingsAbilityKeyDescription'),
            default = common.abilityBindingSettingKey,
            argument = {
                type = 'action',
                key = common.abilityActionKey,
            },
        },
    },
})


I.Settings.registerGroup({
    key = common.castingSettingsGroupKey,
    page = common.settingsPageKey,
    order = 4,
    l10n = common.l10n,
    name = l10n('SettingsCastingGroupName'),
    description = l10n('SettingsCastingGroupDescription'),
    permanentStorage = true,
    settings = {
        {
            key = common.offhandThrowBindingSettingKey,
            renderer = compactBindings.rendererKey,
            name = l10n('SettingsOffhandThrowTestName'),
            description = l10n('SettingsOffhandThrowTestDescription'),
            default = common.offhandThrowBindingSettingKey,
            argument = { type = 'action', key = common.offhandThrowActionKey },
        },
        {
            key = common.staffCastBindingSettingKey,
            renderer = compactBindings.rendererKey,
            name = l10n('SettingsStaffCastName'),
            description = l10n('SettingsStaffCastDescription'),
            default = common.staffCastBindingSettingKey,
            argument = { type = 'action', key = common.staffCastActionKey },
        },
        {
            key = common.quickCastBindingSettingKey,
            renderer = compactBindings.rendererKey,
            name = l10n('SettingsQuickCastKeyName'),
            description = l10n('SettingsQuickCastKeyDescription'),
            default = common.quickCastBindingSettingKey,
            argument = {
                type = 'action',
                key = common.quickCastActionKey,
            },
        },
    },
})

I.Settings.registerGroup({
    key = common.smithingSettingsGroupKey,
    page = common.settingsPageKey,
    order = 5,
    l10n = common.l10n,
    name = l10n('SettingsSmithingGroupName'),
    description = l10n('SettingsSmithingGroupDescription'),
    permanentStorage = true,
    settings = {
        {
            key = common.smithingPortableModeSettingKey,
            renderer = 'checkbox',
            name = l10n('SettingsSmithingPortableModeName'),
            description = l10n('SettingsSmithingPortableModeDescription'),
            default = false,
        },
        {
            key = common.smithingBindingSettingKey,
            renderer = compactBindings.rendererKey,
            name = l10n('SettingsSmithingKeyName'),
            description = l10n('SettingsSmithingKeyDescription'),
            default = common.smithingBindingSettingKey,
            argument = {
                type = 'action',
                key = common.smithingActionKey,
            },
        },
    },
})

I.Settings.registerGroup({
    key = common.enchantingSettingsGroupKey,
    page = common.settingsPageKey,
    order = 6,
    l10n = common.l10n,
    name = l10n('SettingsEnchantingGroupName'),
    description = l10n('SettingsEnchantingGroupDescription'),
    permanentStorage = true,
    settings = {
        {
            key = common.enchantingBindingSettingKey,
            renderer = compactBindings.rendererKey,
            name = l10n('SettingsEnchantingKeyName'),
            description = l10n('SettingsEnchantingKeyDescription'),
            default = common.enchantingBindingSettingKey,
            argument = {
                type = 'action',
                key = common.enchantingActionKey,
            },
        },
    },
})

I.Settings.registerGroup({
    key = common.cookingSettingsGroupKey,
    page = common.settingsPageKey,
    order = 7,
    l10n = common.l10n,
    name = l10n('SettingsCookingGroupName'),
    description = l10n('SettingsCookingGroupDescription'),
    permanentStorage = true,
    settings = {
        {
            key = common.cookingBindingSettingKey,
            renderer = compactBindings.rendererKey,
            name = l10n('SettingsCookingKeyName'),
            description = l10n('SettingsCookingKeyDescription'),
            default = common.cookingBindingSettingKey,
            argument = {
                type = 'action',
                key = common.cookingActionKey,
            },
        },
    },
})

I.Settings.registerGroup({
    key = common.securitySettingsGroupKey,
    page = common.settingsPageKey,
    order = 8,
    l10n = common.l10n,
    name = l10n('SettingsSecurityGroupName'),
    description = l10n('SettingsSecurityGroupDescription'),
    permanentStorage = true,
    settings = {
        {
            key = common.lockpickAutoModeSettingKey,
            renderer = 'select',
            name = l10n('SettingsLockpickAutoModeName'),
            description = l10n('SettingsLockpickAutoModeDescription'),
            default = common.lockpickAutoBestValue,
            argument = {
                l10n = common.l10n,
                items = {
                    common.lockpickAutoBestValue,
                    common.lockpickAutoWeakestValue,
                    common.lockpickAutoManualValue,
                },
            },
        },
    },
})
I.Settings.registerGroup({
    key = common.trapConvenienceSettingsGroupKey,
    page = common.settingsPageKey,
    order = 9,
    l10n = common.l10n,
    name = l10n('SettingsTrapConvenienceGroupName'),
    description = l10n('SettingsTrapConvenienceGroupDescription'),
    permanentStorage = true,
    settings = {
        {
            key = common.trapContextActionSettingKey,
            renderer = 'checkbox',
            name = l10n('SettingsTrapContextActionName'),
            description = l10n('SettingsTrapContextActionDescription'),
            default = true,
        },
        {
            key = common.trapDisarmContextActionSettingKey,
            renderer = 'checkbox',
            name = l10n('SettingsTrapDisarmContextActionName'),
            description = l10n('SettingsTrapDisarmContextActionDescription'),
            default = true,
        },
        {
            key = common.trapSettlementSuppressionSettingKey,
            renderer = 'checkbox',
            name = l10n('SettingsTrapSettlementSuppressionName'),
            description = l10n('SettingsTrapSettlementSuppressionDescription'),
            default = true,
        },
        {
            key = common.trapAutoEquipProbeSettingKey,
            renderer = 'checkbox',
            name = l10n('SettingsTrapAutoEquipProbeName'),
            description = l10n('SettingsTrapAutoEquipProbeDescription'),
            default = true,
        },
    },
})

I.Settings.registerGroup({
    key = common.debugSettingsGroupKey,
    page = common.settingsPageKey,
    order = 10,
    l10n = common.l10n,
    name = l10n('SettingsDebugGroupName'),
    description = l10n('SettingsDebugGroupDescription'),
    permanentStorage = true,
    settings = {
        {
            key = common.debugLoggingSettingKey,
            renderer = 'checkbox',
            name = l10n('SettingsDebugLoggingName'),
            description = l10n('SettingsDebugLoggingDescription'),
            default = false,
        },
        {
            key = common.meleeContactMarkBindingSettingKey,
            renderer = compactBindings.rendererKey,
            name = l10n('SettingsMeleeContactMarkName'),
            description = l10n('SettingsMeleeContactMarkDescription'),
            default = common.meleeContactMarkBindingSettingKey,
            argument = {
                type = 'action',
                key = common.meleeContactMarkActionKey,
            },
        },
    },
})

return {engineHandlers=bindingHandlers}
