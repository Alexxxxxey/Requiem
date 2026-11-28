-- Execute both actual MENU owners; disabling the companion must leave core clean.
package.path='optional/requiem_ui/?.lua;'..package.path
local base=require('scripts.Requiem.guard_common')
local rendererKey=require('scripts.Requiem.settings_binding').rendererKey
local optional=require('scripts.RequiemUI.common')
assert(base.favoritesActionKey==nil and base.favoritesBindingSettingKey==nil)
assert(optional.l10n=='RequiemUI' and optional.settingsPageKey=='RequiemUI')
local actions,pages,groups,renderers={},{},{},{}
local I={Settings={}}
function I.Settings.registerRenderer(key,fn)
    assert(key==rendererKey and not renderers[key]);renderers[key]=fn
end
function I.Settings.registerPage(page)
    assert(not pages[page.key],'Duplicate settings page');pages[page.key]=page
end
function I.Settings.registerGroup(group)
    assert(pages[group.page] and not groups[group.key]);groups[group.key]=group
    for _,setting in ipairs(group.settings) do
        if setting.renderer==rendererKey then
            assert(setting.argument.type=='action' and actions[setting.argument.key],
                'Settings references an unregistered input action')
        end
    end
end
package.loaded['openmw.interfaces']=I
package.loaded['openmw.core']={l10n=function(context)
    assert(context=='Requiem' or context=='RequiemUI')
    return function(key)return context..':'..key end
end}
local saved={}
package.loaded['openmw.storage']={playerSection=function(name)
    assert(name=='OMWInputBindings')
    return {get=function(_,key)return saved[key] end,set=function(_,key,value)saved[key]=value end}
end}
package.loaded['openmw.input']={KEY={F=9},ACTION_TYPE={Boolean='Boolean'},registerAction=function(action)
    assert(not actions[action.key],'Duplicate input action');actions[action.key]=action
end}
local function count(values)local n=0;for _ in pairs(values)do n=n+1 end;return n end
dofile('scripts/Requiem/settings_menu.lua')
assert(pages[base.settingsPageKey] and not pages[optional.settingsPageKey])
assert(not actions[optional.favoritesActionKey] and not actions[optional.closeActionKey]
    and not groups[optional.settingsGroupKey] and not groups[optional.closeModesGroupKey])
assert(actions[base.perkMenuActionKey] and actions[base.guardActionKey]
    and actions[base.enchantingActionKey] and actions[base.cookingActionKey]
    and actions[base.smithingActionKey] and actions[base.staffCastActionKey])
for key,action in pairs(actions)do
    assert(not key:find('Favorites') and key~=optional.closeActionKey and action.l10n=='Requiem')
end
local coreActions,coreGroups=count(actions),count(groups)
local binding=saved[base.markFavoriteBindingSettingKey]
assert(binding.key==base.markFavoriteActionKey and binding.type=='action' and binding.device=='keyboard' and binding.button==9)
local markSetting
for _,setting in ipairs(groups[base.uiSettingsGroupKey].settings) do
    if setting.key==base.markFavoriteBindingSettingKey then markSetting=setting end
end
assert(markSetting and markSetting.argument.key==binding.key and markSetting.default==base.markFavoriteBindingSettingKey)
assert(markSetting.renderer==rendererKey and type(renderers[rendererKey])=='function')
dofile('optional/requiem_ui/scripts/RequiemUI/settings_menu.lua')
assert(count(actions)==coreActions+1 and count(groups)==coreGroups+2)
assert(actions[optional.closeActionKey].l10n=='RequiemUI'
    and actions[optional.closeActionKey].type=='Boolean'
    and actions[optional.closeActionKey].defaultValue==false)
assert(pages[optional.settingsPageKey].l10n=='RequiemUI')
local group=assert(groups[optional.settingsGroupKey])
assert(group.page==optional.settingsPageKey and group.l10n=='RequiemUI' and group.permanentStorage)
assert(#group.settings==3)
assert(group.settings[1].key==optional.hubEnabledSettingKey and group.settings[1].default==true)
assert(group.settings[2].key==optional.closeEnabledSettingKey and group.settings[2].default==true)
assert(group.settings[3].key==optional.closeBindingSettingKey
    and group.settings[3].renderer==rendererKey
    and group.settings[3].argument.key==optional.closeActionKey
    and group.settings[3].default==optional.closeBindingSettingKey)
local closeModes=assert(groups[optional.closeModesGroupKey])
assert(closeModes.page==optional.settingsPageKey and closeModes.l10n=='RequiemUI'
    and closeModes.permanentStorage and closeModes.order>group.order)
assert(#closeModes.settings==#optional.closeModes and #closeModes.settings==19)
local enabled=0
for index,mode in ipairs(optional.closeModes) do
    local setting=closeModes.settings[index]
    assert(setting.key==optional.closeModeSettingPrefix..mode.id and setting.renderer=='checkbox')
    assert(setting.default==(mode.default==true))
    if setting.default then enabled=enabled+1 end
end
assert(enabled==9,'Dialogue and the eight original defaults are initially enabled')
-- Both scripts can safely decline initialization without the public Settings interface.
local actionCount=count(actions)
I.Settings=nil
dofile('scripts/Requiem/settings_menu.lua')
dofile('optional/requiem_ui/scripts/RequiemUI/settings_menu.lua')
assert(count(actions)==actionCount)
-- A second menu initialization must honor a rebound or explicitly cleared key.
I.Settings={registerPage=function()end,registerGroup=function()end,registerRenderer=function()end}
package.loaded['openmw.input'].registerAction=function()end
for _,custom in ipairs({{device='keyboard',button=25},{type='action',button=41}}) do
    saved[base.markFavoriteBindingSettingKey]=custom
    dofile('scripts/Requiem/settings_menu.lua')
    assert(saved[base.markFavoriteBindingSettingKey]==custom)
end
print('PASS: core Toggle favorite binding, visible F default, rebind/clear persistence; optional navigation/native QuickKeys and close-mode settings')
