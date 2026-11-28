local stat={base=100,modifier=0,damage=0,progress=.37}
local factory=require('scripts.Requiem.native_sneak_gate')
local gate=factory.new(function() return stat end)
local function check(native,source)
    assert(math.max(0,stat.base+stat.modifier-stat.damage)==native)
    assert(gate.source()==source and stat.base==100 and stat.progress==.37)
end
assert(gate.sync(true).blocked);check(0,100)
for i=1,200 do gate.sync(true);check(0,100) end
assert(stat.damage==100,'no cumulative engine damage drift')
-- Standard crime awareness cannot distinguish raw 5 and raw 100 without mastery.
stat.base=5;gate.sync(true);assert(stat.damage==5 and stat.base-stat.damage==0)
stat.base=100;gate.sync(true);check(0,100)
local saved=gate.save()
gate=factory.new(function() return stat end);gate.load(saved);gate.sync(true);check(0,100)
-- Preserve outside damage and Fortify Skill, including after save/load and unlock.
stat.damage=stat.damage+12;stat.modifier=25
gate.sync(true);check(0,113);assert(stat.damage==125)
saved=gate.save();gate=factory.new(function() return stat end);gate.load(saved)
assert(stat.damage==12);gate.sync(true);check(0,113)
gate.sync(false);check(113,113);assert(stat.damage==12 and stat.modifier==25)
-- Enable again, then simulate Restore Skill. Reapply without generating damage debt.
gate.sync(true);stat.damage=0;gate.sync(true);check(0,125)
gate.sync(false);check(125,125);assert(stat.damage==0)
-- Owning restoration tracking alone must not suppress an allowed mastery build.
gate.sync(false);assert(gate.save().ownedNativeSneakDamage==0)
local absent=factory.new(function() return nil end)
assert(absent.sync(true)==nil and absent.source()==nil);absent.load({ownedNativeSneakDamage=100})
print('PASS: native Sneak gate, source UI value, perk toggles, external damage/fortify, current save/load, no drift')
