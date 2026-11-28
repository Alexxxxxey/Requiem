---@omw-context menu
-- Optional convenience controls. Core gameplay UI has its own settings owner.
local core = require('openmw.core')
local input = require('openmw.input')
local I = require('openmw.interfaces')
local common = require('scripts.RequiemUI.common')
if not I.Settings then return end
local bindingRenderer = require('scripts.Requiem.settings_binding').rendererKey
local L = core.l10n(common.l10n)
input.registerAction{
    key=common.closeActionKey, type=input.ACTION_TYPE.Boolean,
    l10n=common.l10n, name=L('SettingsCloseActionName'),
    description=L('SettingsCloseActionDescription'), defaultValue=false,
}
I.Settings.registerPage{
    key=common.settingsPageKey, l10n=common.l10n,
    name=L('SettingsPageName'), description=L('SettingsPageDescription'),
}
I.Settings.registerGroup{
    key=common.settingsGroupKey, page=common.settingsPageKey, order=0,
    l10n=common.l10n, name=L('SettingsGroupName'),
    description=L('SettingsGroupDescription'), permanentStorage=true,
    settings={
        {key=common.hubEnabledSettingKey, renderer='checkbox',
            name=L('SettingsNavigationName'), description=L('SettingsNavigationDescription'), default=true},
        {key=common.closeEnabledSettingKey, renderer='checkbox',
            name=L('SettingsCloseName'), description=L('SettingsCloseDescription'), default=true},
        {key=common.closeBindingSettingKey, renderer=bindingRenderer,
            name=L('SettingsCloseKeyName'), description=L('SettingsCloseKeyDescription'),
            default=common.closeBindingSettingKey,
            argument={type='action',key=common.closeActionKey}},
    },
}
local closeSettings={}
for _,mode in ipairs(common.closeModes) do
    closeSettings[#closeSettings+1]={key=common.closeModeSettingPrefix..mode.id,
        renderer='checkbox',name=L('CloseMode'..mode.id),default=mode.default==true}
end
I.Settings.registerGroup{
    key=common.closeModesGroupKey,page=common.settingsPageKey,order=1,
    l10n=common.l10n,name=L('SettingsCloseModesName'),
    description=L('SettingsCloseModesDescription'),permanentStorage=true,
    settings=closeSettings,
}
