local input=require('openmw.input')
local I=require('openmw.interfaces')
local common=require('scripts.Requiem.guard_common')
local id='RequiemCallPackGuar'
local section=require('openmw.storage').playerSection('OMWInputBindings')
input.registerTrigger{key=id,l10n='RequiemCitiesLite',name='whistleName',description='whistleDescription'}
if section:get(id)==nil then
    section:set(id,{type='trigger',key=id,device='keyboard',button=input.KEY.H})
end
I.Settings.registerGroup{key='SettingsRequiemPackGuar',page=common.settingsPageKey,
    order=30,l10n='RequiemCitiesLite',name='packGroup',permanentStorage=true,
    settings={{key=id,name='whistleName',description='whistleDescription',
        renderer=require('scripts.Requiem.settings_binding').rendererKey,
        default=id,argument={type='trigger',key=id}}}}
