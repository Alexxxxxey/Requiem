local rows={}
for _,north in ipairs({false,true})do for rig=1,2 do rows[#rows+1]={master='morrowind.esm',index=0x028371,cell="Caldera, Shenk's Shovel",record='req_bed_pillow_com02',kind='bed',berth=1,poseOnly=true,stripEquipment=true,restLoop=false,rig=rig,north=north,view=north and 2 or 3,variant=1}end end
rows.actorRecords={'brara morvayn','tuls valen'};rows.simulationScale=1;return rows
