-- Native presentation defaults for domain models which exercise real menu
-- hint/controller code. A label click bubbles to its parent hint in OpenMW.
local ui=require('openmw.ui')
local core=require('openmw.core')
local input=package.loaded['openmw.input'] or {KEY={}}
package.loaded['openmw.input']=input
local storage=require('openmw.storage')
local util=require('openmw.util')
core.getGMST=core.getGMST or function()end
ui.TYPE.TextEdit=ui.TYPE.TextEdit or 'TextEdit'
ui.TYPE.Widget=ui.TYPE.Widget or 'Widget'
if ui.layers and type(ui.layers.insertAfter)~='function'then ui.layers.insertAfter=false end
local picker=package.loaded['scripts.Requiem.item_picker_ui']
if picker and not picker.keyboardAllowed then picker.keyboardAllowed=function()return true end end
local context=package.loaded['scripts.Requiem.context_ui']
if context and not context.keycap then
    context.keycap=function(label)
        return {type=ui.TYPE.Widget,props={size=util.vector2(math.max(24,#label*8+12),24)},content=ui.content({
            {type=ui.TYPE.Image,props={}},{type=ui.TYPE.Text,props={text=label,textSize=16}}})}
    end
end
input.KEY=input.KEY or {}
for name,code in pairs({E=18,R=19,Escape=1,Backspace=14})do
    if input.KEY[name]==nil then input.KEY[name]=code end
end
local section=storage.playerSection
storage.playerSection=function(name)
    local result=section(name)
    result.get=result.get or function()end
    return result
end
local create=ui.create
create=create or function(layout)return {layout=layout,update=function()end,destroy=function()end}end
ui.create=function(layout,...)
    local element=create(layout,...)
    if layout.name=='RequiemLoadoutHints'then
        ui.actionHintElements=ui.actionHintElements or {}
        ui.actionHintElements[#ui.actionHintElements+1]=element
        ui.actionHints=element
        local destroy=element.destroy
        element.destroy=function(self)
            if ui.actionHints==element then ui.actionHints=nil end
            return destroy(self)
        end
    end
    return element
end
function ui.findActionHint(label)
    if not ui.actionHints then return end
    for _,hint in ipairs(ui.actionHints.layout.content)do
        for _,child in ipairs(hint.content or {})do
            if child.name==hint.name..'.label' and child.props.text:find(label,1,true)then
                return {props=child.props,events={mouseClick=hint.events.mouseRelease,
                    mouseRelease=hint.events.mouseRelease},hint=hint}
            end
        end
    end
end
