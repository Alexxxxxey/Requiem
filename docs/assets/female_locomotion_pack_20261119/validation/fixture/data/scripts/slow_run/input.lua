local core=require('openmw.core');local start
return {interfaceName='RequiemSprintInput',interface={isCustomPressed=function()local t=start and core.getSimulationTime()-start or 0;return t>=22 and t<26 end,isRunPressed=function()return false end},eventHandlers={SlowRunStart=function()start=core.getSimulationTime()end}}
