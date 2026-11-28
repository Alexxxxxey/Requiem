-- Actual staff input/timeline/payment callback dispatches the new shared spell route.
local file=assert(io.open('tools/test_staff_healing.lua'));local source=file:read('*a');file:close()
source=assert(source:match('^(.-)\n%-%- Early release'))
source=source:gsub('local profile=cfg.healing',"local profile=require('scripts.Requiem.staff_profiles').byKey('llotis')",1)
source=source:gsub("recordId='healing%-staff'",'recordId=profile.recordId',1)
assert(loadstring(source..'\n'..[[
local casts=0
I.RequiemCastingController={getMode=function()return 'none' end,
    releaseStaff=function(weapon,recordId)
        assert(weapon==staff and recordId==profile.recordId)
        casts=casts+1;return true
    end}
press();advance(.2);release();assert(casts==0 and #queue==0)
press();advance(cfg.prepareSeconds);assert(speed==0)
advance(3);assert(casts==0 and #queue==0,'prepared self spell must await button-up')
release();assert(#queue==1 and casts==0)
local beforeCharge=charge
paid();assert(casts==1 and speed>0 and charge==beforeCharge-profile.chargeCost)
advance(2);assert(casts==1 and not group)
print('PASS: Llothis actual staff button hold/READY/release and one paid shared spell dispatch with eqcastr recovery')
]]))()
