-- Identifiers owned exclusively by the optional Requiem UI companion.
return {
    l10n='RequiemUI',
    settingsPageKey='RequiemUI',
    settingsGroupKey='Settings_RequiemUI',
    hubEnabledSettingKey='RequiemUI_NavigationEnabled',
    closeEnabledSettingKey='RequiemUI_CloseMenusEnabled',
    closeActionKey='RequiemUI_CloseMenusAction',
    closeBindingSettingKey='RequiemUI_CloseMenusBinding',
    closeModesGroupKey='Settings_RequiemUI_CloseModes',
    closeModeSettingPrefix='RequiemUI_CloseMode_',
    -- Ordinary dismissible windows only. System/chargen/confirmation modes
    -- are deliberately absent.
    closeModes={
        {id='Interface',default=true}, {id='Container',default=true},
        {id='Book',default=true}, {id='Scroll',default=true},
        {id='Journal',default=true}, {id='Rest',default=true},
        {id='QuickKeysMenu',default=true}, {id='Repair',default=true},
        {id='Dialogue',default=true}, {id='Barter'}, {id='Companion'}, {id='Alchemy'},
        {id='Enchanting'}, {id='SpellBuying'}, {id='SpellCreation'},
        {id='MerchantRepair'}, {id='Recharge'}, {id='Training'}, {id='Travel'},
    },
}
