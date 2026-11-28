local sprint=false
return {interfaceName='RequiemSprintInput',interface={isCustomPressed=function()return sprint end,isRunPressed=function()return false end,setProbeSprint=function(value)sprint=value end}}
