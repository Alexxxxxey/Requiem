-- Real victim-local Soultrap route, with native ActiveSpells modeled.
local f=assert(io.open('tools/test_mysticism_absorb.lua'));local source=f:read('*a');f:close()
local prefix=assert(source:match('^(.-)\nplayer.magicka.current=10;'))
assert(loadstring(prefix.."\n"..[[
local captured={}
types.Actor.activeSpells=function(o)return {add=function(_,data)
    assert(o==current and data.ignoreReflect and data.ignoreResistances and data.ignoreSpellAbsorption)
    assert(data.id==balance.staffTest.soultrap.payloadId and data.caster)
    captured[#captured+1]={target=o,data=data}
end}end
local sequence=0
local function trap(victim,attacker)
    sequence=sequence+1;current=victim
    victim.api.eventHandlers.RequiemElementalStreamHit({hitId='soul:'..sequence,
        attacker=attacker,spellId='requiem_staff_soultrap_bolt',damage=balance.staffTest.soultrap.wardPower})
    flush()
end
trap(target,player);assert(#captured==1 and captured[1].data.caster==player)
assert(target.health.current==100 and target.magicka.current==100 and target.fatigue.current==100)
target.effects={reflect=100};trap(target,player);assert(#captured==2,'native Reflect must be ignored')
target.effects={spellabsorption=100};trap(target,player);assert(#captured==2)
target.effects={resistmagicka=100};trap(target,player);assert(#captured==2)
target.effects={};ward='block';trap(player,target);assert(#captured==2)
ward='mirror';trap(player,target);assert(#captured==3 and captured[3].target==target and captured[3].data.caster==player)
assert(xp==0)
print('PASS: native Soultrap after one owned Ward/Mirror/absorption/MR outcome, no native Reflect and no resource damage')
]]))()
