local core=require('openmw.core')
local start=nil
return {interfaceName='RequiemSprintInput',interface={
 isCustomPressed=function()local t=start and core.getSimulationTime()-start or 0;return t>=7 and t<17 end,
 isRunPressed=function()return false end},eventHandlers={SlowRunStart=function()start=core.getSimulationTime()end}}
