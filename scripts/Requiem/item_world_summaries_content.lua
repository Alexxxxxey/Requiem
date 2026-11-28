-- Run after every equipment LOAD owner, including active/hybrid selectors.
---@omw-context load
local core=require('openmw.core')
local content=require('openmw.content')
return{engineHandlers={onContentFilesLoaded=function()
    require('scripts.Requiem.equipment_summary_records').register(content,core.l10n('Requiem'))
end}}
