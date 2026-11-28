-- Compact control for our Settings pages. Public Settings owns the row title,
-- wrapped description and persistence; this renderer shows only the binding.
local M={rendererKey='RequiemInputBinding'}
function M.register(settings)
    local core=require('openmw.core')
    local input=require('openmw.input')
    local storage=require('openmw.storage')
    local L=core.l10n('Requiem')
    local bindings=storage.playerSection('OMWInputBindings')
    local pending,tokens=nil,{}
    local function refresh(record)if record then record.set(record.id)end end
    local function controllerName(button)
        local names={'A','B','X','Y','Back','Guide','Start','LeftStick','RightStick',
            'LeftShoulder','RightShoulder','DPadUp','DPadDown','DPadLeft','DPadRight'}
        for _,name in ipairs(names)do
            local ok,code=pcall(function()return input.CONTROLLER_BUTTON[name]end)
            if ok and code==button then return L('SettingsBindingController'..name)end
        end
        return tostring(button)
    end
    local function label(id)
        if pending and pending.id==id then return L('SettingsBindingWaiting')end
        local binding=bindings:get(id)
        if not binding or not binding.device then return L('SettingsBindingUnassigned')end
        if binding.device=='keyboard'then return input.getKeyName(binding.button)end
        if binding.device=='mouse'then
            local name=({[1]='Left',[2]='Middle',[3]='Right'})[binding.button]
            return name and L('SettingsBindingMouse'..name)or L('SettingsBindingMouse',{button=tostring(binding.button)})
        end
        if binding.device=='controller'then return L('SettingsBindingController',{button=controllerName(binding.button)})end
        return L('SettingsBindingUnassigned')
    end
    settings.registerRenderer(M.rendererKey,function(id,set,arg)
        -- StorageSection:get may expose a read-only userdata rather than a table.
        assert(type(id)=='string'and arg~=nil and type(arg.key)=='string')
        assert(arg.type=='action'or arg.type=='trigger')
        local available=arg.type=='action'and input.actions or input.triggers
        assert(available and available[arg.key],'Unknown binding action '..arg.key)
        local ui=require('openmw.ui')
        local util=require('openmw.util')
        local async=require('openmw.async')
        local I=require('openmw.interfaces')
        local token={};tokens[id]=token
        local capture=async:callback(function(event)
            if tokens[id]~=token or event and event.button~=1 or pending then return false end
            -- Keep the existing physical assignment until a new press is
            -- committed; Escape writes the ordinary device-less clear.
            pending={id=id,set=set,type=arg.type,key=arg.key}
            refresh(pending)
            return false
        end)
        local caption={template=I.MWUI.templates.textParagraph,
            props={text=label(id),size=util.vector2(120,0),autoSize=true,readOnly=true,
                multiline=true,wordWrap=true,textAlignH=ui.ALIGNMENT.Center,propagateEvents=true},
            events={mouseClick=capture}}
        return {name='requiemBinding.'..id,template=I.MWUI.templates.box,
            content=ui.content({{template=I.MWUI.templates.padding,content=ui.content({caption})}}),
            events={mouseClick=capture}}
    end)
    local function commit(device,button)
        local record=pending
        if not record then return end
        pending=nil
        bindings:set(record.id,{device=device,button=button,type=record.type,key=record.key})
        refresh(record)
    end
    return {
        onKeyPress=function(key)commit(key.code~=input.KEY.Escape and'keyboard'or nil,key.code)end,
        onMouseButtonPress=function(button)commit('mouse',button)end,
        onControllerButtonPress=function(button)commit('controller',button)end,
        onStateChanged=function()
            local record=pending;pending=nil
            refresh(record)
        end,
    }
end
return M
