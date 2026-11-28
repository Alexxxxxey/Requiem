-- Execute the real victim-local Combat consumers for all three actor classes.
local file=assert(io.open('scripts/Requiem/combat.lua'));local source=file:read('*a');file:close()
local body=assert(source:match('(function mageArmorRuntime.wardPhysicalReduction.-)\nlocal function adjustDamageForArmor'))
local function near(a,b)assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b))end
for _,kind in ipairs({'player','npc','humanoid-creature'})do
    local actor={kind=kind}
    local wardDR=50
    local owner={}
    local env=setmetatable({self=actor,mageArmorRuntime=owner,
        I={RequiemReflectChannel={getPhysicalDamageReductionPercent=function()return wardDR end}},
        pure={multiplicativeReduction=function(victim,key)
            assert(victim==actor and key=='lessPhysicalDamage');return {reductionPercent=20}
        end},
        clamp=function(value,lo,hi)return math.max(lo,math.min(hi,value))end,
    },{__index=_G})
    local load=assert(loadstring(body));setfenv(load,env);load()
    near(owner.wardPhysicalReduction(actor),.5)
    near(owner.wardPhysicalReduction({}),0)
    local all,pure,ward=owner.specialPhysicalReduction(actor)
    near(all,.6);near(pure,.2);near(ward,.5)
    wardDR=0;near(owner.specialPhysicalReduction(actor),.2)
    wardDR=80;near(owner.specialPhysicalReduction(actor),.84)
    env.I.RequiemReflectChannel=nil;near(owner.wardPhysicalReduction(actor),0)
end
print('PASS: actual victim-local Combat Ward DR/combined reduction for Player/NPC/humanoid Creature; unrelated victim and stopped source isolation')
