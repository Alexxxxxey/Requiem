local core=require('openmw.core')
local start=nil
return {interfaceName='RequiemSprintInput',interface={
 isCustomPressed=function()local elapsed=start and core.getSimulationTime()-start or 0;return elapsed>=4 and elapsed<14 end,
 isRunPressed=function()return false end},eventHandlers={SlowRunStart=function()start=core.getSimulationTime()end}}
