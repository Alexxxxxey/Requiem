-- Load the real PLAYER helper in a separate script environment. Older focused
-- casting fixtures omit UI/pause because those were outside their boundary;
-- supply ordinary gameplay defaults without replacing modeled live values.
return function(I, core, input, common, native)
    I=I or {}
    if I.UI==nil then I.UI={getMode=function()return nil end}end
    core=core or {}
    if core.isWorldPaused==nil then
        core=setmetatable({isWorldPaused=function()return false end},{__index=core})
    end
    input=input or {}
    common=common or require('scripts.Requiem.guard_common')
    native=native or {}
    local modules={['openmw.interfaces']=I,['openmw.core']=core,
        ['openmw.types']=native.types or {Player={isCharGenFinished=function()return true end}},
        ['openmw.self']=native.self or {},
        ['openmw.input']=input,['scripts.Requiem.guard_common']=common}
    local env=setmetatable({require=function(name)return assert(modules[name],name)end},{__index=_G})
    local progress=assert(loadfile('scripts/Requiem/chargen_progress.lua'))
    setfenv(progress,env);modules['scripts.Requiem.chargen_progress']=progress()
    local chunk=assert(loadfile('scripts/Requiem/gameplay_input.lua'))
    setfenv(chunk,env)
    return chunk()
end
