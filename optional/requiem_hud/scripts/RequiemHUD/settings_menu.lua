---@omw-context menu
local settings=require('openmw.interfaces').Settings
if not settings then return end
settings.registerPage{key='RequiemHUD',l10n='RequiemHUD',name='Title',description='Description'}
settings.registerGroup{key='Settings_RequiemHUD',page='RequiemHUD',order=0,l10n='RequiemHUD',
    name='Display',permanentStorage=true,settings={
        {key='showHud',renderer='checkbox',name='ShowHud',description='ShowHudHint',default=true},
    }}
