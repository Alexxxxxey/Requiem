-- Common cost attribution and own-stat return; engine gameplay is separate.
local b=require('scripts.Requiem.balance_config')
local function near(a,c)assert(math.abs(a-c)<1e-8,tostring(a)..' ~= '..tostring(c))end
local stat={current=10,base=100,modifier=20}
local actor={}
package.loaded['openmw.types']={Actor={stats={dynamic={magicka=function(a)
    assert(a==actor);return stat
end}}}}
local absorption=require('scripts.Requiem.spell_absorption')
near(absorption.value('requiem_fireball',false),60)
near(absorption.value('requiem_fireball',true),90)
near(absorption.value('requiem_fireball',false,{kind='scroll',recordId='requiem_scroll_fireball'}),60)
near(absorption.value('requiem_icewind',false)*.1,1)
near(absorption.value('requiem_icewind',true)*.1,2)
near(absorption.value('requiem_absorb_magicka',false)*.1,1)
near(absorption.value(b.staffTest.magnus.spellId,false,nil,b.staffTest.magnus)*.1,6)
near(absorption.value('requiem_firesparks',false,nil,b.staffTest.stream)*.1,3)
near(absorption.value('requiem_fire_cloak',false)*.25/b.destructionCloaks.duration,.25)
for id,def in pairs(b.illusion.controls) do
    near(absorption.value(id,false),def.baseCost)
end
local staffs=require('scripts.Requiem.staff_profiles')
for _,profile in ipairs(staffs.all()) do
    local value=absorption.value(profile.spellId,false,nil,profile)
    near(value,profile.kind=='channel' and profile.chargePerSecond
        or profile.chargeCost/(1+#(profile.extraSpellIds or {})))
end
near(absorption.value(b.staffTest.magnus.spellId,false,
    {kind='staff',recordId=b.staffTest.magnus.recordId}),60)
near(absorption.restore(actor,22),22);near(stat.current,32)
near(absorption.restore(actor,200),88);near(stat.current,120)
near(absorption.restore(actor,10),0)
stat.current=140;near(absorption.restore(actor,10),0);near(stat.current,140)
for _,amount in ipairs({-1,0,math.huge,0/0}) do near(absorption.restore(actor,amount),0)end
near(absorption.restore(actor,nil),0)
print('PASS absorption: shared base values, empowered/scroll/channel/staff/multi-effect attribution, capped own-stat credit, invalid and overfilled resources')
