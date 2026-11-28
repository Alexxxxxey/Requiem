-- Minimal engine side of the real window placement controller for menu tests.
-- Some domain fixtures use a single content group in place of MWUI templates.
local ui = require('openmw.ui')
local util = require('openmw.util')
local content = ui.content
local methods = { __index = { add = table.insert } }
ui.content = function(rows) return setmetatable(content(rows), methods) end
ui.screenSize = ui.screenSize or function() return util.vector2(1920,1080) end
ui.TYPE.Widget = ui.TYPE.Widget or 'Widget'
ui.TYPE.Image = ui.TYPE.Image or 'Image'
ui.texture = ui.texture or function(spec) return spec end
util.color = util.color or {rgb=function(r,g,b) return {r=r,g=g,b=b} end}
local saved = {}
local storage = package.loaded['openmw.storage'] or {}
storage.playerSection = function()
    return {getCopy=function(_,key) return saved[key] end, set=function(_,key,value) saved[key]=value end}
end
package.loaded['openmw.storage'] = storage
package.loaded['scripts.Requiem.window_placement'] = nil
package.loaded['scripts.Requiem.service_window'] = nil
dofile('tools/fixtures/action_hints_ui.lua')

return function(rows,w,h)
    return {props={size=util.vector2(w,h)},content=ui.content({{content=rows}})}
end
