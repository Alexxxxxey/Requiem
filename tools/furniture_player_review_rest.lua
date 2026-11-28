-- Isolated native PLAYER fixture only. Waiting/property permission is outside
-- this motion test; the chair owner's cancellation call still needs its interface.
return {interfaceName='RequiemPropertyRest',interface={cancel=function()end}}
